extends SceneTree
var errors := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("[RIG ENGINE FAIL] " + label)
		errors += 1
func _init() -> void:
	call_deferred("run")
func run() -> void:
	var world := Node3D.new()
	world.name = "RaceCircuit"
	root.add_child(world)
	var net := NetworkManager.new()
	net.name = "NetworkManager"
	world.add_child(net)
	net.set_process(false)
	var car: CarBase = load("res://src/vehicles/ferrari_f40.tscn").instantiate()
	world.add_child(car)
	car.set_physics_process(false)
	car.in_countdown = false
	net.is_hardware_connected = true
	net.control_hold = false
	net.ignition = true
	net.engine_start = false
	net.throttle = 1.0
	car._physics_process(0.008)
	check(not car.engine_running, "physical throttle cannot start engine after connection")
	net.engine_start = true
	car._physics_process(0.008)
	check(car.engine_running, "ignition + starter starts engine")
	net.engine_start = false
	car._physics_process(0.008)
	check(car.engine_running, "starter release keeps engine running")
	net.ignition = false
	car._physics_process(0.008)
	check(not car.engine_running, "ignition off stops engine")
	car.current_fuel = 0.0
	car.refuel(5.0)
	check(not car.engine_running, "refuel does not bypass physical starter")
	net.ignition = true
	car._physics_process(0.008)
	check(not car.engine_running, "ignition alone cannot restart hardware engine")
	net.is_hardware_connected = false
	car._physics_process(0.008)
	check(not car.engine_running, "disconnected hardware cannot auto-start from throttle")
	net.udp.close()
	world.queue_free()
	print("[RIG ENGINE TEST] errors=", errors)
	quit(0 if errors == 0 else 1)
