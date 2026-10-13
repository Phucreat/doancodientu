# ghost_manager.gd
# Ghi và phát lại "bóng" của vòng chạy tốt nhất trên chính máy người chơi.
extends Node

const SAVE_PATH := "user://simracing_ghosts_v1.save"
const SAMPLE_INTERVAL := 0.12

var ghosts: Dictionary = {}
var recording: Array[Dictionary] = []
var record_time := 0.0
var sample_timer := 0.0
var visual: MeshInstance3D
var visual_track_key := ""

func _ready() -> void:
	load_ghosts()

func load_ghosts() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			ghosts = parsed

func _save_ghosts() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(ghosts))

func begin_recording() -> void:
	recording.clear()
	record_time = 0.0
	sample_timer = 0.0

func record(car: Node3D, delta: float) -> void:
	if car == null:
		return
	record_time += delta
	sample_timer += delta
	if sample_timer < SAMPLE_INTERVAL:
		return
	sample_timer = 0.0
	var p := car.global_position
	recording.append({"t": record_time, "x": p.x, "y": p.y + 0.35, "z": p.z, "yaw": car.rotation.y})

func finish_recording(track_key: String, time_seconds: float) -> bool:
	if recording.size() < 8:
		return false
	var old: Dictionary = ghosts.get(track_key, {})
	if not old.is_empty() and float(old.get("time", 999999.0)) <= time_seconds:
		return false
	ghosts[track_key] = {"time": time_seconds, "samples": recording.duplicate(true)}
	_save_ghosts()
	return true

func attach_visual(parent: Node3D, track_key: String) -> void:
	visual_track_key = track_key
	if visual and is_instance_valid(visual):
		visual.queue_free()
	visual = MeshInstance3D.new()
	visual.name = "PersonalBestGhost"
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.9, 1.0, 0.38)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.75, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	visual.mesh = mesh
	visual.visible = false
	parent.add_child(visual)

func update_visual(elapsed: float) -> void:
	if visual == null or not ghosts.has(visual_track_key):
		return
	var samples: Array = ghosts[visual_track_key].get("samples", [])
	if samples.is_empty():
		visual.visible = false
		return
	var index := mini(int(elapsed / SAMPLE_INTERVAL), samples.size() - 1)
	var sample: Dictionary = samples[index]
	visual.global_position = Vector3(float(sample.x), float(sample.y), float(sample.z))
	visual.rotation.y = float(sample.get("yaw", 0.0))
	visual.visible = true
