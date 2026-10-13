extends RefCounted
## Ordered swept gates. Distance alone never qualifies a lap.
var points: Array[Vector3] = []
var next_gate := 2
var half_width := 12.0

func configure(route: Array[Vector3]) -> void:
	points = route.duplicate()
	reset()

func reset() -> void:
	next_gate = 2

func complete() -> bool:
	return points.size() >= 4 and next_gate >= points.size()

func advance(previous: Vector3, current: Vector3) -> void:
	# A reset/teleport must not sweep through checkpoints.
	if previous.distance_to(current) > 60.0:
		reset()
		return
	while next_gate < points.size():
		var normal := (points[next_gate] - points[next_gate - 1]).normalized()
		if not crosses(previous, current, points[next_gate], normal, half_width):
			break
		next_gate += 1

static func crosses(previous: Vector3, current: Vector3, center: Vector3, normal: Vector3, width: float) -> bool:
	var before := (previous - center).dot(normal)
	var after := (current - center).dot(normal)
	if before > 0.0 or after <= 0.0 or after - before < 0.00001:
		return false
	var hit := previous.lerp(current, -before / (after - before)) - center
	var lateral := normal.cross(Vector3.UP).normalized()
	return absf(hit.dot(lateral)) <= width and absf(hit.y) <= 4.0
