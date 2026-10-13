extends SceneTree
var errors := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error("[ROUTE FAIL] " + message)

func run() -> void:
	await process_frame
	# Free Drive avoids countdown/results/profile writes. Gate checks are explicit below.
	root.get_node("GameManager").current_mode = GameManagerClass.GameMode.FREE_DRIVE
	for track_name in ["coastal_track", "race_circuit"]:
		var track = load("res://src/tracks/%s.tscn" % track_name).instantiate()
		root.add_child(track)
		track.process_mode = Node.PROCESS_MODE_DISABLED
		# Allow asynchronous procedural textures to finish before disposing a whole scene.
		await create_timer(0.5).timeout
		var car: CarBase = track.car
		car.freeze = true
		var route: Array[Vector3] = track.track_points
		check(car.lap_route.points.size() == route.size(), track_name + " configures actual route")
		car.activate_race()
		var start: Vector3 = track.start_line_pos
		var direction: Vector3 = track.start_line_dir
		car.prev_car_pos = start - direction
		car.global_position = start + direction
		car.lap_distance_traveled = 250
		car.check_start_line_crossing(start, direction)
		check(car.lap_count == 1, track_name + " rejects short loop")
		# Follow the complete center line continuously in 1m steps; no force-set checkpoint index.
		car.prev_car_pos = start + direction
		var targets: Array[Vector3] = []
		for i in range(1, route.size()):
			targets.append(route[i])
		targets.append(route[0])
		targets.append(start + direction)
		for target in targets:
			var previous := car.prev_car_pos
			var steps := maxi(1, ceili(previous.distance_to(target)))
			for step in range(1, steps + 1):
				car.global_position = previous.lerp(target, float(step) / steps)
				car.current_lap_time += 0.1
				car.check_start_line_crossing(start, direction)
		check(car.lap_count == 2, track_name + " completes real route in order")
		check(car.best_lap_time < 9999.0, track_name + " records valid lap")
		print("[ROUTE] ", track_name, " points=", route.size(), " lap_count=", car.lap_count)
		track.queue_free()
		await create_timer(0.5).timeout
	print("[ROUTE TEST] errors=", errors)
	quit(0 if errors == 0 else 1)
