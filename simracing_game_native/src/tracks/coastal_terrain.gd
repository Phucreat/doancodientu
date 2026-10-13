class_name CoastalTerrain
extends RefCounted

static func shoreline(x: float) -> float:
	return -310.0 + sin(x * 0.004) * 32.0

static func build(parent: Node3D) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(100):
		var x := -2000.0 + i * 40.0
		var next_x := x + 40.0
		var rows := [Vector3(x, 0, 2000), Vector3(x, 0, shoreline(x)), Vector3(x, -2.5, shoreline(x) - 85.0)]
		var next_rows := [Vector3(next_x, 0, 2000), Vector3(next_x, 0, shoreline(next_x)), Vector3(next_x, -2.5, shoreline(next_x) - 85.0)]
		for row in range(2):
			for vertex in [rows[row], rows[row + 1], next_rows[row], next_rows[row], rows[row + 1], next_rows[row + 1]]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	var mesh := surface.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/tracks/sand.gdshader")
	var instance := MeshInstance3D.new()
	instance.name = "CoastalLand"
	instance.mesh = mesh
	instance.material_override = mat
	parent.add_child(instance)
	var ground := StaticBody3D.new()
	ground.name = "CoastalGround"
	var collider := CollisionShape3D.new()
	collider.shape = mesh.create_trimesh_shape()
	ground.add_child(collider)
	parent.add_child(ground)
	var ocean := MeshInstance3D.new()
	ocean.name = "VisibleOcean"
	var plane := PlaneMesh.new()
	plane.size = Vector2(4500, 2500)
	plane.subdivide_width = 80
	plane.subdivide_depth = 60
	ocean.mesh = plane
	ocean.position = Vector3(0, -0.65, -1400)
	var water := ShaderMaterial.new()
	water.shader = preload("res://src/tracks/ocean.gdshader")
	ocean.material_override = water
	parent.add_child(ocean)
	# Water has no ground collider. Recovery is triggered only after the car falls into it.
	var water_area := Area3D.new()
	water_area.name = "OceanRecovery"
	water_area.collision_layer = 0
	water_area.collision_mask = 2
	var water_collision := CollisionShape3D.new()
	var water_box := BoxShape3D.new()
	water_box.size = Vector3(4400, 10, 2400)
	water_collision.shape = water_box
	water_area.position = Vector3(0, -6.0, -1500)
	water_area.add_child(water_collision)
	parent.add_child(water_area)
	water_area.body_entered.connect(func(body: Node):
		if body is CarBase and body.global_position.y < -1.0:
			body.plunge_into_water())
