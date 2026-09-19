# traffic_light.gd
# Cột đèn tín hiệu giao thông 3 màu (Xanh / Vàng / Đỏ) với chu kỳ tự động và cảm biến vi phạm
class_name TrafficLight
extends Node3D

signal violation_detected(car_node: Node, light_state: String)

enum LightState { GREEN, YELLOW, RED }
var current_state: LightState = LightState.GREEN

@export var green_duration: float = 22.0
@export var yellow_duration: float = 3.5
@export var red_duration: float = 16.0

var state_timer: float = 0.0

# Mesh và Materials của 3 bóng đèn
var mat_red: StandardMaterial3D
var mat_yellow: StandardMaterial3D
var mat_green: StandardMaterial3D

var light_source: OmniLight3D
var stop_sensor: Area3D

func _ready() -> void:
	_build_3d_pole()
	_setup_materials()
	_setup_sensor()
	_update_visuals()

func _build_3d_pole() -> void:
	# 1. Thân cột kim loại xám
	var pole_mesh = CylinderMesh.new()
	pole_mesh.top_radius = 0.09
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 5.2
	var pole_mat = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.22, 0.25, 0.28)
	pole_mat.metallic = 0.85
	pole_mat.roughness = 0.35

	var pole_inst = MeshInstance3D.new()
	pole_inst.mesh = pole_mesh
	pole_inst.material_override = pole_mat
	pole_inst.position = Vector3(0, 2.6, 0)
	add_child(pole_inst)

	# 2. Cần vươn ngang
	var arm_mesh = CylinderMesh.new()
	arm_mesh.top_radius = 0.06
	arm_mesh.bottom_radius = 0.06
	arm_mesh.height = 2.8
	var arm_inst = MeshInstance3D.new()
	arm_inst.mesh = arm_mesh
	arm_inst.material_override = pole_mat
	arm_inst.position = Vector3(1.2, 5.0, 0)
	arm_inst.rotation = Vector3(0, 0, deg_to_rad(90.0))
	add_child(arm_inst)

	# 3. Hộp đèn tín hiệu (Traffic Light Box)
	var box_mesh = BoxMesh.new()
	box_mesh.size = Vector3(0.55, 1.45, 0.45)
	var box_mat = StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.12, 0.13, 0.15)
	box_mat.roughness = 0.8
	box_mat.metallic = 0.1

	var box_inst = MeshInstance3D.new()
	box_inst.mesh = box_mesh
	box_inst.material_override = box_mat
	box_inst.position = Vector3(2.2, 4.8, 0)
	add_child(box_inst)

	# 4. Ba bóng đèn tròn (Đỏ / Vàng / Xanh)
	var lamp_mesh = CylinderMesh.new()
	lamp_mesh.top_radius = 0.16
	lamp_mesh.bottom_radius = 0.16
	lamp_mesh.height = 0.08

	# Đèn Đỏ (Trên cùng)
	mat_red = StandardMaterial3D.new()
	mat_red.albedo_color = Color(0.35, 0.05, 0.05)
	var lamp_red = MeshInstance3D.new()
	lamp_red.mesh = lamp_mesh
	lamp_red.material_override = mat_red
	lamp_red.position = Vector3(2.2, 5.25, 0.22)
	lamp_red.rotation = Vector3(deg_to_rad(90.0), 0, 0)
	add_child(lamp_red)

	# Đèn Vàng (Ở giữa)
	mat_yellow = StandardMaterial3D.new()
	mat_yellow.albedo_color = Color(0.35, 0.30, 0.05)
	var lamp_yel = MeshInstance3D.new()
	lamp_yel.mesh = lamp_mesh
	lamp_yel.material_override = mat_yellow
	lamp_yel.position = Vector3(2.2, 4.80, 0.22)
	lamp_yel.rotation = Vector3(deg_to_rad(90.0), 0, 0)
	add_child(lamp_yel)

	# Đèn Xanh (Dưới cùng)
	mat_green = StandardMaterial3D.new()
	mat_green.albedo_color = Color(0.05, 0.35, 0.10)
	var lamp_grn = MeshInstance3D.new()
	lamp_grn.mesh = lamp_mesh
	lamp_grn.material_override = mat_green
	lamp_grn.position = Vector3(2.2, 4.35, 0.22)
	lamp_grn.rotation = Vector3(deg_to_rad(90.0), 0, 0)
	add_child(lamp_grn)

	# Nguồn sáng OmniLight tỏa sáng rực rỡ
	light_source = OmniLight3D.new()
	light_source.position = Vector3(2.2, 4.8, 0.6)
	light_source.omni_range = 14.0
	light_source.light_energy = 2.5
	add_child(light_source)

func _setup_materials() -> void:
	mat_red.emission_enabled = true
	mat_yellow.emission_enabled = true
	mat_green.emission_enabled = true

func _setup_sensor() -> void:
	# Cảm biến vạch dừng kiểm tra xe vượt đèn đỏ
	stop_sensor = Area3D.new()
	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(14.0, 3.5, 3.0)
	col.shape = shape
	stop_sensor.add_child(col)
	stop_sensor.position = Vector3(2.2, 1.75, 1.5)
	add_child(stop_sensor)
	stop_sensor.body_entered.connect(_on_vehicle_entered_intersection)

func _process(delta: float) -> void:
	state_timer += delta

	match current_state:
		LightState.GREEN:
			if state_timer >= green_duration:
				_set_state(LightState.YELLOW)
		LightState.YELLOW:
			if state_timer >= yellow_duration:
				_set_state(LightState.RED)
		LightState.RED:
			if state_timer >= red_duration:
				_set_state(LightState.GREEN)

func _set_state(new_state: LightState) -> void:
	current_state = new_state
	state_timer = 0.0
	_update_visuals()

func _update_visuals() -> void:
	if not mat_red or not mat_yellow or not mat_green:
		return

	match current_state:
		LightState.GREEN:
			mat_red.emission = Color(0, 0, 0)
			mat_red.emission_energy_multiplier = 0.0
			mat_yellow.emission = Color(0, 0, 0)
			mat_yellow.emission_energy_multiplier = 0.0
			mat_green.emission = Color(0.1, 1.0, 0.25)
			mat_green.emission_energy_multiplier = 4.5
			if light_source:
				light_source.light_color = Color(0.2, 1.0, 0.35)
				light_source.light_energy = 2.2

		LightState.YELLOW:
			mat_red.emission = Color(0, 0, 0)
			mat_red.emission_energy_multiplier = 0.0
			mat_yellow.emission = Color(1.0, 0.85, 0.1)
			mat_yellow.emission_energy_multiplier = 5.0
			mat_green.emission = Color(0, 0, 0)
			mat_green.emission_energy_multiplier = 0.0
			if light_source:
				light_source.light_color = Color(1.0, 0.85, 0.1)
				light_source.light_energy = 2.8

		LightState.RED:
			mat_red.emission = Color(1.0, 0.1, 0.05)
			mat_red.emission_energy_multiplier = 5.5
			mat_yellow.emission = Color(0, 0, 0)
			mat_yellow.emission_energy_multiplier = 0.0
			mat_green.emission = Color(0, 0, 0)
			mat_green.emission_energy_multiplier = 0.0
			if light_source:
				light_source.light_color = Color(1.0, 0.15, 0.1)
				light_source.light_energy = 3.2

func _on_vehicle_entered_intersection(body: Node) -> void:
	if current_state == LightState.RED:
		if body is VehicleBody3D:
			# Kiểm tra xe đi theo chiều tiến vào giao lộ
			var forward_motion = body.linear_velocity.dot(global_transform.basis.z)
			if forward_motion > 2.0 or body.linear_velocity.length() > 3.0:
				print("[TRAFFIC LIGHT] 🚨 PHÁT HIỆN VƯỢT ĐÈN ĐỎ: ", body.name)
				violation_detected.emit(body, "RED_LIGHT")

func is_red() -> bool:
	return current_state == LightState.RED

func is_yellow() -> bool:
	return current_state == LightState.YELLOW

func is_green() -> bool:
	return current_state == LightState.GREEN
