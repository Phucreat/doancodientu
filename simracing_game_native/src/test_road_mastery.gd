extends SceneTree

var errors := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		errors += 1

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var gm = root.get_node("GameManager")
	var mission: Dictionary = gm.career_challenges[0]
	var result := {"mission_completed": true, "manual_launch": true, "health": 100.0, "harsh_brakes": 0, "violations": 0, "overspeed_seconds": 0.0, "mode": 1}
	check(DriveEvaluation.evaluate(result, mission).stars == 3, "Clean manual launch should earn 3 stars")
	result.manual_launch = false
	check(DriveEvaluation.evaluate(result, mission).stars == 0, "Automatic launch must fail manual lesson")
	result.manual_launch = true
	result.mission_completed = false
	result.top_speed = 300.0
	check(DriveEvaluation.evaluate(result, mission).credits == 0, "Speed must not reward an unfinished mission")
	result.mission_completed = true
	result.resets = 1
	check(not DriveEvaluation.evaluate(result, mission).passed, "Reset must invalidate lesson")
	result.resets = 0
	var before: int = DriveEvaluation.evaluate(result, mission).credits
	result.top_speed = 20.0
	check(DriveEvaluation.evaluate(result, mission).credits == before, "Credits must not depend on peak speed")
	var road: Dictionary = gm.career_challenges[1]
	result.harsh_brakes = 4
	check(DriveEvaluation.evaluate(result, road).stars == 2, "Harsh braking should lose comfort star")
	result.laps_completed = 0
	result.target_laps = 1
	check(not DriveEvaluation.evaluate(result, gm.career_challenges[3]).passed, "Unfinished race must fail")

	# Load both real tracks, exercising mode policy, cockpit construction and session integration.
	for track_name in ["coastal_track", "race_circuit"]:
		gm.current_mode = gm.GameMode.QUICK_RACE
		gm.active_challenge = {}
		gm.selected_car = "mercedes"
		var scene = load("res://src/tracks/%s.tscn" % track_name).instantiate()
		root.add_child(scene)
		await process_frame
		await physics_frame
		check(scene.get_node_or_null("RoadsideScenery") != null, "Track needs roadside scenery")
		check(scene.get_node_or_null("ContinuousRoadSurface") != null, "Road needs a continuous collision surface")
		var max_grade := 0.0
		for i in range(scene.track_points.size()):
			var segment: Vector3 = scene.track_points[(i + 1) % scene.track_points.size()] - scene.track_points[i]
			max_grade = maxf(max_grade, absf(segment.y) / maxf(0.1, Vector2(segment.x, segment.z).length()))
		check(max_grade < 0.2, "Road elevation must not jump into a vertical step")
		print("[MAP PHYSICS] ", track_name, " maximum grade=", max_grade)
		var houses: Array[Node] = scene.find_children("*", "StaticBody3D", true, false)
		var checked_houses := 0
		for house in houses:
			if not str(house.name).begins_with("VillageHouse") and not str(house.name).begins_with("RoadsideBuilding"): continue
			var query := PhysicsRayQueryParameters3D.create(house.global_transform * Vector3(-18, 2, 0), house.global_transform * Vector3(0, 2, 0))
			var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(query)
			check(not hit.is_empty(), "Visible house needs a solid wall collider")
			checked_houses += 1
		check(checked_houses > 0, "Map physics test must examine real houses")
		print("[MAP PHYSICS] checked house colliders=", checked_houses)
		if track_name == "coastal_track":
			var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
			var land := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(800, 20, 600), Vector3(800, -10, 600)))
			check(not land.is_empty(), "Coastal land needs a physical surface")
			var sea := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(800, 20, -800), Vector3(800, -10, -800)))
			check(sea.is_empty(), "Ocean must not have an invisible ground plane")
		var traffic = scene.get_node("TrafficManager")
		check(traffic.traffic_vehicles.is_empty(), "Closed track must have no civilian traffic")
		check(not traffic.traffic_system.enabled, "Closed track must not issue fines")
		check(scene.car.speed_needle != null, "New cockpit must have animated gauges")
		var meshes: Array[Node] = scene.car.get_node("ModelInstance").find_children("*", "MeshInstance3D", true, false)
		check(not meshes.is_empty(), "CAD model must contain meshes")
		if not meshes.is_empty():
			var paint: Material = meshes[0].get_surface_override_material(0)
			check(paint is StandardMaterial3D and paint.albedo_color != Color.WHITE, "Untextured CAD must receive paint, not the default white material")
		check(scene.car.global_basis.z.dot(scene.start_line_dir) > 0.99, "Player must spawn facing the route")
		scene.free()
		await process_frame

	gm.current_mode = gm.GameMode.CAREER
	gm.active_challenge = mission
	var practice = load("res://src/tracks/coastal_track.tscn").instantiate()
	root.add_child(practice)
	await process_frame
	var session: DriveSession = practice.drive_session
	check(practice.get_node("TrafficManager").traffic_vehicles.is_empty(), "First lesson must have an empty road")
	check(session._marker != null, "Distance lesson needs a visible destination")
	practice.car.activate_race()
	practice.car.freeze = true
	session.set_physics_process(false)
	# Move along the actual route in small increments; no shortcut/teleport completion.
	for meters in range(2, 182, 2):
		practice.car.global_position = session._point_at_distance(float(meters) + session._start_progress) + Vector3.UP * 0.4
		practice.car.speed_kmh = 25.0
		session._physics_process(0.25)
	check(session.route_progress > 165.0, "Sequential route progress should reach destination")
	check(not session.completed, "Driving through destination must not finish before stopping")
	# Avoid scene transition here; check stopping timer immediately before completion.
	practice.car.speed_kmh = 0.0
	session._physics_process(1.0)
	check(session._stop_seconds > 0.9, "Stopping at destination should start hold timer")
	check(not session.completed, "Destination requires 2 seconds stopped")
	session._physics_process(1.1)
	check(session.completed, "Two seconds at destination must complete the mission")
	check(bool(gm.last_race_results.get("mission_completed", false)), "Results must receive mission completion")
	practice.free()
	await process_frame
	print("ROAD MASTERY TESTS: %d failures" % errors)
	quit(1 if errors else 0)
