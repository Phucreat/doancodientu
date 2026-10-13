# traffic_vehicle.gd
# Phương tiện giao thông AI tự động & ngẫu nhiên (Sedan, SUV, Truck, Taxi)
class_name TrafficVehicle
extends CharacterBody3D

enum VehicleType { SEDAN, GRAND_TOURER, SPORTS_CAR, TAXI, WAGON }
var vehicle_type: VehicleType = VehicleType.SEDAN

@export var max_speed_kmh: float = 60.0
var current_speed_kmh: float = 0.0

# Đường dẫn Waypoints
var waypoints: Array[Vector3] = []
var current_wp_idx: int = 0
var lane_offset: float = 2.8 # Lệch làn đường chuẩn (2.8m bên phải tim đường)

# Raycast và Cảm biến va chạm
var raycast_front: ShapeCast3D
var raycast_ground: RayCast3D
var brake_mat: StandardMaterial3D
var body_mesh_inst: Node3D = null
var light_l: SpotLight3D
var light_r: SpotLight3D

var is_braking: bool = false
var acceleration_mps2 := 1.8
var headway_seconds := 1.8
var waiting_for_light: bool = false
var is_wrecked: bool = false
var vehicle_health := 100.0
var wreck_smoke: GPUParticles3D = null

func _ready() -> void:
	add_to_group("traffic_vehicles")
	set_collision_layer_value(2, true) # Vehicle-only sensors; keep layer 1 for existing world/ray queries.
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

func take_crash_impact(impact_velocity: Vector3, damage: float = 100.0) -> void:
	if is_wrecked: return
	vehicle_health = maxf(0.0, vehicle_health - damage)
	current_speed_kmh = maxf(0.0, current_speed_kmh - impact_velocity.length() * 3.6)
	is_braking = true
	if vehicle_health > 0.0: return
	is_wrecked = true
	current_speed_kmh = 0.0
	velocity = impact_velocity * 0.45
	if wreck_smoke:
		wreck_smoke.emitting = true
	if body_mesh_inst:
		body_mesh_inst.scale *= Vector3(0.92, 0.85, 0.90)
		body_mesh_inst.rotation.x = deg_to_rad(randf_range(-6.0, 6.0))
		body_mesh_inst.rotation.z = deg_to_rad(randf_range(-8.0, 8.0))
	print("[TRAFFIC AI] 💥 Xe dân sự bị tông biến dạng và vô hiệu hóa!")

func _choose_random_type() -> void:
	var r = randf()
	if r < 0.55:
		vehicle_type = VehicleType.WAGON
		max_speed_kmh = randf_range(48.0, 68.0)
	elif r < 0.70:
		vehicle_type = VehicleType.SEDAN
		max_speed_kmh = randf_range(50.0, 75.0)
	elif r < 0.75:
		vehicle_type = VehicleType.GRAND_TOURER
		max_speed_kmh = randf_range(45.0, 68.0)
	elif r < 0.95:
		vehicle_type = VehicleType.TAXI
		max_speed_kmh = randf_range(55.0, 80.0)
	else:
		vehicle_type = VehicleType.SPORTS_CAR
		max_speed_kmh = randf_range(38.0, 52.0)

const CAD_MERCEDES = preload("res://assets/models/mercedes_w210.glb")
const CAD_BUGATTI = preload("res://assets/models/bugatti_centodieci.glb")
const CAD_FERRARI = preload("res://assets/models/ferrari_f40.glb")
const CAD_AUDI = preload("res://assets/models/audi_a4_traffic.glb")

func _build_3d_model() -> void:
	# 1. Khởi tạo Mô hình 3D CAD thật cho phương tiện giao thông
	if vehicle_type == VehicleType.WAGON:
		body_mesh_inst = CAD_AUDI.instantiate()
		body_mesh_inst.position.y = 0.05
		add_child(body_mesh_inst)
	elif vehicle_type == VehicleType.SEDAN or vehicle_type == VehicleType.TAXI:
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
			sign_mat.emission_energy_multiplier = 0.25
			var sign_inst = MeshInstance3D.new()
			sign_inst.mesh = sign_mesh
			sign_inst.material_override = sign_mat
			sign_inst.position = Vector3(0, 1.55, -0.1)
			add_child(sign_inst)
	elif vehicle_type == VehicleType.GRAND_TOURER:
		var model_node = CAD_BUGATTI.instantiate()
		add_child(model_node)
		preload("res://src/vehicles/model_dimensions.gd").fit_length(model_node, 4.65)
		body_mesh_inst = model_node
	else:
		var model_node = CAD_FERRARI.instantiate()
		model_node.scale = Vector3(6.43, 6.43, 6.43)
		model_node.position = Vector3(0, 0.05, 2.099)
		add_child(model_node)
		body_mesh_inst = model_node

	_apply_cad_materials(body_mesh_inst)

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
	var game = get_node_or_null("/root/GameManager")
	var needs_headlights: bool = game != null and game.selected_weather in ["night", "rain", "fog"]
	light_l.visible = needs_headlights
	light_r.visible = needs_headlights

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
	raycast_front = ShapeCast3D.new()
	var sensor_shape := BoxShape3D.new()
	sensor_shape.size = Vector3(1.8, 0.6, 0.1)
	raycast_front.shape = sensor_shape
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
	if pts.size() < 2:
		return
	current_wp_idx = (start_idx + 1) % pts.size()
	lane_offset = offset
	var direction := (pts[current_wp_idx] - pts[start_idx]).normalized()
	global_position = pts[start_idx] + direction.cross(Vector3.UP).normalized() * offset + Vector3.UP * 0.1
	rotation.y = atan2(direction.x, direction.z)
	velocity = Vector3.ZERO

static func following_speed(gap_m: float, lead_mps: float, time_headway: float = 1.8) -> float:
	# Stopping-distance model with a standstill buffer and reaction-time headway.
	var deceleration := 5.0
	var reaction := deceleration * time_headway
	return maxf(0.0, -reaction + sqrt(reaction * reaction + lead_mps * lead_mps + 2.0 * deceleration * maxf(0.0, gap_m - 3.5)))

func _route_leader(max_distance: float) -> Vector2:
	# Curved-road following: find actors in the upcoming lane polyline, not across the centre line.
	var answer := Vector2(max_distance, -1.0)
	var actors := get_tree().get_nodes_in_group("traffic_vehicles")
	actors.append_array(get_tree().get_nodes_in_group("player_vehicle"))
	var start := global_position
	var travelled := 0.0
	for step in range(8):
		var idx := (current_wp_idx + step) % waypoints.size()
		var direction := (waypoints[(idx + 1) % waypoints.size()] - waypoints[idx]).normalized()
		var end := waypoints[idx] + direction.cross(Vector3.UP).normalized() * lane_offset
		var segment := end - start
		var length := segment.length()
		if length < 0.1: continue
		for actor in actors:
			if actor == self or not is_instance_valid(actor): continue
			var along: float = (actor.global_position - start).dot(segment / length)
			if along < 0.0 or along > length: continue
			var nearest := start + segment * (along / length)
			var lateral: Vector3 = actor.global_position - nearest
			if absf(lateral.y) > 2.0 or Vector2(lateral.x, lateral.z).length() > 1.9: continue
			var gap := travelled + along - 4.5
			if gap < answer.x:
				var actor_velocity: Vector3 = actor.linear_velocity if actor is RigidBody3D else actor.velocity
				answer = Vector2(maxf(0.0, gap), maxf(0.0, actor_velocity.dot(segment / length)))
		travelled += length
		if travelled > max_distance: break
		start = end
	return answer

func _apply_cad_materials(node: Node) -> void:
	var colors := [Color(0.12, 0.17, 0.23), Color(0.32, 0.34, 0.36), Color(0.23, 0.045, 0.035), Color(0.65, 0.63, 0.57)]
	VehicleAppearance.apply(node, colors[get_instance_id() % colors.size()])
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
	var right_vec = seg_dir.cross(Vector3.UP).normalized()
	var target_pos = target_pt + right_vec * lane_offset

	# Kiểm tra khoảng cách tới điểm mục tiêu
	var dist_to_wp = global_position.distance_to(target_pos)
	if dist_to_wp < 6.5 or (global_position - target_pos).dot(seg_dir) > 0.0:
		current_wp_idx = next_idx
		target_pos = next_pt + right_vec * lane_offset

	# 2. Xử lý cảm biến Raycast phía trước
	var speed_mps := current_speed_kmh / 3.6
	raycast_front.target_position.z = maxf(18.0, 4.0 + speed_mps * 1.5 + speed_mps * speed_mps / 12.0)
	raycast_front.force_shapecast_update()
	var obstacle_ahead = false
	var obstacle_dist = 999.0
	var obstacle_speed := 0.0
	for hit in range(raycast_front.get_collision_count()):
		var col_obj = raycast_front.get_collider(hit)
		if col_obj != self:
			var hit_dist := global_position.distance_to(raycast_front.get_collision_point(hit)) - 2.0
			if hit_dist < obstacle_dist:
				obstacle_ahead = true
				obstacle_dist = hit_dist
				var other_velocity := Vector3.ZERO
				if col_obj is RigidBody3D: other_velocity = col_obj.linear_velocity
				elif col_obj is CharacterBody3D: other_velocity = col_obj.velocity
				obstacle_speed = maxf(0.0, other_velocity.dot(global_basis.z))
	var leader := _route_leader(raycast_front.target_position.z)
	if leader.y >= 0.0 and leader.x < obstacle_dist:
		obstacle_ahead = true
		obstacle_dist = leader.x
		obstacle_speed = leader.y

	# 3. Kiểm tra Đèn Tín Hiệu Giao Thông Gần Nhất
	_check_traffic_lights()

	# 4. Điều chỉnh Tốc độ
	var target_speed = max_speed_kmh
	# Anticipate the next bend using lateral acceleration, not late emergency steering.
	var after_next := waypoints[(next_idx + 1) % waypoints.size()]
	var bend := seg_dir.angle_to((after_next - next_pt).normalized())
	if bend > 0.02:
		var radius := maxf(5.0, target_pt.distance_to(next_pt) / bend)
		target_speed = minf(target_speed, sqrt(2.2 * radius) * 3.6)
	if waiting_for_light:
		target_speed = 0.0
	elif obstacle_ahead:
		# Safe speed from available stopping distance, plus a time headway.
		target_speed = minf(target_speed, following_speed(obstacle_dist, obstacle_speed, headway_seconds) * 3.6)

	if current_speed_kmh > target_speed:
		var deceleration := 9.0 if obstacle_dist < 8.0 else 5.0
		current_speed_kmh = move_toward(current_speed_kmh, target_speed, deceleration * 3.6 * delta)
		is_braking = true
	else:
		current_speed_kmh = move_toward(current_speed_kmh, target_speed, acceleration_mps2 * 3.6 * delta)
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
	var incoming_velocity := velocity
	move_and_slide()
	for contact in range(get_slide_collision_count()):
		var hit := get_slide_collision(contact)
		var other := hit.get_collider()
		if other is CarBase:
			other.receive_traffic_impact(self, incoming_velocity, -hit.get_normal(), hit.get_position())
			# A kinematic vehicle must not keep commanding speed through the player.
			current_speed_kmh = minf(current_speed_kmh, Vector2(velocity.x, velocity.z).length() * 3.6)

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
