extends RefCounted

static func build(parent: Node3D) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	for ring in range(4):
		var row := PackedVector3Array()
		for i in range(129):
			var angle := float(i % 128) / 128.0 * TAU
			var ridge := 0.55 + 0.20 * sin(angle * 5.0 + 0.3) + 0.13 * cos(angle * 9.0) + 0.07 * sin(angle * 17.0)
			var radius: float = [1100.0, 1450.0, 1850.0, 2350.0][ring]
			var height: float = [0.0, 240.0, 530.0, 160.0][ring] * ridge
			row.append(Vector3(sin(angle) * radius, height - 0.08, cos(angle) * radius))
		rows.append(row)
	for ring in range(3):
		for i in range(128):
			for point in [rows[ring][i], rows[ring][i+1], rows[ring+1][i], rows[ring+1][i], rows[ring][i+1], rows[ring+1][i+1]]:
				surface.add_vertex(point)
	surface.index()
	surface.generate_normals()
	var visual := MeshInstance3D.new()
	visual.name = "DistantRidges"
	visual.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.30, 0.20)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual.material_override = mat
	parent.add_child(visual)
	visual.create_trimesh_collision()
