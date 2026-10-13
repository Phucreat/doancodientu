extends SceneTree
var errors := 0
class AccessoryCar extends Node3D:
	var network: NetworkManager
	var headlights_on: bool = false
	var light_fl := SpotLight3D.new()
	var light_fr := SpotLight3D.new()
func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("[ACCESSORY FAIL] " + label)
		errors += 1
func _init() -> void:
	call_deferred("run")
func run() -> void:
	var car := AccessoryCar.new()
	car.network = NetworkManager.new()
	car.network.is_hardware_connected = true
	root.add_child(car)
	car.add_child(car.light_fl)
	car.add_child(car.light_fr)
	var controls := RigAccessories.new()
	car.add_child(controls)
	controls.setup(car)
	car.network.headlights = 0
	controls.update_controls(0.1)
	check(not car.light_fl.visible and not car.light_fr.visible, "light switch OFF")
	car.network.headlights = 1
	controls.update_controls(0.1)
	check(car.light_fl.visible and car.light_fl.spot_range == 50.0, "low beam")
	car.network.headlights = 2
	controls.update_controls(0.1)
	check(car.light_fr.visible and car.light_fr.spot_range == 100.0, "high beam")
	car.network.horn = true
	controls.update_controls(0.1)
	check(controls.horn_audio.playing, "horn press")
	car.network.horn = false
	controls.update_controls(0.1)
	check(not controls.horn_audio.playing, "horn release")
	car.network.wipers = 1
	controls.update_controls(0.1)
	var slow_phase := controls.wiper_phase
	check(slow_phase > 0.0 and controls.wipers.size() == 2, "two moving wiper blades")
	car.network.wipers = 2
	controls.update_controls(0.1)
	check(is_equal_approx(controls.wiper_phase - slow_phase, slow_phase * 2.0), "fast is twice slow speed")
	car.network.wipers = 0
	for i in range(40): controls.update_controls(0.05)
	check(not controls.wiper_running and controls.wiper_phase == 0.0, "wipers park at OFF")
	for pivot in controls.wipers:
		for blade in pivot.get_children():
			var box: AABB = pivot.transform * blade.transform * blade.get_aabb()
			check(box.end.y < 0.72, "parked wipers stay below windshield sight line")
	car.network.wipers = 2
	controls.update_controls(0.1)
	car.network.is_hardware_connected = false
	for i in range(40): controls.update_controls(0.05)
	check(not controls.wiper_running, "wipers park on disconnect")
	car.network.free()
	car.queue_free()
	print("[ACCESSORY TEST] errors=", errors)
	quit(0 if errors == 0 else 1)
