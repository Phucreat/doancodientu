# network_manager.gd
# Module giao tiếp mạng Ethernet UDP tốc độ cao (120Hz) với ESP32-S3 W5500 và phản hồi lực FFB
class_name NetworkManager
extends Node

const UDP_PORT: int = 9999
const HARDWARE_TIMEOUT: float = 0.25
var _last_input_stamp: int = -1
var control_hold := true
var reconnect_ready := false
var _previous_resume := false
var _window_focused := true
var joy_button: bool = false
var gear_fault: bool = false
var udp: PacketPeerUDP = PacketPeerUDP.new()

# Thông tin đối tác phần cứng ESP32-S3
var remote_ip: String = ""
var remote_port: int = 0
var is_hardware_connected: bool = false
var last_packet_time: float = 0.0
var pps: int = 0
var packet_count: int = 0
var pps_timer: float = 0.0

# Trạng thái điều khiển từ phần cứng
var steer: float = 0.0         # -1.0 .. 1.0
var throttle: float = 0.0      # 0.0 .. 1.0
var brake: float = 0.0         # 0.0 .. 1.0
var clutch: float = 0.0        # 0.0 .. 1.0
var gear: int = 0              # 0: N, 1..5: Số 1..5, 6: Số lùi R (Mặc định N)
var ignition: bool = false
var engine_start: bool = false
var headlights: int = 0        # 0: Tắt, 1: Chiếu gần, 2: Chiếu xa
var wipers: int = 0
var horn: bool = false
var hazard: bool = false
var turn_left: bool = false
var turn_right: bool = false
var joy_cam_x: float = 0.0
var joy_cam_y: float = 0.0

# Giá trị thô dành cho màn hình calibration và chẩn đoán phần cứng.
var raw_encoder_ticks: int = 0
var raw_throttle_adc: int = 0
var raw_brake_adc: int = 0
var raw_clutch_adc: int = 0

# Tham chiếu xe cho telemetry và kiểm tra dừng trước khi nhận rig.
var _auto_shift_car: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hold_controls()
	var listen_port := UDP_PORT
	# Isolated test runs must not receive or control a real rig.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rig-test-port="): listen_port = int(arg.get_slice("=", 1))
	var err = udp.bind(listen_port, "127.0.0.1" if listen_port != UDP_PORT else "0.0.0.0")
	if err == OK:
		print("[Ethernet UDP] Lắng nghe thành công tại cổng ", listen_port)
	else:
		printerr("[Ethernet UDP] Lỗi mở socket UDP: ", err)

func _process(delta: float) -> void:
	# 1. Đọc tất cả các gói tin UDP đang chờ trong buffer
	while udp.get_available_packet_count() > 0:
		var pkt = udp.get_packet()
		accept_packet(pkt, udp.get_packet_ip(), udp.get_packet_port())

	# Only validated packets refresh the hardware lease.
	var current_time = Time.get_ticks_msec() / 1000.0
	var was_connected := is_hardware_connected
	is_hardware_connected = last_packet_time > 0.0 and (current_time - last_packet_time) < HARDWARE_TIMEOUT
	if get_tree().paused and is_hardware_connected:
		control_hold = true
	if was_connected and not is_hardware_connected:
		control_hold = true
		reconnect_ready = false
	var resume_pressed := Input.is_key_pressed(KEY_F9)
	if resume_pressed and not _previous_resume:
		resume_controls(false)
	_previous_resume = resume_pressed
	if control_hold:
		_hold_controls()
	if control_hold or get_tree().paused or not _window_focused:
		send_feedback_to_hardware(0.0, 0.0, 0.0, 0, 0.0)

	# 3. Tính tần số gói tin (PPS)
	pps_timer += delta
	if pps_timer >= 1.0:
		pps = packet_count
		packet_count = 0
		pps_timer = 0.0

	# No keyboard fallback: absent hardware keeps the car stopped.
	if not is_hardware_connected:
		control_hold = true
		_hold_controls()

# Existing 27-byte V2 samples remain readable. New firmware sends exactly 28.
func valid_packet(pkt: PackedByteArray) -> bool:
	if pkt.size() == 14:
		for offset in [0, 2, 4]:
			if pkt.decode_u16(offset) > 4095: return false
		for offset in [6, 7, 8, 9]:
			if pkt[offset] > 1: return false
		return true
	if pkt.size() != 27 and pkt.size() != 28: return false
	if pkt.decode_u16(0) != 0x5349 or pkt.decode_u16(2) != 2: return false
	for offset in [12, 14, 16, 21, 23]:
		if pkt.decode_u16(offset) > 4095: return false
	return pkt[18] <= 6 and pkt[25] <= 1 and pkt.decode_u16(19) <= 0x3ff

func accept_packet(pkt: PackedByteArray, sender_ip: String, sender_port: int) -> bool:
	if not valid_packet(pkt): return false
	var now := Time.get_ticks_msec() / 1000.0
	var lease_active := last_packet_time > 0.0 and now - last_packet_time < HARDWARE_TIMEOUT
	if lease_active and (sender_ip != remote_ip or sender_port != remote_port): return false
	var stamp := int(pkt.decode_u32(10 if pkt.size() == 14 else 4))
	if lease_active and _last_input_stamp >= 0:
		var advance := (stamp - _last_input_stamp) & 0xffffffff
		if advance == 0 or advance >= 0x80000000: return false
	if not lease_active and (not remote_ip.is_empty() or is_instance_valid(_auto_shift_car)):
		control_hold = true
	_last_input_stamp = stamp
	parse_packet(pkt)
	if gear_fault: control_hold = true
	reconnect_ready = not gear_fault and throttle <= 0.03 and brake >= 0.5 and gear == 0 and not engine_start
	if control_hold:
		_hold_controls()
	remote_ip = sender_ip
	remote_port = sender_port
	last_packet_time = now
	is_hardware_connected = true
	packet_count += 1
	return true

func parse_packet(pkt: PackedByteArray) -> void:
	if not valid_packet(pkt): return
	gear_fault = pkt.size() >= 27 and (pkt[26] & 1) != 0
	var sp = StreamPeerBuffer.new()
	sp.data_array = pkt
	sp.big_endian = false # Little-Endian khớp với ESP32

	# --- GÓI V1: 14 BYTES (<HHHBBBBI) ---
	if pkt.size() == 14:
		var joy_x = sp.get_u16()
		var joy_y = sp.get_u16()
		var pedal_pr2 = sp.get_u16()
		var btn_joy = sp.get_u8()
		var btn_u1 = sp.get_u8()
		var btn_ign = sp.get_u8()
		var btn_haz = sp.get_u8()
		var _timestamp = sp.get_u32()
		raw_encoder_ticks = int(joy_x) - 2048
		raw_throttle_adc = pedal_pr2
		raw_brake_adc = 0
		raw_clutch_adc = 0

		var rig = get_node_or_null("/root/RigSettings")
		steer = rig.normalize_legacy_steering(joy_x) if rig else clampf((float(joy_x) - 2048.0) / 2048.0, -1.0, 1.0)
		throttle = rig.normalize_throttle(pedal_pr2) if rig else clampf(float(pedal_pr2) / 4095.0, 0.0, 1.0)
		brake = 0.0
		clutch = 0.0
		gear = 1 if btn_u1 == 1 else 0
		ignition = (btn_ign == 1)
		hazard = (btn_haz == 1)
		joy_button = btn_joy == 1
		engine_start = false
		headlights = 0
		wipers = 0
		horn = false
		turn_left = false
		turn_right = false
		joy_cam_x = (float(joy_x) - 2048.0) / 2048.0
		joy_cam_y = (float(joy_y) - 2048.0) / 2048.0

	# --- GÓI V2: 28 BYTES (Chuẩn 5 số sàn và full ngoại vi) ---
	elif pkt.size() == 27 or pkt.size() == 28:
		var magic = sp.get_u16()
		if magic == 0x5349: # 'SI'
			var _ver = sp.get_u16()
			var _timestamp = sp.get_u32()
			var encoder = sp.get_32() # Ticks encoder quang E38S6G5
			var raw_throttle = sp.get_u16() # PR3 (Ga)
			var raw_brake = sp.get_u16()    # PR2 (Phanh)
			var raw_clutch = sp.get_u16()   # PR1 (Côn)
			var raw_gear = sp.get_u8()      # 0: N, 1..5: Số 1..5, 6: R
			var mask = sp.get_u16()         # MCP23017 switches
			var j_x = sp.get_u16()
			var j_y = sp.get_u16()
			joy_button = sp.get_u8() != 0
			raw_encoder_ticks = encoder
			raw_throttle_adc = raw_throttle
			raw_brake_adc = raw_brake
			raw_clutch_adc = raw_clutch

			# Chuẩn hóa vô lăng (hỗ trợ cả góc lái tương đối và tuyệt đối)
			var rig = get_node_or_null("/root/RigSettings")
			steer = rig.normalize_encoder(encoder) if rig else clampf(float(encoder) / 8000.0, -1.0, 1.0)
			throttle = rig.normalize_throttle(raw_throttle) if rig else clampf(float(raw_throttle) / 4095.0, 0.0, 1.0)
			brake = rig.normalize_brake(raw_brake) if rig else clampf(float(raw_brake) / 4095.0, 0.0, 1.0)
			clutch = rig.normalize_clutch(raw_clutch) if rig else clampf(float(raw_clutch) / 4095.0, 0.0, 1.0)
			gear = clampi(raw_gear, 0, 6)

			# Giải mã bitmask các công tắc buồng lái
			ignition = (mask & (1 << 0)) != 0
			engine_start = (mask & (1 << 1)) != 0
			hazard = (mask & (1 << 2)) != 0
			headlights = 2 if (mask & (1 << 4)) != 0 else (1 if (mask & (1 << 3)) != 0 else 0)
			wipers = 2 if (mask & (1 << 6)) != 0 else (1 if (mask & (1 << 5)) != 0 else 0)
			horn = (mask & (1 << 7)) != 0
			turn_left = (mask & (1 << 8)) != 0
			turn_right = (mask & (1 << 9)) != 0

			joy_cam_x = clampf((float(j_x) - 2048.0) / 2048.0, -1.0, 1.0)
			joy_cam_y = clampf((float(j_y) - 2048.0) / 2048.0, -1.0, 1.0)

# Gửi ngược FFB Torque & Telemetry về ESP32-S3 qua Ethernet UDP
var ffb_seq: int = 0
func send_feedback_to_hardware(torque: float, speed_kmh: float, rpm: float, current_gear: int, rumble: float) -> void:
	if remote_ip == "" or remote_port == 0:
		return
	# Không cho motor giữ lực cũ khi rig vừa mất liên lạc.
	if not is_hardware_connected or control_hold or get_tree().paused or not _window_focused:
		torque = 0.0
		rumble = 0.0
	var rig = get_node_or_null("/root/RigSettings")
	if rig:
		torque = rig.process_ffb(torque)

	var sp = StreamPeerBuffer.new()
	sp.big_endian = false
	sp.put_u16(0x4642) # Magic 'FB'
	sp.put_16(clampi(int(round(torque)), -1000, 1000))
	sp.put_u16(clampi(int(round(speed_kmh * 10.0)), 0, 3500))
	sp.put_u16(clampi(int(round(rpm)), 0, 12000))
	sp.put_u8(clampi(current_gear, 0, 6))
	sp.put_u8(90) # Nhiệt độ nước 90C
	var fuel_percent := 0
	var running := rpm > 400.0
	if is_instance_valid(_auto_shift_car):
		fuel_percent = clampi(int(round(_auto_shift_car.current_fuel / maxf(_auto_shift_car.fuel_capacity, 0.01) * 100.0)), 0, 100)
		running = _auto_shift_car.engine_running
	sp.put_u8(fuel_percent)
	var flags: int = 0
	if running: flags |= (1 << 0)
	if hazard: flags |= (1 << 1)
	var blink := (Time.get_ticks_msec() / 500) % 2 == 0
	if is_instance_valid(_auto_shift_car):
		blink = _auto_shift_car.blinker_state
	if blink and (turn_left or hazard): flags |= (1 << 2)
	if blink and (turn_right or hazard): flags |= (1 << 3)
	if headlights > 0: flags |= (1 << 4)
	if headlights == 2: flags |= (1 << 5)
	sp.put_u8(flags)
	sp.put_u8(45) # Tần số rung gờ 45Hz
	sp.put_u8(clampi(int(round(rumble)), 0, 255))
	ffb_seq = (ffb_seq + 1) & 0xFFFF
	sp.put_u16(ffb_seq)

	udp.set_dest_address(remote_ip, remote_port)
	udp.put_packet(sp.data_array)

func _hold_controls() -> void:
	steer = 0.0
	throttle = 0.0
	brake = 1.0
	clutch = 1.0
	gear = 0
	engine_start = false
	ignition = false
	headlights = 0
	wipers = 0
	horn = false
	hazard = false
	turn_left = false
	turn_right = false
	joy_cam_x = 0.0
	joy_cam_y = 0.0
	joy_button = false

func resume_controls(use_keyboard: bool) -> bool:
	if not control_hold or get_tree().paused or not _window_focused:
		return false
	if is_instance_valid(_auto_shift_car) and _auto_shift_car.speed_kmh > 1.0:
		return false
	if _auto_shift_car is RigidBody3D and _auto_shift_car.linear_velocity.length() > 1.0 / 3.6:
		return false
	var fresh := last_packet_time > 0.0 and Time.get_ticks_msec() / 1000.0 - last_packet_time < HARDWARE_TIMEOUT
	if use_keyboard or not fresh or not reconnect_ready:
		return false
	control_hold = false
	return true

func control_status() -> String:
	if gear_fault and is_hardware_connected:
		return "LỖI CẦN SỐ • Nhiều công tắc số cùng bật • Về N, nhả ga, giữ phanh rồi F9"
	if not control_hold:
		return ""
	if is_hardware_connected:
		return "RIG TẠM KHÓA • Dừng xe, nhả ga, về N, giữ phanh rồi nhấn F9"
	return "CHỜ KẾT NỐI RIG • Đang giữ phanh • Kiểm tra Ethernet; nối lại, về N, nhả ga, giữ phanh rồi F9"

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_window_focused = false
		if is_hardware_connected:
			control_hold = true
			_hold_controls()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = true

func _exit_tree() -> void:
	control_hold = true
	if not remote_ip.is_empty():
		send_feedback_to_hardware(0.0, 0.0, 0.0, 0, 0.0)
	udp.close()
