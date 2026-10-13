class_name RoadsideScenery
extends Node3D

var rng := RandomNumberGenerator.new()
var route: Array[Vector3] = []
var batches: Dictionary = {}
var foliage := StandardMaterial3D.new()
var bark := StandardMaterial3D.new()
var stone := StandardMaterial3D.new()
var wall := ShaderMaterial.new()
var roof_mat := StandardMaterial3D.new()
var glass := StandardMaterial3D.new()

func build(points: Array[Vector3], coastal: bool) -> void:
	route = points
	rng.seed = 5021 if coastal else 8143
	foliage.albedo_color = Color(0.13, 0.24, 0.09)
	foliage.roughness = 0.95
	foliage.vertex_color_use_as_albedo = true
	foliage.cull_mode = BaseMaterial3D.CULL_DISABLED
	bark.albedo_color = Color(0.22, 0.16, 0.105)
	stone.albedo_color = Color(0.36, 0.34, 0.29)
	wall.shader = preload("res://src/tracks/facade.gdshader")
	wall.set_shader_parameter("plaster", Color(0.64, 0.57, 0.44))
	roof_mat.albedo_color = Color(0.27, 0.115, 0.075)
	roof_mat.roughness = 0.95
	glass.albedo_color = Color(0.065, 0.13, 0.16)
	glass.metallic = 0.35
	glass.roughness = 0.23
	for i in range(0, points.size(), 2):
		var point := points[i]
		if coastal and point.y > 2.0: continue # Leave elevated bridge spans unobstructed.
		var direction := (points[(i + 1) % points.size()] - point).normalized()
		var side := direction.cross(Vector3.UP).normalized()
		for sign_side in [-1.0, 1.0]:
			for shrub in range(3):
				var pos: Vector3 = point + side * sign_side * rng.randf_range(9.0, 16.0) + direction * rng.randf_range(-5.0, 5.0)
				if not _clear_of_road(pos, 7.0): continue
				if not coastal: pos = preload("res://src/tracks/road_surface.gd").grounded(get_parent(), pos)
				var size := rng.randf_range(0.6, 1.35)
				_batch("shrubs", Transform3D(Basis.from_scale(Vector3(size * 1.4, size, size)), pos + Vector3.UP * size * 0.35))
			if i % 4 == 0:
				var pos: Vector3 = point + side * sign_side * rng.randf_range(18.0, 29.0)
				if not coastal: pos = preload("res://src/tracks/road_surface.gd").grounded(get_parent(), pos)
				if _clear_of_road(pos, 12.0): _tree(pos, rng.randf_range(4.5, 7.5))
			if i % 8 == 0:
				var pos: Vector3 = point + side * sign_side * rng.randf_range(14.0, 18.0)
				if not coastal: pos = preload("res://src/tracks/road_surface.gd").grounded(get_parent(), pos)
				if _clear_of_road(pos, 10.0):
					_batch("rocks", Transform3D(Basis.from_euler(Vector3(0.1, rng.randf() * TAU, 0.2)).scaled(Vector3(1.3, 0.7, 1.0)), pos))
		# Small village clusters, separated by stretches of vegetation.
		if i % 64 < 16 and i % 4 == 0:
			var pos: Vector3 = point + side * 24.0
			if not coastal: pos = preload("res://src/tracks/road_surface.gd").grounded(get_parent(), pos)
			if _clear_of_road(pos, 17.0): _house(pos, direction)
	_flush_batches()

func _clear_of_road(pos: Vector3, clearance: float) -> bool:
	var flat := Vector2(pos.x, pos.z)
	for i in range(route.size()):
		var a := Vector2(route[i].x, route[i].z)
		var b := Vector2(route[(i + 1) % route.size()].x, route[(i + 1) % route.size()].z)
		if flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, a, b)) < clearance:
			return false
	return true

func _batch(key: String, transform: Transform3D) -> void:
	if not batches.has(key): batches[key] = []
	batches[key].append(transform)

func _tree(pos: Vector3, height: float) -> void:
	_batch("trunks", Transform3D(Basis.from_scale(Vector3(0.24, height * 0.72, 0.24)), pos + Vector3.UP * height * 0.36))
	for crown in range(5):
		var angle := crown * TAU / 5.0
		var offset := Vector3(cos(angle), 0, sin(angle)) * height * 0.19
		var scale := Vector3(height * 0.40, height * 0.35, height * 0.40)
		_batch("crowns", Transform3D(Basis.from_scale(scale), pos + offset + Vector3.UP * height * (0.69 + 0.04 * crown)))

func _flush_batches() -> void:
	for key in batches:
		var mesh: Mesh
		if key == "trunks":
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.65
			trunk.bottom_radius = 1.0
			trunk.height = 1.0
			trunk.radial_segments = 10
			mesh = trunk
			trunk.material = bark
		else:
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 12
			sphere.rings = 6
			mesh = sphere
			sphere.material = stone if key == "rocks" else foliage
		if key == "crowns":
			mesh = preload("res://src/tracks/foliage_geometry.gd").crown()
		if key in ["trunks", "rocks"]:
			var shape := mesh.create_convex_shape(true, false)
			for pose in batches[key]:
				var body := StaticBody3D.new()
				body.add_to_group("solid_scenery")
				var col := CollisionShape3D.new()
				col.shape = shape
				col.transform = pose
				body.add_child(col)
				add_child(body)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = batches[key].size()
		for i in range(mm.instance_count): mm.set_instance_transform(i, batches[key][i])
		var node := MultiMeshInstance3D.new()
		node.name = key.capitalize()
		node.multimesh = mm
		if key == "crowns": node.material_override = foliage
		add_child(node)

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)

func _house(pos: Vector3, direction: Vector3) -> void:
	var house := StaticBody3D.new()
	house.name = "VillageHouse"
	add_child(house)
	house.position = pos
	house.rotation.y = atan2(direction.x, direction.z)
	var height := rng.randf_range(4.5, 6.0)
	_box(house, Vector3(7.0, height, 8.0), Vector3(0, height / 2, 0), wall)
	_box(house, Vector3(7.5, 0.28, 8.5), Vector3(0, 0.14, 0), stone)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(7.0, height, 8.0)
	collider.shape = shape
	collider.position.y = height / 2.0
	house.add_child(collider)
	var roof := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(8.2, 2.0, 9.0)
	roof.mesh = prism
	roof.material_override = roof_mat
	roof.position.y = height + 0.8
	house.add_child(roof)
	# Window frames/glazing are supplied by the facade material on every wall.
	_box(house, Vector3(0.08, 2.2, 1.1), Vector3(-3.56, 1.1, 0), bark)
	_box(house, Vector3(1.7, 0.15, 7.0), Vector3(-4.1, 2.5, 0), roof_mat)
	for z in [-3.0, 3.0]:
		_box(house, Vector3(0.12, 2.4, 0.12), Vector3(-4.7, 1.2, z), wall)
