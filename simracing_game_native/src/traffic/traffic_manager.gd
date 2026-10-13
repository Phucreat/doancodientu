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
	set_player(player)

	if waypoints.size() < 10:
		return

	print("[TRAFFIC MANAGER] Khởi tạo Hệ thống Giao Thông Đô Thị & Cảnh Sát...")

	var gm = get_node_or_null("/root/GameManager")
	var road_rules: bool = gm == null or gm.uses_road_rules()
	traffic_system.enabled = road_rules
	traffic_system.pursuit_enabled = false
	if not road_rules:
		return
	# These maps have no junctions: no arbitrary signals or pursuing police.
	var vehicle_count: int = int(gm.active_challenge.get("traffic_count", 12)) if gm and gm.current_mode == gm.GameMode.CAREER else 12
	traffic_system.speed_limit_kmh = float(gm.active_challenge.get("speed_limit", 80.0)) if gm and gm.current_mode == gm.GameMode.CAREER else 80.0
	if vehicle_count == 0:
		return
	var step = int((pts.size() - 20) / vehicle_count)
	for i in range(vehicle_count):
		var wp_idx = (10 + i * step) % pts.size()
		var p = pts[wp_idx]
		var is_forward = (i % 2 == 0)
		var route: Array[Vector3] = pts.duplicate()
		if not is_forward:
			route.reverse()
			wp_idx = pts.size() - 1 - wp_idx

		var tv = TrafficVehicleScript.new()
		tv.position = p + Vector3(0, 0.2, 0)
		add_child(tv)
		tv.set_waypoints(route, wp_idx, 2.8)
		tv.max_speed_kmh = minf(tv.max_speed_kmh, traffic_system.speed_limit_kmh)
		tv.current_speed_kmh = minf(tv.current_speed_kmh, tv.max_speed_kmh)
		traffic_vehicles.append(tv)



func set_player(player: Node) -> void:
	player_car = player
	if traffic_system and traffic_system.has_method("set_player"):
		traffic_system.set_player(player)

func _on_red_light_violation(body: Node, _state: String) -> void:
	if body == player_car and traffic_system:
		traffic_system.trigger_violation("RED_LIGHT", 1500000, 1)

# Vehicles remain on their routes. Never teleport them into the player's path.
