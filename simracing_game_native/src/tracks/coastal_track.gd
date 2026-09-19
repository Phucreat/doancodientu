# coastal_track.gd
# Đại Lộ Ven Biển (Coastal Highway 2.8km) - Bản Đồ Đua Tốc Độ Cao phong cách Forza Horizon
class_name CoastalTrack
extends Node3D

@onready var network_manager: NetworkManager = $NetworkManager
@onready var car: CarBase = $FerrariF40
@onready var camera: CarCamera = $CarCamera
@onready var hud: MotorsportHUD = $MotorsportHUD

var ferrari_scene = preload("res://src/vehicles/ferrari_f40.tscn")
var mercedes_scene = preload("res://src/vehicles/mercedes_w210.tscn")
var bugatti_scene = preload("res://src/vehicles/bugatti_centodieci.tscn")
const TrafficManagerScript = preload("res://src/traffic/traffic_manager.gd")
var current_car_type: String = "ferrari"
var prev_f5: bool = false
var prev_f6: bool = false
var prev_f7: bool = false
var prev_esc: bool = false

# Dữ liệu hình học đường đua 2.8 km
var track_points: Array[Vector3] = []
var speed_trap_pos: Vector3 = Vector3.ZERO
var speed_trap_dir: Vector3 = Vector3.ZERO
var speed_trap_cooldown: float = 0.0
var gas_station_pos: Vector3 = Vector3.ZERO

# Hải đăng ngọn hải đăng xoay đèn
var lighthouse_light: SpotLight3D

# Race Logic
var race_finished: bool = false
var start_line_pos: Vector3 = Vector3.ZERO
var start_line_dir: Vector3 = Vector3.ZERO

# Pause Menu
var pause_menu_scene = preload("res://src/ui/pause_menu.tscn")
var pause_menu_instance: Node = null

func _ready() -> void:
	print("[Coastal Track] Khởi tạo Đại Lộ Ven Biển 2.8km & Hệ thống Giao Thông AI...")

	var gm = get_node_or_null("/root/GameManager")
	if gm:
		var car_id = gm.selected_car
		if car_id == "mercedes":
			if car:
				var old_trans = car.global_transform
				car.queue_free()
				car = mercedes_scene.instantiate()
				add_child(car)
				car.global_transform = old_trans
				current_car_type = "mercedes"
		elif car_id == "bugatti":
			if car:
				var old_trans = car.global_transform
				car.queue_free()
				car = bugatti_scene.instantiate()
				add_child(car)
				car.global_transform = old_trans
				current_car_type = "bugatti"

	build_procedural_coastal_track()

	if car and track_points.size() > 2:
		var p1 = track_points[0]
		var p2 = track_points[1]
		var spawn_pos = (p1 + p2) * 0.5 + Vector3(0, 0.45, 0)
		var spawn_dir = (p2 - p1).normalized()
		car.global_position = spawn_pos
		car.look_at(spawn_pos + spawn_dir, Vector3.UP)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		start_line_pos = (p1 + p2) * 0.5
		start_line_dir = spawn_dir

	if camera and car:
		camera.target_vehicle = car
	if hud and car:
		hud.car = car
		hud.network = network_manager
		hud.circuit = self
		hud.init_track_points(track_points)

	# Khởi tạo Hệ thống Phương tiện Giao Thông & Cảnh Sát cho Map 2
	var traffic_mgr = TrafficManagerScript.new()
	traffic_mgr.name = "TrafficManager"
	add_child(traffic_mgr)
	traffic_mgr.setup_traffic(track_points, car)

	if traffic_mgr.traffic_system and hud:
		traffic_mgr.traffic_system.violation_triggered.connect(func(v_text, _fine, _stars):
			hud.show_violation(v_text)
		)
		traffic_mgr.traffic_system.wanted_level_changed.connect(func(stars):
			hud.update_wanted_stars(stars)
		)

	_start_countdown()
	_setup_pause_menu()

func _setup_pause_menu() -> void:
	pause_menu_instance = pause_menu_scene.instantiate()
	add_child(pause_menu_instance)

func _start_countdown() -> void:
	if car:
		car.start_countdown()
	if hud:
		hud.start_countdown()

func _process(delta: float) -> void:
	# Pause Menu
	var esc_pressed = Input.is_key_pressed(KEY_ESCAPE)
	if esc_pressed and not prev_esc:
		if pause_menu_instance and pause_menu_instance.has_method("toggle_pause"):
			pause_menu_instance.toggle_pause()
	prev_esc = esc_pressed

	# Car switch
	var f5 = Input.is_key_pressed(KEY_F5)
	if f5 and not prev_f5: switch_car("ferrari")
	prev_f5 = f5

	var f6 = Input.is_key_pressed(KEY_F6)
	if f6 and not prev_f6: switch_car("mercedes")
	prev_f6 = f6

	var f7 = Input.is_key_pressed(KEY_F7)
	if f7 and not prev_f7: switch_car("bugatti")
	prev_f7 = f7

	if Input.is_key_pressed(KEY_F12):
		_take_screenshot()

	# Xoay đèn ngọn hải đăng
	if lighthouse_light:
		lighthouse_light.rotation.y += 0.8 * delta

	# Speed Trap
	if speed_trap_cooldown > 0.0:
		speed_trap_cooldown -= delta
	elif car and speed_trap_pos != Vector3.ZERO:
		var dist_to_trap = car.global_position.distance_to(speed_trap_pos)
		if dist_to_trap < 14.0:
			speed_trap_cooldown = 12.0
			if hud:
				hud.trigger_speed_trap(car.speed_kmh)

	# Kiểm tra Đổ Xăng tại Trạm Xăng Ven Biển 24/7
	if is_instance_valid(car) and gas_station_pos != Vector3.ZERO:
		var dist_to_gas = car.global_position.distance_to(gas_station_pos)
		if dist_to_gas < 25.0:
			if car.speed_kmh < 30.0:
				car.refuel(22.0 * delta)
				if hud and hud.has_method("show_refueling"):
					hud.show_refueling(car.current_fuel, car.fuel_capacity)
			else:
				car.is_refueling = false
		else:
			car.is_refueling = false

	# Lap Detection
	if car and car.race_active and not race_finished and start_line_pos != Vector3.ZERO:
		var finished = car.check_start_line_crossing(start_line_pos, start_line_dir)
		if finished:
			_on_race_finished()

func _on_race_finished() -> void:
	race_finished = true
	print("[Coastal Track] 🏁 HOÀN THÀNH CUỘC ĐUA VEN BIỂN!")
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.store_race_results(car.race_total_time, car.best_lap_time, car.top_speed_reached, car.lap_count - 1)
		await get_tree().create_timer(3.5).timeout
		gm.go_to_results(gm.last_race_results)

func _take_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	if img:
		var time_str = Time.get_datetime_string_from_system().replace(":", "-")
		img.save_png("res://screenshot_" + time_str + ".png")

func switch_car(type: String) -> void:
	if type == current_car_type or not car: return
	var old_trans = car.global_transform
	var old_vel = car.linear_velocity
	car.queue_free()

	var new_car: CarBase
	if type == "mercedes":
		new_car = mercedes_scene.instantiate()
		current_car_type = "mercedes"
	elif type == "bugatti":
		new_car = bugatti_scene.instantiate()
		current_car_type = "bugatti"
	else:
		new_car = ferrari_scene.instantiate()
		current_car_type = "ferrari"

	add_child(new_car)
	new_car.global_transform = old_trans
	new_car.linear_velocity = old_vel
	car = new_car

	if camera: camera.target_vehicle = new_car
	if hud: hud.car = new_car

func build_procedural_coastal_track() -> void:
	var track_body = StaticBody3D.new()
	add_child(track_body)

	# 1. Mặt cát ven biển (Sand Terrain 4000x4000)
	var sand_mesh = PlaneMesh.new()
	sand_mesh.size = Vector2(4000, 4000)
	var sand_mat = StandardMaterial3D.new()
	sand_mat.albedo_color = Color(0.76, 0.70, 0.52) # Cát vàng biển
	sand_mat.roughness = 0.95
	var sand_inst = MeshInstance3D.new()
	sand_inst.mesh = sand_mesh
	sand_inst.material_override = sand_mat
	track_body.add_child(sand_inst)

	var ground_col = CollisionShape3D.new()
	ground_col.shape = WorldBoundaryShape3D.new()
	track_body.add_child(ground_col)

	# 2. Biển Xanh Đại Dương (Ocean Plane)
	var ocean_mesh = PlaneMesh.new()
	ocean_mesh.size = Vector2(4000, 2500)
	var ocean_mat = StandardMaterial3D.new()
	ocean_mat.albedo_color = Color(0.08, 0.35, 0.65, 0.9)
	ocean_mat.roughness = 0.15
	ocean_mat.metallic = 0.6
	var ocean_inst = MeshInstance3D.new()
	ocean_inst.mesh = ocean_mesh
	ocean_inst.material_override = ocean_mat
	add_child(ocean_inst)
	ocean_inst.position = Vector3(0, -0.6, -1400)

	# 3. Đường đua 2.8 km (240 segments)
	track_points.clear()
	var count = 240
	for i in range(count):
		var t = (float(i) / float(count)) * TAU
		var x = sin(t) * 440.0 + sin(t * 2.0) * 110.0
		var z = cos(t) * 400.0 + cos(t * 2.0) * 90.0
		var y = 0.25
		# Cầu vượt biển (Elevated Bridge section từ t=2.0 đến 3.6)
		if t >= 2.0 and t < 3.6:
			var progress = (t - 2.0) / 1.6
			y += sin(progress * PI) * 12.0
		track_points.append(Vector3(x, y, z))

	# Vật liệu
	var road_mat = StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.12, 0.13, 0.15)
	road_mat.roughness = 0.85
	var asphalt_tex = UIHelpers.generate_noise_texture(64, 64, Color(0.12, 0.13, 0.15), 0.04)
	road_mat.albedo_texture = asphalt_tex
	road_mat.uv1_scale = Vector3(8, 8, 1)

	var curb_mat_red = StandardMaterial3D.new()
	curb_mat_red.albedo_color = Color(0.92, 0.08, 0.08)

	var curb_mat_white = StandardMaterial3D.new()
	curb_mat_white.albedo_color = Color(0.96, 0.96, 0.96)

	var line_mat = StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.98, 0.98, 0.98)

	var bridge_mat = StandardMaterial3D.new()
	bridge_mat.albedo_color = Color(0.85, 0.88, 0.92)
	bridge_mat.metallic = 0.8
	bridge_mat.roughness = 0.3

	var track_width = 16.0

	for i in range(count):
		var p1 = track_points[i]
		var p2 = track_points[(i + 1) % count]
		var seg_len = p1.distance_to(p2) + 0.4
		var mid_pos = (p1 + p2) * 0.5
		var dir = (p2 - p1).normalized()
		var norm = Vector3(-dir.z, 0, dir.x).normalized()

		# Mặt đường & Va chạm
		var seg_mesh = BoxMesh.new()
		seg_mesh.size = Vector3(track_width, 0.12, seg_len)
		var seg_inst = MeshInstance3D.new()
		seg_inst.mesh = seg_mesh
		seg_inst.material_override = road_mat
		track_body.add_child(seg_inst)
		seg_inst.global_position = mid_pos
		seg_inst.look_at(p2, Vector3.UP)

		var seg_col = CollisionShape3D.new()
		var col_shape = BoxShape3D.new()
		col_shape.size = Vector3(track_width, 0.12, seg_len)
		seg_col.shape = col_shape
		track_body.add_child(seg_col)
		seg_col.global_position = mid_pos
		seg_col.look_at(p2, Vector3.UP)

		# Vạch viền
		var border_mesh = BoxMesh.new()
		border_mesh.size = Vector3(0.32, 0.124, seg_len)
		for side in [-1, 1]:
			var border = MeshInstance3D.new()
			border.mesh = border_mesh
			border.material_override = line_mat
			track_body.add_child(border)
			border.global_position = mid_pos + norm * (side * (track_width * 0.5 - 0.25))
			border.look_at(p2 + norm * (side * (track_width * 0.5 - 0.25)), Vector3.UP)

		# Tim đường đứt đoạn
		if i % 2 == 0:
			var dash_mesh = BoxMesh.new()
			dash_mesh.size = Vector3(0.28, 0.125, seg_len * 0.65)
			var dash_inst = MeshInstance3D.new()
			dash_inst.mesh = dash_mesh
			dash_inst.material_override = line_mat
			track_body.add_child(dash_inst)
			dash_inst.global_position = mid_pos
			dash_inst.look_at(p2, Vector3.UP)

		# Curbs
		var curb_mesh = BoxMesh.new()
		curb_mesh.size = Vector3(1.4, 0.16, seg_len)
		for side in [-1, 1]:
			var curb = MeshInstance3D.new()
			curb.mesh = curb_mesh
			curb.material_override = curb_mat_red if (i % 2 == 0) else curb_mat_white
			track_body.add_child(curb)
			curb.global_position = mid_pos + norm * (side * (track_width * 0.5 + 0.7))
			curb.look_at(p2 + norm * (side * (track_width * 0.5 + 0.7)), Vector3.UP)

		# Trụ cầu vượt biển khi cao độ > 3m
		if mid_pos.y > 3.0 and i % 4 == 0:
			var pillar = MeshInstance3D.new()
			var pil_mesh = CylinderMesh.new()
			pil_mesh.top_radius = 0.9
			pil_mesh.bottom_radius = 1.1
			pil_mesh.height = mid_pos.y
			pillar.mesh = pil_mesh
			pillar.material_override = bridge_mat
			track_body.add_child(pillar)
			pillar.global_position = Vector3(mid_pos.x, mid_pos.y * 0.5, mid_pos.z)

		# Lề đường cát biển đắp thoải hai bên (Smooth Sandy Shoulders) rộng 8m
		var shoulder_w = 8.0
		var shoulder_mesh = BoxMesh.new()
		shoulder_mesh.size = Vector3(shoulder_w, 0.10, seg_len)
		var shoulder_mat = StandardMaterial3D.new()
		shoulder_mat.albedo_color = Color(0.72, 0.66, 0.48)
		shoulder_mat.roughness = 0.95

		for side in [-1, 1]:
			var shoulder = MeshInstance3D.new()
			shoulder.mesh = shoulder_mesh
			shoulder.material_override = shoulder_mat
			track_body.add_child(shoulder)
			shoulder.global_position = mid_pos + norm * (side * (track_width * 0.5 + shoulder_w * 0.5)) - Vector3(0, 0.01, 0)
			shoulder.look_at(p2 + norm * (side * (track_width * 0.5 + shoulder_w * 0.5)), Vector3.UP)

			var sh_col = CollisionShape3D.new()
			var sh_shape = BoxShape3D.new()
			sh_shape.size = Vector3(shoulder_w, 0.10, seg_len)
			sh_col.shape = sh_shape
			track_body.add_child(sh_col)
			sh_col.global_position = shoulder.global_position
			sh_col.look_at(p2 + norm * (side * (track_width * 0.5 + shoulder_w * 0.5)), Vector3.UP)

		# Rặng cây Cọ Dừa Nhiệt Đới (Palm Trees)
		if i % 5 == 0 and mid_pos.y < 2.0:
			_spawn_palm_tree(mid_pos + norm * (track_width * 0.5 + randf_range(10.0, 26.0)), track_body)
			_spawn_palm_tree(mid_pos - norm * (track_width * 0.5 + randf_range(10.0, 26.0)), track_body)

		# Cổng xuất phát & Vạch đích tại i=0
		if i == 0:
			_build_coastal_start_gantry(mid_pos, p2, norm, track_width, track_body)

		# Speed trap radar tại i=120
		if i == 120:
			speed_trap_pos = mid_pos
			speed_trap_dir = dir
			_build_coastal_speed_trap(mid_pos, p2, norm, track_width, track_body)

		# Trạm Xăng Festival Ven Biển 24/7 (i=180)
		if i == 180:
			gas_station_pos = mid_pos + norm * (track_width * 0.5 + 16.0)
			_spawn_coastal_gas_station(gas_station_pos, -norm, track_body)

		# Đèn đường cao tốc ven biển (Mỗi 8 đốt)
		if i % 8 == 0 and i > 2 and i < count - 3:
			_spawn_coastal_street_light(mid_pos + norm * (track_width * 0.5 + 2.5), -norm, track_body)

		# Biển báo giao thông ven biển
		if i == 10: _spawn_coastal_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_120", track_body)
		elif i == 45: _spawn_coastal_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "curve_right", track_body)
		elif i == 80: _spawn_coastal_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_80", track_body)
		elif i == 140: _spawn_coastal_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_100", track_body)
		elif i == 190: _spawn_coastal_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "curve_left", track_body)

		# Xe ô tô du khách đỗ ven bờ biển ngắm cảnh
		if i in [18, 32, 75, 150, 215]:
			_spawn_beach_car(mid_pos + norm * (track_width * 0.5 + randf_range(6.0, 9.5)), dir, track_body)

	# 4. Ngọn Hải Đăng Lớn (Lighthouse Landmark)
	_build_lighthouse(Vector3(-180, 0, -320))

func _build_coastal_start_gantry(mid_pos: Vector3, p2: Vector3, norm: Vector3, track_width: float, parent: Node) -> void:
	# Vạch sơn ca-rô xuất phát / đích trên mặt đường
	var cell_count = 16
	var cell_w = track_width / float(cell_count)
	var cell_l = 0.9
	var white_mat = StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.95, 0.95, 0.95)
	var black_mat = StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.08, 0.08, 0.08)

	var dir_vec = (p2 - mid_pos).normalized()
	var cell_mesh = BoxMesh.new()
	cell_mesh.size = Vector3(cell_w * 0.95, 0.13, cell_l * 0.95)

	for cx in range(cell_count):
		for cz in range(4):
			var is_white = (cx + cz) % 2 == 0
			var cell_inst = MeshInstance3D.new()
			cell_inst.mesh = cell_mesh
			cell_inst.material_override = white_mat if is_white else black_mat
			parent.add_child(cell_inst)
			var offset_x = (cx - cell_count * 0.5 + 0.5) * cell_w
			var offset_z = (cz - 2.0 + 0.5) * cell_l
			cell_inst.global_position = mid_pos + norm * offset_x + dir_vec * offset_z
			cell_inst.look_at(p2 + norm * offset_x, Vector3.UP)

	# Cột đỡ vòm thép
	var gantry_mat = StandardMaterial3D.new()
	gantry_mat.albedo_color = Color(0.12, 0.14, 0.18)
	gantry_mat.metallic = 0.9
	gantry_mat.roughness = 0.2

	for side in [-1, 1]:
		var col = MeshInstance3D.new()
		var col_m = BoxMesh.new()
		col_m.size = Vector3(0.9, 8.5, 0.9)
		col.mesh = col_m
		col.material_override = gantry_mat
		parent.add_child(col)
		col.global_position = mid_pos + norm * (side * (track_width * 0.5 + 2.5)) + Vector3(0, 4.25, 0)

	var gantry = MeshInstance3D.new()
	var beam_mesh = BoxMesh.new()
	beam_mesh.size = Vector3(track_width + 6.0, 1.6, 1.2)
	gantry.mesh = beam_mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.45, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.08, 0.45, 0.95)
	mat.emission_energy_multiplier = 0.5
	gantry.material_override = mat
	parent.add_child(gantry)
	gantry.global_position = mid_pos + Vector3(0, 7.8, 0)
	gantry.look_at(p2 + Vector3(0, 7.8, 0), Vector3.UP)

	var label = Label3D.new()
	label.text = "🏁 VẠCH XUẤT PHÁT & ĐÍCH - COASTAL SPEEDWAY 🏁"
	label.font_size = 64
	label.modulate = Color(1.0, 0.95, 0.2)
	parent.add_child(label)
	label.global_position = mid_pos + Vector3(0, 7.8, 0) - (p2 - mid_pos).normalized() * 0.7
	label.look_at(mid_pos + Vector3(0, 7.8, 0) - (p2 - mid_pos).normalized() * 20.0, Vector3.UP)

	var label_back = Label3D.new()
	label_back.text = "🏁 VÒNG ĐUA TIẾP THEO / NEXT LAP 🏁"
	label_back.font_size = 56
	label_back.modulate = Color(0.2, 0.95, 1.0)
	parent.add_child(label_back)
	label_back.global_position = mid_pos + Vector3(0, 7.8, 0) + (p2 - mid_pos).normalized() * 0.7
	label_back.look_at(mid_pos + Vector3(0, 7.8, 0) + (p2 - mid_pos).normalized() * 20.0, Vector3.UP)

func _build_coastal_speed_trap(mid_pos: Vector3, p2: Vector3, _norm: Vector3, track_width: float, parent: Node) -> void:
	var trap = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = Vector3(track_width + 4.0, 1.4, 0.8)
	trap.mesh = mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.83, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.83, 1.0)
	mat.emission_energy_multiplier = 0.7
	trap.material_override = mat
	parent.add_child(trap)
	trap.global_position = mid_pos + Vector3(0, 7.2, 0)
	trap.look_at(p2 + Vector3(0, 7.2, 0), Vector3.UP)

	var label = Label3D.new()
	label.text = "⚡ SPEED TRAP RADAR ⚡"
	label.font_size = 54
	label.modulate = Color(1.0, 0.95, 0.2)
	parent.add_child(label)
	label.global_position = mid_pos + Vector3(0, 7.2, 0) - (p2 - mid_pos).normalized() * 0.5
	label.look_at(mid_pos + Vector3(0, 7.2, 0) - (p2 - mid_pos).normalized() * 20.0, Vector3.UP)

func _spawn_palm_tree(pos: Vector3, parent: Node) -> void:
	var tree = Node3D.new()
	parent.add_child(tree)
	tree.global_position = pos

	# Thân cây dừa cong thanh mảnh
	var trunk = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.32
	cyl.height = 6.5
	trunk.mesh = cyl
	var t_mat = StandardMaterial3D.new()
	t_mat.albedo_color = Color(0.42, 0.32, 0.22)
	trunk.material_override = t_mat
	tree.add_child(trunk)
	trunk.position = Vector3(0, 3.25, 0)
	trunk.rotation = Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1))

	# Tán lá dừa tỏa rộng
	var frond_mat = StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.12, 0.45, 0.15)
	frond_mat.roughness = 0.7
	for a in range(6):
		var leaf = MeshInstance3D.new()
		var leaf_mesh = CylinderMesh.new()
		leaf_mesh.top_radius = 0.05
		leaf_mesh.bottom_radius = 0.6
		leaf_mesh.height = 3.8
		leaf.mesh = leaf_mesh
		leaf.material_override = frond_mat
		tree.add_child(leaf)
		leaf.position = Vector3(0, 6.2, 0)
		var angle = (float(a) / 6.0) * TAU
		leaf.rotation = Vector3(0.5 * sin(angle), angle, 0.5 * cos(angle))

func _build_lighthouse(pos: Vector3) -> void:
	var lh = Node3D.new()
	add_child(lh)
	lh.global_position = pos

	# Thân tháp hải đăng
	var tower = MeshInstance3D.new()
	var t_mesh = CylinderMesh.new()
	t_mesh.top_radius = 2.0
	t_mesh.bottom_radius = 4.0
	t_mesh.height = 24.0
	tower.mesh = t_mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.92, 0.95)
	tower.material_override = mat
	lh.add_child(tower)
	tower.position = Vector3(0, 12.0, 0)

	# Vòng sọc đỏ
	var stripe = MeshInstance3D.new()
	var s_mesh = CylinderMesh.new()
	s_mesh.top_radius = 2.4
	s_mesh.bottom_radius = 2.8
	s_mesh.height = 4.5
	stripe.mesh = s_mesh
	var red_mat = StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.92, 0.12, 0.12)
	stripe.material_override = red_mat
	lh.add_child(stripe)
	stripe.position = Vector3(0, 14.0, 0)

	# Đèn hải đăng quay
	lighthouse_light = SpotLight3D.new()
	lighthouse_light.light_energy = 8.0
	lighthouse_light.spot_range = 350.0
	lighthouse_light.spot_angle = 25.0
	lighthouse_light.light_color = Color(1.0, 0.95, 0.7)
	lh.add_child(lighthouse_light)
	lighthouse_light.position = Vector3(0, 24.5, 0)

# --- ĐÈN ĐƯỜNG VEN BIỂN (COASTAL STREET LIGHTS) ---
func _spawn_coastal_street_light(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	var l_root = Node3D.new()
	parent.add_child(l_root)
	l_root.global_position = pos
	l_root.look_at(pos + face_dir, Vector3.UP)

	var pole = MeshInstance3D.new()
	var p_mesh = CylinderMesh.new()
	p_mesh.top_radius = 0.09
	p_mesh.bottom_radius = 0.15
	p_mesh.height = 7.0
	p_mesh.radial_segments = 8
	var p_mat = StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.85, 0.88, 0.92)
	p_mat.metallic = 0.9
	pole.mesh = p_mesh
	pole.material_override = p_mat
	l_root.add_child(pole)
	pole.position = Vector3(0, 3.5, 0)

	var lamp = MeshInstance3D.new()
	var l_mesh = BoxMesh.new()
	l_mesh.size = Vector3(0.35, 0.15, 0.7)
	var l_mat = StandardMaterial3D.new()
	l_mat.albedo_color = Color(0.95, 0.95, 0.9)
	l_mat.emission_enabled = true
	l_mat.emission = Color(1.0, 0.95, 0.85)
	l_mat.emission_energy_multiplier = 3.5
	lamp.mesh = l_mesh
	lamp.material_override = l_mat
	l_root.add_child(lamp)
	lamp.position = Vector3(0, 6.8, 1.6)

	var spot = SpotLight3D.new()
	spot.spot_range = 28.0
	spot.spot_angle = 55.0
	spot.light_energy = 2.2
	spot.light_color = Color(1.0, 0.96, 0.88)
	l_root.add_child(spot)
	spot.position = Vector3(0, 6.7, 1.6)
	spot.rotation = Vector3(-PI * 0.48, 0, 0)

# --- BIỂN BÁO GIAO THÔNG VEN BIỂN ---
func _spawn_coastal_sign(pos: Vector3, face_dir: Vector3, sign_type: String, parent: Node) -> void:
	var s_root = Node3D.new()
	parent.add_child(s_root)
	s_root.global_position = pos
	s_root.look_at(pos + face_dir, Vector3.UP)

	var pole = MeshInstance3D.new()
	var p_mesh = CylinderMesh.new()
	p_mesh.top_radius = 0.05
	p_mesh.bottom_radius = 0.06
	p_mesh.height = 2.6
	p_mesh.radial_segments = 8
	var p_mat = StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.65, 0.68, 0.72)
	p_mat.metallic = 0.8
	pole.mesh = p_mesh
	pole.material_override = p_mat
	s_root.add_child(pole)
	pole.position = Vector3(0, 1.3, 0)

	var plate = MeshInstance3D.new()
	var plate_mat = StandardMaterial3D.new()
	plate_mat.roughness = 0.3

	if "speed" in sign_type:
		var cyl = CylinderMesh.new()
		cyl.top_radius = 0.48
		cyl.bottom_radius = 0.48
		cyl.height = 0.04
		cyl.radial_segments = 24
		plate.mesh = cyl
		plate_mat.albedo_color = Color(0.95, 0.95, 0.95)
		plate.material_override = plate_mat
		plate.position = Vector3(0, 2.3, 0.04)
		plate.rotation = Vector3(PI * 0.5, 0, 0)
		s_root.add_child(plate)

		var ring = MeshInstance3D.new()
		var t_mesh = TorusMesh.new()
		t_mesh.inner_radius = 0.40
		t_mesh.outer_radius = 0.48
		var r_mat = StandardMaterial3D.new()
		r_mat.albedo_color = Color(0.88, 0.1, 0.1)
		ring.mesh = t_mesh
		ring.material_override = r_mat
		ring.position = Vector3(0, 2.3, 0.06)
		ring.rotation = Vector3(PI * 0.5, 0, 0)
		s_root.add_child(ring)

		var parts = sign_type.split("_")
		var num_text = parts[1] if parts.size() > 1 else "80"
		var num_lbl = Label3D.new()
		num_lbl.text = num_text
		num_lbl.font_size = 48
		num_lbl.modulate = Color(0.08, 0.08, 0.08)
		s_root.add_child(num_lbl)
		num_lbl.position = Vector3(0, 2.3, 0.08)
		num_lbl.rotation = Vector3(0, PI, 0)

	elif "curve" in sign_type:
		var box = BoxMesh.new()
		box.size = Vector3(0.85, 0.85, 0.04)
		plate.mesh = box
		plate_mat.albedo_color = Color(0.95, 0.82, 0.08)
		plate.material_override = plate_mat
		s_root.add_child(plate)
		plate.position = Vector3(0, 2.3, 0.04)
		plate.rotation = Vector3(0, 0, PI * 0.25)

		var curve_lbl = Label3D.new()
		curve_lbl.text = "⚡ CUA GẮT" if "left" in sign_type else "CUA GẮT ⚡"
		curve_lbl.font_size = 28
		curve_lbl.modulate = Color(0.08, 0.08, 0.08)
		s_root.add_child(curve_lbl)
		curve_lbl.position = Vector3(0, 2.3, 0.08)
		curve_lbl.rotation = Vector3(0, PI, 0)

# --- XE Ô TÔ ĐỖ VEN BIỂN ---
func _spawn_beach_car(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	var car_root = Node3D.new()
	parent.add_child(car_root)
	car_root.global_position = pos
	car_root.look_at(pos + face_dir, Vector3.UP)

	# Thử nạp model xe CAD 3D thật
	var glb_path = "res://assets/models/mercedes_w210.glb"
	if randf() > 0.5:
		glb_path = "res://assets/models/ferrari_f40.glb"
	
	if ResourceLoader.exists(glb_path):
		var glb_scene = load(glb_path)
		if glb_scene:
			var car_inst = glb_scene.instantiate()
			car_root.add_child(car_inst)
			car_inst.position = Vector3(0, 0.05, 0)
			return

	var car_colors = [Color(0.92, 0.85, 0.1), Color(0.05, 0.65, 0.95), Color(0.95, 0.95, 0.98), Color(0.85, 0.1, 0.15)]
	var body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = car_colors[randi() % car_colors.size()]
	body_mat.metallic = 0.8
	body_mat.roughness = 0.2

	var body = MeshInstance3D.new()
	var b_box = BoxMesh.new()
	b_box.size = Vector3(1.85, 0.75, 4.3)
	body.mesh = b_box
	body.material_override = body_mat
	car_root.add_child(body)
	body.position = Vector3(0, 0.55, 0)

	var cabin = MeshInstance3D.new()
	var c_box = BoxMesh.new()
	c_box.size = Vector3(1.5, 0.6, 2.2)
	var g_mat = StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.1, 0.12, 0.15)
	g_mat.metallic = 0.95
	g_mat.roughness = 0.1
	cabin.mesh = c_box
	cabin.material_override = g_mat
	car_root.add_child(cabin)
	cabin.position = Vector3(0, 1.15, -0.2)

	var w_mat = StandardMaterial3D.new()
	w_mat.albedo_color = Color(0.15, 0.15, 0.15)
	var w_cyl = CylinderMesh.new()
	w_cyl.top_radius = 0.35
	w_cyl.bottom_radius = 0.35
	w_cyl.height = 0.25
	w_cyl.radial_segments = 12
	for wx in [-0.95, 0.95]:
		for wz in [-1.3, 1.3]:
			var wh = MeshInstance3D.new()
			wh.mesh = w_cyl
			wh.material_override = w_mat
			car_root.add_child(wh)
			wh.position = Vector3(wx, 0.35, wz)
			wh.rotation = Vector3(0, 0, PI * 0.5)

# --- TRẠM XĂNG VEN BIỂN (_spawn_coastal_gas_station) ---
func _spawn_coastal_gas_station(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	var station = StaticBody3D.new()
	parent.add_child(station)
	station.global_position = pos
	station.look_at(pos + face_dir, Vector3.UP)

	# 1. Mặt bằng Bê tông Lối vào & Bãi Đỗ Trạm Xăng (Seamless Concrete Apron Platform)
	var apron_mesh = BoxMesh.new()
	apron_mesh.size = Vector3(40.0, 0.6, 32.0)
	var apron_mat = StandardMaterial3D.new()
	apron_mat.albedo_color = Color(0.25, 0.27, 0.31)
	apron_mat.roughness = 0.85
	var apron_inst = MeshInstance3D.new()
	apron_inst.mesh = apron_mesh
	apron_inst.material_override = apron_mat
	station.add_child(apron_inst)
	apron_inst.position = Vector3(0, -0.25, 3.0)

	var apron_col = CollisionShape3D.new()
	var apron_shape = BoxShape3D.new()
	apron_shape.size = Vector3(40.0, 0.6, 32.0)
	apron_col.shape = apron_shape
	station.add_child(apron_col)
	apron_col.position = Vector3(0, -0.25, 3.0)

	# Đảo nâng đặt bốt bơm xăng
	var island = MeshInstance3D.new()
	var isl_mesh = BoxMesh.new()
	isl_mesh.size = Vector3(26.0, 0.20, 14.0)
	var isl_mat = StandardMaterial3D.new()
	isl_mat.albedo_color = Color(0.38, 0.40, 0.45)
	isl_mat.roughness = 0.8
	island.mesh = isl_mesh
	island.material_override = isl_mat
	station.add_child(island)
	island.position = Vector3(0, 0.10, 0)

	# Mái che trạm xăng lớn phong cách Shell / Ferrari Racing
	var canopy = MeshInstance3D.new()
	var can_mesh = BoxMesh.new()
	can_mesh.size = Vector3(24.0, 0.9, 14.0)
	var can_mat = StandardMaterial3D.new()
	can_mat.albedo_color = Color(0.92, 0.15, 0.15)
	can_mat.metallic = 0.6
	can_mat.roughness = 0.3
	canopy.mesh = can_mesh
	canopy.material_override = can_mat
	station.add_child(canopy)
	canopy.position = Vector3(0, 6.2, 0)

	# Viền mái che phát sáng vàng
	var trim_mesh = BoxMesh.new()
	trim_mesh.size = Vector3(24.4, 0.3, 14.4)
	var trim_mat = StandardMaterial3D.new()
	trim_mat.albedo_color = Color(1.0, 0.85, 0.1)
	trim_mat.emission_enabled = true
	trim_mat.emission = Color(1.0, 0.85, 0.1)
	trim_mat.emission_energy_multiplier = 2.0
	var trim_inst = MeshInstance3D.new()
	trim_inst.mesh = trim_mesh
	trim_inst.material_override = trim_mat
	station.add_child(trim_inst)
	trim_inst.position = Vector3(0, 6.2, 0)

	# 4 Trụ đỡ mái thép cao
	var p_mat = StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.85, 0.88, 0.92)
	p_mat.metallic = 0.85
	for px in [-9.0, 9.0]:
		for pz in [-5.0, 5.0]:
			var col = MeshInstance3D.new()
			var c_mesh = CylinderMesh.new()
			c_mesh.top_radius = 0.4
			c_mesh.bottom_radius = 0.45
			c_mesh.height = 6.0
			col.mesh = c_mesh
			col.material_override = p_mat
			station.add_child(col)
			col.position = Vector3(px, 3.0, pz)

			var col_shape = CollisionShape3D.new()
			var cyl_s = CylinderShape3D.new()
			cyl_s.radius = 0.45
			cyl_s.height = 6.0
			col_shape.shape = cyl_s
			station.add_child(col_shape)
			col_shape.position = Vector3(px, 3.0, pz)

	# 4 Cây Bơm Xăng Điện Tử Hiện Đại
	var pump_mat = StandardMaterial3D.new()
	pump_mat.albedo_color = Color(0.12, 0.14, 0.18)
	pump_mat.metallic = 0.7
	var meter_mat = StandardMaterial3D.new()
	meter_mat.albedo_color = Color(0.1, 0.9, 0.3)
	meter_mat.emission_enabled = true
	meter_mat.emission = Color(0.1, 0.9, 0.3)
	meter_mat.emission_energy_multiplier = 2.5

	for px in [-6.0, 6.0]:
		for pz in [-2.5, 2.5]:
			var pump_stand = MeshInstance3D.new()
			var p_box = BoxMesh.new()
			p_box.size = Vector3(1.4, 2.4, 0.9)
			pump_stand.mesh = p_box
			pump_stand.material_override = pump_mat
			station.add_child(pump_stand)
			pump_stand.position = Vector3(px, 1.2, pz)

			var meter_screen = MeshInstance3D.new()
			var m_box = BoxMesh.new()
			m_box.size = Vector3(0.9, 0.45, 0.92)
			meter_screen.mesh = m_box
			meter_screen.material_override = meter_mat
			station.add_child(meter_screen)
			meter_screen.position = Vector3(px, 1.75, pz)

			var p_lbl = Label3D.new()
			p_lbl.text = "RON 95\n24.500đ"
			p_lbl.font_size = 28
			p_lbl.modulate = Color(1.0, 1.0, 1.0)
			station.add_child(p_lbl)
			p_lbl.position = Vector3(px, 1.75, pz + 0.48)

			var p_col = CollisionShape3D.new()
			var p_shape = BoxShape3D.new()
			p_shape.size = Vector3(1.4, 2.4, 0.9)
			p_col.shape = p_shape
			station.add_child(p_col)
			p_col.position = Vector3(px, 1.2, pz)

	# Cửa Hàng Tiện Lợi 24/7
	var mart = MeshInstance3D.new()
	var m_box = BoxMesh.new()
	m_box.size = Vector3(18.0, 4.8, 8.0)
	var mart_mat = StandardMaterial3D.new()
	mart_mat.albedo_color = Color(0.95, 0.95, 0.98)
	mart.mesh = m_box
	mart.material_override = mart_mat
	station.add_child(mart)
	mart.position = Vector3(0, 2.4, -11.0)

	var mart_col = CollisionShape3D.new()
	var m_col_shape = BoxShape3D.new()
	m_col_shape.size = Vector3(18.0, 4.8, 8.0)
	mart_col.shape = m_col_shape
	station.add_child(mart_col)
	mart_col.position = Vector3(0, 2.4, -11.0)

	var glass = MeshInstance3D.new()
	var g_box = BoxMesh.new()
	g_box.size = Vector3(15.0, 3.2, 0.15)
	var g_mat = StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.2, 0.5, 0.8, 0.5)
	g_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g_mat.metallic = 0.8
	glass.mesh = g_box
	glass.material_override = g_mat
	station.add_child(glass)
	glass.position = Vector3(0, 2.0, -6.9)

	var sign_lbl = Label3D.new()
	sign_lbl.text = "⛽ TRẠM XĂNG FESTIVAL 24/7 - SHELL V-POWER ⛽"
	sign_lbl.font_size = 54
	sign_lbl.modulate = Color(1.0, 0.92, 0.1)
	station.add_child(sign_lbl)
	sign_lbl.position = Vector3(0, 6.2, 7.1)
	sign_lbl.rotation = Vector3(0, PI, 0)

	var ceiling_light = OmniLight3D.new()
	ceiling_light.light_color = Color(1.0, 0.98, 0.92)
	ceiling_light.light_energy = 4.5
	ceiling_light.omni_range = 28.0
	station.add_child(ceiling_light)
	ceiling_light.position = Vector3(0, 5.5, 0)

	var mart_light = OmniLight3D.new()
	mart_light.light_color = Color(1.0, 0.85, 0.6)
	mart_light.light_energy = 2.5
	mart_light.omni_range = 18.0
	station.add_child(mart_light)
	mart_light.position = Vector3(0, 3.0, -9.0)
