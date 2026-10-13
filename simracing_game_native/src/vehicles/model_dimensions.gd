extends RefCounted
## Imported CAD units and origins are not necessarily metres or the vehicle centre.
static func local_bounds(model: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var inverse := model.global_transform.affine_inverse()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		if child.mesh == null: continue
		var box: AABB = (inverse * child.global_transform) * child.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result

static func fit_length(model: Node3D, length_metres: float, ground_clearance := 0.05) -> void:
	var bounds := local_bounds(model)
	var source_length := maxf(bounds.size.x, bounds.size.z)
	if source_length < 0.0001 or not is_finite(source_length):
		push_error("Invalid CAD dimensions: " + model.scene_file_path)
		return
	# These vehicles use +Z forward. Keep the authored upright axis and proportions.
	model.rotation = Vector3(0, PI * 0.5 if bounds.size.x > bounds.size.z else 0.0, 0)
	model.scale = Vector3.ONE * length_metres / source_length
	model.position = Vector3.ZERO
	var fitted := model.transform * bounds
	model.position = Vector3(-fitted.get_center().x, ground_clearance - fitted.position.y, -fitted.get_center().z)
