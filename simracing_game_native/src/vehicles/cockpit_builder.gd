class_name CockpitBuilder
extends RefCounted

static func material(color: Color, roughness: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat

static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.material_override = mat
	parent.add_child(node)
	return node

static func dial(parent: Node3D, pos: Vector3, maximum: int, caption: String) -> Node3D:
	var gauge := Node3D.new()
	gauge.position = pos
	# Face toward the driver, who is behind the dashboard along -Z.
	gauge.rotation.y = PI
	parent.add_child(gauge)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256"><rect width="256" height="256" fill="#151b21"/><circle cx="128" cy="128" r="124" fill="#151b21" stroke="#69717a" stroke-width="4"/>'
	for i in range(27):
		var angle := deg_to_rad(-220.0 + i * 10.0)
		var inner := 96.0 if i % 2 == 0 else 104.0
		var a := Vector2(128, 128) + Vector2(cos(angle), sin(angle)) * inner
		var b := Vector2(128, 128) + Vector2(cos(angle), sin(angle)) * 114.0
		svg += '<path d="M %.2f %.2f L %.2f %.2f" stroke="#dfe4e6" stroke-width="2"/>' % [a.x, a.y, b.x, b.y]
		if i % 4 == 0:
			var p := Vector2(128, 128) + Vector2(cos(angle), sin(angle)) * 80.0
			var number := Label3D.new()
			number.text = str(int(float(i) / 26.0 * maximum))
			number.font_size = 32
			number.pixel_size = 0.00028
			number.outline_size = 0
			number.position = Vector3((p.x - 128.0) / 256.0 * 0.175, -(p.y - 128.0) / 256.0 * 0.175, 0.002)
			gauge.add_child(number)
	svg += '</svg>'
	var unit := Label3D.new()
	unit.text = caption
	unit.font_size = 28
	unit.pixel_size = 0.00025
	unit.outline_size = 0
	unit.position = Vector3(0, -0.04, 0.002)
	gauge.add_child(unit)
	var image := Image.new()
	image.load_svg_from_string(svg)
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.175, 0.175)
	face.mesh = quad
	var mat := material(Color.WHITE)
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face.material_override = mat
	gauge.add_child(face)
	var needle := Node3D.new()
	needle.position.z = 0.001
	gauge.add_child(needle)
	box(needle, Vector3(0.004, 0.068, 0.001), Vector3(0, 0.027, 0), material(Color(0.85, 0.22, 0.10)))
	return needle

static func build(car: Node3D) -> void:
	var root := Node3D.new()
	root.name = "CockpitInterior"
	car.add_child(root)
	car.cockpit_node = root
	var leather := material(Color(0.045, 0.05, 0.055))
	var trim := material(Color(0.24, 0.26, 0.28), 0.35, 0.65)
	box(root, Vector3(1.72, 0.2, 0.55), Vector3(0, 0.66, 0.6), leather)
	box(root, Vector3(1.68, 0.025, 0.035), Vector3(0, 0.69, 0.3), trim)
	box(root, Vector3(0.48, 0.065, 0.27), Vector3(-0.35, 0.87, 0.46), leather)
	box(root, Vector3(0.3, 0.38, 0.36), Vector3(0.2, 0.4, 0.32), leather)
	for x in [-0.72, 0.05, 0.30, 0.7]:
		box(root, Vector3(0.13, 0.065, 0.02), Vector3(x, 0.75, 0.315), material(Color(0.012, 0.015, 0.018)))
		for line in range(4):
			box(root, Vector3(0.115, 0.003, 0.024), Vector3(x, 0.73 + line * 0.012, 0.3), trim)
	car.speed_needle = dial(root, Vector3(-0.45, 0.78, 0.315), 260, "km/h")
	car.rpm_needle = dial(root, Vector3(-0.25, 0.78, 0.315), 8, "rpm x1000")
	var display := Label3D.new()
	display.font_size = 32
	display.pixel_size = 0.0007
	display.outline_size = 0
	display.modulate = Color(0.78, 0.88, 0.8)
	display.rotation.y = PI
	display.position = Vector3(-0.35, 0.655, 0.295)
	root.add_child(display)
	car.cluster_gear_lbl = display
	var wheel := Node3D.new()
	wheel.position = Vector3(-0.35, 0.74, 0.02)
	wheel.rotation.x = deg_to_rad(-15)
	root.add_child(wheel)
	car.steering_wheel_node = wheel
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.158
	torus.outer_radius = 0.185
	torus.rings = 64
	torus.ring_segments = 16
	rim.mesh = torus
	rim.rotation.x = PI / 2.0
	rim.material_override = leather
	wheel.add_child(rim)
	box(wheel, Vector3(0.3, 0.027, 0.025), Vector3.ZERO, trim)
	box(wheel, Vector3(0.03, 0.15, 0.025), Vector3(0, -0.075, 0), trim)
	box(wheel, Vector3(0.13, 0.095, 0.055), Vector3(0, 0, -0.02), leather)
	# Side trims frame the road without a solid mirror blocking the view.
	for side in [-1.0, 1.0]:
		# The generic cockpit has no authored roof: do not put floating pillars in the windshield.
		box(root, Vector3(0.065, 0.3, 0.95), Vector3(side * 0.85, 0.58, -0.12), leather)
	car.hood_mesh_inst = box(root, Vector3(1.7, 0.08, 1.35), Vector3(0, 0.54, 1.55), material(Color(0.18, 0.2, 0.22), 0.3, 0.5))
