extends SceneTree

var errors := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1

func _init() -> void:
	call_deferred("run")

func run() -> void:
	check(TrafficVehicle.following_speed(0.0, 0.0) == 0.0, "Bumper-to-bumper queue must stop")
	check(TrafficVehicle.following_speed(25.0, 10.0) > TrafficVehicle.following_speed(25.0, 0.0), "Moving leader should permit a higher following speed")
	check(TrafficVehicle.following_speed(10.0, 0.0) < TrafficVehicle.following_speed(30.0, 0.0), "Speed must decrease as gap closes")
	var points: Array[Vector3] = [Vector3.ZERO, Vector3(0, 0, 30), Vector3(10, 0, 55), Vector3(30, 0, 80), Vector3(100, 0, 80)]
	var follower := TrafficVehicle.new()
	var leader := TrafficVehicle.new()
	root.add_child(follower)
	root.add_child(leader)
	follower.set_physics_process(false)
	leader.set_physics_process(false)
	follower.set_waypoints(points, 0, 2.8)
	leader.set_waypoints(points, 1, 2.8)
	leader.velocity = Vector3(0, 0, 8)
	var found := follower._route_leader(65.0)
	check(found.y >= 0.0, "Leader must be detected along curved lane")
	leader.position.x += 6.0
	check(follower._route_leader(30.0).y < 0.0, "Vehicle in opposing lane must not be treated as leader")
	leader.position = Vector3(-2.8, 0.1, 35)
	leader.velocity = Vector3.ZERO
	follower.current_speed_kmh = 60.0
	# Integrate the following model for ten seconds against a stationary queue.
	var travelled := 0.0
	var speed := 60.0 / 3.6
	for tick in range(1200):
		var gap := 30.5 - travelled
		var safe := TrafficVehicle.following_speed(gap, 0.0)
		speed = move_toward(speed, safe, (9.0 if gap < 8.0 else 5.0) / 120.0)
		travelled += speed / 120.0
	check(travelled < 30.5, "Follower must stop before contact")
	check(speed < 0.2, "Follower must settle at a standstill")
	follower.free()
	leader.free()
	print("TRAFFIC FOLLOWING: %d failures" % errors)
	quit(1 if errors else 0)
