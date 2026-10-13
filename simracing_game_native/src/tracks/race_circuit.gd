# race_circuit.gd
# Quản lý Đồ họa Môi trường Đua xe 3D, Sinh đại lộ & đèo dốc Horizon 3.5km & Race Logic
class_name RaceCircuit
extends Node3D

@onready var network_manager: NetworkManager = $NetworkManager
@onready var car: CarBase = $FerrariF40
@onready var camera: CarCamera = $CarCamera
@onready var hud: MotorsportHUD = $MotorsportHUD

var ferrari_scene = preload("res://src/vehicles/ferrari_f40.tscn")
var mercedes_scene = preload("res://src/vehicles/mercedes_w210.tscn")
var bugatti_scene = preload("res://src/vehicles/bugatti_centodieci.tscn")
const TrafficManagerScript = preload("res://src/traffic/traffic_manager.gd")
const WeatherSystemScript = preload("res://src/core/weather_system.gd")
var weather_system: WeatherSystem
var drive_session: DriveSession
var current_car_type: String = "ferrari"
var prev_f5: bool = false
var prev_f6: bool = false
var prev_f7: bool = false
var prev_esc: bool = false

# Dữ liệu hình học đường đua 3.5 km cho Mini-map và định vị
var track_points: Array[Vector3] = []
var speed_trap_pos: Vector3 = Vector3.ZERO
var speed_trap_dir: Vector3 = Vector3.ZERO
var speed_trap_cooldown: float = 0.0
var gas_station_pos: Vector3 = Vector3.ZERO

# Các khinh khí cầu trang trí bầu trời
var balloons: Array[Node3D] = []

# Race Logic
var race_started: bool = false
var countdown_finished: bool = false
var race_finished: bool = false
var start_line_pos: Vector3 = Vector3.ZERO
var start_line_dir: Vector3 = Vector3.ZERO
var ghost_key: String = ""

# Pause Menu
var pause_menu_scene = preload("res://src/ui/pause_menu.tscn")
var pause_menu_instance: Node = null

func _ready() -> void:
	print("[Race Circuit] Khởi tạo Đại lộ & Cung đèo Horizon 3.5km...")

	# Load xe theo GameManager selection
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		var car_id = gm.selected_car
		if car_id == "mercedes":
			# Remove default Ferrari, add Mercedes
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

	build_procedural_track()
	var scenery := RoadsideScenery.new()
	scenery.name = "RoadsideScenery"
	add_child(scenery)
	scenery.build(track_points, false)
	var gm_mode = get_node_or_null("/root/GameManager")
	if gm_mode and car:
		car.total_laps = gm_mode.get_active_laps()

	# Đặt xe vào vạch xuất phát hướng thẳng theo đường đua
	if car and track_points.size() > 2:
		var p1 = track_points[0]
		var p2 = track_points[1]
		var spawn_pos = (p1 + p2) * 0.5 + Vector3(0, 0.45, 0)
		var spawn_dir = (p2 - p1).normalized()
		car.global_position = spawn_pos + spawn_dir.cross(Vector3.UP).normalized() * 2.8
		car.look_at(car.global_position + spawn_dir, Vector3.UP, true)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		start_line_pos = (p1 + p2) * 0.5
		start_line_dir = spawn_dir
		car.lap_route.configure(track_points)

	# Gắn kết Camera và HUD
	if camera and car:
		camera.target_vehicle = car
	if hud and car:
		hud.car = car
		hud.network = network_manager
		hud.circuit = self
		hud.init_track_points(track_points)
	var ghost = get_node_or_null("/root/GhostManager")
	if ghost:
		ghost_key = "mountain_%s_laps%d" % [(gm_mode.selected_car if gm_mode else "ferrari"), car.total_laps]
		ghost.begin_recording()
		ghost.attach_visual(self, ghost_key)
	weather_system = WeatherSystemScript.new()
	add_child(weather_system)
	weather_system.setup($WorldEnvironment, $SunLight, car, gm_mode.selected_weather if gm_mode else "clear")

	# Khởi tạo Hệ thống Phương tiện Giao Thông & Cảnh Sát
	var traffic_mgr = TrafficManagerScript.new()
	traffic_mgr.name = "TrafficManager"
	add_child(traffic_mgr)
	traffic_mgr.setup_traffic(track_points, car)
	drive_session = DriveSession.new()
	drive_session.name = "DriveSession"
	add_child(drive_session)
	drive_session.setup(car, track_points, gm_mode.active_challenge if gm_mode and gm_mode.current_mode == gm_mode.GameMode.CAREER else {})

	if traffic_mgr.traffic_system and hud:
		traffic_mgr.traffic_system.violation_triggered.connect(func(v_text, _fine, _stars):
			hud.show_violation(v_text)
		)
		traffic_mgr.traffic_system.wanted_level_changed.connect(func(stars):
			hud.update_wanted_stars(stars)
		)

	# Khởi động Countdown
	_start_countdown()

	# Tạo Pause Menu instance
	_setup_pause_menu()

func _setup_pause_menu() -> void:
	pause_menu_instance = pause_menu_scene.instantiate()
	add_child(pause_menu_instance)

func _start_countdown() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm and gm.is_free_drive():
		if car:
			car.activate_race()
		return
	if car:
		car.start_countdown()
	if hud:
		hud.start_countdown()

func _process(delta: float) -> void:
	# 0. Pause Menu toggle (ESC)
	var esc_pressed = Input.is_key_pressed(KEY_ESCAPE)
	if esc_pressed and not prev_esc:
		if pause_menu_instance and pause_menu_instance.has_method("toggle_pause"):
			pause_menu_instance.toggle_pause()
	prev_esc = esc_pressed

	var ghost = get_node_or_null("/root/GhostManager")
	if ghost and car and car.race_active:
		var ghost_gm = get_node_or_null("/root/GameManager")
		if not ghost_gm or not ghost_gm.is_free_drive():
			ghost.record(car, delta)
		ghost.update_visual(car.race_total_time)

	# 1. Phím tắt chuyển đổi xe: F5/F6/F7
	var f5 = Input.is_key_pressed(KEY_F5)
	if f5 and not prev_f5:
		switch_car("ferrari")
	prev_f5 = f5

	var f6 = Input.is_key_pressed(KEY_F6)
	if f6 and not prev_f6:
		switch_car("mercedes")
	prev_f6 = f6

	var f7 = Input.is_key_pressed(KEY_F7)
	if f7 and not prev_f7:
		switch_car("bugatti")
	prev_f7 = f7

	if Input.is_key_pressed(KEY_F12):
		_take_screenshot()

	# 2. Hiệu ứng khinh khí cầu bồng bềnh trên bầu trời
	var t = Time.get_ticks_msec() * 0.001
	for b in balloons:
		if is_instance_valid(b):
			b.position.y += sin(t + b.position.x * 0.01) * 0.05 * delta
			b.rotation.y += 0.02 * delta

	# 3. Kiểm tra kích hoạt Cổng Radar Bắn Tốc Độ
	if speed_trap_cooldown > 0.0:
		speed_trap_cooldown -= delta
	elif car and speed_trap_pos != Vector3.ZERO:
		var dist_to_trap = car.global_position.distance_to(speed_trap_pos)
		if dist_to_trap < 14.0:
			speed_trap_cooldown = 12.0
			if hud:
				hud.trigger_speed_trap(car.speed_kmh)

	# 3b. Kiểm tra Đổ Xăng tại Trạm Xăng Festival 24/7 (Gas Station Refueling)
	if is_instance_valid(car) and gas_station_pos != Vector3.ZERO:
		var dist_to_gas = car.global_position.distance_to(gas_station_pos)
		if dist_to_gas < 22.0:
			if car.speed_kmh < 1.0:
				car.refuel(22.0 * delta)
				if hud and hud.has_method("show_refueling"):
					hud.show_refueling(car.current_fuel, car.fuel_capacity)
			else:
				car.is_refueling = false
		else:
			car.is_refueling = false

	# 4. Lap Detection
	var gm = get_node_or_null("/root/GameManager")
	if car and car.race_active and not race_finished and (not gm or (not gm.is_free_drive() and not gm.is_distance_challenge())) and start_line_pos != Vector3.ZERO:
		var finished = car.check_start_line_crossing(start_line_pos, start_line_dir)
		if finished:
			_on_race_finished()

func _on_race_finished() -> void:
	if race_finished: return
	race_finished = true
	car.race_active = false
	print("[Race Circuit] 🏁 HOÀN THÀNH CUỘC ĐUA!")

	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.store_race_results(car.race_total_time, car.best_lap_time, car.top_speed_reached, car.lap_count - 1)
		gm.last_race_results["health"] = car.vehicle_health
		if drive_session:
			gm.last_race_results.merge(drive_session.snapshot(), true)
		var tm = get_node_or_null("TrafficManager")
		if tm and tm.traffic_system:
			gm.last_race_results["violations"] = tm.traffic_system.violation_count
		var ghost = get_node_or_null("/root/GhostManager")
		if ghost and not gm.is_distance_challenge():
			gm.last_race_results["new_ghost"] = ghost.finish_recording(ghost_key, car.race_total_time)
		# Chờ 3 giây hiển thị kết quả rồi chuyển scene
		await get_tree().create_timer(3.0).timeout
		gm.go_to_results(gm.last_race_results)

func _on_river_area_body_entered(body: Node) -> void:
	if not is_instance_valid(body):
		return
	# Chỉ kích hoạt khi xe thực sự rơi từ cầu/sườn dốc xuống sát mặt nước thung lũng (y < 2.5m)
	if body is Node3D and body.global_position.y > 2.5:
		return
	if body == car and is_instance_valid(car):
		if car.has_method("plunge_into_water"):
			car.plunge_into_water()
	elif is_instance_valid(body) and body.has_method("take_crash_impact"):
		body.take_crash_impact(Vector3(0, -6, 0))

func _take_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	if img:
		var time_str = Time.get_datetime_string_from_system().replace(":", "-")
		img.save_png("res://screenshot_" + time_str + ".png")
		print("[SCREENSHOT] Da luu anh chup man hinh vao res://screenshot_" + time_str + ".png")

func switch_car(type: String) -> void:
	if type == current_car_type or not car:
		return
	var gm = get_node_or_null("/root/GameManager")
	if gm and not gm.is_free_drive():
		return
	var progression = get_node_or_null("/root/ProgressionManager")
	if gm and progression and progression.get_stars() < int(gm.get_car_data(type).get("required_stars", 0)):
		return
	print("[Race Circuit] Đang chuyển đổi sang dòng xe: ", type.to_upper())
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
	if drive_session:
		drive_session.car = new_car
	new_car.total_laps = gm.get_active_laps() if gm else 3
	if gm:
		gm.selected_car = type
	new_car.lap_route.configure(track_points)
	new_car.activate_race()
	if weather_system:
		weather_system.set_player(new_car)
	var traffic_mgr = get_node_or_null("TrafficManager")
	if traffic_mgr and traffic_mgr.has_method("set_player"):
		traffic_mgr.set_player(new_car)

	if camera:
		camera.target_vehicle = new_car
	if hud:
		hud.car = new_car
	if drive_session:
		drive_session.car = new_car
	print("[Race Circuit] Chuyển đổi thành công sang: ", new_car.car_name)

func build_procedural_track() -> void:
	var track_body = StaticBody3D.new()
	add_child(track_body)

	# ══════════════════════════════════════════════════
	# 1. MẶT ĐẤT BAO LA HORIZON (Terrain 4500m x 4500m)
	# ══════════════════════════════════════════════════
	var terrain_mesh = PlaneMesh.new()
	terrain_mesh.size = Vector2(4500, 4500)
	terrain_mesh.subdivide_width = 4
	terrain_mesh.subdivide_depth = 4
	var terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = preload("res://src/tracks/ground.gdshader")
	var terrain_inst = MeshInstance3D.new()
	terrain_inst.mesh = terrain_mesh
	terrain_inst.material_override = terrain_mat
	track_body.add_child(terrain_inst)
	preload("res://src/tracks/scenic_landscape.gd").build(self)

	var ground_col = CollisionShape3D.new()
	var ground_shape = WorldBoundaryShape3D.new()
	ground_col.shape = ground_shape
	track_body.add_child(ground_col)

	# ══════════════════════════════════════════════════
	# 2. XÂY DỰNG CUNG ĐƯỜNG 3.5 KM
	# ══════════════════════════════════════════════════
	track_points.clear()
	var count = 320
	for i in range(count):
		var t = (float(i) / float(count)) * TAU
		var x = sin(t) * 580.0 + sin(t * 2.0) * 160.0 - cos(t * 3.0) * 70.0
		var z = cos(t) * 460.0 + cos(t * 2.0) * 130.0 + sin(t * 3.0) * 80.0
		var y = 0.25
		if t >= 0.8 and t < 3.2:
			var progress = (t - 0.8) / 2.4
			y += pow(sin(progress * PI), 2.0) * 25.0 + smoothstep(0.0, 1.0, progress) * 18.0
		elif t >= 3.2 and t < 4.8:
			var progress = (t - 3.2) / 1.6
			y += (1.0 - smoothstep(0.0, 1.0, progress)) * 18.0 + pow(sin(progress * PI), 2.0) * 4.0
		elif t >= 4.8 and t < 5.8:
			var progress = (t - 4.8) / 1.0
			y += pow(sin(progress * PI), 2.0) * 6.0
		track_points.append(Vector3(x, y, z))

	# ══════════════════════════════════════════════════
	# 3. VẬT LIỆU CAO CẤP
	# ══════════════════════════════════════════════════
	var road_mat := ShaderMaterial.new()
	road_mat.shader = preload("res://src/tracks/asphalt.gdshader")
	set_meta("asphalt_material", road_mat)

	var curb_mat_red = StandardMaterial3D.new()
	curb_mat_red.albedo_color = Color(0.92, 0.08, 0.08)

	var curb_mat_white = StandardMaterial3D.new()
	curb_mat_white.albedo_color = Color(0.96, 0.96, 0.96)

	var line_mat_white = StandardMaterial3D.new()
	line_mat_white.albedo_color = Color(0.98, 0.98, 0.98)
	line_mat_white.roughness = 0.35

	var armco_mat = StandardMaterial3D.new()
	armco_mat.albedo_color = Color(0.85, 0.87, 0.90)
	armco_mat.metallic = 0.95
	armco_mat.roughness = 0.20

	var gantry_mat = StandardMaterial3D.new()
	gantry_mat.albedo_color = Color(0.18, 0.20, 0.24)
	gantry_mat.metallic = 0.85
	gantry_mat.roughness = 0.3

	var banner_mat = StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.92, 0.10, 0.10)
	banner_mat.emission_enabled = true
	banner_mat.emission = Color(0.92, 0.10, 0.10)
	banner_mat.emission_energy_multiplier = 0.4

	var sponsor_colors = [
		Color(0.96, 0.82, 0.08), # Pirelli Yellow
		Color(0.88, 0.08, 0.08), # Shell Red
		Color(0.08, 0.45, 0.95), # Alpine Blue
		Color(0.95, 0.95, 0.95), # Mobil 1 White
		Color(0.08, 0.85, 0.55)  # Petronas Cyan
	]

	# Pit Lane materials
	var pit_mat = StandardMaterial3D.new()
	pit_mat.albedo_color = Color(0.20, 0.22, 0.25)
	pit_mat.metallic = 0.6
	pit_mat.roughness = 0.4

	var pit_glass_mat = StandardMaterial3D.new()
	pit_glass_mat.albedo_color = Color(0.4, 0.6, 0.8, 0.4)
	pit_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pit_glass_mat.metallic = 0.5

	var layout_game = get_node_or_null("/root/GameManager")
	var public_road: bool = layout_game != null and layout_game.uses_road_rules()
	var track_width = 10.0 if public_road else 16.0
	set_meta("shoulder_material", terrain_mat)
	preload("res://src/tracks/road_surface.gd").build(self, track_points, track_width, 15.4)
	var center_line_mat := StandardMaterial3D.new()
	center_line_mat.albedo_color = Color(0.82, 0.61, 0.12) if public_road else Color(0.85, 0.85, 0.85)
	center_line_mat.roughness = 0.85
	if public_road:
		curb_mat_red.albedo_color = Color(0.32, 0.33, 0.31)
		curb_mat_white.albedo_color = Color(0.35, 0.36, 0.34)

	# ══════════════════════════════════════════════════
	# 4. TRẢI TỪNG ĐỐT ĐƯỜNG 3D
	# ══════════════════════════════════════════════════
	for i in range(count):
		var p1 = track_points[i]
		var p2 = track_points[(i + 1) % count]
		var seg_len = p1.distance_to(p2) + 0.4
		var mid_pos = (p1 + p2) * 0.5
		var dir = (p2 - p1).normalized()
		var norm = Vector3(-dir.z, 0, dir.x).normalized()

		# A. Mặt đường nhựa & Va chạm
		# Road surface is rendered once by ContinuousRoadSurface.


		# B. Vạch sơn viền 2 bên mép đường
		var border_mesh = BoxMesh.new()
		border_mesh.size = Vector3(0.32, 0.124, seg_len)

		var border_l = MeshInstance3D.new()
		border_l.mesh = border_mesh
		border_l.material_override = line_mat_white
		track_body.add_child(border_l)
		border_l.global_position = mid_pos + norm * (track_width * 0.5 - 0.25)
		border_l.look_at(p2 + norm * (track_width * 0.5 - 0.25), Vector3.UP)

		var border_r = MeshInstance3D.new()
		border_r.mesh = border_mesh
		border_r.material_override = line_mat_white
		track_body.add_child(border_r)
		border_r.global_position = mid_pos - norm * (track_width * 0.5 - 0.25)
		border_r.look_at(p2 - norm * (track_width * 0.5 - 0.25), Vector3.UP)

		# C. Vạch sơn tim đường đứt đoạn
		if i % 2 == 0:
			var dash_mesh = BoxMesh.new()
			dash_mesh.size = Vector3(0.28, 0.125, seg_len * 0.65)
			var dash_inst = MeshInstance3D.new()
			dash_inst.mesh = dash_mesh
			dash_inst.material_override = center_line_mat
			track_body.add_child(dash_inst)
			dash_inst.global_position = mid_pos
			dash_inst.look_at(p2, Vector3.UP)

		# D. Gờ giảm tốc thể thao (Apex Curbs)
		var curb_mesh = BoxMesh.new()
		curb_mesh.size = Vector3(1.4, 0.16, seg_len)

		var curb_l = MeshInstance3D.new()
		curb_l.mesh = curb_mesh
		curb_l.material_override = curb_mat_red if i % 2 == 0 else curb_mat_white
		track_body.add_child(curb_l)
		curb_l.global_position = mid_pos + norm * (track_width * 0.5 + 0.7)
		curb_l.look_at(p2 + norm * (track_width * 0.5 + 0.7), Vector3.UP)

		var curb_r = MeshInstance3D.new()
		curb_r.mesh = curb_mesh
		curb_r.material_override = curb_mat_white if i % 2 == 0 else curb_mat_red
		track_body.add_child(curb_r)
		curb_r.global_position = mid_pos - norm * (track_width * 0.5 + 0.7)
		curb_r.look_at(p2 - norm * (track_width * 0.5 + 0.7), Vector3.UP)

		# D2. Lề Cỏ / Đất Đắp Thoải 2 Bên (Smooth Flush Road Shoulders 14m)
		# Giúp xe phóng ra bãi đất và chạy vào mặt đường 100% êm ái, không gờ, không lơ lửng
		# ContinuousRoadSurface renders shoulders and embankments without overlapping boxes.

		# E. Rào Hộ Lan Kim Loại Armco (Đoạn Cầu Vượt Vực i=120..142)
		if i >= 120 and i <= 142:
			var guard_mesh = BoxMesh.new()
			guard_mesh.size = Vector3(0.18, 0.75, seg_len)
			var guard_l = MeshInstance3D.new()
			guard_l.mesh = guard_mesh
			guard_l.material_override = armco_mat
			track_body.add_child(guard_l)
			guard_l.global_position = mid_pos + norm * (track_width * 0.5 + 1.8) + Vector3(0, 0.45, 0)
			guard_l.look_at(p2 + norm * (track_width * 0.5 + 1.8) + Vector3(0, 0.45, 0), Vector3.UP)

			var guard_r = MeshInstance3D.new()
			guard_r.mesh = guard_mesh
			guard_r.material_override = armco_mat
			track_body.add_child(guard_r)
			guard_r.global_position = mid_pos - norm * (track_width * 0.5 + 1.8) + Vector3(0, 0.45, 0)
			guard_r.look_at(p2 - norm * (track_width * 0.5 + 1.8) + Vector3(0, 0.45, 0), Vector3.UP)
			for guard in [guard_l, guard_r]:
				var guard_col := CollisionShape3D.new()
				var guard_shape := BoxShape3D.new()
				guard_shape.size = guard_mesh.size
				guard_col.shape = guard_shape
				track_body.add_child(guard_col)
				guard_col.global_transform = guard.global_transform

		# F. Biển Quảng Cáo Sponsor (Mỗi 5 đốt)
		if not public_road and i % 5 == 0 and i > 4 and i < count - 4:
			var board_mesh = BoxMesh.new()
			board_mesh.size = Vector3(0.2, 1.2, 4.2)
			var board_mat = StandardMaterial3D.new()
			board_mat.albedo_color = sponsor_colors[(i / 5) % sponsor_colors.size()]
			board_mat.roughness = 0.3
			var board_inst = MeshInstance3D.new()
			board_inst.mesh = board_mesh
			board_inst.material_override = board_mat
			track_body.add_child(board_inst)
			board_inst.global_position = mid_pos + norm * (track_width * 0.5 + 3.0) + Vector3(0, 0.65, 0)
			board_inst.look_at(p2 + norm * (track_width * 0.5 + 3.0) + Vector3(0, 0.65, 0), Vector3.UP)

		# G. Cổng Xuất Phát Festival Horizon (i=0)
		if i == 0:
			_build_festival_start_gantry(mid_pos, p2, norm, track_width, track_body, gantry_mat, banner_mat, line_mat_white)

		# H. Khán Đài Khán Giả
		if not public_road and ((i >= 2 and i <= 16 and i % 4 == 0) or (i >= 306 and i <= 318 and i % 4 == 0)):
			_spawn_grandstand(mid_pos + norm * (track_width * 0.5 + 8.5), -norm, track_body)
			_spawn_grandstand(mid_pos - norm * (track_width * 0.5 + 8.5), norm, track_body)

		# I. Rừng Cây Thông + Cây đa dạng & Hoa dại
		if i % 4 == 0 and i > 25 and i < 285:
			_spawn_pine_tree(mid_pos + norm * (track_width * 0.5 + randf_range(12.0, 38.0)), track_body)
			_spawn_pine_tree(mid_pos - norm * (track_width * 0.5 + randf_range(12.0, 38.0)), track_body)
			# Thêm bụi cỏ ven đường
			if i % 8 == 0:
				_spawn_grass_tuft(mid_pos + norm * (track_width * 0.5 + randf_range(2.5, 6.0)), track_body)
				_spawn_grass_tuft(mid_pos - norm * (track_width * 0.5 + randf_range(2.5, 6.0)), track_body)

		# Hoa dại ven lề đường
		if not public_road and i % 3 == 0:
			_spawn_wildflower(mid_pos + norm * (track_width * 0.5 + randf_range(1.8, 4.2)), track_body)
			_spawn_wildflower(mid_pos - norm * (track_width * 0.5 + randf_range(1.8, 4.2)), track_body)

		# J. Bảng Cự Ly Phanh
		if i == 30: _spawn_braking_marker(mid_pos + norm * (track_width * 0.5 + 2.5), dir, "200M", track_body)
		elif i == 32: _spawn_braking_marker(mid_pos + norm * (track_width * 0.5 + 2.5), dir, "150M", track_body)
		elif i == 34: _spawn_braking_marker(mid_pos + norm * (track_width * 0.5 + 2.5), dir, "100M", track_body)
		elif i == 36: _spawn_braking_marker(mid_pos + norm * (track_width * 0.5 + 2.5), dir, "50M", track_body)

		# K. Cổng Radar Speed Trap (i=215)
		if i == 215:
			speed_trap_pos = mid_pos
			speed_trap_dir = dir
			_build_speed_trap_gantry(mid_pos, p2, norm, track_width, track_body, gantry_mat)

		# L. Đá boulder dọc sườn đèo
		if i >= 40 and i <= 170 and i % 7 == 0:
			_spawn_boulder(mid_pos + norm * (track_width * 0.5 + randf_range(5.0, 20.0)) + Vector3(0, randf_range(0, 2.0), 0), track_body)

		# M. Pit Lane area (i=295..305)
		if i == 295:
			_build_pit_lane(mid_pos, p2, norm, track_width, track_body, pit_mat, pit_glass_mat)

		# N. Cột Đèn Đường Chiếu Sáng Kim Loại (Mỗi 8 đốt ~ 35m)
		if i % 8 == 0 and i > 2 and i < count - 4:
			_spawn_street_light(mid_pos + norm * (track_width * 0.5 + 2.6), -norm, track_body)

		# O. Biển Báo Giao Thông Tiêu Chuẩn Ngoài Đời Thực
		if i == 8: _spawn_traffic_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_120", track_body)
		elif i == 28: _spawn_traffic_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "curve_right", track_body)
		elif i == 35: _spawn_traffic_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_80", track_body)
		elif i == 80: _spawn_traffic_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_60", track_body)
		elif i == 135: _spawn_traffic_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "curve_left", track_body)
		elif i == 180: _spawn_traffic_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_100", track_body)
		elif i == 230: _spawn_traffic_sign(mid_pos + norm * (track_width * 0.5 + 2.2), -dir, "speed_80", track_body)

		# P. Dãy Nhà Phố & Biệt Thự Hiện Đại Ven Đường
		if (i >= 12 and i <= 22 and i % 3 == 0) or (i >= 265 and i <= 290 and i % 4 == 0):
			_spawn_building(mid_pos + norm * (track_width * 0.5 + randf_range(16.0, 24.0)), -norm, track_body)

		# Q. Trạm Xăng Festival 24/7 (Gas Station)
		if i == 248:
			gas_station_pos = mid_pos + norm * (track_width * 0.5 + 18.0)
			_spawn_gas_station(gas_station_pos, -norm, track_body)

		# R. Xe Ô Tô Đỗ Ven Lề Đường
		if i in [14, 20, 244, 253, 270, 282, 312]:
			_spawn_parked_car(mid_pos + norm * (track_width * 0.5 + 5.2), dir, track_body)

	# ══════════════════════════════════════════════════
	# 4b. THUNG LŨNG SÔNG SÂU & CẦU CẠN ĐÈO NÚI (RIVER VALLEY & ELEVATED BRIDGE)
	# Mở rộng tự do phóng xe ra bãi đất (Off-road) & Cầu vượt vực sâu
	# ══════════════════════════════════════════════════
	# 1. Trụ Cầu Bê Tông Nâng Đỡ Đoạn Đèo Núi (i=40..170 khi y > 6m)
	var pillar_mat = StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.35, 0.38, 0.42)
	pillar_mat.roughness = 0.85

	for i in range(40, 175, 4):
		var pt = track_points[i]
		if pt.y > 5.0:
			var pil_m = CylinderMesh.new()
			pil_m.top_radius = 1.35
			pil_m.bottom_radius = 1.65
			pil_m.height = pt.y
			var pil_inst = MeshInstance3D.new()
			pil_inst.mesh = pil_m
			pil_inst.material_override = pillar_mat
			track_body.add_child(pil_inst)
			pil_inst.global_position = Vector3(pt.x, pt.y * 0.5, pt.z)

	# 2. Mặt Nước Sông PBR Dưới Thung Lũng Núi (Canyon River Surface dưới Cầu i=120..140)
	var water_mesh = PlaneMesh.new()
	water_mesh.size = Vector2(260, 200)
	var water_mat = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.06, 0.28, 0.52, 0.88)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.08
	water_mat.metallic = 0.85
	water_mat.clearcoat_enabled = true
	water_mat.clearcoat = 1.0

	var water_inst = MeshInstance3D.new()
	water_inst.mesh = water_mesh
	water_inst.material_override = water_mat
	water_inst.position = Vector3(160.0, 0.45, -250.0)
	track_body.add_child(water_inst)

	# 3. Vùng Cảm Biến Nước Sông Sâu Dưới Cầu Vực (Water Plunge & Deep Canyon Fall Zone)
	var river_area = Area3D.new()
	river_area.name = "RiverWaterArea"
	river_area.collision_layer = 0
	river_area.collision_mask = 2
	var river_col = CollisionShape3D.new()
	var river_box = BoxShape3D.new()
	river_box.size = Vector3(260.0, 3.0, 200.0)
	river_col.shape = river_box
	river_area.add_child(river_col)
	river_area.position = Vector3(160.0, 1.0, -250.0)
	add_child(river_area)

	river_area.body_entered.connect(_on_river_area_body_entered)

	# ══════════════════════════════════════════════════
	# 5. KHINH KHÍ CẦU LỄ HỘI
	# ══════════════════════════════════════════════════
	_spawn_hot_air_balloon(Vector3(-70, 95, 380), Color(0.95, 0.15, 0.15), Color(0.95, 0.85, 0.15), 1.3)
	_spawn_hot_air_balloon(Vector3(140, 120, 450), Color(0.12, 0.65, 0.95), Color(0.98, 0.98, 0.98), 1.5)
	_spawn_hot_air_balloon(Vector3(-380, 145, 120), Color(0.85, 0.15, 0.85), Color(0.95, 0.80, 0.10), 1.2)
	_spawn_hot_air_balloon(Vector3(450, 110, -280), Color(0.95, 0.45, 0.05), Color(0.10, 0.85, 0.65), 1.4)

	# ══════════════════════════════════════════════════
	# 6. MÂY 3D TRÔI TRÊN BẦU TRỜI
	# ══════════════════════════════════════════════════
	_spawn_clouds()

# ══════════════════════════════════════════════════════════
# CÁC HÀM XÂY DỰNG MÔI TRƯỜNG
# ══════════════════════════════════════════════════════════

func _build_festival_start_gantry(mid_pos: Vector3, p2: Vector3, norm: Vector3, track_width: float, parent: Node, gantry_mat: Material, banner_mat: Material, line_mat: Material) -> void:
	var layout_game = get_node_or_null("/root/GameManager")
	if layout_game and layout_game.uses_road_rules(): return
	# Vạch xuất phát kẻ ô ca-rô (Checkered pattern)
	var checker_width = track_width
	var checker_len = 3.0
	var cell_count = 8
	var cell_w = checker_width / cell_count
	var cell_l = checker_len / 4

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

	# Cột thép đôi
	var pillar_mesh = BoxMesh.new()
	pillar_mesh.size = Vector3(0.9, 8.5, 0.9)

	var p_l = MeshInstance3D.new()
	p_l.mesh = pillar_mesh
	p_l.material_override = gantry_mat
	parent.add_child(p_l)
	p_l.global_position = mid_pos + norm * (track_width * 0.5 + 2.5) + Vector3(0, 4.25, 0)

	var p_r = MeshInstance3D.new()
	p_r.mesh = pillar_mesh
	p_r.material_override = gantry_mat
	parent.add_child(p_r)
	p_r.global_position = mid_pos - norm * (track_width * 0.5 + 2.5) + Vector3(0, 4.25, 0)

	# Xà ngang Festival Arch
	var beam_mesh = BoxMesh.new()
	beam_mesh.size = Vector3(track_width + 6.0, 1.6, 1.2)
	var beam = MeshInstance3D.new()
	beam.mesh = beam_mesh
	beam.material_override = banner_mat
	parent.add_child(beam)
	beam.global_position = mid_pos + Vector3(0, 7.8, 0)
	beam.look_at(p2 + Vector3(0, 7.8, 0), Vector3.UP)

	# Label "VẠCH XUẤT PHÁT & ĐÍCH" mặt trước
	var title_label = Label3D.new()
	title_label.text = "🏁 VẠCH XUẤT PHÁT & ĐÍCH - FINISH LINE 🏁"
	title_label.font_size = 64
	title_label.modulate = Color(1.0, 0.95, 0.2)
	parent.add_child(title_label)
	title_label.global_position = mid_pos + Vector3(0, 7.8, 0) - (p2 - mid_pos).normalized() * 0.7
	title_label.look_at(mid_pos + Vector3(0, 7.8, 0) - (p2 - mid_pos).normalized() * 20.0, Vector3.UP)

	# Label "START / FINISH" mặt sau
	var title_back = Label3D.new()
	title_back.text = "🏁 VÒNG ĐUA TIẾP THEO / NEXT LAP 🏁"
	title_back.font_size = 56
	title_back.modulate = Color(0.2, 0.95, 1.0)
	parent.add_child(title_back)
	title_back.global_position = mid_pos + Vector3(0, 7.8, 0) + (p2 - mid_pos).normalized() * 0.7
	title_back.look_at(mid_pos + Vector3(0, 7.8, 0) + (p2 - mid_pos).normalized() * 20.0, Vector3.UP)

func _spawn_grandstand(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	var layout_game = get_node_or_null("/root/GameManager")
	if layout_game and layout_game.uses_road_rules(): return
	var gs_root = Node3D.new()
	parent.add_child(gs_root)
	gs_root.global_position = Vector3(pos.x, 0.05, pos.z)
	gs_root.look_at(gs_root.global_position + face_dir, Vector3.UP)

	var base_mesh = BoxMesh.new()
	base_mesh.size = Vector3(12.0, 1.2, 7.0)
	var base_mat = StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.24, 0.26, 0.29)
	base_mat.roughness = 0.95
	var base_inst = MeshInstance3D.new()
	base_inst.mesh = base_mesh
	base_inst.material_override = base_mat
	gs_root.add_child(base_inst)
	base_inst.position = Vector3(0, 0.6, 0)

	# 5 Tầng ghế ngồi
	var seat_colors = [
		Color(0.12, 0.45, 0.85),
		Color(0.85, 0.12, 0.12),
		Color(0.12, 0.45, 0.85),
		Color(0.85, 0.75, 0.08),
		Color(0.12, 0.45, 0.85)
	]
	for t in range(5):
		var tier_mesh = BoxMesh.new()
		tier_mesh.size = Vector3(11.2, 0.48, 0.95)
		var seat_mat = StandardMaterial3D.new()
		seat_mat.albedo_color = seat_colors[t]
		seat_mat.roughness = 0.45
		var tier_inst = MeshInstance3D.new()
		tier_inst.mesh = tier_mesh
		tier_inst.material_override = seat_mat
		gs_root.add_child(tier_inst)
		tier_inst.position = Vector3(0, 1.2 + (t + 1) * 0.48, -2.2 + t * 0.95)

	# Mái che
	var roof_mesh = BoxMesh.new()
	roof_mesh.size = Vector3(12.6, 0.18, 8.2)
	var roof_mat = StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.18, 0.20, 0.23)
	roof_mat.metallic = 0.75
	var roof_inst = MeshInstance3D.new()
	roof_inst.mesh = roof_mesh
	roof_inst.material_override = roof_mat
	gs_root.add_child(roof_inst)
	roof_inst.position = Vector3(0, 5.0, 0.3)

	# Trụ thép
	var pillar_mat = StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.85, 0.88, 0.92)
	pillar_mat.metallic = 0.95
	var pillar_mesh = CylinderMesh.new()
	pillar_mesh.top_radius = 0.08
	pillar_mesh.bottom_radius = 0.08
	pillar_mesh.height = 4.8

	var corners = [
		Vector3(-5.8, 2.4, -3.2), Vector3(5.8, 2.4, -3.2),
		Vector3(-5.8, 2.4, 3.2), Vector3(5.8, 2.4, 3.2)
	]
	for c in corners:
		var pil = MeshInstance3D.new()
		pil.mesh = pillar_mesh
		pil.material_override = pillar_mat
		gs_root.add_child(pil)
		pil.position = c

func _spawn_pine_tree(pos: Vector3, parent: Node) -> void:
	pos = preload("res://src/tracks/road_surface.gd").grounded(self, pos)
	var tree_root = Node3D.new()
	parent.add_child(tree_root)
	tree_root.global_position = pos

	var is_deciduous = randf() > 0.45
	var scale_var = randf_range(0.8, 1.5)
	tree_root.scale = Vector3.ONE * scale_var

	if is_deciduous:
		# Cây Tán Rộng Rực Rỡ (Broadleaf Deciduous Tree)
		var trunk_mesh = CylinderMesh.new()
		trunk_mesh.top_radius = 0.25
		trunk_mesh.bottom_radius = 0.42
		trunk_mesh.height = 4.2
		var trunk_mat = StandardMaterial3D.new()
		trunk_mat.albedo_color = Color(0.28, 0.18, 0.12)
		var trunk_inst = MeshInstance3D.new()
		trunk_inst.mesh = trunk_mesh
		trunk_inst.material_override = trunk_mat
		tree_root.add_child(trunk_inst)
		trunk_inst.position = Vector3(0, 2.1, 0)

		var fol_mat = StandardMaterial3D.new()
		var fol_colors = [
			Color(0.18, 0.48, 0.16),
			Color(0.28, 0.55, 0.18),
			Color(0.65, 0.52, 0.15),
			Color(0.55, 0.25, 0.12)
		]
		fol_mat.albedo_color = fol_colors[randi() % fol_colors.size()]
		fol_mat.roughness = 0.85

		for i in range(4):
			var ball = SphereMesh.new()
			ball.radius = randf_range(1.6, 2.4)
			ball.height = ball.radius * 1.8
			var ball_inst = MeshInstance3D.new()
			ball_inst.mesh = preload("res://src/tracks/foliage_geometry.gd").crown()
			ball_inst.scale = Vector3(ball.radius * 2.0, ball.height, ball.radius * 2.0)
			fol_mat.vertex_color_use_as_albedo = true
			fol_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			ball_inst.material_override = fol_mat
			tree_root.add_child(ball_inst)
			var ang = (float(i) / 4.0) * TAU
			ball_inst.position = Vector3(cos(ang) * 0.9, 4.5 + randf_range(-0.4, 0.6), sin(ang) * 0.9)
	else:
		# Cây Thông Rừng Núi (Alpine Pine Tree)
		var trunk_mesh = CylinderMesh.new()
		trunk_mesh.top_radius = 0.22
		trunk_mesh.bottom_radius = 0.35
		trunk_mesh.height = 3.6
		var trunk_mat = StandardMaterial3D.new()
		trunk_mat.albedo_color = Color(0.25, 0.16, 0.10)
		var trunk_inst = MeshInstance3D.new()
		trunk_inst.mesh = trunk_mesh
		trunk_inst.material_override = trunk_mat
		tree_root.add_child(trunk_inst)
		trunk_inst.position = Vector3(0, 1.8, 0)

		var foliage_mat = StandardMaterial3D.new()
		foliage_mat.albedo_color = Color(0.10 + randf_range(-0.03, 0.03), 0.30 + randf_range(-0.06, 0.06), 0.12 + randf_range(-0.03, 0.03))
		foliage_mat.roughness = 0.9

		for lvl in range(4):
			var foliage_mesh = CylinderMesh.new()
			foliage_mesh.top_radius = 0.06
			foliage_mesh.bottom_radius = 2.6 - lvl * 0.55
			foliage_mesh.height = 2.4
			var fol_inst = MeshInstance3D.new()
			fol_inst.mesh = preload("res://src/tracks/foliage_geometry.gd").crown(true)
			fol_inst.scale = Vector3(foliage_mesh.bottom_radius * 2.0, foliage_mesh.height, foliage_mesh.bottom_radius * 2.0)
			foliage_mat.vertex_color_use_as_albedo = true
			foliage_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			fol_inst.material_override = foliage_mat
			tree_root.add_child(fol_inst)
			fol_inst.position = Vector3(0, 3.0 + lvl * 1.6, 0)
	preload("res://src/tracks/scenery_collision.gd").solid(tree_root.get_child(0))


func _spawn_grass_tuft(pos: Vector3, parent: Node) -> void:
	pos = preload("res://src/tracks/road_surface.gd").grounded(self, pos)
	var tuft = MeshInstance3D.new()
	var quad = SphereMesh.new()
	quad.radius = randf_range(0.3, 0.6)
	quad.height = quad.radius * 0.6
	quad.radial_segments = 8
	quad.rings = 4
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.15 + randf_range(-0.05, 0.05), 0.35 + randf_range(-0.1, 0.1), 0.12)
	mat.roughness = 1.0
	tuft.mesh = quad
	tuft.material_override = mat
	parent.add_child(tuft)
	tuft.global_position = pos + Vector3(0, quad.height * 0.25, 0)

func _spawn_boulder(pos: Vector3, parent: Node) -> void:
	pos = preload("res://src/tracks/road_surface.gd").grounded(self, pos)
	var boulder = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = randf_range(0.8, 2.5)
	sphere.height = sphere.radius * randf_range(1.2, 1.8)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.35 + randf_range(-0.08, 0.08), 0.33 + randf_range(-0.06, 0.06), 0.30)
	mat.roughness = 0.95
	boulder.mesh = sphere
	boulder.material_override = mat
	parent.add_child(boulder)
	boulder.global_position = pos
	boulder.rotation = Vector3(randf_range(-0.3, 0.3), randf_range(0, TAU), randf_range(-0.2, 0.2))
	preload("res://src/tracks/scenery_collision.gd").solid(boulder)


func _build_pit_lane(mid_pos: Vector3, p2: Vector3, norm: Vector3, track_width: float, parent: Node, pit_mat: Material, glass_mat: Material) -> void:
	var pit_dir = (p2 - mid_pos).normalized()

	# Pit lane dải đường phụ
	for box_idx in range(4):
		# Garage box
		var box_root = Node3D.new()
		parent.add_child(box_root)
		var box_offset = mid_pos + norm * (track_width * 0.5 + 6.0) + pit_dir * (box_idx * 8.0 - 12.0)
		box_root.global_position = box_offset
		box_root.look_at(box_offset - norm, Vector3.UP)

		# Tường sau
		var wall_mesh = BoxMesh.new()
		wall_mesh.size = Vector3(6.5, 4.0, 0.25)
		var wall_inst = MeshInstance3D.new()
		wall_inst.mesh = wall_mesh
		wall_inst.material_override = pit_mat
		box_root.add_child(wall_inst)
		wall_inst.position = Vector3(0, 2.0, 2.5)
		preload("res://src/tracks/scenery_collision.gd").solid(wall_inst)

		# Mái
		var roof_mesh = BoxMesh.new()
		roof_mesh.size = Vector3(6.8, 0.15, 5.2)
		var roof_inst = MeshInstance3D.new()
		roof_inst.mesh = roof_mesh
		roof_inst.material_override = pit_mat
		box_root.add_child(roof_inst)
		roof_inst.position = Vector3(0, 4.1, 0)
		preload("res://src/tracks/scenery_collision.gd").solid(roof_inst)

		# Tường bên (2 bên)
		var side_mesh = BoxMesh.new()
		side_mesh.size = Vector3(0.2, 4.0, 5.0)
		for side in [-1, 1]:
			var side_inst = MeshInstance3D.new()
			side_inst.mesh = side_mesh
			side_inst.material_override = pit_mat
			box_root.add_child(side_inst)
			side_inst.position = Vector3(side * 3.25, 2.0, 0)
			preload("res://src/tracks/scenery_collision.gd").solid(side_inst)

		# Cửa kính phía trước
		var glass_mesh = BoxMesh.new()
		glass_mesh.size = Vector3(6.3, 2.0, 0.08)
		var glass_inst = MeshInstance3D.new()
		glass_inst.mesh = glass_mesh
		glass_inst.material_override = glass_mat
		box_root.add_child(glass_inst)
		glass_inst.position = Vector3(0, 3.0, -2.5)

		# Số box
		var num_label = Label3D.new()
		num_label.text = str(box_idx + 1)
		num_label.font_size = 48
		num_label.modulate = Color(1.0, 1.0, 1.0)
		box_root.add_child(num_label)
		num_label.position = Vector3(0, 3.5, 2.55)

func _spawn_braking_marker(pos: Vector3, dir: Vector3, text: String, parent: Node) -> void:
	var marker_root = Node3D.new()
	parent.add_child(marker_root)
	marker_root.global_position = pos
	marker_root.look_at(pos + dir, Vector3.UP)

	var board_mesh = BoxMesh.new()
	board_mesh.size = Vector3(0.12, 1.0, 1.6)
	var board_mat = StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.92, 0.10, 0.10)
	var b_inst = MeshInstance3D.new()
	b_inst.mesh = board_mesh
	b_inst.material_override = board_mat
	marker_root.add_child(b_inst)
	b_inst.position = Vector3(0, 1.4, 0)

	var label = Label3D.new()
	label.text = text
	label.font_size = 64
	label.modulate = Color(1.0, 1.0, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	marker_root.add_child(label)
	label.position = Vector3(0.08, 1.4, 0)
	label.rotation = Vector3(0, PI * 0.5, 0)
	preload("res://src/tracks/scenery_collision.gd").breakaway(marker_root, 6.0)


func _build_speed_trap_gantry(mid_pos: Vector3, p2: Vector3, norm: Vector3, track_width: float, parent: Node, gantry_mat: Material) -> void:
	var layout_game = get_node_or_null("/root/GameManager")
	if layout_game and layout_game.uses_road_rules(): return
	var trap_beam = MeshInstance3D.new()
	var beam_mesh = BoxMesh.new()
	beam_mesh.size = Vector3(track_width + 4.0, 1.4, 0.8)
	trap_beam.mesh = beam_mesh
	var trap_mat = StandardMaterial3D.new()
	trap_mat.albedo_color = Color(0.08, 0.45, 0.95)
	trap_mat.emission_enabled = true
	trap_mat.emission = Color(0.08, 0.45, 0.95)
	trap_mat.emission_energy_multiplier = 0.6
	trap_beam.material_override = trap_mat
	parent.add_child(trap_beam)
	trap_beam.global_position = mid_pos + Vector3(0, 7.2, 0)
	trap_beam.look_at(p2 + Vector3(0, 7.2, 0), Vector3.UP)

	var pillar_mesh = BoxMesh.new()
	pillar_mesh.size = Vector3(0.7, 8.0, 0.7)
	var p_l = MeshInstance3D.new()
	p_l.mesh = pillar_mesh
	p_l.material_override = gantry_mat
	parent.add_child(p_l)
	p_l.global_position = mid_pos + norm * (track_width * 0.5 + 1.8) + Vector3(0, 4.0, 0)

	var p_r = MeshInstance3D.new()
	p_r.mesh = pillar_mesh
	p_r.material_override = gantry_mat
	parent.add_child(p_r)
	p_r.global_position = mid_pos - norm * (track_width * 0.5 + 1.8) + Vector3(0, 4.0, 0)

	var label = Label3D.new()
	label.text = "⚡ SPEED TRAP RADAR ⚡"
	label.font_size = 54
	label.modulate = Color(1.0, 0.95, 0.2)
	parent.add_child(label)
	label.global_position = mid_pos + Vector3(0, 7.2, 0) - (p2 - mid_pos).normalized() * 0.5
	label.look_at(mid_pos + Vector3(0, 7.2, 0) - (p2 - mid_pos).normalized() * 20.0, Vector3.UP)

func _spawn_hot_air_balloon(pos: Vector3, color1: Color, color2: Color, scale_factor: float) -> void:
	var balloon = Node3D.new()
	add_child(balloon)
	balloon.global_position = pos
	balloon.scale = Vector3.ONE * scale_factor
	balloons.append(balloon)

	var sphere = SphereMesh.new()
	sphere.radius = 7.5
	sphere.height = 18.0
	sphere.radial_segments = 24
	sphere.rings = 16
	var b_mat = StandardMaterial3D.new()
	b_mat.albedo_color = color1
	b_mat.roughness = 0.4
	var b_inst = MeshInstance3D.new()
	b_inst.mesh = sphere
	b_inst.material_override = b_mat
	balloon.add_child(b_inst)

	var stripe_mesh = TorusMesh.new()
	stripe_mesh.inner_radius = 7.4
	stripe_mesh.outer_radius = 7.7
	var stripe_mat = StandardMaterial3D.new()
	stripe_mat.albedo_color = color2
	var stripe_inst = MeshInstance3D.new()
	stripe_inst.mesh = stripe_mesh
	stripe_inst.material_override = stripe_mat
	balloon.add_child(stripe_inst)

	var basket_mesh = BoxMesh.new()
	basket_mesh.size = Vector3(2.6, 1.8, 2.6)
	var basket_mat = StandardMaterial3D.new()
	basket_mat.albedo_color = Color(0.40, 0.26, 0.15)
	var basket_inst = MeshInstance3D.new()
	basket_inst.mesh = basket_mesh
	basket_inst.material_override = basket_mat
	balloon.add_child(basket_inst)
	basket_inst.position = Vector3(0, -12.0, 0)

func _spawn_clouds() -> void:
	var cloud_mat = StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.95, 0.95, 0.98, 0.4)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.albedo_texture = UIHelpers.generate_radial_smoke_texture(128)
	cloud_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in range(20):
		var cloud = MeshInstance3D.new()
		var quad = QuadMesh.new()
		quad.size = Vector2(randf_range(80, 200), randf_range(30, 60))
		cloud.mesh = quad
		cloud.material_override = cloud_mat
		add_child(cloud)
		cloud.global_position = Vector3(
			randf_range(-1500, 1500),
			randf_range(120, 280),
			randf_range(-1500, 1500)
		)

# ══════════════════════════════════════════════════════════
# CÁC HÀM TẠO CHI TIẾT GIAO THÔNG & MÔI TRƯỜNG THỰC TẾ
# ══════════════════════════════════════════════════════════

# --- ĐÈN ĐƯỜNG CHIẾU SÁNG CAO CẤP (STREET LIGHTS) ---
func _spawn_street_light(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	var light_root = Node3D.new()
	parent.add_child(light_root)
	light_root.global_position = pos
	light_root.look_at(pos + face_dir, Vector3.UP)

	# Thân cột thép mạ kẽm cao 7.2m
	var pole_mesh = CylinderMesh.new()
	pole_mesh.top_radius = 0.10
	pole_mesh.bottom_radius = 0.16
	pole_mesh.height = 7.0
	pole_mesh.radial_segments = 10
	var pole_mat = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.35, 0.38, 0.42)
	pole_mat.metallic = 0.85
	pole_mat.roughness = 0.35
	var pole_inst = MeshInstance3D.new()
	pole_inst.mesh = pole_mesh
	pole_inst.material_override = pole_mat
	light_root.add_child(pole_inst)
	pole_inst.position = Vector3(0, 3.5, 0)

	# Cần vươn ra lòng đường (Arm)
	var arm_mesh = CylinderMesh.new()
	arm_mesh.top_radius = 0.08
	arm_mesh.bottom_radius = 0.08
	arm_mesh.height = 2.4
	arm_mesh.radial_segments = 8
	var arm_inst = MeshInstance3D.new()
	arm_inst.mesh = arm_mesh
	arm_inst.material_override = pole_mat
	light_root.add_child(arm_inst)
	arm_inst.position = Vector3(0, 6.8, 0.9)
	arm_inst.rotation = Vector3(PI * 0.35, 0, 0)

	# Hộp đèn LED phát sáng
	var lamp_mesh = BoxMesh.new()
	lamp_mesh.size = Vector3(0.35, 0.15, 0.7)
	var lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.95, 0.95, 0.9)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.95, 0.85)
	lamp_mat.emission_energy_multiplier = 3.5
	var lamp_inst = MeshInstance3D.new()
	lamp_inst.mesh = lamp_mesh
	lamp_inst.material_override = lamp_mat
	light_root.add_child(lamp_inst)
	lamp_inst.position = Vector3(0, 6.6, 1.8)

	# Ánh sáng tỏa xuống mặt đường
	var spot = SpotLight3D.new()
	spot.spot_range = 28.0
	spot.spot_angle = 55.0
	spot.light_energy = 2.2
	spot.light_color = Color(1.0, 0.96, 0.88)
	spot.shadow_enabled = false
	light_root.add_child(spot)
	spot.position = Vector3(0, 6.5, 1.8)
	spot.rotation = Vector3(-PI * 0.48, 0, 0)

# --- BIỂN BÁO GIAO THÔNG (TRAFFIC SIGNS) ---
	preload("res://src/tracks/scenery_collision.gd").solid(pole_inst)


func _spawn_traffic_sign(pos: Vector3, face_dir: Vector3, sign_type: String, parent: Node) -> void:
	var sign_root = Node3D.new()
	parent.add_child(sign_root)
	sign_root.global_position = pos
	sign_root.look_at(pos + face_dir, Vector3.UP)

	# Cột biển báo kim loại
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
	sign_root.add_child(pole)
	pole.position = Vector3(0, 1.3, 0)

	# Mặt biển báo
	var plate = MeshInstance3D.new()
	var plate_mat = StandardMaterial3D.new()
	plate_mat.roughness = 0.3

	if "speed" in sign_type:
		# Biển tròn giới hạn tốc độ (Trắng viền đỏ)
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
		sign_root.add_child(plate)

		# Viền đỏ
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
		sign_root.add_child(ring)

		# Số tốc độ
		var parts = sign_type.split("_")
		var num_text = parts[1] if parts.size() > 1 else "80"
		var rules = get_node_or_null("/root/GameManager")
		if rules and rules.uses_road_rules():
			num_text = str(int(rules.active_challenge.get("speed_limit", 80))) if rules.current_mode == rules.GameMode.CAREER else "80"
		var num_lbl = Label3D.new()
		num_lbl.text = num_text
		num_lbl.font_size = 48
		num_lbl.modulate = Color(0.08, 0.08, 0.08)
		sign_root.add_child(num_lbl)
		num_lbl.position = Vector3(0, 2.3, 0.08)
		num_lbl.rotation = Vector3(0, PI, 0)

	elif "curve" in sign_type:
		# Biển tam giác cảnh báo cua nguy hiểm (Vàng viền đỏ)
		var box = BoxMesh.new()
		box.size = Vector3(0.85, 0.85, 0.04)
		plate.mesh = box
		plate_mat.albedo_color = Color(0.95, 0.82, 0.08) # Vàng rực
		plate.material_override = plate_mat
		sign_root.add_child(plate)
		plate.position = Vector3(0, 2.3, 0.04)
		plate.rotation = Vector3(0, 0, PI * 0.25)

		var curve_lbl = Label3D.new()
		curve_lbl.text = "⚡ CUA GẮT" if "left" in sign_type else "CUA GẮT ⚡"
		curve_lbl.font_size = 28
		curve_lbl.modulate = Color(0.08, 0.08, 0.08)
		sign_root.add_child(curve_lbl)
		curve_lbl.position = Vector3(0, 2.3, 0.08)
		curve_lbl.rotation = Vector3(0, PI, 0)

# --- CÔNG TRÌNH NHÀ PHỐ / BIỆT THỰ VEN ĐƯỜNG (_spawn_building) ---
	preload("res://src/tracks/scenery_collision.gd").breakaway(sign_root)


func _spawn_building(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	pos = preload("res://src/tracks/road_surface.gd").grounded(self, pos)
	var b_root = StaticBody3D.new()
	b_root.name = "RoadsideBuilding"
	parent.add_child(b_root)
	b_root.global_position = pos
	b_root.look_at(pos + face_dir, Vector3.UP)

	# Khối nhà chính 2 tầng
	var body_mesh = BoxMesh.new()
	var w = randf_range(11.0, 15.0)
	var h = randf_range(7.0, 9.5)
	var d = randf_range(10.0, 14.0)
	body_mesh.size = Vector3(w, h, d)
	var wall_mat = ShaderMaterial.new()
	wall_mat.shader = preload("res://src/tracks/facade.gdshader")
	var colors = [Color(0.92, 0.90, 0.86), Color(0.85, 0.85, 0.88), Color(0.82, 0.78, 0.72), Color(0.35, 0.38, 0.42)]
	wall_mat.set_shader_parameter("plaster", colors[randi() % colors.size()])
	var body_inst = MeshInstance3D.new()
	body_inst.mesh = body_mesh
	body_inst.material_override = wall_mat
	b_root.add_child(body_inst)
	body_inst.position = Vector3(0, h * 0.5, 0)
	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = body_mesh.size
	wall_collision.shape = wall_shape
	wall_collision.position = body_inst.position
	b_root.add_child(wall_collision)

	# Mái nhà dốc
	var roof_mesh = BoxMesh.new()
	roof_mesh.size = Vector3(w + 1.2, 0.5, d + 1.2)
	var roof_mat = StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.22, 0.24, 0.26)
	roof_mat.roughness = 0.6
	var roof_inst = MeshInstance3D.new()
	roof_inst.mesh = roof_mesh
	roof_inst.material_override = roof_mat
	b_root.add_child(roof_inst)
	roof_inst.position = Vector3(0, h + 0.25, 0)

	# Cửa kính lớn phản quang
	var glass_mesh = BoxMesh.new()
	glass_mesh.size = Vector3(w * 0.65, h * 0.35, 0.15)
	var glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.12, 0.22, 0.35, 0.9)
	glass_mat.metallic = 0.9
	glass_mat.roughness = 0.08
	var glass_inst = MeshInstance3D.new()
	glass_inst.mesh = glass_mesh
	glass_inst.material_override = glass_mat
	b_root.add_child(glass_inst)
	glass_inst.position = Vector3(0, h * 0.6, d * 0.5 + 0.08)

	# Đèn hiên trước cửa nhà
	var porch_light = OmniLight3D.new()
	porch_light.light_color = Color(1.0, 0.85, 0.6)
	porch_light.light_energy = 1.8
	porch_light.omni_range = 14.0
	b_root.add_child(porch_light)
	porch_light.position = Vector3(0, 3.2, d * 0.5 + 1.2)

# --- TRẠM XĂNG VEN ĐƯỜNG (_spawn_gas_station) ---
func _spawn_gas_station(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	var station = StaticBody3D.new()
	parent.add_child(station)
	station.global_position = pos
	station.look_at(pos + face_dir, Vector3.UP)

	# 1. Mặt bằng Bê tông Lối vào & Bãi Đỗ Trạm Xăng (Seamless Concrete Apron Platform)
	# Dày 0.6m, rộng 40m x 32m nối phẳng hoàn toàn từ mép đường vào tận bốt xăng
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
	apron_col.set_meta("road_surface", true)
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
	can_mat.albedo_color = Color(0.92, 0.15, 0.15) # Đỏ rực Festival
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

			# Collider cho cột thép
			var col_shape = CollisionShape3D.new()
			var cyl_s = CylinderShape3D.new()
			cyl_s.radius = 0.45
			cyl_s.height = 6.0
			col_shape.shape = cyl_s
			station.add_child(col_shape)
			col_shape.position = Vector3(px, 3.0, pz)

	# 4 Cây Bơm Xăng Điện Tử Hiện Đại (Electronic Fuel Dispensers)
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

			# Màn hình hiển thị số lít & giá tiền
			var meter_screen = MeshInstance3D.new()
			var m_box = BoxMesh.new()
			m_box.size = Vector3(0.9, 0.45, 0.92)
			meter_screen.mesh = m_box
			meter_screen.material_override = meter_mat
			station.add_child(meter_screen)
			meter_screen.position = Vector3(px, 1.75, pz)

			# Chữ giá xăng
			var p_lbl = Label3D.new()
			p_lbl.text = "RON 95\n24.500đ"
			p_lbl.font_size = 28
			p_lbl.modulate = Color(1.0, 1.0, 1.0)
			station.add_child(p_lbl)
			p_lbl.position = Vector3(px, 1.75, pz + 0.48)

			# Collider cho trụ bơm
			var p_col = CollisionShape3D.new()
			var p_shape = BoxShape3D.new()
			p_shape.size = Vector3(1.4, 2.4, 0.9)
			p_col.shape = p_shape
			station.add_child(p_col)
			p_col.position = Vector3(px, 1.2, pz)

	# Cửa Hàng Tiện Lợi 24/7 (Mart Convenience Building)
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

	# Kính mặt tiền cửa hàng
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

	# Biển hiệu Trạm Xăng Festival phát sáng lớn
	var sign_lbl = Label3D.new()
	sign_lbl.text = "⛽ TRẠM XĂNG FESTIVAL 24/7 - SHELL V-POWER ⛽"
	sign_lbl.font_size = 54
	sign_lbl.modulate = Color(1.0, 0.92, 0.1)
	station.add_child(sign_lbl)
	sign_lbl.position = Vector3(0, 6.2, 7.1)
	sign_lbl.rotation = Vector3(0, PI, 0)

	# Đèn trần PBR chiếu sáng bốt xăng rực rỡ ban đêm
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

# --- XE Ô TÔ ĐỖ VEN ĐƯỜNG (_spawn_parked_car) ---
func _spawn_parked_car(pos: Vector3, face_dir: Vector3, parent: Node) -> void:
	var car_root = Node3D.new()
	parent.add_child(car_root)
	car_root.global_position = pos
	car_root.look_at(pos + face_dir, Vector3.UP)
	preload("res://src/tracks/scenery_collision.gd").box(car_root, Vector3(1.9, 1.35, 4.5), Vector3(0, 0.75, 0))

	# Thân xe
	var car_colors = [Color(0.85, 0.1, 0.1), Color(0.12, 0.35, 0.75), Color(0.92, 0.92, 0.95), Color(0.15, 0.15, 0.18), Color(0.65, 0.68, 0.72)]
	var body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = car_colors[randi() % car_colors.size()]
	body_mat.metallic = 0.8
	body_mat.roughness = 0.25

	var body_inst = MeshInstance3D.new()
	var b_box = BoxMesh.new()
	b_box.size = Vector3(1.8, 0.7, 4.2)
	body_inst.mesh = b_box
	body_inst.material_override = body_mat
	car_root.add_child(body_inst)
	body_inst.position = Vector3(0, 0.55, 0)

	# Buồng lái kính cabin
	var cabin = MeshInstance3D.new()
	var c_box = BoxMesh.new()
	c_box.size = Vector3(1.5, 0.6, 2.2)
	var glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.1, 0.12, 0.15)
	glass_mat.metallic = 0.95
	glass_mat.roughness = 0.1
	cabin.mesh = c_box
	cabin.material_override = glass_mat
	car_root.add_child(cabin)
	cabin.position = Vector3(0, 1.15, -0.2)

	# 4 Bánh xe
	var wheel_mat = StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.15, 0.15, 0.15)
	var w_cyl = CylinderMesh.new()
	w_cyl.top_radius = 0.34
	w_cyl.bottom_radius = 0.34
	w_cyl.height = 0.25
	w_cyl.radial_segments = 12
	for wx in [-0.95, 0.95]:
		for wz in [-1.3, 1.3]:
			var wh = MeshInstance3D.new()
			wh.mesh = w_cyl
			wh.material_override = wheel_mat
			car_root.add_child(wh)
			wh.position = Vector3(wx, 0.34, wz)
			wh.rotation = Vector3(0, 0, PI * 0.5)

# --- BỤI HOA DẠI SẶC SỠ VEN ĐƯỜNG (_spawn_wildflower) ---
func _spawn_wildflower(pos: Vector3, parent: Node) -> void:
	var flower = MeshInstance3D.new()
	var quad = QuadMesh.new()
	quad.size = Vector2(randf_range(0.4, 0.7), randf_range(0.4, 0.7))
	var flower_colors = [Color(0.95, 0.85, 0.1), Color(0.92, 0.2, 0.3), Color(0.7, 0.2, 0.9), Color(0.95, 0.95, 0.98)]
	var mat = StandardMaterial3D.new()
	mat.albedo_color = flower_colors[randi() % flower_colors.size()]
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flower.mesh = quad
	flower.material_override = mat
	parent.add_child(flower)
	flower.global_position = pos + Vector3(0, 0.25, 0)
