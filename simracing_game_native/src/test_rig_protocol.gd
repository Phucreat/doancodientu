extends SceneTree
var errors := 0
var net: NetworkManager
class FakeCar extends Node:
	var speed_kmh: float = 0.0
	var blinker_state: bool = true
	var current_fuel: float = 15.0
	var fuel_capacity: float = 60.0
	var engine_running: bool = true
func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("[RIG FAIL] " + label)
		errors += 1
func packet(stamp: int = 100) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(28)
	data.encode_u16(0, 0x5349)
	data.encode_u16(2, 2)
	data.encode_u32(4, stamp)
	data.encode_s32(8, -1200)
	data.encode_u16(12, 4095)
	data.encode_u16(14, 2000)
	data.encode_u16(16, 1000)
	data[18] = 6
	data.encode_u16(19, 0x3ff)
	data.encode_u16(21, 4095)
	data.encode_u16(23, 0)
	data[25] = 1
	return data
func _init() -> void:
	call_deferred("run")
func run() -> void:
	await create_timer(0.05).timeout
	net = NetworkManager.new()
	root.add_child(net)
	net.set_process(false)
	check(net.control_hold and net.throttle == 0.0 and net.brake == 1.0 and not net.ignition, "startup waits for hardware with brake held")
	check(not net.resume_controls(true), "keyboard fallback is disabled")
	# Remaining framing checks simulate an acknowledged hardware session.
	net.control_hold = false
	var p := packet()
	check(net.valid_packet(p), "28-byte firmware frame")
	net.parse_packet(p)
	check(net.raw_encoder_ticks == -1200 and net.throttle > 0.99 and net.gear == 6, "offsets + reverse gear")
	check(net.ignition and net.engine_start and net.hazard and net.horn and net.turn_left and net.turn_right, "all button bits")
	check(net.headlights == 2 and net.wipers == 2 and net.joy_button and net.joy_cam_y == -1.0, "rotary switches and joystick")
	var legacy := p.duplicate()
	legacy.resize(27)
	check(net.valid_packet(legacy), "legacy 27-byte compatibility")
	for size in [0, 1, 13, 15, 26, 29, 100]:
		var bad := p.duplicate()
		bad.resize(size)
		check(not net.valid_packet(bad), "reject packet length " + str(size))
	for offset in [0, 2, 12, 14, 16, 19, 21, 23]:
		var bad := p.duplicate()
		bad.encode_u16(offset, 65535)
		check(not net.valid_packet(bad), "reject field " + str(offset))
	var bad_gear := p.duplicate()
	bad_gear[18] = 7
	check(not net.valid_packet(bad_gear), "gear 7 not supported")
	var peer := PacketPeerUDP.new()
	check(peer.bind(19001, "127.0.0.1") == OK, "test feedback receiver")
	peer.set_dest_address("127.0.0.1", net.udp.get_local_port())
	peer.put_packet(p)
	await create_timer(0.03).timeout
	net._process(0.001)
	check(net.is_hardware_connected and net.remote_port == 19001, "real UDP input")
	var lease := net.last_packet_time
	check(not net.accept_packet(packet(101), "127.0.0.2", 19001), "active peer cannot be replaced")
	check(not net.accept_packet(p, "127.0.0.1", 19001), "duplicate timestamp rejected")
	check(not net.accept_packet(packet(99), "127.0.0.1", 19001), "old timestamp rejected")
	check(net.last_packet_time == lease, "invalid packets do not renew lease")
	check(net.accept_packet(packet(101), "127.0.0.1", 19001), "fresh input accepted")
	var fake := FakeCar.new()
	root.add_child(fake)
	net._auto_shift_car = fake
	net.send_feedback_to_hardware(500.0, 40.5, 2200.0, 6, 23.0)
	await create_timer(0.03).timeout
	check(peer.get_available_packet_count() > 0, "feedback delivered over UDP")
	if peer.get_available_packet_count() > 0:
		var feedback := peer.get_packet()
		check(feedback.size() == 16 and feedback.decode_u16(0) == 0x4642, "16-byte feedback framing")
		check(feedback.decode_u16(4) == 405 and feedback.decode_u16(6) == 2200 and feedback[8] == 6, "speed units RPM gear")
		check(feedback[10] == 25 and (feedback[11] & 0x33) == 0x33, "real fuel + engine/hazard/headlights flags")
		check(feedback.decode_s16(2) > 0 and feedback.decode_s16(2) <= 500, "bounded game FFB")
	net.last_packet_time -= 1.0
	net._process(0.01)
	check(not net.is_hardware_connected and net.throttle == 0.0 and not net.hazard and not net.joy_button, "disconnect clears hardware controls")
	net.send_feedback_to_hardware(500.0, 0.0, 0.0, 0, 23.0)
	await create_timer(0.03).timeout
	if peer.get_available_packet_count() > 0:
		var feedback := peer.get_packet()
		check(feedback.decode_s16(2) == 0 and feedback[13] == 0, "disconnect sends zero force")
	else:
		check(false, "zero force packet delivered")
	check(net.accept_packet(packet(1), "127.0.0.1", 19001), "controller reboot accepted after timeout")
	net._last_input_stamp = 0xfffffff0
	check(net.accept_packet(packet(10), "127.0.0.1", 19001), "millis rollover")
	var fault := packet(11)
	fault[26] = 1
	check(net.accept_packet(fault, "127.0.0.1", 19001), "S3 gear fault frame accepted for diagnostics")
	check(net.gear_fault and net.control_hold and not net.reconnect_ready and net.throttle == 0.0, "gear fault holds controls and blocks resume")
	var clean := packet(12)
	clean.encode_u16(12, 0)
	clean.encode_u16(14, 4095)
	clean[18] = 0
	clean.encode_u16(19, 1)
	check(net.accept_packet(clean, "127.0.0.1", 19001), "clean neutral frame after gear fault")
	check(not net.gear_fault and net.control_hold and net.reconnect_ready, "clearing fault still requires acknowledgement")
	peer.close()
	net.udp.close()
	net.queue_free()
	fake.queue_free()
	print("[RIG TEST] errors=", errors)
	quit(0 if errors == 0 else 1)
