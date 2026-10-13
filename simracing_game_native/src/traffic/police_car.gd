# police_car.gd
# Xe Cảnh Sát Tuần Tra & Rượt Đuổi (Police Interceptor) với Còi Hú Siren & Đèn Chớp Xanh/Đỏ
class_name PoliceCar
extends CharacterBody3D

enum PoliceState { PATROL, PURSUIT, ARREST }
var current_state: PoliceState = PoliceState.PATROL

@export var max_patrol_speed: float = 60.0
@export var max_pursuit_speed: float = 175.0
var current_speed_kmh: float = 0.0

var target_player: Node3D = null
var waypoints: Array[Vector3] = []
var current_wp_idx: int = 0
var lane_offset: float = -2.8 # Làn trái hoặc phải

# Đèn chớp Xanh / Đỏ trên nóc xe
var strobe_red: MeshInstance3D
var strobe_blue: MeshInstance3D
var strobe_light_r: OmniLight3D
var strobe_light_b: OmniLight3D
var strobe_timer: float = 0.0
var strobe_toggle: bool = false

var mat_strobe_red: StandardMaterial3D
var mat_strobe_blue: StandardMaterial3D

# Còi hú Siren Audio
var siren_audio: AudioStreamPlayer3D
var raycast_ground: RayCast3D = null
var body_mesh_inst: Node3D = null
var is_wrecked: bool = false
var vehicle_health := 100.0
var wreck_smoke: GPUParticles3D = null

func _ready() -> void:
	add_to_group("traffic_vehicles")
	set_collision_layer_value(2, true) # Vehicle-only sensors; keep layer 1 for existing world/ray queries.
	_build_police_interceptor()
	_setup_siren_audio()
	_setup_sensors()
	_setup_wreck_smoke()
	current_speed_kmh = max_patrol_speed

func _setup_sensors() -> void:
	raycast_ground = RayCast3D.new()
	raycast_ground.target_position = Vector3(0, -15.0, 0)
	raycast_ground.position = Vector3(0, 2.5, 0)
	raycast_ground.enabled = true
	add_child(raycast_ground)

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
	if vehicle_health > 0.0: return
	is_wrecked = true
	current_speed_kmh = 0.0
	velocity = impact_velocity * 0.45
	if wreck_smoke:
		wreck_smoke.emitting = true
	if body_mesh_inst:
		body_mesh_inst.scale = Vector3(0.92, 0.85, 0.90)
		body_mesh_inst.rotation.x = deg_to_rad(randf_range(-6.0, 6.0))
		body_mesh_inst.rotation.z = deg_to_rad(randf_range(-8.0, 8.0))
	print("[POLICE AI] 💥 Xe Cảnh Sát bị đâm biến dạng và vô hiệu hóa!")

func _move_with_impact_report() -> void:
	var incoming_velocity := velocity
	move_and_slide()
	for contact in range(get_slide_collision_count()):
		var hit := get_slide_collision(contact)
		var other := hit.get_collider()
		if other is CarBase:
			other.receive_traffic_impact(self, incoming_velocity, -hit.get_normal(), hit.get_position())
			current_speed_kmh = minf(current_speed_kmh, Vector2(velocity.x, velocity.z).length() * 3.6)

const CAD_MERCEDES = preload("res://assets/models/mercedes_w210.glb")

func _build_police_interceptor() -> void:
	# 1. Thân xe Thể Thao Cảnh Sát CAD Mercedes Sedan
	var model_node = CAD_MERCEDES.instantiate()
	model_node.position = Vector3(0.42, 1.50, 1.004)
	add_child(model_node)
	body_mesh_inst = model_node

	# 2. Thanh Đèn Nháy Cảnh Sát Trên Nóc (Police Lightbar)
	var bar_base = BoxMesh.new()
	bar_base.size = Vector3(1.15, 0.10, 0.28)
	var bar_mat = StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.1, 0.1, 0.1)
	var bar_inst = MeshInstance3D.new()
	bar_inst.mesh = bar_base
	bar_inst.material_override = bar_mat
	bar_inst.position = Vector3(0, 1.58, -0.15)
	add_child(bar_inst)

	# Đèn Chớp ĐỎ (Bên Trái)
	mat_strobe_red = StandardMaterial3D.new()
	mat_strobe_red.albedo_color = Color(0.4, 0.05, 0.05)
	mat_strobe_red.emission_enabled = true
	mat_strobe_red.emission = Color(1.0, 0.05, 0.05)
	mat_strobe_red.emission_energy_multiplier = 0.0

	var strb_mesh = BoxMesh.new()
	strb_mesh.size = Vector3(0.45, 0.12, 0.22)

	strobe_red = MeshInstance3D.new()
	strobe_red.mesh = strb_mesh
	strobe_red.material_override = mat_strobe_red
	strobe_red.position = Vector3(-0.32, 1.62, -0.15)
	add_child(strobe_red)

	strobe_light_r = OmniLight3D.new()
	strobe_light_r.light_color = Color(1.0, 0.1, 0.1)
	strobe_light_r.omni_range = 16.0
	strobe_light_r.light_energy = 0.0
	strobe_light_r.position = Vector3(-0.35, 1.7, -0.15)
	add_child(strobe_light_r)

	# Đèn Chớp XANH (Bên Phải)
	mat_strobe_blue = StandardMaterial3D.new()
	mat_strobe_blue.albedo_color = Color(0.05, 0.1, 0.4)
	mat_strobe_blue.emission_enabled = true
	mat_strobe_blue.emission = Color(0.1, 0.35, 1.0)
	mat_strobe_blue.emission_energy_multiplier = 0.0

	strobe_blue = MeshInstance3D.new()
	strobe_blue.mesh = strb_mesh
	strobe_blue.material_override = mat_strobe_blue
	strobe_blue.position = Vector3(0.32, 1.62, -0.15)
	add_child(strobe_blue)

	strobe_light_b = OmniLight3D.new()
	strobe_light_b.light_color = Color(0.1, 0.4, 1.0)
	strobe_light_b.omni_range = 16.0
	strobe_light_b.light_energy = 0.0
	strobe_light_b.position = Vector3(0.35, 1.7, -0.15)
	add_child(strobe_light_b)

	# 5. Va chạm Vật lý
	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(1.95, 1.4, 4.6)
	col.shape = shape
	col.position = Vector3(0, 0.7, 0)
	add_child(col)

func _setup_siren_audio() -> void:
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var sample_count = 22050 # 1 giây chu kỳ hú còi
	wav.loop_begin = 0
	wav.loop_end = sample_count
	var data = PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t = float(i) / 22050.0
		# Sóng còi hú Siren cảnh sát dao động từ 650 Hz đến 1450 Hz
		var freq = 650.0 + (sin(TAU * 1.6 * t) * 0.5 + 0.5) * 800.0
		var s = 0.65 * sin(TAU * freq * t) + 0.25 * sin(TAU * freq * 2.0 * t) + 0.10 * sin(TAU * freq * 3.0 * t)
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data

	siren_audio = AudioStreamPlayer3D.new()
	siren_audio.stream = wav
	siren_audio.unit_size = 25.0
	siren_audio.max_distance = 250.0
	siren_audio.volume_db = -80.0
	add_child(siren_audio)
	siren_audio.play()

func set_waypoints(pts: Array[Vector3], start_idx: int = 0, offset: float = -2.8) -> void:
	waypoints = pts
	current_wp_idx = start_idx
	lane_offset = offset

func set_pursuit_target(player_node: Node3D) -> void:
	target_player = player_node
	current_state = PoliceState.PURSUIT
	print("[POLICE] 🚨 BẬT CHẾ ĐỘ RƯỢT ĐUỔI XE NGƯỜI CHƠI!")

func cancel_pursuit() -> void:
	current_state = PoliceState.PATROL
	target_player = null
	if siren_audio: siren_audio.volume_db = -80.0
	_set_strobes_active(false)
	print("[POLICE] 🟢 KẾT THÚC RƯỢT ĐUỔI - QUAY VỀ TUẦN TRA.")

func _process(delta: float) -> void:
	# Cập nhật Đèn Chớp Xanh / Đỏ khi đang rượt đuổi
	if current_state == PoliceState.PURSUIT:
		strobe_timer += delta
		if strobe_timer >= 0.14:
			strobe_timer = 0.0
			strobe_toggle = not strobe_toggle
			_update_strobe_flashing()
		if siren_audio:
			siren_audio.volume_db = move_toward(siren_audio.volume_db, 6.0, 30.0 * delta)
	else:
		_set_strobes_active(false)
		if siren_audio:
			siren_audio.volume_db = move_toward(siren_audio.volume_db, -80.0, 40.0 * delta)

func _update_strobe_flashing() -> void:
	if mat_strobe_red and mat_strobe_blue:
		mat_strobe_red.emission_energy_multiplier = 9.0 if strobe_toggle else 0.0
		mat_strobe_blue.emission_energy_multiplier = 9.0 if not strobe_toggle else 0.0
		strobe_light_r.light_energy = 4.5 if strobe_toggle else 0.0
		strobe_light_b.light_energy = 4.5 if not strobe_toggle else 0.0

func _set_strobes_active(active: bool) -> void:
	if mat_strobe_red and mat_strobe_blue:
		mat_strobe_red.emission_energy_multiplier = 0.0
		mat_strobe_blue.emission_energy_multiplier = 0.0
		strobe_light_r.light_energy = 0.0
		strobe_light_b.light_energy = 0.0

func _physics_process(delta: float) -> void:
	if is_wrecked:
		velocity.x = move_toward(velocity.x, 0.0, 25.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 25.0 * delta)
		velocity.y -= 9.8 * delta
		move_and_slide()
		_set_strobes_active(false)
		if siren_audio:
			siren_audio.volume_db = move_toward(siren_audio.volume_db, -80.0, 40.0 * delta)
		return

	if current_state == PoliceState.PURSUIT and target_player:
		_handle_pursuit_ai(delta)
	else:
		_handle_patrol_ai(delta)

func _handle_patrol_ai(delta: float) -> void:
	if waypoints.is_empty(): return
	var target_pt = waypoints[current_wp_idx]
	var next_idx = (current_wp_idx + 1) % waypoints.size()
	var next_pt = waypoints[next_idx]

	var seg_dir = (next_pt - target_pt).normalized()
	var right_vec = Vector3(-seg_dir.z, 0, seg_dir.x).normalized()
	var target_pos = target_pt + right_vec * lane_offset

	if global_position.distance_to(target_pos) < 6.5:
		current_wp_idx = next_idx
		target_pos = next_pt + right_vec * lane_offset

	current_speed_kmh = move_toward(current_speed_kmh, max_patrol_speed, 15.0 * delta)
	var to_target = (target_pos - global_position)
	var horiz_dir = Vector2(to_target.x, to_target.z).normalized()
	if horiz_dir.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(horiz_dir.x, horiz_dir.y), 4.0 * delta)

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
	_move_with_impact_report()

func _handle_pursuit_ai(delta: float) -> void:
	if not target_player: return
	var player_pos = target_player.global_position
	var dist_to_player = global_position.distance_to(player_pos)

	# Bám sát và tìm cách vượt lên chặn đầu
	var target_dest = player_pos - target_player.global_transform.basis.z * 4.0
	if dist_to_player < 18.0:
		# Áp sát bên hông để chặn xe
		target_dest = player_pos + target_player.global_transform.basis.x * 2.2

	var target_speed = max_pursuit_speed
	if dist_to_player < 6.0:
		var p_spd = target_player.linear_velocity.length() * 3.6 if "linear_velocity" in target_player else 0.0
		target_speed = p_spd

	current_speed_kmh = move_toward(current_speed_kmh, target_speed, 45.0 * delta)
	var to_dest = (target_dest - global_position)
	var horiz_dir = Vector2(to_dest.x, to_dest.z).normalized()
	if horiz_dir.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(horiz_dir.x, horiz_dir.y), 6.5 * delta)

	var speed_ms = (current_speed_kmh / 3.6)
	if raycast_ground and raycast_ground.is_colliding():
		var hit_y = raycast_ground.get_collision_point().y
		global_position.y = lerp(global_position.y, hit_y + 0.02, 12.0 * delta)
		velocity.y = 0.0
	else:
		global_position.y = lerp(global_position.y, target_dest.y + 0.1, 8.0 * delta)
		velocity.y = (target_dest.y - global_position.y) * 4.0

	velocity.x = global_transform.basis.z.x * speed_ms
	velocity.z = global_transform.basis.z.z * speed_ms
	_move_with_impact_report()
