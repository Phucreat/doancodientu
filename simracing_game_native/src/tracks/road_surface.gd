extends RefCounted

# Shared vertices remove the vertical end faces of overlapping road boxes.
static func build(parent: Node3D, points: Array[Vector3], width: float, shoulder: float) -> void:
	if points.size() < 3: return
	var body := StaticBody3D.new()
	body.name = "ContinuousRoadSurface"
	body.add_to_group("road_surface")
	parent.add_child(body)
	var half := width * 0.5
	var offsets := [-half - shoulder, -half - 1.4, -half - 0.7, -half, half, half + 0.7, half + 1.4, half + shoulder]
	var heights := [0.04, 0.06, 0.08, 0.06, 0.06, 0.08, 0.06, 0.04]
	var rows: Array[PackedVector3Array] = []
	for i in range(points.size()):
		var incoming := (points[i] - points[posmod(i - 1, points.size())])
		var outgoing := points[(i + 1) % points.size()] - points[i]
		incoming.y = 0.0
		outgoing.y = 0.0
		incoming = incoming.normalized()
		outgoing = outgoing.normalized()
		var side := (incoming + outgoing).normalized().cross(Vector3.UP)
		var miter := 1.0 / maxf(0.7, side.dot(outgoing.cross(Vector3.UP)))
		var row := PackedVector3Array()
		for j in range(offsets.size()):
			row.append(points[i] + side * float(offsets[j]) * miter + Vector3.UP * float(heights[j]))
		rows.append(row)
	var faces := PackedVector3Array()
	for i in range(points.size()):
		var next := (i + 1) % points.size()
		for j in range(offsets.size() - 1):
			faces.append_array(PackedVector3Array([rows[i][j], rows[next][j], rows[i][j + 1],
				rows[i][j + 1], rows[next][j], rows[next][j + 1]]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	parent.set_meta("road_ground_faces", faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	# Render the same shared road edges as physics, eliminating overlapping box tops.
	var asphalt: Material = parent.get_meta("asphalt_material") if parent.has_meta("asphalt_material") else null
	if asphalt:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(points.size()):
			var tangent := points[(i + 1) % points.size()] - points[posmod(i - 1, points.size())]
			var normal := (rows[i][4] - rows[i][3]).cross(tangent).normalized()
			for edge in [3, 4]:
				surface.set_normal(normal)
				surface.add_vertex(rows[i][edge])
		for i in range(points.size()):
			var next := (i + 1) % points.size()
			for index in [i * 2, next * 2, i * 2 + 1, i * 2 + 1, next * 2, next * 2 + 1]:
				surface.add_index(index)
		var visual := MeshInstance3D.new()
		visual.name = "ContinuousAsphalt"
		visual.mesh = surface.commit()
		visual.material_override = asphalt
		body.add_child(visual)

	var shoulder_material: Material = parent.get_meta("shoulder_material") if parent.has_meta("shoulder_material") else null
	if shoulder_material:
		var terrain := SurfaceTool.new()
		terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(points.size()):
			var next := (i + 1) % points.size()
			for strip in [0, 1, 2, 4, 5, 6]:
				for vertex in [rows[i][strip], rows[next][strip], rows[i][strip + 1], rows[i][strip + 1], rows[next][strip], rows[next][strip + 1]]:
					terrain.add_vertex(vertex)
			# Side slopes close the elevated road to ground without boxes crossing its top.
			for edge in [0, 7]:
				var a := rows[i][edge]
				var b := rows[next][edge]
				var foot_a := Vector3(a.x, -0.05, a.z)
				var foot_b := Vector3(b.x, -0.05, b.z)
				var vertices := [a, foot_a, b, b, foot_a, foot_b] if edge == 0 else [a, b, foot_a, b, foot_b, foot_a]
				for vertex in vertices:
					terrain.add_vertex(vertex)
		terrain.generate_normals()
		var visual := MeshInstance3D.new()
		visual.name = "ContinuousShoulders"
		visual.mesh = terrain.commit()
		visual.material_override = shoulder_material
		body.add_child(visual)

static func grounded(parent: Node3D, pos: Vector3) -> Vector3:
	# Sample the actual road/shoulder triangles, not the centreline's height.
	if not parent.has_meta("road_ground_faces"): return pos
	var faces: PackedVector3Array = parent.get_meta("road_ground_faces")
	var top := Vector3(pos.x, 200.0, pos.z)
	var bottom := Vector3(pos.x, -1.0, pos.z)
	var height := 0.0
	for i in range(0, faces.size(), 3):
		var hit = Geometry3D.segment_intersects_triangle(top, bottom, faces[i], faces[i + 1], faces[i + 2])
		if hit != null: height = maxf(height, hit.y)
	return Vector3(pos.x, height, pos.z)
