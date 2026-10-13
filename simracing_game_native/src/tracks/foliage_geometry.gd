extends RefCounted
static var crowns: Dictionary = {}

static func crown(conifer := false) -> ArrayMesh:
	if crowns.has(conifer): return crowns[conifer]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9831 if conifer else 4517
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in range(420):
		var direction := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var center := direction * pow(rng.randf(), 0.3333) * 0.48
		if conifer:
			center.y = rng.randf_range(-0.5, 0.5)
			center.x *= 0.6 - center.y * 0.7
			center.z *= 0.6 - center.y * 0.7
		var normal := (direction + Vector3.UP * 0.5).normalized()
		var tangent := normal.cross(Vector3.FORWARD).normalized()
		var bitangent := normal.cross(tangent)
		var length := rng.randf_range(0.045, 0.09)
		var color := Color(0.65, 0.77, 0.48).lerp(Color(1.15, 1.08, 0.82), rng.randf())
		var points := [Vector2(0, -1), Vector2(0.55, -0.35), Vector2(0.5, 0.45), Vector2(0, 1), Vector2(-0.5, 0.45), Vector2(-0.55, -0.35)]
		for i in range(1, 5):
			for index in [0, i, i + 1]:
				surface.set_normal(normal)
				surface.set_color(color)
				surface.add_vertex(center + tangent * points[index].x * length + bitangent * points[index].y * length)
	var mesh := surface.commit()
	crowns[conifer] = mesh
	return mesh
