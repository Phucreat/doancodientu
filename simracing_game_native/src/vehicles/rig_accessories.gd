class_name RigAccessories
extends Node3D

var car: Node3D
var horn_audio: AudioStreamPlayer3D
var wipers: Array[Node3D] = []
var wiper_phase: float = 0.0
var wiper_running: bool = false
var wiper_rate: float = 0.75

func setup(vehicle: Node3D) -> void:
	car = vehicle
	name = "RigAccessories"
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 11025
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = 2205
	var samples := PackedByteArray()
	samples.resize(4410)
	for i in range(2205):
		var t := float(i) / 11025.0
		var signal_value := (sin(TAU * 350.0 * t) + 0.7 * sin(TAU * 440.0 * t)) * 9000.0
		samples.encode_s16(i * 2, int(signal_value))
	wav.data = samples
	horn_audio = AudioStreamPlayer3D.new()
	horn_audio.name = "HardwareHorn"
	horn_audio.stream = wav
	horn_audio.volume_db = -10.0
	horn_audio.max_distance = 60.0
	add_child(horn_audio)
	var rubber := CockpitBuilder.material(Color(0.018, 0.022, 0.026), 0.65)
	for x in [-0.28, 0.45]:
		var pivot := Node3D.new()
		pivot.position = Vector3(x, 0.67, 1.13)
		pivot.rotation.x = deg_to_rad(-25.0)
		pivot.rotation.z = 1.55
		add_child(pivot)
		CockpitBuilder.box(pivot, Vector3(0.013, 0.40, 0.018), Vector3(0, 0.20, 0), rubber)
		CockpitBuilder.box(pivot, Vector3(0.025, 0.32, 0.024), Vector3(0, 0.42, 0), rubber)
		wipers.append(pivot)

func update_controls(delta: float) -> void:
	var network: NetworkManager = car.network
	var hardware: bool = is_instance_valid(network) and network.is_hardware_connected
	var horn_pressed: bool = is_instance_valid(network) and network.horn
	if horn_pressed and not horn_audio.playing:
		horn_audio.play()
	elif not horn_pressed and horn_audio.playing:
		horn_audio.stop()

	if hardware:
		car.headlights_on = network.headlights > 0
		for lamp in [car.light_fl, car.light_fr]:
			if is_instance_valid(lamp):
				lamp.visible = car.headlights_on
				lamp.spot_range = 100.0 if network.headlights == 2 else 50.0
				lamp.spot_angle = 24.0 if network.headlights == 2 else 38.0
				lamp.light_energy = 4.8 if network.headlights == 2 else 2.5

	var requested: int = network.wipers if hardware else 0
	if requested > 0:
		wiper_running = true
		wiper_rate = 1.5 if requested == 2 else 0.75
	if wiper_running:
		wiper_phase += delta * TAU * wiper_rate
		if wiper_phase >= TAU:
			wiper_phase = fmod(wiper_phase, TAU)
			if requested == 0:
				wiper_running = false
				wiper_phase = 0.0
	var angle := 1.55 - (0.5 - 0.5 * cos(wiper_phase)) * 1.4
	for pivot in wipers:
		pivot.rotation.z = angle
