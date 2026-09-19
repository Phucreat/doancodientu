# traffic_vehicle.gd
# Phương tiện giao thông AI tự động & ngẫu nhiên (Sedan, SUV, Truck, Taxi)
class_name TrafficVehicle
extends CharacterBody3D

enum VehicleType { SEDAN, SUV, TRUCK, TAXI }
var vehicle_type: VehicleType = VehicleType.SEDAN

@export var max_speed_kmh: float = 60.0
var current_speed_kmh: float = 0.0

# Đường dẫn Waypoints
var waypoints: Array[Vector3] = []
var current_wp_idx: int = 0
var lane_offset: float = 2.8 # Lệch làn đường chuẩn (2.8m bên phải tim đường)

# Raycast và Cảm biến va chạm
var raycast_front: RayCast3D
var raycast_ground: RayCast3D
var brake_mat: StandardMaterial3D
var body_mesh_inst: Node3D = null
var light_l: SpotLight3D
var light_r: SpotLight3D

var is_braking: bool = false
var waiting_for_light: bool = false
var is_wrecked: bool = false
var wreck_smoke: GPUParticles3D = null

func _ready() -> void:
	add_to_group("traffic_vehicles")
	_choose_random_type()
	_build_3d_model()
	_setup_sensors()
	_setup_wreck_smoke()
	current_speed_kmh = max_speed_kmh * 0.8

func _setup_wreck_smoke() -> void:
	wreck_smoke = GPUParticles3D.new()
	wreck_smoke.amount = 32
	wreck_smoke.lifetime = 1.6
	wreck_smoke.emitting = false
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.3
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 25.0
	mat.initial_velocity_min = 1.5
	mat.initial_velocity_max = 3.5
	mat.gravity = Vector3(0, 1.2, 0)
	mat.scale_min = 0.8
	mat.scale_max = 2.5
	wreck_smoke.process_material = mat

	var quad = QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	var q_mat = StandardMaterial3D.new()
	q_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q_mat.albedo_texture = UIHelpers.generate_radial_smoke_texture(64)
	q_mat.albedo_color = Color(0.15, 0.15, 0.15, 0.6)
	quad.material = q_mat
	wreck_smoke.draw_pass_1 = quad
	wreck_smoke.position = Vector3(0, 1.0, 1.2)
	add_child(wreck_smoke)

func take_crash_impact(impact_velocity: Vector3) -> void:
	if is_wrecked: return
	is_wrecked = true
	current_speed_kmh = 0.0
	velocity = impact_velocity * 0.45
	if wreck_smoke:
		wreck_smoke.emitting = true
	if body_mesh_inst:
		body_mesh_inst.scale = Vector3(0.92, 0.85, 0.90)
		body_mesh_inst.rotation.x = deg_to_rad(randf_range(-6.0, 6.0))
		body_mesh_inst.rotation.z = deg_to_rad(randf_range(-8.0, 8.0))
	print("[TRAFFIC AI] 💥 Xe dân sự bị tông biến dạng và vô hiệu hóa!")

func _choose_random_type() -> void:
	var r = randf()
	if r < 0.45:
		vehicle_type = VehicleType.SEDAN
		max_speed_kmh = randf_range(50.0, 75.0)
	elif r < 0.70:
		vehicle_type = VehicleType.SUV
		max_speed_kmh = randf_range(45.0, 68.0)
	elif r < 0.85:
		vehicle_type = VehicleType.TAXI
		max_speed_kmh = randf_range(55.0, 80.0)
	else:
		vehicle_type = VehicleType.TRUCK
		max_speed_kmh = randf_range(38.0, 52.0)

const CAD_MERCEDES = preload("res://assets/models/mercedes_w210.glb")
const CAD_BUGATTI = preload("res://assets/models/bugatti_centodieci.glb")
const CAD_FERRARI = preload("res://assets/models/ferrari_f40.glb")

func _build_3d_model() -> void:
	# 1. Khởi tạo Mô hình 3D CAD thật cho phương tiện giao thông
	if vehicle_type == VehicleType.SEDAN or vehicle_type == VehicleType.TAXI:
		var model_node = CAD_MERCEDES.instantiate()
		model_node.position = Vector3(0.42, 1.50, 1.004)
		add_child(model_node)
		body_mesh_inst = model_node

		# Mào Taxi nếu là xe Taxi
		if vehicle_type == VehicleType.TAXI:
			var sign_mesh = BoxMesh.new()
			sign_mesh.size = Vector3(0.65, 0.18, 0.22)
			var sign_mat = StandardMaterial3D.new()
			sign_mat.albedo_color = Color(1.0, 0.9, 0.1)
			sign_mat.emission_enabled = true
			sign_mat.emission = Color(1.0, 0.85, 0.1)
			sign_mat.emission_energy_multiplier = 2.0
			var sign_inst = MeshInstance3D.new()
			sign_inst.mesh = sign_mesh
			sign_inst.material_override = sign_mat
			sign_inst.position = Vector3(0, 1.55, -0.1)
			add_child(sign_inst)
	elif vehicle_type == VehicleType.SUV:
		var model_node = CAD_BUGATTI.instantiate()
		model_node.scale = Vector3(0.9, 0.9, 0.9)
		model_node.position = Vector3(0, 0.05, 0)
		add_child(model_node)
		body_mesh_inst = model_node
	else:
		var model_node = CAD_FERRARI.instantiate()
		model_node.scale = Vector3(6.43, 6.43, 6.43)
		model_node.position = Vector3(0, 0.05, 2.099)
		add_child(model_node)
		body_mesh_inst = model_node

	# 2. Đèn Pha Phía Trước (Chiếu sáng ban đêm PBR)
	light_l = SpotLight3D.new()
	light_l.position = Vector3(-0.65, 0.55, 2.1)
	light_l.spot_range = 45.0
	light_l.spot_angle = 38.0
	light_l.light_energy = 2.2
	add_child(light_l)
	light_l.look_at(light_l.global_position + Vector3(0, -0.05, 1.0), Vector3.UP)

	light_r = SpotLight3D.new()
	light_r.position = Vector3(0.65, 0.55, 2.1)
	light_r.spot_range = 45.0
	light_r.spot_angle = 38.0
	light_r.light_energy = 2.2
	add_child(light_r)
	light_r.look_at(light_r.global_position + Vector3(0, -0.05, 1.0), Vector3.UP)

	# 3. Đèn Phanh Hậu (Đỏ rực rỡ khi phanh)
	brake_mat = StandardMaterial3D.new()
	brake_mat.albedo_color = Color(0.4, 0.05, 0.05)
	brake_mat.emission_enabled = true
	brake_mat.emission = Color(0.95, 0.05, 0.05)
	brake_mat.emission_energy_multiplier = 0.5

	var brk_box = BoxMesh.new()
	brk_box.size = Vector3(0.25, 0.12, 0.08)

	var brk_l = MeshInstance3D.new()
	brk_l.mesh = brk_box
	brk_l.material_override = brake_mat
	brk_l.position = Vector3(-0.65, 0.55, -2.1)
	add_child(brk_l)

	var brk_r = MeshInstance3D.new()
	brk_r.mesh = brk_box
	brk_r.material_override = brake_mat
	brk_r.position = Vector3(0.65, 0.55, -2.1)
	add_child(brk_r)

	# 4. Va chạm Vật lý
	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(1.95, 1.25, 4.5)
	col.shape = shape
	col.position = Vector3(0, 0.65, 0)
	add_child(col)

func _setup_sensors() -> void:
	raycast_front = RayCast3D.new()
	raycast_front.target_position = Vector3(0, 0, 18.0)
	raycast_front.position = Vector3(0, 0.65, 2.0)
	raycast_front.enabled = true
	add_child(raycast_front)

	raycast_ground = RayCast3D.new()
	raycast_ground.target_position = Vector3(0, -15.0, 0)
	raycast_ground.position = Vector3(0, 2.5, 0)
	raycast_ground.enabled = true
	add_child(raycast_ground)

func set_waypoints(pts: Array[Vector3], start_idx: int = 0, offset: float = 2.8) -> void:
	waypoints = pts
	current_wp_idx = start_idx
	lane_offset = offset

func _physics_process(delta: float) -> void:
	if is_wrecked:
		# Xe đã bị tông hỏng: từ từ trôi dừng lại và áp dụng trọng lực
		velocity.x = move_toward(velocity.x, 0.0, 25.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 25.0 * delta)
		velocity.y -= 9.8 * delta
		move_and_slide()
		return

	if waypoints.is_empty():
		return

	# 1. Tìm điểm Waypoint tiếp theo trên làn đường
	var target_pt = waypoints[current_wp_idx]
	var next_idx = (current_wp_idx + 1) % waypoints.size()
	var next_pt = waypoints[next_idx]

	# Tính toán vị trí làn đường chuẩn 3D
	var seg_dir = (next_pt - target_pt).normalized()
	var right_vec = Vector3(-seg_dir.z, 0, seg_dir.x).normalized()
	var target_pos = target_pt + right_vec * lane_offset

	# Kiểm tra khoảng cách tới điểm mục tiêu
	var dist_to_wp = global_position.distance_to(target_pos)
	if dist_to_wp < 6.5:
		current_wp_idx = next_idx
		target_pos = next_pt + right_vec * lane_offset

	# 2. Xử lý cảm biến Raycast phía trước
	var obstacle_ahead = false
	var obstacle_dist = 999.0
	if raycast_front.is_colliding():
		var col_obj = raycast_front.get_collider()
		if col_obj != self:
			obstacle_ahead = true
			var hit_pos = raycast_front.get_collision_point()
			obstacle_dist = global_position.distance_to(hit_pos)

	# 3. Kiểm tra Đèn Tín Hiệu Giao Thông Gần Nhất
	_check_traffic_lights()

	# 4. Điều chỉnh Tốc độ
	var target_speed = max_speed_kmh
	if waiting_for_light:
		target_speed = 0.0
	elif obstacle_ahead:
		if obstacle_dist < 6.5:
			target_speed = 0.0
		elif obstacle_dist < 14.0:
			target_speed = max_speed_kmh * 0.35

	if current_speed_kmh > target_speed:
		current_speed_kmh = move_toward(current_speed_kmh, target_speed, 35.0 * delta)
		is_braking = true
	else:
		current_speed_kmh = move_toward(current_speed_kmh, target_speed, 18.0 * delta)
		is_braking = false

	# Cập nhật đèn phanh sau
	if brake_mat:
		brake_mat.emission_energy_multiplier = 5.0 if is_braking else 0.5

	# 5. Đánh lái và Di chuyển AI mượt mà bám sát độ dốc 3D
	var to_target = (target_pos - global_position)
	var horiz_dir = Vector2(to_target.x, to_target.z).normalized()
	if horiz_dir.length() > 0.01:
		var target_rot_y = atan2(horiz_dir.x, horiz_dir.y)
		rotation.y = lerp_angle(rotation.y, target_rot_y, 4.5 * delta)

	# Nghiêng Pitch theo độ dốc cung đường
	var forward_3d = (next_pt - target_pt).normalized()
	if forward_3d.length() > 0.1:
		var pitch_angle = -atan2(forward_3d.y, Vector2(forward_3d.x, forward_3d.z).length())
		rotation.x = lerp_angle(rotation.x, pitch_angle, 6.0 * delta)

	var speed_ms = (current_speed_kmh / 3.6)
	if raycast_ground and raycast_ground.is_colliding():
		var hit_y = raycast_ground.get_collision_point().y
		global_position.y = lerp(global_position.y, hit_y + 0.02, 12.0 * delta)
		velocity.y = 0.0
	else:
		global_position.y = lerp(global_position.y, target_pos.y + 0.1, 8.0 * delta)
		velocity.y = (target_pos.y - global_position.y) * 4.0

	velocity.x = global_transform.basis.z.x * speed_ms
	velocity.z = global_transform.basis.z.z * speed_ms
	move_and_slide()

func _check_traffic_lights() -> void:
	waiting_for_light = false
	var lights = get_tree().get_nodes_in_group("traffic_lights")
	for l in lights:
		if is_instance_valid(l) and l.has_method("is_red"):
			var d = global_position.distance_to(l.global_position)
			if d < 32.0 and d > 4.0:
				# Kiểm tra đèn ở phía trước đầu xe
				var to_light = (l.global_position - global_position).normalized()
				var dot = global_transform.basis.z.dot(to_light)
				if dot > 0.6:
					if l.is_red() or l.is_yellow():
						waiting_for_light = true
						break
