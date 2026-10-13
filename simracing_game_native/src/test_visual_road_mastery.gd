extends SceneTree

func _init() -> void:
	call_deferred("run")

func run() -> void:
	seed(7)
	var gm = root.get_node("GameManager")
	gm.current_mode = gm.GameMode.FREE_DRIVE
	gm.selected_car = "mercedes"
	gm.selected_weather = "clear"
	var scene = load("res://src/tracks/coastal_track.tscn").instantiate()
	root.add_child(scene)
	if scene.drive_session == null:
		push_error("Track setup did not complete")
		quit(1)
		return
	for i in range(90): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://road_mastery_cockpit.png")
	scene.camera.mode = 1
	for i in range(60): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://road_mastery_exterior.png")
	var audi = load("res://assets/models/audi_a4_traffic.glb").instantiate()
	scene.add_child(audi)
	audi.global_position = scene.car.global_position + scene.car.global_basis.z * 12.0
	audi.rotation.y = scene.car.rotation.y
	var asset_camera := Camera3D.new()
	scene.add_child(asset_camera)
	asset_camera.global_position = audi.global_position + audi.basis * Vector3(5.5, 2.5, 6)
	asset_camera.look_at(audi.global_position + Vector3.UP * 0.8)
	asset_camera.current = true
	scene.hud.hide()
	for i in range(8): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://road_mastery_audi.png")
	asset_camera.global_position = Vector3(150, 22, -220)
	asset_camera.look_at(Vector3(0, 0, -430))
	for i in range(8): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://road_mastery_coast.png")
	scene.free()
	gm.last_race_results = {"car_name": "Mercedes-Benz W210", "track_name": "Ven biển", "total_time": 42.0,
		"best_lap": 0.0, "health": 100.0, "distance_km": 0.18, "mission_completed": true,
		"manual_launch": true, "challenge": gm.career_challenges[0]}
	gm.last_race_results["rewards"] = DriveEvaluation.evaluate(gm.last_race_results, gm.career_challenges[0])
	var results = load("res://src/ui/race_results.tscn").instantiate()
	root.add_child(results)
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://road_mastery_results.png")
	results.free()
	print("VISUAL PASS: cockpit and exterior captured")
	quit(0)
