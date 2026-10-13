extends RefCounted

class BreakawayProp extends RigidBody3D:
	func take_crash_impact(velocity: Vector3, _damage: float) -> void:
		if not freeze: return
		freeze = false
		sleeping = false
		apply_central_impulse(velocity.limit_length(25.0) * mass * 0.65)
		apply_torque_impulse(Vector3(velocity.z, 0, -velocity.x) * mass * 0.15)

static func solid(mesh: MeshInstance3D) -> void:
	mesh.create_convex_collision(true, false)
	for child in mesh.get_children():
		if child is StaticBody3D: child.add_to_group("solid_scenery")

static func box(parent: Node3D, size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	body.add_to_group("solid_scenery")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = center
	body.add_child(col)
	parent.add_child(body)

static func breakaway(root: Node3D, weight := 18.0) -> RigidBody3D:
	var body := BreakawayProp.new()
	body.name = "BreakawayProp"
	body.mass = weight
	body.freeze = true
	body.continuous_cd = true
	body.add_to_group("movable_scenery")
	var visuals := root.get_children()
	root.add_child(body)
	for node in visuals: node.reparent(body, false)
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		var col := CollisionShape3D.new()
		col.shape = mesh.mesh.create_convex_shape(true, false)
		col.transform = body.global_transform.affine_inverse() * mesh.global_transform
		body.add_child(col)
	return body
