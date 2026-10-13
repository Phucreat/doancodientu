extends SceneTree
var output := "D:/project/simracing/reports/cockpit_0_3_2"
var errors := 0

class FixedTraffic extends TrafficVehicle:
	var chosen_type := 0
	func _choose_random_type() -> void:
		vehicle_type = chosen_type

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error("[VISIBILITY FAIL] " + message)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	var ground_fixture := Node3D.new()
	ground_fixture.set_meta("road_ground_faces", PackedVector3Array([Vector3(0, 5, 0), Vector3(10, 5, 0), Vector3(0, 5, 10)]))
	var surface = preload("res://src/tracks/road_surface.gd")
	check(is_equal_approx(surface.grounded(ground_fixture, Vector3(2, 99, 2)).y, 5.0), "scenery uses triangle height instead of spawn height")
	check(is_zero_approx(surface.grounded(ground_fixture, Vector3(30, 99, 30)).y), "scenery outside embankment uses ground plane")
	ground_fixture.free()
	seed(7)
	var gm = root.get_node("GameManager")
	gm.current_mode = gm.GameMode.FREE_DRIVE
	gm.selected_car = "mercedes"
	gm.selected_weather = "clear"
	for model_name in ["ferrari_f40", "mercedes_w210", "bugatti_centodieci"]:
		var vehicle = load("res://src/vehicles/%s.tscn" % model_name).instantiate()
		root.add_child(vehicle)
		vehicle.freeze = true
		vehicle.set_physics_process(false)
		var model: Node3D = vehicle.get_node("ModelInstance")
		var bounds: AABB = model.transform * preload("res://src/vehicles/model_dimensions.gd").local_bounds(model)
		print("[PLAYER BOUNDS] ", model_name, " ", bounds)
		check(bounds.size.x < 3.0 and bounds.size.y < 2.5 and bounds.size.z < 6.0, "player CAD fits car dimensions: " + model_name)
		vehicle.free()
	var track = load("res://src/tracks/race_circuit.tscn").instantiate()
	root.add_child(track)
	track.process_mode = Node.PROCESS_MODE_DISABLED
	track.network_manager.set_process(false)
	track.car.freeze = true
	var car: CarBase = track.car
	var camera: CarCamera = track.camera
	# Exercise every import, never rely on random traffic to cover oversized CAD.
	for kind in TrafficVehicle.VehicleType.size():
		var actor := FixedTraffic.new()
		actor.chosen_type = kind
		track.add_child(actor)
		actor.position = Vector3(kind * 6.0, 1.0, 20.0)
	for actor in get_nodes_in_group("traffic_vehicles"):
		var bounds := AABB()
		var first := true
		for mesh in actor.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null: continue
			var world_bounds: AABB = mesh.global_transform * mesh.get_aabb()
			bounds = world_bounds if first else bounds.merge(world_bounds)
			first = false
		print("[TRAFFIC BOUNDS] ", actor.vehicle_type, " ", bounds.size)
		check(bounds.size.length() < 12.0, "traffic model must fit vehicle scale")
	camera.global_position = Vector3(12, 7, 8)
	camera.look_at(Vector3(12, 1, 20))
	await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(output.path_join("traffic_lineup.png"))
	# Route teleport samples must not start inside a parked traffic actor.
	for actor in get_nodes_in_group("traffic_vehicles"):
		actor.free()
	for index in [0, 40, 80, 120, 160, 200, 240, 280]:
		var direction: Vector3 = (track.track_points[(index + 1) % track.track_points.size()] - track.track_points[index]).normalized()
		car.global_position = track.track_points[index] + direction.cross(Vector3.UP) * 2.8 + Vector3.UP * 0.5
		car.look_at(car.global_position + direction, Vector3.UP, true)
		camera.mode = 0
		for frame in 30:
			camera._process(1.0 / 60.0)
			await process_frame
		track.hud._process(0.016)
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png(output.path_join("after_%03d.png" % index))
		# Log nearby oversized visual bounds, including non-colliding imported meshes.
		for node in track.find_children("*", "MeshInstance3D", true, false):
			if not node.is_visible_in_tree() or node.mesh == null: continue
			var bounds: AABB = node.global_transform * node.get_aabb()
			if bounds.grow(3.0).has_point(camera.global_position) and bounds.size.length() > 10.0:
				print("[CAMERA BOUNDS] index=", index, " mesh=", node.get_path(), " bounds=", bounds)
	for delta in [0.00833, 0.01667, 0.0333, 0.1, 0.25]:
		car.global_position += car.global_basis.z * 10.0
		camera._process(delta)
		var seat := car.global_position - car.global_basis.x * 0.35 + car.global_basis.y * 1.12 - car.global_basis.z * 0.32
		check(camera.global_position.distance_to(seat) < 0.00001, "stationary cockpit stays exactly at seat after teleport, even with low FPS")
		check(not car.get_node("ModelInstance").visible, "own CAD shell hidden in cockpit")
	track.queue_free()
	await create_timer(0.5).timeout
	print("[COCKPIT CAPTURE] errors=", errors)
	quit(0 if errors == 0 else 1)
