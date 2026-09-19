# network_manager.gd
# Module giao tiếp mạng Ethernet UDP tốc độ cao (120Hz) với ESP32-S3 W5500 và phản hồi lực FFB
class_name NetworkManager
extends Node

const UDP_PORT: int = 9999
var udp: PacketPeerUDP = PacketPeerUDP.new()

# Thông tin đối tác phần cứng ESP32-S3
var remote_ip: String = ""
var remote_port: int = 0
var is_hardware_connected: bool = false
var last_packet_time: float = 0.0
var pps: int = 0
var packet_count: int = 0
var pps_timer: float = 0.0

# Trạng thái điều khiển (Hợp nhất giữa Phần Cứng và Bàn phím)
var steer: float = 0.0         # -1.0 .. 1.0
var throttle: float = 0.0      # 0.0 .. 1.0
var brake: float = 0.0         # 0.0 .. 1.0
var clutch: float = 0.0        # 0.0 .. 1.0
var gear: int = 1              # 0: N, 1..5: Số 1..5, 6: Số lùi R (Mặc định số 1)
var ignition: bool = true
var engine_start: bool = false
var headlights: int = 0        # 0: Tắt, 1: Chiếu gần, 2: Chiếu xa
var wipers: int = 0
var horn: bool = false
var hazard: bool = false
var turn_left: bool = false
var turn_right: bool = false
var joy_cam_x: float = 0.0
var joy_cam_y: float = 0.0

# Tham chiếu xe hiện tại cho auto-shift (được set bởi CarBase._ready)
var _auto_shift_car: Node = null
var _prev_key_q: bool = false
var _prev_key_e: bool = false
var _prev_key_z: bool = false

func _ready() -> void:
	var err = udp.bind(UDP_PORT, "0.0.0.0")
	if err == OK:
		print("[Ethernet UDP] Lắng nghe thành công tại cổng ", UDP_PORT)
	else:
		printerr("[Ethernet UDP] Lỗi mở socket UDP: ", err)

func _process(delta: float) -> void:
	# 1. Đọc tất cả các gói tin UDP đang chờ trong buffer
	while udp.get_available_packet_count() > 0:
		var pkt = udp.get_packet()
		remote_ip = udp.get_packet_ip()
		remote_port = udp.get_packet_port()
		last_packet_time = Time.get_ticks_msec() / 1000.0
		packet_count += 1
		parse_packet(pkt)

	# 2. Kiểm tra trạng thái kết nối phần cứng (timeout 1.5 giây)
	var current_time = Time.get_ticks_msec() / 1000.0
	is_hardware_connected = (current_time - last_packet_time) < 1.5

	# 3. Tính tần số gói tin (PPS)
	pps_timer += delta
	if pps_timer >= 1.0:
		pps = packet_count
		packet_count = 0
		pps_timer = 0.0

	# 4. Nếu không có phần cứng cắm mạng, cập nhật từ Bàn phím
	if not is_hardware_connected:
		update_from_keyboard(delta)

func parse_packet(pkt: PackedByteArray) -> void:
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

		steer = clampf((float(joy_x) - 2048.0) / 2048.0, -1.0, 1.0)
		throttle = clampf(float(pedal_pr2) / 4095.0, 0.0, 1.0)
		brake = 0.0
		clutch = 0.0
		gear = 1 if btn_u1 == 1 else 0
		ignition = (btn_ign == 1)
		hazard = (btn_haz == 1)
		joy_cam_x = (float(joy_x) - 2048.0) / 2048.0
		joy_cam_y = (float(joy_y) - 2048.0) / 2048.0

	# --- GÓI V2: 28 BYTES (Chuẩn 5 số sàn và full ngoại vi) ---
	elif pkt.size() >= 28:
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
			var j_x = sp.get_16()
			var j_y = sp.get_16()
			var _btn_j = sp.get_u8()

			# Chuẩn hóa vô lăng (hỗ trợ cả góc lái tương đối và tuyệt đối)
			if abs(encoder) <= 2048:
				steer = clampf(float(encoder) / 2048.0, -1.0, 1.0)
			else:
				steer = clampf(float(encoder) / 8000.0, -1.0, 1.0)

			throttle = clampf(float(raw_throttle) / 4095.0, 0.0, 1.0)
			brake = clampf(float(raw_brake) / 4095.0, 0.0, 1.0)
			clutch = clampf(float(raw_clutch) / 4095.0, 0.0, 1.0)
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

func update_from_keyboard(delta: float) -> void:
	# Vô lăng: A / D hoặc Mũi tên Trái / Phải
	# VehicleBody3D: steering > 0 = quay TRÁI, steering < 0 = quay PHẢI
	# A = quay trái (nhìn trên màn hình) → +1.0, D = quay phải → -1.0
	var target_steer: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		target_steer += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		target_steer -= 1.0
	steer = move_toward(steer, target_steer, 6.0 * delta)

	# Xi nhan Q (Trái) / E (Phải) / Z (Đèn báo nguy Hazard)
	var key_q = Input.is_key_pressed(KEY_Q)
	if key_q and not _prev_key_q:
		turn_left = not turn_left
		if turn_left:
			turn_right = false
			hazard = false
	_prev_key_q = key_q

	var key_e = Input.is_key_pressed(KEY_E)
	if key_e and not _prev_key_e:
		turn_right = not turn_right
		if turn_right:
			turn_left = false
			hazard = false
	_prev_key_e = key_e

	var key_z = Input.is_key_pressed(KEY_Z)
	if key_z and not _prev_key_z:
		hazard = not hazard
		if hazard:
			turn_left = false
			turn_right = false
	_prev_key_z = key_z

	# Kiểm tra người chơi có nhấn phím gài số thủ công (0..5) không
	var manual_gear_pressed: bool = false
	if Input.is_key_pressed(KEY_0): gear = 0; manual_gear_pressed = true
	elif Input.is_key_pressed(KEY_1): gear = 1; manual_gear_pressed = true
	elif Input.is_key_pressed(KEY_2): gear = 2; manual_gear_pressed = true
	elif Input.is_key_pressed(KEY_3): gear = 3; manual_gear_pressed = true
	elif Input.is_key_pressed(KEY_4): gear = 4; manual_gear_pressed = true
	elif Input.is_key_pressed(KEY_5): gear = 5; manual_gear_pressed = true

	var w_pressed = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var s_pressed = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)

	# VẬN HÀNH THỰC TẾ: TỰ ĐỘNG LÙI KHI NHẤN S & TIẾN KHI NHẤN W
	var target_throttle: float = 0.0
	var target_brake: float = 0.0
	var cur_speed = _auto_shift_car.speed_kmh if _auto_shift_car != null else 0.0

	if not manual_gear_pressed and _auto_shift_car != null:
		if gear == 6:
			# Đang ở số lùi (R)
			if s_pressed:
				# Giữ S để lùi tiếp
				target_throttle = 1.0
				target_brake = 0.0
			elif w_pressed:
				# Nhấn W khi đang lùi -> Phanh lại, khi dừng thì về số 1 để tiến
				if cur_speed > 3.0:
					target_throttle = 0.0
					target_brake = 1.0
				else:
					gear = 1
					target_throttle = 1.0
					target_brake = 0.0
			else:
				target_throttle = 0.0
				target_brake = 0.0
		else:
			# Đang ở số tiến (1..5) hoặc Mo (0)
			if w_pressed:
				target_throttle = 1.0
				target_brake = 0.0
			elif s_pressed:
				if cur_speed > 3.5:
					# Đang chạy nhanh mà nhấn S -> Phanh giảm tốc
					target_throttle = 0.0
					target_brake = 1.0
				else:
					# Đã dừng lại hoặc tốc độ rất chậm (<3.5 km/h) mà nhấn S -> Tự động vào số lùi (R)
					gear = 6
					target_throttle = 1.0
					target_brake = 0.0
			else:
				target_throttle = 0.0
				target_brake = 0.0

			# Tự động sang số tiến (1 -> 5) theo tốc độ khi không gài số thủ công
			if gear != 6 and gear != 0:
				if cur_speed < 36.0:
					gear = 1
				elif cur_speed < 68.0:
					gear = 2
				elif cur_speed < 108.0:
					gear = 3
				elif cur_speed < 162.0:
					gear = 4
				else:
					gear = 5
	else:
		# Chế độ thủ công thông thường
		target_throttle = 1.0 if w_pressed else 0.0
		target_brake = 1.0 if s_pressed else 0.0

	throttle = move_toward(throttle, target_throttle, 8.0 * delta)
	brake = move_toward(brake, target_brake, 8.0 * delta)

	# Côn: Phím C hoặc Space
	var target_clutch: float = 1.0 if (Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_SPACE)) else 0.0
	clutch = move_toward(clutch, target_clutch, 10.0 * delta)

	# Khởi động: Phím Enter
	if Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_ENTER):
		engine_start = true
	else:
		engine_start = false

	# Còi xe: Phím H
	if Input.is_key_pressed(KEY_H):
		horn = true
	else:
		horn = false

# Gửi ngược FFB Torque & Telemetry về ESP32-S3 qua Ethernet UDP
var ffb_seq: int = 0
func send_feedback_to_hardware(torque: float, speed_kmh: float, rpm: float, current_gear: int, rumble: float) -> void:
	if remote_ip == "" or remote_port == 0:
		return

	var sp = StreamPeerBuffer.new()
	sp.big_endian = false
	sp.put_u16(0x4642) # Magic 'FB'
	sp.put_16(clampi(int(round(torque)), -1000, 1000))
	sp.put_u16(clampi(int(round(speed_kmh * 10.0)), 0, 3500))
	sp.put_u16(clampi(int(round(rpm)), 0, 12000))
	sp.put_u8(clampi(current_gear, 0, 6))
	sp.put_u8(90) # Nhiệt độ nước 90C
	sp.put_u8(100) # Nhiên liệu 100%
	var flags: int = 0
	if rpm > 400: flags |= (1 << 0)
	if headlights > 0: flags |= (1 << 4)
	sp.put_u8(flags)
	sp.put_u8(45) # Tần số rung gờ 45Hz
	sp.put_u8(clampi(int(round(rumble)), 0, 255))
	ffb_seq = (ffb_seq + 1) & 0xFFFF
	sp.put_u16(ffb_seq)

	udp.set_dest_address(remote_ip, remote_port)
	udp.put_packet(sp.data_array)
