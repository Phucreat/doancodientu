class_name DriveSession
extends Node3D

var car: Node3D
var route: Array[Vector3] = []
var challenge: Dictionary = {}
var distance_m := 0.0
var route_progress := 0.0
var harsh_brakes := 0
var overspeed_seconds := 0.0
var reset_count := 0
var clutch_used := false
var manual_launch := false
var completed := false
var finished := false
var hint := ""
var _previous_position := Vector3.ZERO
var _previous_speed := 0.0
var _brake_duration := 0.0
var _brake_cooldown := 0.0
var _stop_seconds := 0.0
var _segment := 0
var _segment_distance := 0.0
var _start_progress := 0.0
var _destination := Vector3.ZERO
var _marker: Node3D

func setup(vehicle: Node3D, points: Array[Vector3], task: Dictionary) -> void:
	car = vehicle
	route = points
	challenge = task
	_previous_position = car.global_position
	if route.size() < 2:
		return
	_start_progress = (car.global_position - route[0]).dot((route[1] - route[0]).normalized())
	if challenge.has("distance_m"):
		_destination = _point_at_distance(float(challenge.distance_m) + _start_progress)
		_build_destination()

func _point_at_distance(meters: float) -> Vector3:
	for i in range(route.size()):
		var a := route[i]
		var b := route[(i + 1) % route.size()]
		var length := a.distance_to(b)
		if meters <= length:
			return a.lerp(b, meters / length) + (b - a).normalized().cross(Vector3.UP) * 2.8
		meters -= length
	return route[0]

func _build_destination() -> void:
	_marker = Node3D.new()
	add_child(_marker)
	_marker.position = _destination + Vector3.UP * 0.15
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 3.0
	mesh.outer_radius = 3.15
	mesh.rings = 48
	mesh.ring_segments = 8
	ring.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.7, 0.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	_marker.add_child(ring)
	var label := Label3D.new()
	label.text = "ĐIỂM DỪNG"
	label.font_size = 40
	label.pixel_size = 0.012
	label.position.y = 2.5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.add_child(label)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(car) or finished or not car.race_active:
		return
	var speed: float = car.speed_kmh / 3.6
	var step := car.global_position.distance_to(_previous_position)
	if step > maxf(15.0, speed * delta * 4.0):
		reset_count += 1
	else:
		distance_m += step
		_update_route_progress()
	_previous_position = car.global_position
	_brake_cooldown = maxf(0.0, _brake_cooldown - delta)
	var deceleration := (_previous_speed - speed) / maxf(delta, 0.001)
	_brake_duration = _brake_duration + delta if deceleration > 4.5 and speed > 2.0 else 0.0
	if _brake_duration > 0.25 and _brake_cooldown == 0.0:
		harsh_brakes += 1
		_brake_cooldown = 3.0
	_previous_speed = speed
	var limit := float(challenge.get("speed_limit", 80.0))
	if car.speed_kmh > limit + 5.0:
		overspeed_seconds += delta
	var network = car.network
	if is_instance_valid(network) and network.clutch > 0.7:
		clutch_used = true
	var manual: bool = is_instance_valid(network) and network.is_hardware_connected
	if manual and clutch_used and car.current_gear == 1 and car.speed_kmh > 5.0:
		manual_launch = true
	if not challenge.has("distance_m"):
		return
	var remaining := maxf(0.0, float(challenge.distance_m) - route_progress)
	hint = "%s · Còn %d m · Giới hạn %d km/h" % [challenge.name, int(remaining), int(limit)]
	if bool(challenge.get("manual_required", false)) and not manual_launch:
		hint = "M: số tay · Giữ côn, vào số 1, thêm ga và nhả côn từ từ"
	var destination_delta := car.global_position - _destination
	var at_destination := Vector2(destination_delta.x, destination_delta.z).length() < 3.0 and absf(destination_delta.y) < 2.0 and remaining < 6.0
	if at_destination:
		hint = "Dừng trong vòng xanh và giữ xe đứng yên 2 giây"
	_stop_seconds = _stop_seconds + delta if at_destination and car.speed_kmh < 1.5 else 0.0
	if _stop_seconds >= 2.0 or car.is_wrecked:
		completed = _stop_seconds >= 2.0
		finished = true
		get_parent()._on_race_finished()

func _update_route_progress() -> void:
	# Sequential segments prevent shortcuts, reverse driving and resets earning route progress.
	if route.size() < 2:
		return
	var a := route[_segment]
	var b := route[(_segment + 1) % route.size()]
	var direction := (b - a).normalized()
	var along := clampf((car.global_position - a).dot(direction), 0.0, a.distance_to(b))
	var nearest := a + direction * along
	if car.global_position.distance_to(nearest) > 8.0:
		return
	route_progress = maxf(route_progress, _segment_distance + along - _start_progress)
	if along >= a.distance_to(b) - 2.0:
		_segment_distance += a.distance_to(b)
		_segment = (_segment + 1) % route.size()

func snapshot() -> Dictionary:
	return {"distance_km": distance_m / 1000.0, "harsh_brakes": harsh_brakes,
		"overspeed_seconds": overspeed_seconds, "manual_launch": manual_launch,
		"resets": reset_count, "mission_completed": completed if challenge.has("distance_m") else true}
