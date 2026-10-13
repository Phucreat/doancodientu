extends SceneTree
const SafeSave = preload("res://src/core/safe_save.gd")
const LapRoute = preload("res://src/core/lap_route.gd")
var errors := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("[FOUNDATION FAIL] " + message)

func _init() -> void:
	call_deferred("run")

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func packet(stamp: int, gas := 0, brake_value := 4095, gear_value := 0) -> PackedByteArray:
	var p := PackedByteArray()
	p.resize(28)
	p.encode_u16(0, 0x5349)
	p.encode_u16(2, 2)
	p.encode_u32(4, stamp)
	p.encode_u16(12, gas)
	p.encode_u16(14, brake_value)
	p[18] = gear_value
	p.encode_u16(21, 2048)
	p.encode_u16(23, 2048)
	return p

func run() -> void:
	await process_frame
	var net := NetworkManager.new()
	root.add_child(net)
	net.set_process(false)
	net._window_focused = true
	# Only loopback: these tests never contact a physical rig.
	var receiver := PacketPeerUDP.new()
	check(receiver.bind(19002, "127.0.0.1") == OK, "loopback receiver")
	check(net.accept_packet(packet(1), "127.0.0.1", 19002), "valid first frame")
	net.last_packet_time -= 1.0
	key(KEY_W, true)
	for i in 60:
		net._process(1.0 / 60.0)
	check(net.control_hold and net.brake == 1.0 and net.throttle == 0.0 and net.gear == 0, "timeout stays latched despite keyboard throttle after one second")
	check(not net.resume_controls(true), "held keyboard accelerator cannot resume")
	key(KEY_W, false)
	check(net.accept_packet(packet(2, 4095, 0, 1), "127.0.0.1", 19002), "unsafe reconnect accepted for telemetry")
	check(net.control_hold and net.throttle == 0.0 and not net.resume_controls(false), "held hardware accelerator does not rearm")
	check(net.accept_packet(packet(3), "127.0.0.1", 19002), "safe reconnect frame")
	check(net.control_hold and net.reconnect_ready, "safe frame still requires confirmation")
	check(net.resume_controls(false), "neutral, brake, released accelerator allow confirmation")
	check(net.throttle == 0.0 and net.brake == 1.0, "confirmation does not replay stale controls")
	net.accept_packet(packet(4), "127.0.0.1", 19002)
	# Driving keys cannot overwrite a live hardware frame.
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_C, KEY_SPACE, KEY_ENTER, KEY_R, KEY_M, KEY_H, KEY_L, KEY_Q, KEY_E, KEY_Z, KEY_F10]:
		key(code, true)
	net._process(0.016)
	check(not net.control_hold and net.gear == 0 and net.throttle == 0 and net.steer == 0 and net.clutch == 0 and not net.engine_start and not net.horn and not net.hazard, "driving keys cannot override connected hardware")
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_C, KEY_SPACE, KEY_ENTER, KEY_R, KEY_M, KEY_H, KEY_L, KEY_Q, KEY_E, KEY_Z, KEY_F10]:
		key(code, false)
	net._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(net.control_hold and not net.resume_controls(false), "focus loss locks controls")
	net._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	net.accept_packet(packet(5), "127.0.0.1", 19002)
	check(net.resume_controls(false), "fresh safe frame permits resume after focus return")
	while receiver.get_available_packet_count() > 0:
		receiver.get_packet()
	paused = true
	net.send_feedback_to_hardware(700.0, 0, 2000, 1, 70)
	await create_timer(0.04, true).timeout
	check(receiver.get_available_packet_count() > 0, "pause feedback delivered")
	if receiver.get_available_packet_count() > 0:
		var feedback := receiver.get_packet()
		check(feedback.decode_s16(2) == 0 and feedback[13] == 0, "pause torque and rumble zero")
	paused = false
	net.last_packet_time -= 1.0
	net._process(0.016)
	check(not net.resume_controls(true), "keyboard fallback remains disabled")
	check(net.control_hold and net.gear == 0, "disconnected rig stays held in neutral")
	# Reconnect after keyboard fallback is held too, including when a packet arrives before timeout processing.
	net.accept_packet(packet(6, 4095, 0, 1), "127.0.0.1", 19002)
	check(net.control_hold and net.throttle == 0, "late packet cannot skip timeout latch")
	net.last_packet_time -= 1
	net._process(0.016)
	net.resume_controls(true)
	net.remote_ip = ""

	var car: CarBase = load("res://src/vehicles/ferrari_f40.tscn").instantiate()
	root.add_child(car)
	car.set_physics_process(false)
	car.freeze = true
	car.network = net
	net._auto_shift_car = car
	net.last_packet_time = 0.0
	net.accept_packet(packet(7, 4095, 0, 1), "127.0.0.1", 19002)
	check(net.control_hold and net.throttle == 0.0, "first rig attachment in active race requires confirmation")
	net.accept_packet(packet(8), "127.0.0.1", 19002)
	car.speed_kmh = 0.0
	car.linear_velocity = Vector3(5, 0, 0)
	check(not net.resume_controls(false), "sideways motion cannot be mistaken for stationary")
	car.linear_velocity = Vector3.ZERO
	check(net.resume_controls(false), "stationary rig may arm")
	paused = true
	net._process(0.016)
	check(net.control_hold and net.throttle == 0.0, "pause latches rig controls")
	paused = false
	net.last_packet_time -= 1.0
	net._process(0.016)
	net.resume_controls(true)
	net.remote_ip = ""
	car.global_position = Vector3(100, 2, 100)
	var position_before := car.global_position
	key(KEY_R, true)
	net._process(0.016)
	car._physics_process(0.016)
	check(net.gear == 0 and car.global_position == position_before, "R cannot select gear or teleport")
	key(KEY_R, false)
	key(KEY_BACKSPACE, true)
	car.linear_velocity = Vector3(0, 0, 15)
	car._physics_process(0.016)
	check(car.global_position == position_before, "rescue blocked while moving")
	key(KEY_BACKSPACE, false)
	car._physics_process(0.016)
	car.linear_velocity = Vector3.ZERO
	key(KEY_BACKSPACE, true)
	car._physics_process(0.016)
	check(car.global_position.distance_to(position_before) > 50, "Backspace rescues at rest")
	key(KEY_BACKSPACE, false)
	car._physics_process(0.016)

	key(KEY_SPACE, true)
	net._process(0.2)
	check(net.clutch > 0.99 and not net.engine_start, "Space leaves disconnected controls held")
	key(KEY_SPACE, false)
	key(KEY_ENTER, true)
	net._process(0.2)
	check(not net.engine_start, "Enter cannot start engine")
	key(KEY_ENTER, false)
	car.global_position = Vector3(100, 2, 100)
	car.apply_damage(100)
	car.linear_velocity = Vector3.ZERO
	key(KEY_SPACE, true)
	car._physics_process(0.016)
	check(not car.is_wrecked and car.vehicle_health == 100.0 and car.global_position.x < 50, "Space rescues a stopped wreck")
	key(KEY_SPACE, false)
	car._physics_process(0.016)

	var route: Array[Vector3] = [Vector3(0,0,-10), Vector3(0,0,10), Vector3(0,0,30), Vector3(30,0,30), Vector3(30,0,-30), Vector3(0,0,-30)]
	car.lap_route.configure(route)
	car.activate_race()
	car.lap_distance_traveled = 220
	car.prev_car_pos = Vector3(0,0,-1)
	car.global_position = Vector3(0,0,1)
	car.check_start_line_crossing(Vector3.ZERO, Vector3.BACK)
	check(car.lap_count == 1, "200m short loop no longer earns lap")
	for i in range(2, route.size()):
		var direction := (route[i] - route[i-1]).normalized()
		car.prev_car_pos = route[i] - direction
		car.global_position = route[i] + direction
		car.check_start_line_crossing(Vector3.ZERO, Vector3.BACK)
	check(car.lap_route.complete(), "all ordered gates qualify")
	car.prev_car_pos = Vector3(0,0,-1)
	car.global_position = Vector3(0,0,1)
	car.current_lap_time = 30
	car.check_start_line_crossing(Vector3.ZERO, Vector3.BACK)
	check(car.lap_count == 2 and not car.lap_route.complete(), "valid route advances exactly one lap and resets gates")
	var gates := LapRoute.new()
	gates.configure(route)
	gates.advance(Vector3(29,0,30), Vector3(31,0,30))
	check(gates.next_gate == 2, "later checkpoint cannot bypass expected gate")
	gates.advance(Vector3(0,0,31), Vector3(0,0,29))
	check(gates.next_gate == 2, "wrong direction rejected")
	gates.advance(Vector3(20,0,29), Vector3(20,0,31))
	check(gates.next_gate == 2, "off-road gate crossing rejected")
	gates.advance(Vector3(0,10,29), Vector3(0,10,31))
	check(gates.next_gate == 2, "flying over gate rejected")
	gates.advance(Vector3(0,0,29), Vector3(0,0,31))
	check(gates.next_gate == 3, "correct crossing accepted")
	gates.advance(Vector3(0,0,31), Vector3(100,0,31))
	check(gates.next_gate == 2, "teleport invalidates progress")
	car.lap_route.next_gate = 4
	car.respawn_at_start()
	check(car.lap_route.next_gate == 2 and car.prev_car_pos == car.global_position, "rescue resets gates and previous position")
	car.free()
	net.free()
	receiver.close()

	test_saves()
	print("[FOUNDATION TEST] checks=", checks, " errors=", errors)
	quit(0 if errors == 0 else 1)

func write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func test_saves() -> void:
	# Unique disposable directory; never use the customer's profile paths.
	var directory := "user://foundation_test_%s" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(directory)
	var manager = load("res://src/core/progression_manager.gd").new()
	manager.save_path = directory + "/profile.json"
	manager.load_profile()
	check(manager.get_credits() == 0, "new profile defaults")
	manager.profile.credits = 100
	manager.save_profile()
	check(manager.save_error.is_empty(), "first save succeeds")
	manager.profile.credits = 200
	manager.save_profile()
	manager.load_profile()
	check(manager.get_credits() == 200, "replacement atomic save round trip")
	write_text(manager.save_path, "{truncated")
	manager.load_profile()
	check(manager.get_credits() == 100 and manager.recovered_backup, "truncated primary recovers previous generation")
	manager.profile.credits = 300
	manager.save_profile()
	write_text(manager.save_path, "{truncated again")
	manager.load_profile()
	check(manager.get_credits() == 100, "saving after corruption preserves healthy backup")
	var malformed: Dictionary = manager._default_profile()
	malformed.completed_challenges = {"broken": "wrong type"}
	check(not manager._valid_profile(malformed), "nested profile schema rejects malformed challenges")
	malformed = manager._default_profile()
	malformed.credits = -10
	check(not manager._valid_profile(malformed), "negative credits rejected")
	manager.save_path = directory + "/missing/fail.json"
	manager.save_profile()
	check(not manager.save_error.is_empty(), "write failure surfaced")
	manager.free()
	var rig = load("res://src/core/rig_settings.gd").new()
	rig.save_path = directory + "/rig.json"
	rig.save_settings()
	rig.steering_half_range_ticks = 9000
	rig.save_settings()
	rig.load_settings()
	check(rig.steering_half_range_ticks == 9000 and rig.save_error.is_empty(), "rig settings round trip")
	var bad: Dictionary = rig._settings_data()
	bad.ffb_strength = 50
	write_text(rig.save_path, JSON.stringify(bad))
	rig.load_settings()
	check(rig.recovered_backup and rig.ffb_strength == 0.55 and rig.steering_half_range_ticks == 8000, "invalid FFB configuration recovers validated backup")
	bad = rig._settings_data()
	bad.invert_brake = "false"
	check(not rig._valid_settings(bad), "string boolean rejected instead of inverting brake")
	check(not SafeSave.number(NAN, 0, 1), "nonfinite values rejected")
	rig.free()
	for filename in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(filename))
	DirAccess.remove_absolute(directory)
