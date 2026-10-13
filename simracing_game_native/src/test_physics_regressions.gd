extends SceneTree

var errors := 0
var world: Node3D
var car: CarBase
var wall: StaticBody3D
const Models = ["ferrari_f40", "mercedes_w210", "bugatti_centodieci"]

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("[PHYSICS FAIL] " + label)
		errors += 1

func _init() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in range(maxi(1, ceili(count * Engine.physics_ticks_per_second / 120.0))): await physics_frame

func box(size: Vector3, pos: Vector3, road := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = pos
	if road: body.add_to_group("road_surface")
	world.add_child(body)
	return body

func setup(model := "ferrari_f40", with_floor := true) -> void:
	world = Node3D.new()
	root.add_child(world)
	if with_floor: box(Vector3(200, 1, 200), Vector3(0, -0.5, 0), true)
	car = load("res://src/vehicles/" + model + ".tscn").instantiate()
	car.position = Vector3(0, 0.6, 0)
	world.add_child(car)
	car.set_physics_process(false)
	car.startup_grace_timer = 0.0
	await frames(150)

func cleanup() -> void:
	world.queue_free()
	await process_frame
	await physics_frame

func wall_hit(speed: float, direction: Vector3, yaw := 0.0, model := "ferrari_f40") -> float:
	await setup(model)
	car.rotation.y = yaw
	# Lift the sideways test clear of tire friction so it actually reaches the wall.
	if yaw != 0.0: car.position = Vector3(0, 2, 5)
	wall = box(Vector3(30, 6, 0.3), Vector3(0, 3, 8))
	if direction.z < 0.0: wall.position.z = -8
	car.linear_velocity = direction * speed / 3.6
	await frames(190)
	var health := car.vehicle_health
	print("[PHYSICS] wall ", model, " ", speed, " km/h yaw=", yaw, " health=", health)
	check(health < 99.0, "Real wall impact must damage " + model)
	var once := health
	await frames(100)
	check(absf(car.vehicle_health - once) < 0.2, "Resting against a wall must not repeatedly charge damage")
	await cleanup()
	return health

func run() -> void:
	if "--60hz" in OS.get_cmdline_user_args(): Engine.physics_ticks_per_second = 60
	print("[PHYSICS] tick rate=", Engine.physics_ticks_per_second)
	# Real rigid-body contacts, not direct calls to the damage formula.
	var low := await wall_hit(20, Vector3.FORWARD)
	var moderate := await wall_hit(50, Vector3.BACK)
	var high := await wall_hit(100, Vector3.BACK)
	check(low > moderate and moderate > high, "Impact severity must scale with speed")
	check(low > 85 and moderate > 20, "Low/moderate wall impacts must not instantly total a healthy car")
	check(high < 20, "High-speed frontal wall impact must cause major damage")
	await wall_hit(60, Vector3.BACK, PI * 0.5)
	for model in ["mercedes_w210", "bugatti_centodieci"]:
		await wall_hit(80, Vector3.BACK, 0.0, model)

	await setup()
	car.linear_velocity = Vector3(0, 0, 100.0 / 3.6)
	car.brake = 85.0
	await frames(300)
	print("[PHYSICS] emergency braking health=", car.vehicle_health)
	check(car.vehicle_health == 100.0, "Emergency braking is not a crash")
	await cleanup()

	await setup()
	# A 12 cm rounded road hump, approximated with a convex trapezoid.
	var hump := StaticBody3D.new()
	hump.add_to_group("road_surface")
	var shape := ConvexPolygonShape3D.new()
	var vertices := PackedVector3Array()
	for x in [-5.0, 5.0]:
		for p in [Vector2(4, 0), Vector2(5, 0.12), Vector2(7, 0.12), Vector2(8, 0)]:
			vertices.append(Vector3(x, p.y, p.x))
	shape.points = vertices
	var col := CollisionShape3D.new()
	col.shape = shape
	hump.add_child(col)
	world.add_child(hump)
	car.linear_velocity = Vector3(0, 0, 40.0 / 3.6)
	await frames(200)
	print("[PHYSICS] 12cm hump at 40km/h health=", car.vehicle_health, " z=", car.position.z)
	check(car.vehicle_health >= 95.0 and not car.is_wrecked, "Moderate speed over a hump must be survivable")
	check(car.position.z > 9.0, "Car must actually cross the hump")
	await cleanup()

	await setup()
	car.position.y = 10
	car.linear_velocity = Vector3(0, -14, 0)
	car.prev_velocity = car.linear_velocity
	await frames(180)
	print("[PHYSICS] hard landing health=", car.vehicle_health)
	check(car.vehicle_health < 90.0, "Hard falls must still damage the car")
	await cleanup()

	await setup()
	car.apply_damage(65)
	check(car.vehicle_health == 35.0 and not car.is_wrecked, "A 65-point hit must leave 35 health")
	car.apply_damage(35)
	car.set_physics_process(true)
	await frames(4)
	check(car.brake == 85.0 and car.engine_force == 0.0, "Wrecked car must hold brakes and disable drive")
	car.respawn_at_start()
	check(car.vehicle_health == 100.0 and not car.is_wrecked and car._impact_contacts.is_empty(), "Recovery must clear damage and stale contacts")
	car.startup_grace_timer = 0.0
	car.plunge_into_water()
	await frames(4)
	check(not car.engine_fire.emitting, "Submerged car must not reignite")
	await cleanup()

	await setup()
	var parked := TrafficVehicle.new()
	world.add_child(parked)
	parked.set_physics_process(false)
	parked.position = Vector3(0, 0, 8)
	var nearby := TrafficVehicle.new()
	world.add_child(nearby)
	nearby.set_physics_process(false)
	nearby.position = Vector3(3.5, 0, 7)
	car.linear_velocity = Vector3(0, 0, 60.0 / 3.6)
	await frames(120)
	print("[PHYSICS] car into traffic player=", car.vehicle_health, " hit=", parked.vehicle_health, " nearby=", nearby.vehicle_health)
	check(car.vehicle_health < 100 and parked.vehicle_health < 100, "Actual vehicle contact must damage both involved cars")
	check(nearby.vehicle_health == 100, "Nearby car without contact must not receive damage")
	check(not parked.is_wrecked, "Moderate collision must not automatically destroy the AI car")
	await cleanup()

	await setup()
	var follower := TrafficVehicle.new()
	world.add_child(follower)
	var route: Array[Vector3] = [Vector3(0, 0, -20), Vector3(0, 0, 40), Vector3(0, 0, 80)]
	follower.set_waypoints(route, 0, 0.0)
	follower.position = Vector3(0, 0, -7)
	follower.current_speed_kmh = 90
	follower.max_speed_kmh = 90
	await frames(100)
	print("[PHYSICS] AI rear impact player=", car.vehicle_health, " AI=", follower.vehicle_health)
	check(car.vehicle_health < 100, "Kinematic AI impact must be registered by the stationary player")
	await cleanup()


	await setup()
	var scenery := RoadsideScenery.new()
	world.add_child(scenery)
	scenery._house(Vector3(0, 0, 12), Vector3.BACK)
	car.linear_velocity = Vector3(0, 0, 50.0 / 3.6)
	await frames(180)
	print("[PHYSICS] real village house at 50km/h health=", car.vehicle_health)
	check(car.vehicle_health < 95.0 and car.vehicle_health > 20.0, "Actual village house must damage car without a false instant total loss")
	check(car.position.z < 8.5, "Car must not pass through the house")
	await cleanup()

	# Continuous road: physics ray checks at segment boundaries and across curbs.
	world = Node3D.new()
	root.add_child(world)
	var points: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0.5, 20), Vector3(5, 1, 40), Vector3(50, 1, 40), Vector3(50, 0, 0)]
	preload("res://src/tracks/road_surface.gd").build(world, points, 10.0, 8.0)
	await frames(2)
	for point in points:
		var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3, point - Vector3.UP))
		check(not hit.is_empty(), "Continuous road must support tires at every seam")
	await cleanup()
	print("[PHYSICS] COMPLETE errors=", errors)
	quit(1 if errors else 0)
