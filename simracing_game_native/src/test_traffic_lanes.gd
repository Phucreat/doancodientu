extends SceneTree

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var route: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0, 100), Vector3(100, 0, 100), Vector3(100, 0, 0)]
	var reverse: Array[Vector3] = route.duplicate()
	reverse.reverse()
	var forward_car := TrafficVehicle.new()
	var reverse_car := TrafficVehicle.new()
	root.add_child(forward_car)
	root.add_child(reverse_car)
	forward_car.set_physics_process(false)
	reverse_car.set_physics_process(false)
	forward_car.set_waypoints(route, 0, 2.8)
	reverse_car.set_waypoints(reverse, 2, 2.8)
	assert(forward_car.position.x < 0.0, "Forward traffic must stay to its right")
	assert(reverse_car.position.x > 0.0, "Opposing traffic must use the other lane")
	assert(forward_car.basis.z.dot(reverse_car.basis.z) < -0.99, "Opposing routes must face opposite ways")
	assert(forward_car.current_wp_idx == 1, "Spawn must target the next waypoint")
	assert(forward_car.raycast_front.shape is BoxShape3D, "Sensors must cover the car width")
	# A stopped vehicle must be detected early enough for highway braking.
	var obstacle := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.4, 4.5)
	collision.shape = box
	obstacle.add_child(collision)
	root.add_child(obstacle)
	obstacle.position = forward_car.position + Vector3(0, 0.7, 22)
	await physics_frame
	forward_car.current_speed_kmh = 70
	forward_car._physics_process(1.0 / 60.0)
	assert(forward_car.is_braking, "Traffic must brake before reaching a stopped car")
	assert(forward_car.current_speed_kmh < 70)
	print("PASS: opposing lanes, spawn heading, next waypoint, wide sensor and stopping distance")
	quit(0)
