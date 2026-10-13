extends SceneTree
const Guidance = preload("res://src/ui/driver_guidance.gd")
var errors := 0
var output := "D:/project/simracing/reports/driver_0_3_4"

func check(ok: bool, text: String) -> void:
	if not ok:
		errors += 1
		push_error("[DRIVER FAIL] " + text)

func _init() -> void: call_deferred("run")

func capture(track, name: String) -> void:
	track.camera._process(0.016)
	track.hud._process(0.016)
	await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(output.path_join(name + ".png"))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	var game = root.get_node("GameManager")
	game.current_mode = game.GameMode.FREE_DRIVE
	var track = load("res://src/tracks/race_circuit.tscn").instantiate()
	root.add_child(track)
	track.process_mode = Node.PROCESS_MODE_DISABLED
	var car = track.car
	var net = track.network_manager
	net.control_hold = false
	car.freeze = true
	car.in_countdown = false
	car.engine_running = true
	net.gear = 0
	check("SỐ N" in Guidance.message(car, net), "neutral explains why car cannot move")
	await capture(track, "neutral")
	net.gear = 1
	net.throttle = 1.0
	net.clutch = 1.0
	check("ĐẠP CÔN" in Guidance.message(car, net), "clutch instruction")
	net.clutch = 0.0
	net.brake = 1.0
	check("GIỮ PHANH" in Guidance.message(car, net), "brake instruction")
	net.brake = 0.0
	car.engine_running = false
	check("CHỜ RIG" in Guidance.message(car, net), "missing hardware instruction")
	net.is_hardware_connected = true
	net.ignition = false
	check("khóa điện" in Guidance.message(car, net), "hardware ignition instruction")
	net.control_hold = true
	check("RIG" in Guidance.message(car, net), "rig hold takes priority")
	await capture(track, "rig_hold")
	net.control_hold = false
	net.is_hardware_connected = false
	car.engine_running = true
	car.apply_damage(0.4)
	check(track.hud.damage_notice_timer > 0 and "0.4" in track.hud.damage_notice.text, "small damage is visible")
	await capture(track, "minor_impact")
	car.apply_damage(100)
	car.linear_velocity = Vector3(10, 0, 0)
	check(not car.request_recovery(), "mouse and keyboard recovery share movement guard")
	check("Chờ xe dừng" in Guidance.recovery_message(car), "moving wreck explains recovery lock")
	track.hud._process(0.016)
	check(track.hud.rescue_button.disabled, "button disabled while moving")
	car.linear_velocity = Vector3.ZERO
	await capture(track, "recovery")
	check(not track.hud.rescue_button.disabled, "recovery button enabled at rest")
	net.is_hardware_connected = true
	track.hud.rescue_button.pressed.emit()
	check(not car.is_wrecked and car.vehicle_health == 100, "recovery button restores vehicle")
	check(net.control_hold and not net.reconnect_ready and net.throttle == 0, "hardware recovery cannot reuse held throttle")
	check(track.hud.damage_notice_timer == 0, "recovery clears old damage message")
	track.queue_free()
	await create_timer(0.3).timeout
	print("[DRIVER] errors=", errors)
	quit(1 if errors else 0)
