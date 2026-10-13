# car_camera.gd
# Quản lý Camera buồng lái tài xế (Cockpit POV 6DOF) và góc nhìn ngoài chuẩn Forza Horizon
class_name CarCamera
extends Camera3D

var _previous_rig_camera_button := false

@export var target_vehicle: VehicleBody3D
@export var mode: int = 0 # 0: Cockpit POV (Mặc định), 1: Chase Cam, 2: Hood Cam, 3: Bumper Cam

# Vị trí mượt mà
var smooth_pos: Vector3 = Vector3.ZERO
var smooth_look: Vector3 = Vector3.ZERO

# Intro cinematic bay lượn quay xe trước xuất phát
var intro_active: bool = false
var intro_timer: float = 0.0
var intro_duration: float = 3.0

# Tham chiếu NetworkManager để đọc Joystick xoay đầu tài xế
var network: NetworkManager = null
var prev_key_c: bool = false

func _ready() -> void:
	top_level = true
	near = 0.05 # Chống clipping khi vô lăng ở cự ly gần
	far = 3000.0
	
	network = get_node_or_null("/root/RaceCircuit/NetworkManager")
	if not network:
		network = get_node_or_null("/root/CoastalTrack/NetworkManager")
	
	if target_vehicle:
		var car_trans = target_vehicle.global_transform
		var forward = car_trans.basis.z
		var right = car_trans.basis.x
		var up = car_trans.basis.y
		
		# Khởi tạo ngay tại ghế lái tài xế
		smooth_pos = car_trans.origin - right * 0.35 + up * 1.12 - forward * 0.32
		smooth_look = car_trans.origin - right * 0.35 + up * 0.98 + forward * 35.0
		global_position = smooth_pos
		look_at(smooth_look, up)

func _process(delta: float) -> void:
	if not target_vehicle:
		return

	var car_trans = target_vehicle.global_transform
	var car_pos = car_trans.origin
	var forward = car_trans.basis.z
	var up = car_trans.basis.y
	var right = car_trans.basis.x
	var speed_ms = target_vehicle.linear_velocity.length()
	var speed_kmh = speed_ms * 3.6

	# Phím tắt đổi Camera: F1=Cockpit, F2=Chase, F3=Hood, F4=Bumper, V=Tuần tự
	var rig_camera_pressed: bool = is_instance_valid(network) and network.is_hardware_connected and network.joy_button
	if rig_camera_pressed and not _previous_rig_camera_button:
		mode = (mode + 1) % 4
	_previous_rig_camera_button = rig_camera_pressed
	if Input.is_key_pressed(KEY_F1): mode = 0
	elif Input.is_key_pressed(KEY_F2): mode = 1
	elif Input.is_key_pressed(KEY_F3): mode = 2
	elif Input.is_key_pressed(KEY_F4): mode = 3

	var key_c = Input.is_key_pressed(KEY_V)
	if key_c and not prev_key_c:
		mode = (mode + 1) % 4
	prev_key_c = key_c

	# Thông báo cho xe biết góc nhìn để bật/tắt nội thất buồng lái
	if target_vehicle.has_method("set_cockpit_view_active"):
		target_vehicle.set_cockpit_view_active(mode == 0)

	# --- CHẾ ĐỘ 0: COCKPIT POV (GÓC NHÌN TÀI XẾ BUỒNG LÁI 6DOF) ---
	if mode == 0:
		# 1. Tọa độ mắt người lái tại ghế lái bên trái
		var base_eye_pos = car_pos - right * 0.35 + up * 1.12 - forward * 0.32
		
		# 2. Vật lý quán tính đầu tài xế (G-Force Head Physics)
		var lat_accel = -target_vehicle.linear_velocity.dot(right)
		var long_accel = 0.0
		if "prev_speed_kmh" in target_vehicle:
			long_accel = (speed_kmh - target_vehicle.prev_speed_kmh) / max(delta, 0.001)

		# Chúi về trước khi phanh (-long_g), ngửa ra sau khi tăng tốc (+long_g)
		var head_pitch = clampf(-long_accel * 0.0012, -0.07, 0.07)
		# Nghiêng người sang hai bên khi ôm cua gắt (-lat_g)
		var head_roll = clampf(-lat_accel * 0.0025, -0.06, 0.06)
		# Rung chấn cơ khí mặt đường
		var vibe = sin(Time.get_ticks_msec() * 0.035) * (speed_kmh / 250.0) * 0.003
		
		var eye_pos = base_eye_pos + up * (vibe + head_pitch * 0.05) - forward * (head_pitch * 0.08)

		# 3. Góc quay đầu tự do bằng Joystick hoặc Chuột
		var joy_x = network.joy_cam_x if is_instance_valid(network) else 0.0
		var joy_y = network.joy_cam_y if is_instance_valid(network) else 0.0
		var look_yaw = clampf(joy_x * 75.0, -85.0, 85.0)
		var look_pitch = clampf(joy_y * 30.0, -35.0, 35.0)

		# Vector hướng nhìn qua vô lăng và kính lái ra mặt đường
		var look_target = eye_pos + forward * 35.0 - up * 1.8
		if abs(look_yaw) > 1.0 or abs(look_pitch) > 1.0:
			look_target += right * (tan(deg_to_rad(look_yaw)) * 35.0) + up * (tan(deg_to_rad(look_pitch)) * 35.0)

		# Keep the eye attached to the seat; world-space lag can cross the CAD shell.
		smooth_pos = eye_pos
		smooth_look = look_target

		global_position = smooth_pos
		var cam_up = up + right * head_roll
		look_at(smooth_look, cam_up)
		fov = 76.0

	# --- CHẾ ĐỘ 1: CHASE CAM (GÓC NHÌN ĐUÔI XE THỨ BA) ---
	elif mode == 1:
		var chase_dist = 6.2 + (speed_kmh / 200.0) * 1.8
		var chase_height = 2.15 + (speed_kmh / 250.0) * 0.35
		var target_cam_pos = car_pos - forward * chase_dist + Vector3(0, chase_height, 0)

		smooth_pos = smooth_pos.lerp(target_cam_pos, 1.0 - exp(-9.0 * delta))
		global_position = smooth_pos

		var target_look = car_pos + forward * 3.5 + Vector3(0, 0.95, 0)
		smooth_look = smooth_look.lerp(target_look, 1.0 - exp(-14.0 * delta))
		look_at(smooth_look, Vector3.UP)

		var target_fov = 65.0 + clampf((speed_kmh / 250.0) * 27.0, 0.0, 27.0)
		fov = lerp(fov, target_fov, 1.0 - exp(-8.0 * delta))

	# --- CHẾ ĐỘ 2: HOOD CAM (GÓC NHÌN NẮP CAPO) ---
	elif mode == 2:
		var target_pos = car_pos + up * 0.82 + forward * 1.4
		smooth_pos = smooth_pos.lerp(target_pos, 1.0 - exp(-22.0 * delta))
		global_position = smooth_pos
		look_at(car_pos + forward * 35.0 + up * 0.75, up)
		fov = 70.0

	# --- CHẾ ĐỘ 3: BUMPER CAM (GÓC NHÌN CẢN TRƯỚC SÁT ĐẤT) ---
	elif mode == 3:
		var target_pos = car_pos + up * 0.38 + forward * 2.15
		global_position = target_pos
		look_at(car_pos + forward * 35.0 + up * 0.35, up)
		fov = 65.0
