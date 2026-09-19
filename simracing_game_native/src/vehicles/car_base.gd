# car_base.gd
# Lớp cơ sở điều khiển Động lực học xe đua 5 số sàn (VehicleBody3D) chuẩn Forza Horizon
class_name CarBase
extends VehicleBody3D

@export var car_name: String = "Sports Car"
@export var max_engine_torque: float = 480.0    # Nm
@export var idle_rpm: float = 900.0
@export var redline_rpm: float = 8200.0
@export var max_steer_angle: float = 0.55       # ~31.5 độ bánh lái

# Hộp số sàn 5 cấp (5-Speed Manual Transmission + Reverse)
# Index 0: N, 1: 1st, 2: 2nd, 3: 3rd, 4: 4th, 5: 5th, 6: Reverse
@export var gear_ratios: Array[float] = [0.0, 3.82, 2.15, 1.48, 1.10, 0.88, -3.50]
@export var final_drive: float = 3.77
@export var tire_radius: float = 0.33           # m

# Trạng thái động cơ & truyền động
var rpm: float = 0.0
var speed_kmh: float = 0.0
var prev_speed_kmh: float = 0.0
var engine_running: bool = false
var is_cranking: bool = false
var current_gear: int = 0
var ffb_torque: float = 0.0                     # -1000 .. +1000
var is_on_curb: bool = false
var prev_throttle: float = 0.0

# Góc nghiêng thân xe (Chassis Roll & Pitch Dynamics)
var chassis_roll: float = 0.0
var chassis_pitch: float = 0.0

# Tham chiếu các bánh xe VehicleWheel3D
@onready var wheel_fl: VehicleWheel3D = $WheelFL
@onready var wheel_fr: VehicleWheel3D = $WheelFR
@onready var wheel_rl: VehicleWheel3D = $WheelRL
@onready var wheel_rr: VehicleWheel3D = $WheelRR

var network: NetworkManager

# Hệ thống Âm thanh Đa tầng & Chiếu sáng
var engine_audio: AudioStreamPlayer3D
var screech_audio: AudioStreamPlayer3D
var turbo_audio: AudioStreamPlayer3D
var wind_audio: AudioStreamPlayer

var headlights_on: bool = true
var light_fl: SpotLight3D
var light_fr: SpotLight3D
var brake_light_mat: StandardMaterial3D
var brake_mesh_l: MeshInstance3D
var brake_mesh_r: MeshInstance3D

# Lửa pô Backfire & Khói lốp GPU
var flame_l: MeshInstance3D
var flame_r: MeshInstance3D
var flame_light: OmniLight3D
var flame_timer: float = 0.0
var smoke_rl: GPUParticles3D
var smoke_rr: GPUParticles3D
var smoke_fl: GPUParticles3D  # Khói bánh trước khi phanh gấp
var smoke_fr: GPUParticles3D

# Khói xả exhaust liên tục
var exhaust_smoke_l: GPUParticles3D
var exhaust_smoke_r: GPUParticles3D

# Lửa ống xả particles
var flame_particles_l: GPUParticles3D
var flame_particles_r: GPUParticles3D

# Đèn lùi (Reverse Lights) & Xi nhan (Turn Signals)
var reverse_light_mat: StandardMaterial3D
var reverse_mesh_l: MeshInstance3D
var reverse_mesh_r: MeshInstance3D
var reverse_light: SpotLight3D

var indicator_mat_l: StandardMaterial3D
var indicator_mat_r: StandardMaterial3D
var indicator_mesh_fl: MeshInstance3D
var indicator_mesh_fr: MeshInstance3D
var indicator_mesh_rl: MeshInstance3D
var indicator_mesh_rr: MeshInstance3D
var indicator_light_fl: OmniLight3D
var indicator_light_fr: OmniLight3D
var indicator_light_rl: OmniLight3D
var indicator_light_rr: OmniLight3D
var blinker_timer: float = 0.0
var blinker_state: bool = false
var blinker_audio: AudioStreamPlayer
var rearview_cam: Camera3D

var prev_l_pressed: bool = false
var prev_r_pressed: bool = false

# 3D Cockpit Interior & Vô Lăng
var cockpit_node: Node3D = null
var steering_wheel_node: Node3D = null
var cluster_speed_lbl: Label3D = null
var cluster_gear_lbl: Label3D = null
var is_cockpit_view: bool = true
var hood_mesh_inst: MeshInstance3D = null

# Hệ thống Độ Bền Xe & Hỏng Hóc Tai Nạn (Vehicle Health & Crash System)
var vehicle_health: float = 100.0
var is_wrecked: bool = false
var is_in_water: bool = false
var prev_velocity: Vector3 = Vector3.ZERO
var crash_cooldown: float = 0.0
var startup_grace_timer: float = 3.0

var crash_audio: AudioStreamPlayer3D = null
var splash_audio: AudioStreamPlayer3D = null
var engine_fire: GPUParticles3D = null
var engine_steam: GPUParticles3D = null
var spark_particles: GPUParticles3D = null
var water_splash: GPUParticles3D = null
var dirt_smoke_l: GPUParticles3D = null
var dirt_smoke_r: GPUParticles3D = null

# Auto-respawn khi lạc đường
var off_track_timer: float = 0.0

# Hệ thống Nhiên Liệu & Tiêu Hao Xăng (Fuel & Gas System)
var fuel_capacity: float = 60.0 # Dung tích bình xăng 60 Lít
var current_fuel: float = 60.0  # Mức xăng hiện tại (Lít)
var is_out_of_fuel: bool = false
var is_refueling: bool = false

# ═══════════════════════════════════════════════════════
# 🏁 HỆ THỐNG GIẢI ĐUA FORZA HORIZON (RACE TELEMETRY & LAPS)
# ═══════════════════════════════════════════════════════
signal lap_completed(lap_number: int, lap_time: float, is_final_lap: bool)
signal race_finished_victory(total_time: float, best_lap: float)

var race_active: bool = false
var in_countdown: bool = false
var lap_count: int = 1
var total_laps: int = 3
var lap_times: Array[float] = []
var current_lap_time: float = 0.0
var best_lap_time: float = 9999.0
var race_total_time: float = 0.0
var top_speed_reached: float = 0.0
var lap_cooldown: float = 0.0
var prev_car_pos: Vector3 = Vector3.ZERO
var lap_distance_traveled: float = 0.0

func _ready() -> void:
	network = get_node_or_null("/root/RaceCircuit/NetworkManager")
	if not network:
		network = get_node_or_null("/root/CoastalTrack/NetworkManager")

	engine_running = true
	rpm = idle_rpm
	setup_car_materials()
	setup_cockpit_interior()
	setup_engine_audio()
	setup_screech_audio()
	setup_turbo_audio()
	setup_wind_audio()
	setup_lights()
	setup_exhaust_flames()
	setup_tire_smoke()
	setup_exhaust_smoke()
	setup_blinker_audio()
	setup_rearview_mirror()
	setup_damage_fx()

	# Mặc định ẩn vỏ ngoài CAD ở góc nhìn tài xế để chống tuyệt đối việc clipping trần xe
	set_cockpit_view_active(true)

	# Đăng ký với NetworkManager để auto-shift đọc được speed_kmh
	if is_instance_valid(network):
		network._auto_shift_car = self

func set_cockpit_view_active(active: bool) -> void:
	is_cockpit_view = active
	if has_node("ModelInstance"):
		$ModelInstance.visible = not active
	if cockpit_node:
		cockpit_node.visible = active

func start_countdown() -> void:
	in_countdown = true
	race_active = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	engine_force = 0.0
	brake = 85.0

func activate_race() -> void:
	in_countdown = false
	race_active = true
	brake = 0.0
	current_lap_time = 0.0
	race_total_time = 0.0
	lap_count = 1
	lap_times.clear()
	lap_distance_traveled = 0.0
	prev_car_pos = global_position
	print("[CAR BASE] 🟢 XUẤT PHÁT! Cuộc đua chính thức bắt đầu.")

func check_start_line_crossing(start_pos: Vector3, start_dir: Vector3) -> bool:
	if not race_active:
		return false

	var curr_pos = global_position
	if prev_car_pos == Vector3.ZERO:
		prev_car_pos = curr_pos
		return false

	lap_distance_traveled += curr_pos.distance_to(prev_car_pos)

	# Tọa độ hình chiếu có dấu theo hướng tiến start_dir
	var d_prev = (prev_car_pos - start_pos).dot(start_dir)
	var d_curr = (curr_pos - start_pos).dot(start_dir)
	var to_curr = curr_pos - start_pos
	var lat_vec = to_curr - start_dir * d_curr
	var dist_lat = lat_vec.length()

	# Xe vừa cắt qua mặt phẳng vạch đích từ phía sau ra phía trước
	var crossed = (d_prev <= 0.0 and d_curr > 0.0 and dist_lat < 24.0)

	# Chỉ tính hoàn thành vòng khi đã chạy tối thiểu 200m của vòng đó và hết cooldown
	if crossed and lap_distance_traveled > 200.0 and lap_cooldown <= 0.0:
		lap_cooldown = 10.0
		lap_distance_traveled = 0.0
		var lap_time = current_lap_time
		lap_times.append(lap_time)

		if lap_time < best_lap_time and lap_time > 8.0:
			best_lap_time = lap_time
			print("[CAR BASE] ⚡ KỶ LỤC VÒNG MỚI: ", best_lap_time, " giây!")

		lap_count += 1
		current_lap_time = 0.0
		var is_final = (lap_count == total_laps)
		var is_finished = (lap_count > total_laps)

		print("[CAR BASE] 🏁 Qua vạch đích! Chuyển sang vòng: ", lap_count, " / ", total_laps)
		lap_completed.emit(lap_count - 1, lap_time, is_final)

		if is_finished:
			race_active = false
			print("[CAR BASE] 🏆 HOÀN THÀNH TOÀN BỘ CUỘC ĐUA!")
			race_finished_victory.emit(race_total_time, best_lap_time)
			return true

	prev_car_pos = curr_pos
	return false

func _physics_process(delta: float) -> void:
	# Cập nhật thời gian vòng đua và thời gian hồi
	if race_active:
		current_lap_time += delta
		race_total_time += delta
	if lap_cooldown > 0.0:
		lap_cooldown -= delta

	# 1. Đọc dữ liệu đầu vào từ NetworkManager hoặc Bàn phím
	var input_steer: float = network.steer if is_instance_valid(network) else 0.0
	var input_throttle: float = network.throttle if is_instance_valid(network) else 0.0
	var input_brake: float = network.brake if is_instance_valid(network) else 0.0
	var input_clutch: float = network.clutch if is_instance_valid(network) else 0.0
	var target_gear: int = network.gear if is_instance_valid(network) else 0

	# Khóa ga/phanh khi đang đếm ngược xuất phát 3-2-1
	if in_countdown:
		input_throttle = 0.0
		input_brake = 1.0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO

	# Xử lý khi xe bị tai nạn phá hủy hoàn toàn (Wrecked / Total Loss)
	if is_wrecked:
		input_throttle = 0.0
		engine_running = false
		rpm = move_toward(rpm, 0.0, 3500.0 * delta)
		brake = 85.0
		steering = move_toward(steering, 0.0, 4.0 * delta)
		if crash_audio and not crash_audio.playing and engine_fire and not engine_fire.emitting:
			engine_fire.emitting = true

	# 2. Quản lý Đề nổ (Ignition & Starter) & Nhiên Liệu Xăng
	var ign = network.ignition if is_instance_valid(network) else true
	var start_cmd = network.engine_start if is_instance_valid(network) else false
	if is_out_of_fuel or current_fuel <= 0.0:
		engine_running = false
		input_throttle = 0.0
		is_out_of_fuel = true
	elif ign and not is_wrecked:
		if start_cmd or (input_throttle > 0.05 and not engine_running):
			engine_running = true
			if rpm < idle_rpm:
				rpm = idle_rpm + 500.0
	else:
		engine_running = false

	# Tiêu hao nhiên liệu theo vòng tua động cơ & chân ga
	if engine_running and not is_wrecked and not is_refueling:
		var fuel_rate = (0.015 + (rpm / max(redline_rpm, 1000.0)) * 0.045 * (0.3 + input_throttle * 0.7))
		current_fuel = maxf(0.0, current_fuel - fuel_rate * delta)
		if current_fuel <= 0.0:
			is_out_of_fuel = true
			engine_running = false
			print("[CAR BASE] ⛽ HẾT XĂNG! Động cơ đã tắt máy.")
			var hud = get_node_or_null("/root/RaceCircuit/MotorsportHUD")
			if not hud:
				hud = get_node_or_null("/root/CoastalTrack/MotorsportHUD")
			if hud and hud.has_method("show_violation"):
				hud.show_violation("⛽ HẾT XĂNG! Xe đã tắt máy. Hãy vào Trạm Xăng hoặc nhấn [R]!")

	# 3. Tính toán vận tốc xe (+Z là chiều tiến của VehicleBody3D)
	var forward_vec = global_transform.basis.z
	var current_velocity = linear_velocity
	var forward_speed = current_velocity.dot(forward_vec)
	speed_kmh = abs(forward_speed) * 3.6

	if speed_kmh > top_speed_reached:
		top_speed_reached = speed_kmh

	# 4. HỆ THỐNG LÁI BIẾN THIÊN THEO TỐC ĐỘ (Speed-Sensitive Steering Filter)
	var speed_ratio = clampf(speed_kmh / 220.0, 0.0, 1.0)
	var effective_max_steer = lerp(max_steer_angle, max_steer_angle * 0.22, speed_ratio)
	var target_steering = input_steer * effective_max_steer

	var steer_speed = 7.0 if speed_kmh > 70.0 else 14.0
	steering = move_toward(steering, target_steering, steer_speed * delta)

	# 5. KHÍ ĐỘNG HỌC LỰC ÉP MẶT ĐƯỜNG (Aerodynamic Downforce)
	var downforce = current_velocity.length_squared() * 1.65
	apply_central_force(-global_transform.basis.y * downforce)

	# 6. HIỆU ỨNG NGHIÊNG LẮC THÂN XE (Chassis Roll & Pitch Body Dynamics)
	var lat_accel = -linear_velocity.dot(global_transform.basis.x)
	var target_roll = clampf(lat_accel * 0.006, -0.065, 0.065)
	var long_accel = (speed_kmh - prev_speed_kmh) / max(delta, 0.001)
	var target_pitch = clampf(long_accel * 0.0006, -0.04, 0.04)

	chassis_roll = move_toward(chassis_roll, target_roll, 5.0 * delta)
	chassis_pitch = move_toward(chassis_pitch, target_pitch, 6.0 * delta)

	if has_node("ModelInstance"):
		var mi = $ModelInstance
		mi.rotation.z = chassis_roll
		mi.rotation.x = chassis_pitch
	prev_speed_kmh = speed_kmh

	# 7. Mô phỏng Động cơ & Côn sàn 5 số
	current_gear = target_gear
	var gear_ratio = gear_ratios[current_gear] if current_gear < gear_ratios.size() else 0.0

	var effective_clutch = input_clutch
	if is_instance_valid(network) and not network.is_hardware_connected and input_clutch < 0.05 and speed_kmh < 15.0 and current_gear != 0:
		effective_clutch = clampf(1.0 - (input_throttle * 0.85 + speed_kmh / 15.0), 0.0, 1.0)
	var clutch_engagement = 1.0 - effective_clutch

	var wheel_rpm = (abs(forward_speed) / (2.0 * PI * tire_radius)) * 60.0
	var driveshaft_rpm = wheel_rpm * abs(gear_ratio) * final_drive

	if engine_running and not is_wrecked:
		if current_gear == 0 or clutch_engagement < 0.15:
			var target_rpm = idle_rpm + input_throttle * (redline_rpm - idle_rpm)
			rpm = move_toward(rpm, target_rpm, 7500.0 * delta)
		else:
			var target_rpm = max(idle_rpm, driveshaft_rpm)
			rpm = move_toward(rpm, target_rpm, 4500.0 * delta)
			rpm += input_throttle * 650.0 * delta

		if rpm < idle_rpm: rpm = idle_rpm
		# Rev Limiter Backfire
		if rpm >= redline_rpm:
			rpm = redline_rpm - randf_range(60.0, 180.0)
			trigger_backfire()
	else:
		rpm = move_toward(rpm, 0.0, 1500.0 * delta)

	# 8. Truyền lực kéo xuống bánh sau (RWD) hoặc cả 4 bánh (AWD cho Bugatti)
	var drive_force: float = 0.0
	if engine_running and current_gear != 0 and not in_countdown and not is_wrecked:
		var health_factor = clampf(vehicle_health / 100.0 + 0.3, 0.3, 1.0)
		var torque_curve = sin(clampf((rpm - 1000.0) / 7000.0 * PI, 0.0, PI))
		var current_torque = max_engine_torque * health_factor * (0.6 + 0.4 * torque_curve) * input_throttle
		drive_force = (current_torque * abs(gear_ratio) * final_drive * clutch_engagement) / tire_radius
		if current_gear == 6:
			drive_force = -abs(drive_force) * 1.6 # Lực lùi cực mạnh, leo dốc vượt lầy
		else:
			drive_force = abs(drive_force)

	engine_force = drive_force * 0.5
	brake = input_brake * 85.0 if not in_countdown else 85.0

	# 9. Kiểm tra độ trượt lốp (Wheel Slip) để kích hoạt Khói lốp & Tiếng rít
	var slip_speed = abs(linear_velocity.dot(global_transform.basis.x))
	var is_burnout = (current_gear == 1 and input_throttle > 0.8 and speed_kmh < 35.0 and not in_countdown)
	var is_drifting = (slip_speed > 3.8 and speed_kmh > 20.0)
	var is_hard_braking = (input_brake > 0.7 and speed_kmh > 40.0)

	update_tire_effects(is_burnout or is_drifting, is_drifting or is_hard_braking, slip_speed, delta)

	# 10. Kiểm tra va chạm & Gia tốc giảm tốc đột ngột (Crash Impact Detection)
	if startup_grace_timer > 0.0:
		startup_grace_timer -= delta
		prev_velocity = linear_velocity
		crash_cooldown = 0.5
	elif crash_cooldown > 0.0:
		crash_cooldown -= delta
	else:
		# Kiểm tra va chạm thực sự dựa trên độ sụt giảm vận tốc tức thời (Longitudinal deceleration)
		var p_spd = prev_velocity.length() * 3.6
		var forward_decel = (prev_velocity - linear_velocity).dot(forward_vec)
		var total_speed_drop = prev_velocity.length() - linear_velocity.length()

		# Chỉ kích hoạt va chạm khi có lực hãm/khựng đột ngột cực mạnh (đâm vào vật cản/xe khác)
		# Bỏ qua các rung chấn dọc trục Y (nhún gờ đường) và lực ly tâm khi bẻ lái ôm cua
		if p_spd > 40.0 and (forward_decel > 16.0 or total_speed_drop > 16.0):
			crash_cooldown = 0.6
			var impact_force = maxf(forward_decel, total_speed_drop)
			var dmg = clampf(impact_force * 3.8, 12.0, 100.0)
			apply_damage(dmg, global_position)

			# Kiểm tra va vào xe AI hoặc xe Cảnh sát lân cận để gây hỏng hóc cho xe kia
			var traffic_nodes = get_tree().get_nodes_in_group("traffic_vehicles")
			for tv in traffic_nodes:
				if is_instance_valid(tv) and tv != self:
					if global_position.distance_to(tv.global_position) < 5.2:
						if tv.has_method("take_crash_impact"):
							tv.take_crash_impact(prev_velocity)

	prev_velocity = linear_velocity

	# 11. Kiểm tra xe chạy ngoài bãi đất / cỏ (Off-road Dirt Dust FX)
	_update_offroad_effects()

	# 12. Kiểm tra xả áp Turbo Blow-Off Valve
	if prev_throttle > 0.65 and input_throttle < 0.15 and rpm > 4200.0:
		trigger_turbo_blowoff()
	prev_throttle = input_throttle

	# 13. Cập nhật Âm thanh Đa tầng & Ánh sáng & Lửa pô & Khói xả
	update_engine_audio(input_throttle, delta)
	update_wind_audio(delta)
	update_lights(input_brake, delta)
	update_exhaust_flames(delta)
	update_exhaust_smoke(input_throttle)

	# 14. Kiểm tra xe rơi khỏi bản đồ
	check_off_track(delta)

	# 15. Phản hồi lực FFB
	calculate_ffb(input_steer, delta)

	# 16. Phím tắt tiện ích
	var l_pressed = Input.is_key_pressed(KEY_L)
	if l_pressed and not prev_l_pressed:
		headlights_on = not headlights_on
		if light_fl: light_fl.visible = headlights_on
		if light_fr: light_fr.visible = headlights_on
	prev_l_pressed = l_pressed

	var r_pressed = Input.is_key_pressed(KEY_R)
	if r_pressed and not prev_r_pressed:
		respawn_at_start()
	prev_r_pressed = r_pressed

	# 15. Cập nhật Buồng Lái Tài Xế 3D & Vô Lăng Xoay Động
	if steering_wheel_node:
		steering_wheel_node.rotation.z = -steering * 4.2
	if cluster_speed_lbl:
		cluster_speed_lbl.text = str(int(speed_kmh)) + " KM/H"
	if cluster_gear_lbl:
		var g_str = "N" if current_gear == 0 else ("R" if current_gear == 6 else str(current_gear))
		cluster_gear_lbl.text = "G " + g_str + " | " + str(int(rpm)) + " RPM"
	if cockpit_node:
		cockpit_node.visible = is_cockpit_view
	if has_node("ModelInstance"):
		$ModelInstance.visible = not is_cockpit_view

func calculate_ffb(input_steer: float, _delta: float) -> void:
	var lat_accel = -linear_velocity.dot(global_transform.basis.x)
	var sat = lat_accel * 45.0 - (input_steer * 200.0)
	var rumble = 0.0
	if is_on_curb and speed_kmh > 10.0:
		rumble = 200.0 * sin(Time.get_ticks_msec() * 0.04)
	ffb_torque = clampf(sat + rumble, -1000.0, 1000.0)
	if is_instance_valid(network):
		network.send_feedback_to_hardware(ffb_torque, speed_kmh, rpm, current_gear, abs(rumble))

# --- ÂM THANH ĐA TẦNG ---
func setup_engine_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var sample_count = 22050
	wav.loop_begin = 0
	wav.loop_end = sample_count
	var data = PackedByteArray()
	data.resize(sample_count * 2)

	# Tần số cơ bản phụ thuộc loại xe: Bugatti W16 trầm hơn, Ferrari V8 gào thét
	var f0 = 42.0 if "Bugatti" in car_name else (54.0 if "Mercedes" in car_name else 48.0)
	for i in range(sample_count):
		var t = float(i) / 22050.0
		var s = 0.35 * sin(TAU * f0 * t) + 0.28 * sin(TAU * f0 * 2.0 * t) + 0.20 * sin(TAU * f0 * 3.0 * t) + 0.14 * sin(TAU * f0 * 4.0 * t) + 0.10 * sin(TAU * f0 * 6.0 * t) + 0.06 * sin(TAU * f0 * 8.0 * t)
		s = tanh(s * 1.8)
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	engine_audio = AudioStreamPlayer3D.new()
	engine_audio.stream = wav
	engine_audio.unit_size = 15.0
	engine_audio.max_distance = 160.0
	add_child(engine_audio)
	engine_audio.play()

func setup_screech_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var sample_count = 11025
	wav.loop_begin = 0
	wav.loop_end = sample_count
	var data = PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t = float(i) / 22050.0
		var s = (randf() * 2.0 - 1.0) * 0.4 + sin(TAU * 1250.0 * t) * 0.3 + sin(TAU * 2600.0 * t) * 0.2
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	screech_audio = AudioStreamPlayer3D.new()
	screech_audio.stream = wav
	screech_audio.unit_size = 12.0
	screech_audio.volume_db = -80.0
	add_child(screech_audio)
	screech_audio.play()

func setup_turbo_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	var sample_count = 8820
	var data = PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t = float(i) / 22050.0
		var env = exp(-t * 9.0)
		var s = (randf() * 2.0 - 1.0) * env * 0.7 + sin(TAU * 3400.0 * t) * env * 0.3
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	turbo_audio = AudioStreamPlayer3D.new()
	turbo_audio.stream = wav
	turbo_audio.unit_size = 14.0
	turbo_audio.volume_db = -2.0
	add_child(turbo_audio)

func setup_wind_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var sample_count = 11025
	wav.loop_begin = 0
	wav.loop_end = sample_count
	var data = PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var s = (randf() * 2.0 - 1.0) * 0.35
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	wind_audio = AudioStreamPlayer.new()
	wind_audio.stream = wav
	wind_audio.volume_db = -80.0
	add_child(wind_audio)
	wind_audio.play()

func trigger_turbo_blowoff() -> void:
	if turbo_audio and not turbo_audio.playing:
		turbo_audio.pitch_scale = randf_range(0.95, 1.15)
		turbo_audio.play()

func update_engine_audio(input_throttle: float, delta: float) -> void:
	if not engine_audio: return
	if engine_running:
		if not engine_audio.playing: engine_audio.play()
		var target_pitch = clampf(rpm / 1200.0, 0.45, 4.8)
		engine_audio.pitch_scale = move_toward(engine_audio.pitch_scale, target_pitch, 10.0 * delta)
		var load_factor = clampf(input_throttle * 0.7 + (rpm / redline_rpm) * 0.4, 0.15, 1.0)
		var target_vol = lerp(-14.0, 4.0, load_factor)
		if rpm >= redline_rpm - 150.0 and randf() > 0.6:
			target_vol -= 9.0
			engine_audio.pitch_scale *= randf_range(0.93, 1.06)
		engine_audio.volume_db = move_toward(engine_audio.volume_db, target_vol, 25.0 * delta)
	else:
		engine_audio.volume_db = move_toward(engine_audio.volume_db, -80.0, 30.0 * delta)

func update_wind_audio(delta: float) -> void:
	if not wind_audio: return
	if speed_kmh > 80.0:
		var target_vol = clampf(-35.0 + (speed_kmh - 80.0) * 0.22, -35.0, 3.0)
		wind_audio.volume_db = move_toward(wind_audio.volume_db, target_vol, 15.0 * delta)
		wind_audio.pitch_scale = clampf(0.8 + (speed_kmh / 250.0) * 0.6, 0.8, 1.6)
	else:
		wind_audio.volume_db = move_toward(wind_audio.volume_db, -80.0, 25.0 * delta)

# --- KHÓI LỐP & TIẾNG RÍT (UPGRADED) ---
func setup_tire_smoke() -> void:
	smoke_rl = _create_smoke_emitter(Vector3(-0.85, 0.22, -1.22), 120)
	smoke_rr = _create_smoke_emitter(Vector3(0.85, 0.22, -1.22), 120)
	# Khói bánh trước khi phanh gấp (ít particles hơn)
	smoke_fl = _create_smoke_emitter(Vector3(-0.85, 0.22, 1.22), 60)
	smoke_fr = _create_smoke_emitter(Vector3(0.85, 0.22, 1.22), 60)

func _create_smoke_emitter(local_pos: Vector3, particle_count: int) -> GPUParticles3D:
	var p = GPUParticles3D.new()
	p.amount = particle_count
	p.lifetime = 0.85
	p.explosiveness = 0.02
	p.randomness = 0.5
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.2
	mat.direction = Vector3(0, 0.8, -1.0)
	mat.spread = 40.0
	mat.initial_velocity_min = 1.0
	mat.initial_velocity_max = 3.5
	mat.gravity = Vector3(0, 0.9, 0)
	mat.damping_min = 2.0
	mat.damping_max = 4.0
	mat.scale_min = 0.2
	mat.scale_max = 0.75
	# Gradient màu: mờ nhẹ, trong suốt tự nhiên không chói trắng
	var color_ramp = GradientTexture1D.new()
	var gradient = Gradient.new()
	gradient.set_offset(0, 0.0)
	gradient.set_color(0, Color(0.85, 0.85, 0.88, 0.14))
	gradient.add_point(0.35, Color(0.75, 0.75, 0.78, 0.08))
	gradient.add_point(0.7, Color(0.65, 0.65, 0.70, 0.03))
	gradient.set_offset(1, 1.0)
	gradient.set_color(1, Color(0.60, 0.60, 0.65, 0.0))
	color_ramp.gradient = gradient
	mat.color_ramp = color_ramp

	var scale_curve = CurveTexture.new()
	var curve = Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(0.4, 0.7))
	curve.add_point(Vector2(1.0, 1.0))
	scale_curve.curve = curve
	mat.scale_curve = scale_curve
	p.process_material = mat

	var quad = QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	var q_mat = StandardMaterial3D.new()
	q_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q_mat.albedo_color = Color(0.85, 0.85, 0.88, 0.15)
	q_mat.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	q_mat.vertex_color_use_as_albedo = true
	quad.material = q_mat
	p.draw_pass_1 = quad

	p.position = local_pos
	p.emitting = false
	add_child(p)
	return p

func update_tire_effects(should_smoke: bool, should_screech: bool, slip_speed: float, delta: float) -> void:
	if smoke_rl: smoke_rl.emitting = should_smoke
	if smoke_rr: smoke_rr.emitting = should_smoke

	# Khói bánh trước khi phanh gấp
	var front_brake_smoke = (network.brake if is_instance_valid(network) else 0.0) > 0.7 and speed_kmh > 45.0
	if smoke_fl: smoke_fl.emitting = front_brake_smoke
	if smoke_fr: smoke_fr.emitting = front_brake_smoke

	if screech_audio:
		if should_screech:
			var target_vol = clampf(-20.0 + slip_speed * 3.0, -20.0, 2.0)
			screech_audio.volume_db = move_toward(screech_audio.volume_db, target_vol, 30.0 * delta)
		else:
			screech_audio.volume_db = move_toward(screech_audio.volume_db, -80.0, 20.0 * delta)

# --- LỬA ỐNG XẢ GPUParticles3D (EXHAUST FLAMES UPGRADED) ---
func setup_exhaust_flames() -> void:
	# Lửa particle trái
	flame_particles_l = _create_flame_particles(Vector3(-0.25, 0.35, -2.15))
	# Lửa particle phải
	flame_particles_r = _create_flame_particles(Vector3(0.25, 0.35, -2.15))

	flame_light = OmniLight3D.new()
	flame_light.light_color = Color(1.0, 0.6, 0.2)
	flame_light.light_energy = 0.0
	flame_light.omni_range = 5.0
	flame_light.position = Vector3(0, 0.35, -2.2)
	add_child(flame_light)

func _create_flame_particles(local_pos: Vector3) -> GPUParticles3D:
	var p = GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.22
	p.explosiveness = 0.85
	p.one_shot = true
	p.emitting = false
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.06
	mat.direction = Vector3(0, 0.3, -1.0)
	mat.spread = 18.0
	mat.initial_velocity_min = 5.0
	mat.initial_velocity_max = 12.0
	mat.gravity = Vector3(0, 2.0, 0)
	mat.scale_min = 0.15
	mat.scale_max = 0.55
	# Gradient lửa: vàng sáng → cam → đỏ → tắt
	var color_ramp = GradientTexture1D.new()
	var gradient = Gradient.new()
	gradient.set_offset(0, 0.0)
	gradient.set_color(0, Color(1.0, 0.95, 0.5, 1.0))  # Vàng sáng
	gradient.add_point(0.25, Color(1.0, 0.65, 0.15, 0.9))  # Cam
	gradient.add_point(0.6, Color(1.0, 0.3, 0.05, 0.6))    # Đỏ cam
	gradient.set_offset(1, 1.0)
	gradient.set_color(1, Color(0.6, 0.1, 0.02, 0.0))      # Tắt
	color_ramp.gradient = gradient
	mat.color_ramp = color_ramp
	p.process_material = mat

	var quad = QuadMesh.new()
	quad.size = Vector2(0.35, 0.35)
	var q_mat = StandardMaterial3D.new()
	q_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q_mat.albedo_color = Color(1.0, 0.8, 0.3, 0.9)
	q_mat.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	q_mat.vertex_color_use_as_albedo = true
	quad.material = q_mat
	p.draw_pass_1 = quad

	p.position = local_pos
	add_child(p)
	return p

func trigger_backfire() -> void:
	flame_timer = 0.25
	if flame_particles_l:
		flame_particles_l.emitting = true
		flame_particles_l.restart()
	if flame_particles_r:
		flame_particles_r.emitting = true
		flame_particles_r.restart()
	if flame_light:
		flame_light.light_energy = 6.0

func update_exhaust_flames(delta: float) -> void:
	if flame_timer > 0.0:
		flame_timer -= delta
		# Fade-out mượt mà thay vì tắt đột ngột
		if flame_light:
			flame_light.light_energy = clampf(flame_timer / 0.25 * 6.0, 0.0, 6.0)
		if flame_timer <= 0.0:
			if flame_light: flame_light.light_energy = 0.0

# --- CHIẾU SÁNG & SƠN XE ---

# --- KHÓI XẢ EXHAUST LIÊN TỤC ---
func setup_exhaust_smoke() -> void:
	exhaust_smoke_l = _create_exhaust_smoke(Vector3(-0.25, 0.35, -2.25))
	exhaust_smoke_r = _create_exhaust_smoke(Vector3(0.25, 0.35, -2.25))

func _create_exhaust_smoke(local_pos: Vector3) -> GPUParticles3D:
	var p = GPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.65
	p.explosiveness = 0.0
	p.randomness = 0.5
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.03
	mat.direction = Vector3(0, 0.4, -1.0)
	mat.spread = 18.0
	mat.initial_velocity_min = 1.0
	mat.initial_velocity_max = 2.5
	mat.gravity = Vector3(0, 0.5, 0)
	mat.damping_min = 1.5
	mat.damping_max = 3.0
	mat.scale_min = 0.1
	mat.scale_max = 0.35
	# Gradient: mờ nhẹ trong suốt
	var color_ramp = GradientTexture1D.new()
	var gradient = Gradient.new()
	gradient.set_offset(0, 0.0)
	gradient.set_color(0, Color(0.55, 0.55, 0.58, 0.12))
	gradient.add_point(0.4, Color(0.60, 0.60, 0.65, 0.06))
	gradient.set_offset(1, 1.0)
	gradient.set_color(1, Color(0.65, 0.65, 0.70, 0.0))
	color_ramp.gradient = gradient
	mat.color_ramp = color_ramp
	p.process_material = mat

	var quad = QuadMesh.new()
	quad.size = Vector2(0.25, 0.25)
	var q_mat = StandardMaterial3D.new()
	q_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q_mat.albedo_color = Color(0.6, 0.6, 0.65, 0.12)
	q_mat.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	q_mat.vertex_color_use_as_albedo = true
	quad.material = q_mat
	p.draw_pass_1 = quad

	p.position = local_pos
	p.emitting = false
	add_child(p)
	return p

func update_exhaust_smoke(input_throttle: float) -> void:
	if not engine_running:
		if exhaust_smoke_l: exhaust_smoke_l.emitting = false
		if exhaust_smoke_r: exhaust_smoke_r.emitting = false
		return

	# Luôn phát khói nhẹ khi động cơ chạy, đậm hơn khi tăng ga
	if exhaust_smoke_l:
		exhaust_smoke_l.emitting = true
		var pmat = exhaust_smoke_l.process_material as ParticleProcessMaterial
		if pmat:
			pmat.initial_velocity_max = 2.0 + input_throttle * 4.0
			pmat.scale_max = 0.5 + input_throttle * 1.2
	if exhaust_smoke_r:
		exhaust_smoke_r.emitting = true
		var pmat = exhaust_smoke_r.process_material as ParticleProcessMaterial
		if pmat:
			pmat.initial_velocity_max = 2.0 + input_throttle * 4.0
			pmat.scale_max = 0.5 + input_throttle * 1.2

# --- AUTO-RESPAWN KHI LẠC ĐƯỜNG ---
func check_off_track(_delta: float) -> void:
	# Rơi khỏi map xuống vực sâu y < -12.0
	if global_position.y < -12.0:
		print("[CAR BASE] ⚠️ Xe rơi xuống vực sâu! Tự động respawn...")
		respawn_at_start()
		return
func setup_lights() -> void:
	# Đèn pha chiếu gần / xa (Pha Xenon)
	light_fl = SpotLight3D.new()
	light_fl.position = Vector3(-0.65, 0.45, 1.95)
	light_fl.spot_range = 85.0
	light_fl.spot_angle = 38.0
	light_fl.light_energy = 3.8
	light_fl.light_color = Color(0.95, 0.98, 1.0)
	light_fl.shadow_enabled = true
	add_child(light_fl)
	light_fl.look_at(light_fl.global_position + Vector3(0, -0.05, 1.0), Vector3.UP)

	light_fr = SpotLight3D.new()
	light_fr.position = Vector3(0.65, 0.45, 1.95)
	light_fr.spot_range = 85.0
	light_fr.spot_angle = 38.0
	light_fr.light_energy = 3.8
	light_fr.light_color = Color(0.95, 0.98, 1.0)
	light_fr.shadow_enabled = true
	add_child(light_fr)
	light_fr.look_at(light_fr.global_position + Vector3(0, -0.05, 1.0), Vector3.UP)

	# Đèn hậu phanh (Brake Lights)
	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(0.35, 0.02, 0.02)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(0.95, 0.05, 0.05)
	brake_light_mat.emission_energy_multiplier = 0.8

	var box_m = BoxMesh.new()
	box_m.size = Vector3(0.32, 0.12, 0.08)

	brake_mesh_l = MeshInstance3D.new()
	brake_mesh_l.mesh = box_m
	brake_mesh_l.material_override = brake_light_mat
	brake_mesh_l.position = Vector3(-0.55, 0.55, -2.05)
	add_child(brake_mesh_l)

	brake_mesh_r = MeshInstance3D.new()
	brake_mesh_r.mesh = box_m
	brake_mesh_r.material_override = brake_light_mat
	brake_mesh_r.position = Vector3(0.55, 0.55, -2.05)
	add_child(brake_mesh_r)

	# Đèn lùi (Reverse Lights - Màu Trắng Sáng khi cài số R)
	reverse_light_mat = StandardMaterial3D.new()
	reverse_light_mat.albedo_color = Color(0.2, 0.2, 0.2)
	reverse_light_mat.emission_enabled = true
	reverse_light_mat.emission = Color(1.0, 1.0, 1.0)
	reverse_light_mat.emission_energy_multiplier = 0.0

	var rev_box = BoxMesh.new()
	rev_box.size = Vector3(0.18, 0.10, 0.08)

	reverse_mesh_l = MeshInstance3D.new()
	reverse_mesh_l.mesh = rev_box
	reverse_mesh_l.material_override = reverse_light_mat
	reverse_mesh_l.position = Vector3(-0.25, 0.55, -2.05)
	add_child(reverse_mesh_l)

	reverse_mesh_r = MeshInstance3D.new()
	reverse_mesh_r.mesh = rev_box
	reverse_mesh_r.material_override = reverse_light_mat
	reverse_mesh_r.position = Vector3(0.25, 0.55, -2.05)
	add_child(reverse_mesh_r)

	reverse_light = SpotLight3D.new()
	reverse_light.position = Vector3(0, 0.55, -2.05)
	reverse_light.spot_range = 28.0
	reverse_light.spot_angle = 50.0
	reverse_light.light_energy = 0.0
	reverse_light.light_color = Color(0.95, 0.95, 1.0)
	add_child(reverse_light)
	reverse_light.look_at(reverse_light.global_position + Vector3(0, -0.1, -1.0), Vector3.UP)

	# Đèn xi nhan vàng hổ phách (Amber Turn Signal LEDs)
	indicator_mat_l = StandardMaterial3D.new()
	indicator_mat_l.albedo_color = Color(0.3, 0.15, 0.0)
	indicator_mat_l.emission_enabled = true
	indicator_mat_l.emission = Color(1.0, 0.6, 0.05)
	indicator_mat_l.emission_energy_multiplier = 0.0

	indicator_mat_r = StandardMaterial3D.new()
	indicator_mat_r.albedo_color = Color(0.3, 0.15, 0.0)
	indicator_mat_r.emission_enabled = true
	indicator_mat_r.emission = Color(1.0, 0.6, 0.05)
	indicator_mat_r.emission_energy_multiplier = 0.0

	var ind_box = BoxMesh.new()
	ind_box.size = Vector3(0.16, 0.08, 0.08)

	# Trước Trái (FL) & Sau Trái (RL)
	indicator_mesh_fl = MeshInstance3D.new()
	indicator_mesh_fl.mesh = ind_box
	indicator_mesh_fl.material_override = indicator_mat_l
	indicator_mesh_fl.position = Vector3(-0.82, 0.45, 1.90)
	add_child(indicator_mesh_fl)

	indicator_mesh_rl = MeshInstance3D.new()
	indicator_mesh_rl.mesh = ind_box
	indicator_mesh_rl.material_override = indicator_mat_l
	indicator_mesh_rl.position = Vector3(-0.82, 0.55, -2.05)
	add_child(indicator_mesh_rl)

	indicator_light_fl = OmniLight3D.new()
	indicator_light_fl.light_color = Color(1.0, 0.6, 0.05)
	indicator_light_fl.omni_range = 3.5
	indicator_light_fl.light_energy = 0.0
	indicator_light_fl.position = Vector3(-0.85, 0.45, 1.90)
	add_child(indicator_light_fl)

	indicator_light_rl = OmniLight3D.new()
	indicator_light_rl.light_color = Color(1.0, 0.6, 0.05)
	indicator_light_rl.omni_range = 3.5
	indicator_light_rl.light_energy = 0.0
	indicator_light_rl.position = Vector3(-0.85, 0.55, -2.05)
	add_child(indicator_light_rl)

	# Trước Phải (FR) & Sau Phải (RR)
	indicator_mesh_fr = MeshInstance3D.new()
	indicator_mesh_fr.mesh = ind_box
	indicator_mesh_fr.material_override = indicator_mat_r
	indicator_mesh_fr.position = Vector3(0.82, 0.45, 1.90)
	add_child(indicator_mesh_fr)

	indicator_mesh_rr = MeshInstance3D.new()
	indicator_mesh_rr.mesh = ind_box
	indicator_mesh_rr.material_override = indicator_mat_r
	indicator_mesh_rr.position = Vector3(0.82, 0.55, -2.05)
	add_child(indicator_mesh_rr)

	indicator_light_fr = OmniLight3D.new()
	indicator_light_fr.light_color = Color(1.0, 0.6, 0.05)
	indicator_light_fr.omni_range = 3.5
	indicator_light_fr.light_energy = 0.0
	indicator_light_fr.position = Vector3(0.85, 0.45, 1.90)
	add_child(indicator_light_fr)

	indicator_light_rr = OmniLight3D.new()
	indicator_light_rr.light_color = Color(1.0, 0.6, 0.05)
	indicator_light_rr.omni_range = 3.5
	indicator_light_rr.light_energy = 0.0
	indicator_light_rr.position = Vector3(0.85, 0.55, -2.05)
	add_child(indicator_light_rr)

func setup_blinker_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	var sample_count = 1600
	var data = PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t = float(i) / 22050.0
		var env = exp(-t * 85.0)
		var s = sin(TAU * 1850.0 * t) * env * 0.4 + (randf() * 2.0 - 1.0) * env * 0.2
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	blinker_audio = AudioStreamPlayer.new()
	blinker_audio.stream = wav
	blinker_audio.volume_db = -8.0
	add_child(blinker_audio)

func setup_rearview_mirror() -> void:
	rearview_cam = Camera3D.new()
	rearview_cam.name = "RearviewCamera"
	rearview_cam.fov = 68.0
	rearview_cam.near = 0.3
	rearview_cam.far = 400.0
	rearview_cam.position = Vector3(0.0, 1.05, 0.2)
	rearview_cam.rotation = Vector3(0.0, PI, 0.0) # Nhìn ngược về sau đuôi xe
	add_child(rearview_cam)

func update_lights(input_brake: float, delta: float) -> void:
	# 1. Đèn Phanh Hậu
	if brake_light_mat:
		brake_light_mat.emission_energy_multiplier = 6.0 if input_brake > 0.05 else 0.8

	# 2. Đèn Lùi Trắng khi vào số 6 (Reverse)
	var is_reversing = (current_gear == 6)
	if reverse_light_mat:
		reverse_light_mat.emission_energy_multiplier = 5.0 if is_reversing else 0.0
	if reverse_light:
		reverse_light.light_energy = 3.5 if is_reversing else 0.0

	# 3. Chu kỳ nháy xi nhan (Blinker 1.4Hz)
	blinker_timer += delta
	var prev_state = blinker_state
	if blinker_timer >= 0.36:
		blinker_timer = 0.0
		blinker_state = not blinker_state

	var sig_l = is_instance_valid(network) and (network.turn_left or network.hazard)
	var sig_r = is_instance_valid(network) and (network.turn_right or network.hazard)

	# Phát âm thanh xi nhan tích tắc
	if (sig_l or sig_r) and blinker_state != prev_state and blinker_state:
		if blinker_audio and not blinker_audio.playing:
			blinker_audio.play()

	# Cập nhật độ sáng LED xi nhan Trái
	var left_lit = sig_l and blinker_state
	if indicator_mat_l:
		indicator_mat_l.emission_energy_multiplier = 6.5 if left_lit else 0.0
	if indicator_light_fl: indicator_light_fl.light_energy = 2.0 if left_lit else 0.0
	if indicator_light_rl: indicator_light_rl.light_energy = 2.0 if left_lit else 0.0

	# Cập nhật độ sáng LED xi nhan Phải
	var right_lit = sig_r and blinker_state
	if indicator_mat_r:
		indicator_mat_r.emission_energy_multiplier = 6.5 if right_lit else 0.0
	if indicator_light_fr: indicator_light_fr.light_energy = 2.0 if right_lit else 0.0
	if indicator_light_rr: indicator_light_rr.light_energy = 2.0 if right_lit else 0.0

	# Tự động ngắt xi nhan khi trả lái (Auto-cancel)
	if is_instance_valid(network):
		if network.turn_left and steering < -0.18:
			network.turn_left = false
		if network.turn_right and steering > 0.18:
			network.turn_right = false

func setup_car_materials() -> void:
	if not has_node("ModelInstance"): return
	var paint_mat = StandardMaterial3D.new()
	if "Mercedes" in car_name:
		paint_mat.albedo_color = Color(0.18, 0.19, 0.22)
		paint_mat.metallic = 0.85
	elif "Bugatti" in car_name:
		paint_mat.albedo_color = Color(0.05, 0.15, 0.35) # Bugatti French Racing Blue
		paint_mat.metallic = 0.90
	else:
		paint_mat.albedo_color = Color(0.88, 0.04, 0.04) # Rosso Corsa Red
		paint_mat.metallic = 0.35

	paint_mat.roughness = 0.18
	paint_mat.clearcoat_enabled = true
	paint_mat.clearcoat = 1.0
	paint_mat.clearcoat_roughness = 0.08

	var tire_mat = StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.12, 0.12, 0.14)
	tire_mat.roughness = 0.88
	tire_mat.metallic = 0.02

	var chrome_mat = StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.92, 0.93, 0.95)
	chrome_mat.metallic = 0.95
	chrome_mat.roughness = 0.12

	_apply_mat_recursive($ModelInstance, paint_mat, tire_mat, chrome_mat)

func _apply_mat_recursive(node: Node, paint: Material, tire: Material, chrome: Material) -> void:
	if node is MeshInstance3D:
		var n_name = node.name.to_lower()
		var m_name = node.mesh.resource_name.to_lower() if node.mesh else ""
		if "tire" in n_name or "tire" in m_name:
			node.material_override = tire
		elif "logo" in n_name or "wheel" in n_name or "rim" in n_name:
			node.material_override = chrome
		else:
			node.material_override = paint
	for child in node.get_children():
		_apply_mat_recursive(child, paint, tire, chrome)

# ═══════════════════════════════════════════════════════
# 🏎️ XÂY DỰNG NỘI THẤT BUỒNG LÁI SIÊU XE 3D (3D COCKPIT)
# ═══════════════════════════════════════════════════════
func setup_cockpit_interior() -> void:
	cockpit_node = Node3D.new()
	cockpit_node.name = "CockpitInterior"
	add_child(cockpit_node)

	# 1. Táp-lô Da Alcantara Đen Mờ
	var dash_mesh = BoxMesh.new()
	dash_mesh.size = Vector3(1.75, 0.16, 0.68)
	var dash_mat = StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.10, 0.11, 0.13)
	dash_mat.roughness = 0.88
	dash_mat.metallic = 0.05
	var dash_inst = MeshInstance3D.new()
	dash_inst.mesh = dash_mesh
	dash_inst.material_override = dash_mat
	dash_inst.position = Vector3(0.0, 0.65, 0.45)
	cockpit_node.add_child(dash_inst)

	# Bệ táp-lô vòm che trước mặt tài xế
	var pod_mesh = BoxMesh.new()
	pod_mesh.size = Vector3(0.44, 0.10, 0.28)
	var pod_inst = MeshInstance3D.new()
	pod_inst.mesh = pod_mesh
	pod_inst.material_override = dash_mat
	pod_inst.position = Vector3(-0.35, 0.72, 0.38)
	cockpit_node.add_child(pod_inst)

	# 2. Cụm Đồng Hồ Kỹ Thuật Số Digital Cluster Rực Sáng
	var cluster_bg_mesh = QuadMesh.new()
	cluster_bg_mesh.size = Vector2(0.32, 0.14)
	var cluster_bg_mat = StandardMaterial3D.new()
	cluster_bg_mat.albedo_color = Color(0.02, 0.05, 0.10)
	cluster_bg_mat.emission_enabled = true
	cluster_bg_mat.emission = Color(0.0, 0.85, 1.0)
	cluster_bg_mat.emission_energy_multiplier = 0.15
	var cluster_bg_inst = MeshInstance3D.new()
	cluster_bg_inst.mesh = cluster_bg_mesh
	cluster_bg_inst.material_override = cluster_bg_mat
	cluster_bg_inst.position = Vector3(-0.35, 0.73, 0.26)
	cluster_bg_inst.rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(180.0), 0)
	cockpit_node.add_child(cluster_bg_inst)

	# Chữ số Digital Speed & Gear
	cluster_speed_lbl = Label3D.new()
	cluster_speed_lbl.text = "0 KM/H"
	cluster_speed_lbl.font_size = 32
	cluster_speed_lbl.modulate = Color(0.0, 0.95, 1.0)
	cluster_speed_lbl.position = Vector3(-0.35, 0.745, 0.255)
	cluster_speed_lbl.rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(180.0), 0)
	cockpit_node.add_child(cluster_speed_lbl)

	cluster_gear_lbl = Label3D.new()
	cluster_gear_lbl.text = "G 1 | 900 RPM"
	cluster_gear_lbl.font_size = 22
	cluster_gear_lbl.modulate = Color(1.0, 0.8, 0.1)
	cluster_gear_lbl.position = Vector3(-0.35, 0.705, 0.255)
	cluster_gear_lbl.rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(180.0), 0)
	cockpit_node.add_child(cluster_gear_lbl)

	# 3. Vô Lăng Thể Thao D-Cut 3D Xoay Động
	steering_wheel_node = Node3D.new()
	steering_wheel_node.name = "SteeringWheel"
	steering_wheel_node.position = Vector3(-0.35, 0.82, 0.16)
	steering_wheel_node.rotation = Vector3(deg_to_rad(-18.0), 0, 0)
	cockpit_node.add_child(steering_wheel_node)

	# Vành Vô Lăng (Torus Mesh)
	var torus_mesh = TorusMesh.new()
	torus_mesh.outer_radius = 0.175
	torus_mesh.inner_radius = 0.145
	torus_mesh.rings = 32
	torus_mesh.ring_segments = 16
	var rim_mat = StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.15, 0.16, 0.18)
	rim_mat.roughness = 0.65
	rim_mat.metallic = 0.2
	var rim_inst = MeshInstance3D.new()
	rim_inst.mesh = torus_mesh
	rim_inst.material_override = rim_mat
	steering_wheel_node.add_child(rim_inst)

	# Vạch Đỏ Định Tâm 12h
	var stripe_mesh = BoxMesh.new()
	stripe_mesh.size = Vector3(0.024, 0.045, 0.045)
	var stripe_mat = StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(1.0, 0.1, 0.1)
	stripe_mat.emission_enabled = true
	stripe_mat.emission = Color(1.0, 0.1, 0.1)
	stripe_mat.emission_energy_multiplier = 1.2
	var stripe_inst = MeshInstance3D.new()
	stripe_inst.mesh = stripe_mesh
	stripe_inst.material_override = stripe_mat
	stripe_inst.position = Vector3(0.0, 0.16, 0.0)
	steering_wheel_node.add_child(stripe_inst)

	# Hub Trung Tâm Vô Lăng & Logo Vàng
	var hub_mesh = CylinderMesh.new()
	hub_mesh.top_radius = 0.052
	hub_mesh.bottom_radius = 0.052
	hub_mesh.height = 0.035
	var hub_mat = StandardMaterial3D.new()
	hub_mat.albedo_color = Color(0.08, 0.09, 0.10)
	hub_mat.roughness = 0.4
	hub_mat.metallic = 0.8
	var hub_inst = MeshInstance3D.new()
	hub_inst.mesh = hub_mesh
	hub_inst.material_override = hub_mat
	hub_inst.rotation = Vector3(deg_to_rad(90.0), 0, 0)
	steering_wheel_node.add_child(hub_inst)

	var badge_mesh = CylinderMesh.new()
	badge_mesh.top_radius = 0.026
	badge_mesh.bottom_radius = 0.026
	badge_mesh.height = 0.01
	var badge_mat = StandardMaterial3D.new()
	badge_mat.albedo_color = Color(1.0, 0.85, 0.1)
	badge_mat.metallic = 0.95
	badge_mat.roughness = 0.15
	var badge_inst = MeshInstance3D.new()
	badge_inst.mesh = badge_mesh
	badge_inst.material_override = badge_mat
	badge_inst.position = Vector3(0, 0, 0.02)
	badge_inst.rotation = Vector3(deg_to_rad(90.0), 0, 0)
	steering_wheel_node.add_child(badge_inst)

	# 3 Chấu Kim Loại Phay Xước
	var spoke_mesh_h = BoxMesh.new()
	spoke_mesh_h.size = Vector3(0.13, 0.022, 0.016)
	var spoke_mesh_v = BoxMesh.new()
	spoke_mesh_v.size = Vector3(0.022, 0.12, 0.016)
	var spoke_mat = StandardMaterial3D.new()
	spoke_mat.albedo_color = Color(0.7, 0.75, 0.8)
	spoke_mat.metallic = 0.88
	spoke_mat.roughness = 0.25

	var spoke_l = MeshInstance3D.new()
	spoke_l.mesh = spoke_mesh_h
	spoke_l.material_override = spoke_mat
	spoke_l.position = Vector3(-0.085, 0.0, 0.0)
	steering_wheel_node.add_child(spoke_l)

	var spoke_r = MeshInstance3D.new()
	spoke_r.mesh = spoke_mesh_h
	spoke_r.material_override = spoke_mat
	spoke_r.position = Vector3(0.085, 0.0, 0.0)
	steering_wheel_node.add_child(spoke_r)

	var spoke_b = MeshInstance3D.new()
	spoke_b.mesh = spoke_mesh_v
	spoke_b.material_override = spoke_mat
	spoke_b.position = Vector3(0.0, -0.085, 0.0)
	steering_wheel_node.add_child(spoke_b)

	# Lẫy Chuyển Số Đỏ Thể Thao (Paddle Shifters)
	var pad_mesh = BoxMesh.new()
	pad_mesh.size = Vector3(0.038, 0.11, 0.012)
	var pad_mat = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.9, 0.15, 0.15)
	pad_mat.metallic = 0.9
	pad_mat.roughness = 0.25

	var pad_l = MeshInstance3D.new()
	pad_l.mesh = pad_mesh
	pad_l.material_override = pad_mat
	pad_l.position = Vector3(-0.13, 0.035, -0.035)
	steering_wheel_node.add_child(pad_l)

	var pad_r = MeshInstance3D.new()
	pad_r.mesh = pad_mesh
	pad_r.material_override = pad_mat
	pad_r.position = Vector3(0.13, 0.035, -0.035)
	steering_wheel_node.add_child(pad_r)

	# 4. Trụ A và Khung Trần Kính Lái
	var pillar_mesh = CylinderMesh.new()
	pillar_mesh.top_radius = 0.038
	pillar_mesh.bottom_radius = 0.038
	pillar_mesh.height = 0.95
	var pillar_mat = StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.12, 0.13, 0.15)
	pillar_mat.roughness = 0.85

	var pill_l = MeshInstance3D.new()
	pill_l.mesh = pillar_mesh
	pill_l.material_override = pillar_mat
	pill_l.position = Vector3(-0.80, 1.05, 0.10)
	pill_l.rotation = Vector3(deg_to_rad(-25.0), 0, deg_to_rad(-12.0))
	cockpit_node.add_child(pill_l)

	var pill_r = MeshInstance3D.new()
	pill_r.mesh = pillar_mesh
	pill_r.material_override = pillar_mat
	pill_r.position = Vector3(0.80, 1.05, 0.10)
	pill_r.rotation = Vector3(deg_to_rad(-25.0), 0, deg_to_rad(12.0))
	cockpit_node.add_child(pill_r)

	# 5. Gương Chiếu Hậu Trong Xe
	var mirror_mesh = BoxMesh.new()
	mirror_mesh.size = Vector3(0.25, 0.065, 0.035)
	var mirror_inst = MeshInstance3D.new()
	mirror_inst.mesh = mirror_mesh
	mirror_inst.material_override = pillar_mat
	mirror_inst.position = Vector3(0.0, 1.18, 0.15)
	cockpit_node.add_child(mirror_inst)

	# 6. Nắp Capo Phía Trước
	var hood_mesh = BoxMesh.new()
	hood_mesh.size = Vector3(1.78, 0.22, 2.05)
	var hood_mat = StandardMaterial3D.new()
	if "Mercedes" in car_name:
		hood_mat.albedo_color = Color(0.18, 0.19, 0.22)
		hood_mat.metallic = 0.85
	elif "Bugatti" in car_name:
		hood_mat.albedo_color = Color(0.05, 0.15, 0.35)
		hood_mat.metallic = 0.90
	else:
		hood_mat.albedo_color = Color(0.88, 0.04, 0.04)
		hood_mat.metallic = 0.4
	hood_mat.roughness = 0.18
	hood_mat.clearcoat_enabled = true
	hood_mat.clearcoat = 1.0

	hood_mesh_inst = MeshInstance3D.new()
	hood_mesh_inst.mesh = hood_mesh
	hood_mesh_inst.material_override = hood_mat
	hood_mesh_inst.position = Vector3(0.0, 0.58, 1.35)
	cockpit_node.add_child(hood_mesh_inst)

# ═══════════════════════════════════════════════════════════════════
# 💥 HỆ THỐNG ĐỘ BỀN, BIẾN DẠNG, TAI NẠN VÀ CỨU HỘ XE (DAMAGE & CRASH)
# ═══════════════════════════════════════════════════════════════════

func setup_damage_fx() -> void:
	# 1. Khói trắng hơi nước két tản nhiệt rò rỉ (mờ nhẹ, vị trí mũi xe thấp)
	engine_steam = GPUParticles3D.new()
	engine_steam.amount = 18
	engine_steam.lifetime = 0.9
	engine_steam.emitting = false
	var steam_mat = ParticleProcessMaterial.new()
	steam_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	steam_mat.emission_sphere_radius = 0.18
	steam_mat.direction = Vector3(0, 0.6, -0.8)
	steam_mat.spread = 28.0
	steam_mat.initial_velocity_min = 1.2
	steam_mat.initial_velocity_max = 2.8
	steam_mat.gravity = Vector3(0, 0.8, 0)
	steam_mat.scale_min = 0.15
	steam_mat.scale_max = 0.55
	engine_steam.process_material = steam_mat
	var quad_s = QuadMesh.new()
	quad_s.size = Vector2(0.35, 0.35)
	var mat_s = StandardMaterial3D.new()
	mat_s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_s.albedo_color = Color(0.88, 0.90, 0.94, 0.14)
	mat_s.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	quad_s.material = mat_s
	engine_steam.draw_pass_1 = quad_s
	engine_steam.position = Vector3(0, 0.38, 2.1)
	add_child(engine_steam)

	# 2. Lửa cháy khoang động cơ khi tai nạn phá hủy (mờ nhẹ, vị trí thấp không che khuất kính)
	engine_fire = GPUParticles3D.new()
	engine_fire.amount = 20
	engine_fire.lifetime = 0.75
	engine_fire.emitting = false
	var fire_mat = ParticleProcessMaterial.new()
	fire_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fire_mat.emission_sphere_radius = 0.22
	fire_mat.direction = Vector3(0, 0.8, -0.6)
	fire_mat.spread = 25.0
	fire_mat.initial_velocity_min = 1.5
	fire_mat.initial_velocity_max = 3.5
	fire_mat.gravity = Vector3(0, 1.2, 0)
	fire_mat.scale_min = 0.2
	fire_mat.scale_max = 0.55
	engine_fire.process_material = fire_mat
	var quad_f = QuadMesh.new()
	quad_f.size = Vector2(0.4, 0.4)
	var mat_f = StandardMaterial3D.new()
	mat_f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_f.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_f.albedo_color = Color(1.0, 0.45, 0.08, 0.35)
	mat_f.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	quad_f.material = mat_f
	engine_fire.draw_pass_1 = quad_f
	engine_fire.position = Vector3(0, 0.42, 2.05)
	add_child(engine_fire)

	# 3. Tia lửa kim loại khi va chạm (Sparks)
	spark_particles = GPUParticles3D.new()
	spark_particles.amount = 64
	spark_particles.lifetime = 0.4
	spark_particles.explosiveness = 0.95
	spark_particles.one_shot = true
	spark_particles.emitting = false
	var spark_mat = ParticleProcessMaterial.new()
	spark_mat.direction = Vector3(0, 0.5, -1)
	spark_mat.spread = 60.0
	spark_mat.initial_velocity_min = 8.0
	spark_mat.initial_velocity_max = 16.0
	spark_mat.gravity = Vector3(0, -9.8, 0)
	spark_mat.scale_min = 0.08
	spark_mat.scale_max = 0.25
	spark_particles.process_material = spark_mat
	var quad_spk = QuadMesh.new()
	quad_spk.size = Vector2(0.15, 0.15)
	var mat_spk = StandardMaterial3D.new()
	mat_spk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_spk.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_spk.albedo_color = Color(1.0, 0.85, 0.3)
	quad_spk.material = mat_spk
	spark_particles.draw_pass_1 = quad_spk
	spark_particles.position = Vector3(0, 0.5, 1.8)
	add_child(spark_particles)

	# 4. Cột nước bắn tung tóe khi rơi xuống sông (Water Splash)
	water_splash = GPUParticles3D.new()
	water_splash.amount = 80
	water_splash.lifetime = 1.8
	water_splash.explosiveness = 0.9
	water_splash.one_shot = true
	water_splash.emitting = false
	var w_mat = ParticleProcessMaterial.new()
	w_mat.direction = Vector3(0, 1, 0)
	w_mat.spread = 45.0
	w_mat.initial_velocity_min = 8.0
	w_mat.initial_velocity_max = 18.0
	w_mat.gravity = Vector3(0, -14.0, 0)
	w_mat.scale_min = 0.8
	w_mat.scale_max = 3.2
	water_splash.process_material = w_mat
	var quad_w = QuadMesh.new()
	quad_w.size = Vector2(1.5, 1.5)
	var mat_w = StandardMaterial3D.new()
	mat_w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_w.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_w.albedo_color = Color(0.85, 0.92, 0.98, 0.75)
	mat_w.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	quad_w.material = mat_w
	water_splash.draw_pass_1 = quad_w
	water_splash.position = Vector3(0, 0.2, 0)
	add_child(water_splash)

	# 5. Khói bụi đất khi chạy off-road
	dirt_smoke_l = _create_dirt_particles(Vector3(-0.75, 0.15, -1.2))
	dirt_smoke_r = _create_dirt_particles(Vector3(0.75, 0.15, -1.2))

	# 6. Âm thanh va chạm & nước
	_setup_crash_audio()
	_setup_splash_audio()

func _create_dirt_particles(local_pos: Vector3) -> GPUParticles3D:
	var p = GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.85
	p.emitting = false
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.2
	mat.direction = Vector3(0, 0.8, -1.0)
	mat.spread = 35.0
	mat.initial_velocity_min = 2.0
	mat.initial_velocity_max = 6.5
	mat.gravity = Vector3(0, -2.5, 0)
	mat.scale_min = 0.6
	mat.scale_max = 2.0
	p.process_material = mat

	var quad = QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var q_mat = StandardMaterial3D.new()
	q_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q_mat.albedo_color = Color(0.45, 0.35, 0.22, 0.45)
	q_mat.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	quad.material = q_mat
	p.draw_pass_1 = quad

	p.position = local_pos
	add_child(p)
	return p

func _update_offroad_effects() -> void:
	var is_offroad = false
	var circuit = get_node_or_null("/root/RaceCircuit")
	if not circuit:
		circuit = get_node_or_null("/root/CoastalTrack")
	if circuit and "track_points" in circuit:
		var pts = circuit.track_points
		var min_dist = 9999.0
		for idx in range(0, pts.size(), 6):
			var d = global_position.distance_to(pts[idx])
			if d < min_dist:
				min_dist = d
		if min_dist > 9.5:
			is_offroad = true

	if dirt_smoke_l: dirt_smoke_l.emitting = (is_offroad and speed_kmh > 12.0)
	if dirt_smoke_r: dirt_smoke_r.emitting = (is_offroad and speed_kmh > 12.0)

func _setup_crash_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	var sample_count = 14000
	var data = PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t = float(i) / 22050.0
		var env = exp(-t * 8.0)
		var s = (randf() * 2.0 - 1.0) * env * 0.85 + sin(TAU * 180.0 * t) * env * 0.4
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	crash_audio = AudioStreamPlayer3D.new()
	crash_audio.stream = wav
	crash_audio.unit_size = 20.0
	crash_audio.volume_db = 6.0
	add_child(crash_audio)

func _setup_splash_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	var sample_count = 18000
	var data = PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t = float(i) / 22050.0
		var env = exp(-t * 4.5)
		var s = (randf() * 2.0 - 1.0) * env * 0.95
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	splash_audio = AudioStreamPlayer3D.new()
	splash_audio.stream = wav
	splash_audio.unit_size = 25.0
	splash_audio.volume_db = 8.0
	add_child(splash_audio)

func apply_damage(amount: float, _impact_point: Vector3 = Vector3.ZERO) -> void:
	if startup_grace_timer > 0.0 or is_wrecked: return
	vehicle_health = max(0.0, vehicle_health - amount)
	print("[CAR BASE] 💥 Va chạm! Trừ ", int(amount), "% độ bền -> Còn: ", int(vehicle_health), "%")

	if crash_audio:
		crash_audio.play()
	if spark_particles:
		spark_particles.restart()

	var hud = get_node_or_null("/root/RaceCircuit/MotorsportHUD")
	if not hud:
		hud = get_node_or_null("/root/CoastalTrack/MotorsportHUD")
	if hud and hud.has_method("update_vehicle_health"):
		hud.update_vehicle_health(vehicle_health)

	if vehicle_health < 65.0 and engine_steam:
		engine_steam.emitting = true

	if vehicle_health <= 0.0 or amount >= 60.0:
		is_wrecked = true
		vehicle_health = 0.0
		engine_running = false
		rpm = 0.0
		if engine_fire:
			engine_fire.emitting = true
		if hood_mesh_inst:
			hood_mesh_inst.position = Vector3(0.0, 0.82, 1.25)
			hood_mesh_inst.rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(6.0), deg_to_rad(-10.0))
		print("[CAR BASE] 🚨 TAI NẠN XE NGHIÊM TRỌNG! Xe đã bị phá hủy hoàn toàn.")
		if hud and hud.has_method("show_critical_crash"):
			hud.show_critical_crash("🚨 TAI NẠN XE NGHIÊM TRỌNG - XE ĐÃ BỊ PHÁ HỦY HOÀN TOÀN\nNhấn [R] để Gọi Xe Cứu Hộ / Đặt Lại Xe")

func plunge_into_water() -> void:
	if startup_grace_timer > 0.0 or is_in_water: return
	is_in_water = true
	is_wrecked = true
	vehicle_health = 0.0
	engine_running = false
	rpm = 0.0
	linear_velocity = linear_velocity * 0.15
	angular_velocity = angular_velocity * 0.2

	if splash_audio:
		splash_audio.play()
	if water_splash:
		water_splash.restart()
	if engine_steam:
		engine_steam.emitting = true

	var hud = get_node_or_null("/root/RaceCircuit/MotorsportHUD")
	if not hud:
		hud = get_node_or_null("/root/CoastalTrack/MotorsportHUD")
	if hud and hud.has_method("update_vehicle_health"):
		hud.update_vehicle_health(0.0)
	if hud and hud.has_method("show_critical_crash"):
		hud.show_critical_crash("🌊 XE RƠI XUỐNG SÔNG - CHÌM DƯỚI NƯỚC HỎNG TOÀN BỘ!\nNhấn [R] để Trục Vớt & Cứu Hộ Xe")
	print("[CAR BASE] 🌊 Xe rơi xuống sông! Chìm dưới nước và hỏng hoàn toàn.")

func respawn_at_start() -> void:
	print("[CAR BASE] 🔄 Gọi Cứu Hộ / Đặt Lại Xe...")
	var circuit = get_node_or_null("/root/RaceCircuit")
	if not circuit:
		circuit = get_node_or_null("/root/CoastalTrack")

	var spawn_pos = Vector3(0, 0.45, 0)
	var spawn_dir = Vector3(0, 0, 1)

	if circuit and "track_points" in circuit and circuit.track_points.size() > 2:
		var p1 = circuit.track_points[0]
		var p2 = circuit.track_points[1]
		spawn_pos = (p1 + p2) * 0.5 + Vector3(0, 0.45, 0)
		spawn_dir = (p2 - p1).normalized()

	global_position = spawn_pos
	look_at(spawn_pos + spawn_dir, Vector3.UP)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	prev_velocity = Vector3.ZERO

	# Phục hồi 100% tình trạng xe & Bình xăng đầy
	vehicle_health = 100.0
	current_fuel = fuel_capacity
	is_out_of_fuel = false
	is_wrecked = false
	is_in_water = false
	startup_grace_timer = 2.0
	engine_running = true
	rpm = idle_rpm
	current_gear = 1
	off_track_timer = 0.0

	# Tắt khói lửa
	if engine_fire: engine_fire.emitting = false
	if engine_steam: engine_steam.emitting = false
	if spark_particles: spark_particles.emitting = false
	if water_splash: water_splash.emitting = false

	# Khôi phục nắp Capo nguyên vẹn
	if hood_mesh_inst:
		hood_mesh_inst.position = Vector3(0.0, 0.58, 1.35)
		hood_mesh_inst.rotation = Vector3.ZERO

	var hud = get_node_or_null("/root/RaceCircuit/MotorsportHUD")
	if not hud:
		hud = get_node_or_null("/root/CoastalTrack/MotorsportHUD")
	if hud and hud.has_method("update_vehicle_health"):
		hud.update_vehicle_health(100.0)
	if hud and hud.has_method("hide_crash_screen"):
		hud.hide_crash_screen()

	print("[CAR BASE] 🟢 Xe đã được cứu hộ phục hồi hoàn toàn!")

func refuel(amount: float) -> void:
	is_refueling = true
	current_fuel = minf(fuel_capacity, current_fuel + amount)
	is_out_of_fuel = false
	if current_fuel > 2.0 and not is_wrecked:
		engine_running = true


