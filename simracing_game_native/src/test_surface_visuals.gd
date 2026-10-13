extends SceneTree
var errors := 0
var checks := 0
var output := "D:/project/simracing/reports/surface_0_3_1"

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("[SURFACE FAIL] " + label)

func _init() -> void:
	call_deferred("run")

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): output = arg.trim_prefix("--capture-dir=")
	if RenderingServer.get_rendering_device() == null:
		output += "/compatibility"
	DirAccess.make_dir_recursive_absolute(output)
	var crown = preload("res://src/tracks/foliage_geometry.gd").crown()
	check(crown.get_faces().size() > 5000, "leaf geometry replaces solid sphere crowns")
	check(crown == preload("res://src/tracks/foliage_geometry.gd").crown(), "foliage geometry shared across trees")
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var authored := StandardMaterial3D.new()
	authored.albedo_color = Color.GREEN
	mesh.material_override = authored
	VehicleAppearance.apply(mesh, Color.RED)
	check(mesh.material_override == authored, "preserve whole-mesh authored material")
	mesh.material_override = null
	mesh.set_surface_override_material(0, authored)
	VehicleAppearance.apply(mesh, Color.RED)
	check(mesh.get_active_material(0) == authored, "preserve surface authored material")
	mesh.set_surface_override_material(0, null)
	mesh.name = "wheel_rim"
	VehicleAppearance.apply(mesh, Color.RED)
	check(mesh.get_active_material(0).metallic > 0.8, "wheel rim is metal, not rubber")
	mesh.set_surface_override_material(0, null)
	mesh.name = "front_tyre"
	VehicleAppearance.apply(mesh, Color.RED)
	check(mesh.get_active_material(0).roughness > 0.8, "tyre fallback stays rubber")
	mesh.free()
	seed(7)
	var gm = root.get_node("GameManager")
	gm.current_mode = gm.GameMode.FREE_DRIVE
	gm.selected_car = "mercedes"
	gm.selected_weather = "clear"
	for track_name in ["coastal_track", "race_circuit"]:
		var track = load("res://src/tracks/%s.tscn" % track_name).instantiate()
		root.add_child(track)
		if track_name == "race_circuit":
			var ridge = track.get_node_or_null("DistantRidges")
			check(ridge != null and ridge.get_child_count() > 0, "distant terrain has collision")
		track.process_mode = Node.PROCESS_MODE_DISABLED
		track.network_manager.set_process(false)
		track.car.freeze = true
		track.camera.mode = 0
		key(KEY_C, true)
		track.camera._process(0.016)
		check(track.camera.mode == 0, "clutch C must not change camera")
		key(KEY_C, false)
		key(KEY_V, true)
		track.camera._process(0.016)
		check(track.camera.mode == 1, "V cycles camera")
		key(KEY_V, false)
		track.car.set_cockpit_view_active(false)
		check(track.get_node_or_null("ContinuousRoadSurface/ContinuousAsphalt") != null, "continuous visual road")
		track.hud.hide()
		var cam := Camera3D.new()
		track.add_child(cam)
		cam.fov = 60
		cam.global_position = track.car.global_position + track.car.global_basis * Vector3(5, 2.6, 7)
		cam.look_at(track.car.global_position + Vector3.UP * 0.8)
		cam.current = true
		var weather: WeatherSystem = track.weather_system
		check(weather.road_material != null, track_name + " binds asphalt")
		for mode in ["clear", "rain", "night"]:
			weather.set_weather(mode)
			weather._process(6.0)
			check(is_equal_approx(weather.road_wetness, 1.0 if mode == "rain" else 0.0), track_name + " wetness " + mode)
			check(weather.world_environment.environment.ssr_enabled == (RenderingServer.get_rendering_device() != null), "backend-specific reflections (Forward+ / Compatibility)")
			for frame in 35:
				await process_frame
			RenderingServer.force_draw()
			var path := output.path_join(track_name + "_" + mode + ".png")
			check(root.get_texture().get_image().save_png(path) == OK, "capture " + mode)
		weather.set_weather("clear")
		check(weather.sun.light_energy > 1.0 and not weather.rain.emitting, "clear restores lighting/rain state")
		track.queue_free()
		await create_timer(0.6).timeout
	print("[SURFACE TEST] checks=", checks, " errors=", errors)
	quit(0 if errors == 0 else 1)
