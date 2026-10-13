extends "res://src/test_physics_regressions.gd"
const SceneryCollision = preload("res://src/tracks/scenery_collision.gd")

func run() -> void:
	for speed in [12.0, 100.0]:
		await setup()
		var scenery := RoadsideScenery.new()
		world.add_child(scenery)
		scenery._house(Vector3(0, 0, 9), Vector3.BACK)
		car.linear_velocity = Vector3.BACK * speed / 3.6
		await frames(230)
		print("[SCENERY] house speed=", speed, " health=", car.vehicle_health, " z=", car.position.z)
		check(car.position.z < 5.5, "solid house stops car")
		check(car.vehicle_health < 100 and car.vehicle_health > 85 if speed < 20 else car.is_wrecked, "house impact severity")
		await cleanup()
	await setup()
	var prop_root := Node3D.new()
	world.add_child(prop_root)
	prop_root.position = Vector3(0, 0, 6)
	var mesh := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(1, 1.2, 0.15)
	mesh.mesh = block
	mesh.position.y = 0.6
	prop_root.add_child(mesh)
	var prop := SceneryCollision.breakaway(prop_root, 18.0)
	var origin := prop.global_position
	car.linear_velocity = Vector3.BACK * 50.0 / 3.6
	await frames(150)
	print("[SCENERY] sign health=", car.vehicle_health, " displacement=", prop.global_position.distance_to(origin))
	check(not prop.freeze and prop.global_position.distance_to(origin) > 1.0, "light prop physically knocked away")
	check(car.vehicle_health > 90 and car.vehicle_health < 100, "light prop causes small nonzero damage")
	await cleanup()
	await setup()
	var scenery := RoadsideScenery.new()
	world.add_child(scenery)
	scenery._tree(Vector3(0, 0, 6), 6.0)
	scenery._flush_batches()
	car.linear_velocity = Vector3.BACK * 50.0 / 3.6
	await frames(150)
	check(car.vehicle_health < 95 and car.position.z < 6, "batched tree trunk blocks and damages car")
	await cleanup()
	for track_name in ["race_circuit", "coastal_track"]:
		var track = load("res://src/tracks/%s.tscn" % track_name).instantiate()
		root.add_child(track)
		track.set_process(false)
		await frames(2)
		check(get_nodes_in_group("solid_scenery").size() > 50, track_name + " solid scenery coverage")
		check(get_nodes_in_group("movable_scenery").size() >= 4, track_name + " breakaway signs present")
		print("[SCENERY] ", track_name, " fixed=", get_nodes_in_group("solid_scenery").size(), " movable=", get_nodes_in_group("movable_scenery").size())
		track.queue_free()
		await process_frame
		await frames(2)
	print("[SCENERY] COMPLETE errors=", errors)
	quit(1 if errors else 0)
