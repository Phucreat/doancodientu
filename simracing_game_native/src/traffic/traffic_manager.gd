# traffic_manager.gd
# Điều phối toàn bộ mạng lưới giao thông AI, Đèn tín hiệu và Xe Cảnh Sát
class_name TrafficManager
extends Node3D

const TrafficVehicleScript = preload("res://src/traffic/traffic_vehicle.gd")
const PoliceCarScript = preload("res://src/traffic/police_car.gd")
const TrafficLightScript = preload("res://src/traffic/traffic_light.gd")
const TrafficSystemScript = preload("res://src/traffic/traffic_system.gd")

var traffic_vehicles: Array = []
var police_cars: Array = []
var traffic_lights: Array = []

var traffic_system: Node = null
var player_car: Node = null
var waypoints: Array[Vector3] = []

var recycle_timer: float = 0.0

func _ready() -> void:
	traffic_system = TrafficSystemScript.new()
	traffic_system.name = "TrafficSystem"
	add_child(traffic_system)

func setup_traffic(pts: Array[Vector3], player: Node) -> void:
	waypoints = pts
	player_car = player
	if traffic_system and traffic_system.has_method("set_player"):
		traffic_system.set_player(player)

	if waypoints.size() < 10:
		return

	print("[TRAFFIC MANAGER] Khởi tạo Hệ thống Giao Thông Đô Thị & Cảnh Sát...")

	# 1. Sinh các cột đèn tín hiệu giao thông (Traffic Lights) tại các nút giao lộ
	var light_indices = [5, int(pts.size() * 0.28), int(pts.size() * 0.55), int(pts.size() * 0.80)]
	for idx in light_indices:
		var p = pts[idx % pts.size()]
		var next_p = pts[(idx + 1) % pts.size()]
		var dir = (next_p - p).normalized()
		var right_vec = dir.cross(Vector3.UP).normalized()

		var tl = TrafficLightScript.new()
		tl.position = p + right_vec * 6.5
		tl.rotation.y = atan2(dir.x, dir.z)
		tl.add_to_group("traffic_lights")
		add_child(tl)
		traffic_lights.append(tl)

		tl.violation_detected.connect(_on_red_light_violation)

	# 2. Sinh 12 Xe Dân Sự (Sedan, SUV, Truck, Taxi) lưu thông 2 chiều (cách xa vạch xuất phát 80m+)
	var vehicle_count = 12
	var step = int((pts.size() - 20) / vehicle_count)
	for i in range(vehicle_count):
		var wp_idx = (10 + i * step) % pts.size()
		var p = pts[wp_idx]
		var is_forward = (i % 2 == 0)
		var lane_offset = 2.8 if is_forward else -2.8

		var tv = TrafficVehicleScript.new()
		tv.position = p + Vector3(0, 0.2, 0)
		add_child(tv)
		tv.set_waypoints(pts, wp_idx, lane_offset)
		traffic_vehicles.append(tv)

	# 3. Sinh 2 Xe Cảnh Sát Tuần Tra (Police Interceptors)
	for i in range(2):
		var p_idx = (18 + i * int(pts.size() * 0.5)) % pts.size()
		var p = pts[p_idx]

		var police = PoliceCarScript.new()
		police.position = p + Vector3(0, 0.2, 0)
		add_child(police)
		police.set_waypoints(pts, p_idx, -2.8)
		police_cars.append(police)
		if traffic_system and traffic_system.has_method("register_police"):
			traffic_system.register_police(police)

	print("[TRAFFIC MANAGER] Đã sinh thành công: %d xe dân sự, %d xe cảnh sát, %d cột đèn giao thông." % [traffic_vehicles.size(), police_cars.size(), traffic_lights.size()])

func _on_red_light_violation(body: Node, _state: String) -> void:
	if body == player_car and traffic_system:
		traffic_system.trigger_violation("RED_LIGHT", 1500000, 1)

func _process(delta: float) -> void:
	if not player_car or waypoints.is_empty():
		return

	# Tối ưu hóa: Điều phối xe AI luôn xuất hiện quanh người chơi (Traffic Recycling)
	recycle_timer += delta
	if recycle_timer >= 3.0:
		recycle_timer = 0.0
		_recycle_distant_vehicles()

func _recycle_distant_vehicles() -> void:
	var p_pos = player_car.global_position
	var p_fwd = player_car.global_transform.basis.z

	for tv in traffic_vehicles:
		if is_instance_valid(tv):
			var d = tv.global_position.distance_to(p_pos)
			if d > 280.0:
				var spawn_pos = p_pos + p_fwd * randf_range(90.0, 160.0) + player_car.global_transform.basis.x * (2.8 if randf() > 0.5 else -2.8)
				var closest_idx = 0
				var min_dist = 999999.0
				for idx in range(0, waypoints.size(), 4):
					var wd = spawn_pos.distance_to(waypoints[idx])
					if wd < min_dist:
						min_dist = wd
						closest_idx = idx

				tv.global_position = waypoints[closest_idx] + Vector3(0, 0.2, 0)
				tv.current_wp_idx = closest_idx
				tv.current_speed_kmh = randf_range(45.0, 70.0)
