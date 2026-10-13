extends SceneTree

# Audit isolated game objects. No profile writes, firmware or motor connection.
# Reproduced findings are NOT passing product acceptance tests.
var observations := {}

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var net := NetworkManager.new()
	world.add_child(net)
	net.udp.close()
	net.set_process(false)
	var car: CarBase = load("res://src/vehicles/ferrari_f40.tscn").instantiate()
	world.add_child(car)
	car.set_physics_process(false)
	car.freeze = true
	car.network = net
	net._auto_shift_car = car
	car.position = Vector3(0, 1, 100)
	var initial_position := car.position
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await process_frame
	net.update_from_keyboard(0.016)
	var requested_gear := net.gear
	car._physics_process(0.016)
	observations["QA01_reverse_also_rescues"] = {
		"reproduced": requested_gear == 6 and car.position.distance_to(initial_position) > 50,
		"requested_gear": requested_gear, "teleport_distance_m": car.position.distance_to(initial_position)}
	var release := InputEventKey.new()
	release.keycode = KEY_R
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await process_frame
	car.race_active = true
	car.lap_count = 1
	car.lap_cooldown = 0
	car.lap_distance_traveled = 220
	car.prev_car_pos = Vector3(0, 1, -1)
	car.position = Vector3(0, 1, 1)
	car.check_start_line_crossing(Vector3.ZERO, Vector3.BACK)
	observations["QA02_lap_without_full_route"] = {
		"reproduced": car.lap_count == 2, "lap_count": car.lap_count,
		"method": "Isolated lap-state probe: 220m arbitrary travel and finish-line crossing; no route checkpoints."}
	net.is_hardware_connected = true
	net.last_packet_time = Time.get_ticks_msec() / 1000.0 - 1.0
	net.throttle = 1.0
	net.brake = 0.0
	net.remote_ip = ""
	net._process(0.016)
	var first_brake := net.brake
	for i in range(20): net._process(0.016)
	observations["QA03_disconnect_brake_not_latched"] = {
		"reproduced": not net.is_hardware_connected and net.brake == 0.0,
		"first_frame_brake": first_brake, "brake_after_336ms": net.brake,
		"throttle_after_disconnect": net.throttle,
		"scope": "Software fallback only; not a physical motor-force test."}
	print("[BA_QA_PROBES] ", JSON.stringify(observations))
	world.queue_free()
	await process_frame
	quit(0)
