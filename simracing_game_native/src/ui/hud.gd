# hud.gd
# Giao diện Bảng đồng hồ Taplo xe đua thể thao chuyên nghiệp & Lễ hội Forza Horizon
class_name MotorsportHUD
extends CanvasLayer

@export var car: CarBase
@export var network: NetworkManager
var circuit: Node

@onready var lbl_speed: Label = $Cluster/SpeedBox/LblSpeed
@onready var lbl_rpm: Label = $Cluster/RPMBox/LblRPM
@onready var lbl_gear: Label = $Cluster/GearBox/LblGear
@onready var bar_rpm: ProgressBar = $Cluster/RPMBar
@onready var bar_clutch: ProgressBar = $TelemetryBox/Pedals/ClutchBar
@onready var bar_brake: ProgressBar = $TelemetryBox/Pedals/BrakeBar
@onready var bar_throttle: ProgressBar = $TelemetryBox/Pedals/ThrottleBar
@onready var lbl_ffb: Label = $TelemetryBox/FFBBox/LblFFB
@onready var lbl_network: Label = $TopBar/LblNetworkStatus
@onready var help_panel: PanelContainer = $HelpPanel

# Gương chiếu hậu & Đèn tín hiệu giao thông
@onready var mirror_cam: Camera3D = $RearviewMirror/SubViewportContainer/SubViewport/MirrorCamera
@onready var lbl_turn_left: Label = $Cluster/LblTurnLeft
@onready var lbl_turn_right: Label = $Cluster/LblTurnRight
@onready var lbl_hazard: Label = $Cluster/LblHazard

# Cổng Bắn Tốc Độ Forza Speed Trap
@onready var speed_trap_banner: PanelContainer = $SpeedTrapBanner
@onready var lbl_trap_speed: Label = $SpeedTrapBanner/VBox/LblTrapSpeed
@onready var lbl_trap_stars: Label = $SpeedTrapBanner/VBox/LblTrapStars
@onready var flash_overlay: ColorRect = $FlashOverlay

# Thời gian Vòng đua & Đếm ngược Xuất Phát
@onready var countdown_label: Label = $CountdownLabel
@onready var lbl_lap: Label = $LapTimePanel/VBox/LblLap
@onready var lbl_lap_time: Label = $LapTimePanel/VBox/LblLapTime
@onready var lbl_best_lap: Label = $LapTimePanel/VBox/LblBestLap
@onready var mini_map_draw: Control = $MiniMapPanel/MiniMapDraw

# Traffic Violation & Wanted UI
var violation_banner: PanelContainer
var lbl_violation_text: Label
var violation_display_timer: float = 0.0

var wanted_panel: PanelContainer
var lbl_wanted_stars: Label
var wanted_stars_count: int = 0
var wanted_flash_timer: float = 0.0

var speed_limit_panel: PanelContainer
var lbl_speed_limit: Label

# Health, Fuel, Crash & Refueling UI
var health_panel: PanelContainer = null
var hp_bar: ProgressBar = null
var lbl_hp_val: Label = null

var fuel_panel: PanelContainer = null
var fuel_bar: ProgressBar = null
var lbl_fuel_val: Label = null

var refuel_banner: PanelContainer = null
var lbl_refuel_text: Label = null
var refuel_display_timer: float = 0.0

var crash_banner: PanelContainer = null
var lbl_crash: Label = null

var lap_banner: PanelContainer = null
var lbl_lap_banner: Label = null
var lap_display_timer: float = 0.0

var victory_banner: PanelContainer = null
var lbl_victory_title: Label = null
var lbl_victory_stats: Label = null
var victory_display_timer: float = 0.0
var car_signals_connected: bool = false

var control_warning: Label
const Guidance = preload("res://src/ui/driver_guidance.gd")
var rescue_button: Button
var damage_notice: Label
var damage_notice_timer := 0.0
var damage_notice_total := 0.0
var prev_h: bool = false
var telemetry_visible := false
var prev_f8 := false
var mission_label: Label
var speed_trap_display_timer: float = 0.0
var flash_timer: float = 0.0

# Countdown logic
var countdown_active: bool = false
var countdown_timer: float = 0.0
var countdown_step: int = 0 # 0: 3, 1: 2, 2: 1, 3: GO!

# Tọa độ điểm đường đua cho Mini-map
var map_points_2d: PackedVector2Array = PackedVector2Array()
var map_min: Vector2 = Vector2.ZERO
var map_max: Vector2 = Vector2.ZERO

func _ready() -> void:
	if mini_map_draw:
		mini_map_draw.draw.connect(_on_mini_map_draw)
	if help_panel:
		help_panel.visible = false
	control_warning = Label.new()
	control_warning.position = Vector2(280, 200)
	control_warning.size = Vector2(1000, 85)
	control_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	control_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	control_warning.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	control_warning.add_theme_color_override("font_shadow_color", Color.BLACK)
	control_warning.add_theme_constant_override("shadow_offset_y", 2)
	control_warning.add_theme_font_size_override("font_size", 22)
	add_child(control_warning)
	control_warning.position = Vector2(560, 155)
	control_warning.size = Vector2(720, 64)
	control_warning.add_theme_font_size_override("font_size", 18)
	var notice_style := StyleBoxFlat.new()
	notice_style.bg_color = Color(0.025, 0.04, 0.065, 0.92)
	notice_style.content_margin_left = 18
	notice_style.content_margin_right = 18
	notice_style.content_margin_top = 12
	notice_style.content_margin_bottom = 12
	notice_style.corner_radius_top_left = 8
	notice_style.corner_radius_top_right = 8
	notice_style.corner_radius_bottom_left = 8
	notice_style.corner_radius_bottom_right = 8
	control_warning.add_theme_stylebox_override("normal", notice_style)
	damage_notice = Label.new()
	damage_notice.position = Vector2(20, 260)
	damage_notice.add_theme_font_size_override("font_size", 17)
	damage_notice.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
	damage_notice.add_theme_stylebox_override("normal", notice_style)
	damage_notice.visible = false
	add_child(damage_notice)
	_setup_traffic_ui()
	crash_banner.add_theme_stylebox_override("panel", notice_style)
	lbl_crash.modulate = Color(1.0, 0.8, 0.5)
	rescue_button.add_theme_color_override("font_color", Color(0.3, 0.95, 0.8))
	$TelemetryBox.visible = false
	$TopBar.visible = false
	$Cluster.pivot_offset = Vector2(220, 160)
	$Cluster.scale = Vector2(0.7, 0.7)
	mission_label = Label.new()
	mission_label.position = Vector2(28, 150)
	mission_label.size = Vector2(520, 90)
	mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_label.add_theme_font_size_override("font_size", 18)
	mission_label.add_theme_color_override("font_color", Color(0.85, 0.94, 0.9))
	mission_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	mission_label.add_theme_constant_override("shadow_offset_x", 1)
	mission_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(mission_label)
	var shortcuts := Label.new()
	shortcuts.text = "F11: trợ giúp   H: còi   R: số lùi   Backspace: cứu hộ khi dừng   F8: thông số rig"
	shortcuts.position = Vector2(28, 12)
	shortcuts.add_theme_font_size_override("font_size", 13)
	shortcuts.modulate = Color(0.8, 0.85, 0.88, 0.8)
	shortcuts.add_theme_color_override("font_shadow_color", Color.BLACK)
	shortcuts.add_theme_constant_override("shadow_offset_y", 2)
	add_child(shortcuts)

func start_countdown() -> void:
	countdown_active = true
	countdown_timer = 0.0
	countdown_step = 0
	if countdown_label:
		countdown_label.visible = true
		countdown_label.text = "3"
		countdown_label.modulate = Color(1.0, 0.2, 0.2) # Đỏ

func init_track_points(points_3d: Array[Vector3]) -> void:
	map_points_2d.clear()
	if points_3d.is_empty():
		return
	var min_x = 999999.0
	var max_x = -999999.0
	var min_z = 999999.0
	var max_z = -999999.0

	for p in points_3d:
		min_x = min(min_x, p.x)
		max_x = max(max_x, p.x)
		min_z = min(min_z, p.z)
		max_z = max(max_z, p.z)

	map_min = Vector2(min_x, min_z)
	map_max = Vector2(max_x, max_z)

	for p in points_3d:
		map_points_2d.append(Vector2(p.x, p.z))

func _process(delta: float) -> void:
	if control_warning:
		control_warning.text = Guidance.message(car, network)
		control_warning.visible = not control_warning.text.is_empty()
	damage_notice_timer = maxf(0.0, damage_notice_timer - delta)
	if damage_notice: damage_notice.visible = damage_notice_timer > 0.0 and is_instance_valid(car) and not car.is_wrecked
	if is_instance_valid(car) and car.is_wrecked and crash_banner:
		crash_banner.visible = true
		lbl_crash.text = Guidance.recovery_message(car)
		rescue_button.disabled = not car.can_request_recovery()
	var f8 := Input.is_key_pressed(KEY_F8)
	if f8 and not prev_f8:
		telemetry_visible = not telemetry_visible
		$TelemetryBox.visible = telemetry_visible
		$TopBar.visible = telemetry_visible
	prev_f8 = f8
	var game = get_node_or_null("/root/GameManager")
	if wanted_panel:
		wanted_panel.visible = wanted_stars_count > 0
	if speed_limit_panel:
		speed_limit_panel.visible = game == null or game.uses_road_rules()
		if lbl_speed_limit:
			lbl_speed_limit.text = str(int(game.active_challenge.get("speed_limit", 80))) if game and game.current_mode == game.GameMode.CAREER else "80"
	if mission_label and is_instance_valid(circuit) and circuit.drive_session:
		mission_label.text = circuit.drive_session.hint
		if is_instance_valid(car) and game and not game.is_free_drive() and not game.is_distance_challenge():
			var route = car.lap_route
			if route.points.size() >= 4:
				if route.complete():
					mission_label.text += "\nĐã đủ checkpoint • Tiếp tục về vạch đích"
				else:
					mission_label.text += "\nCheckpoint %d/%d • Điểm tiếp theo: %d m" % [route.next_gate - 2, route.points.size() - 2, int(car.global_position.distance_to(route.points[route.next_gate]))]
	# 1. Phím H ẩn / hiện bảng phím tắt
	var h_down = Input.is_key_pressed(KEY_F11)
	if h_down and not prev_h:
		if help_panel:
			help_panel.visible = not help_panel.visible
	prev_h = h_down

	# 2. Xử lý Đếm Ngược 3 - 2 - 1 - GO!
	if countdown_active:
		countdown_timer += delta
		if countdown_timer < 1.0:
			if countdown_step != 0:
				countdown_step = 0
				countdown_label.text = "3"
				countdown_label.modulate = Color(1.0, 0.2, 0.2) # Đỏ
		elif countdown_timer < 2.0:
			if countdown_step != 1:
				countdown_step = 1
				countdown_label.text = "2"
				countdown_label.modulate = Color(1.0, 0.8, 0.1) # Vàng
		elif countdown_timer < 3.0:
			if countdown_step != 2:
				countdown_step = 2
				countdown_label.text = "1"
				countdown_label.modulate = Color(0.2, 0.9, 0.3) # Xanh
		elif countdown_timer < 4.2:
			if countdown_step != 3:
				countdown_step = 3
				countdown_label.text = "GO!"
				countdown_label.modulate = Color(1.0, 1.0, 1.0)
				if car and car.has_method("activate_race"):
					car.activate_race()
		else:
			countdown_active = false
			if countdown_label:
				countdown_label.visible = false

	# 3. Đếm thời gian vòng đua từ CarBase
	if car:
		var gm = get_node_or_null("/root/GameManager")
		var cur_lap = car.lap_count
		var max_lap = car.total_laps
		lbl_lap.text = "🌄 FREE DRIVE" if gm and gm.is_free_drive() else "🏁 LAP " + str(min(cur_lap, max_lap)) + " / " + str(max_lap)
		if gm and gm.is_distance_challenge():
			lbl_lap.text = "ROAD MASTERY · LUYỆN LÁI"
		lbl_best_lap.visible = not (gm and (gm.is_free_drive() or gm.is_distance_challenge()))

		var lap_sec = car.current_lap_time
		var minutes = int(lap_sec / 60.0)
		var seconds = int(fmod(lap_sec, 60.0))
		var millis = int(fmod(lap_sec * 100.0, 100.0))
		lbl_lap_time.text = "%02d:%02d.%02d" % [minutes, seconds, millis]

		if car.best_lap_time < 999.0:
			var b_min = int(car.best_lap_time / 60.0)
			var b_sec = int(fmod(car.best_lap_time, 60.0))
			var b_ms = int(fmod(car.best_lap_time * 100.0, 100.0))
			lbl_best_lap.text = "⚡ BEST: %02d:%02d.%02d" % [b_min, b_sec, b_ms]
		else:
			lbl_best_lap.text = "⚡ BEST: --:--.--"

	# 4. Hiệu ứng Banner Bắn Tốc Độ
	if speed_trap_display_timer > 0.0:
		speed_trap_display_timer -= delta
		if speed_trap_display_timer <= 0.0:
			speed_trap_banner.visible = false

	# 5. Hiệu ứng lóe chớp Flash khi bị bắn tốc độ
	if flash_timer > 0.0:
		flash_timer -= delta
		flash_overlay.color.a = clampf(flash_timer * 4.0, 0.0, 0.7)
	else:
		flash_overlay.color.a = 0.0

	# 5b. Hiệu ứng Banner Vi Phạm Giao Thông & Nhấp Nháy Sao Truy Nã
	if violation_display_timer > 0.0:
		violation_display_timer -= delta
		if violation_display_timer <= 0.0 and violation_banner:
			violation_banner.visible = false

	# 5c. Hiệu ứng Banner Tiếp Nhiên Liệu Trạm Xăng
	if refuel_display_timer > 0.0:
		refuel_display_timer -= delta
		if refuel_display_timer <= 0.0 and refuel_banner:
			refuel_banner.visible = false

	# 5d. Hiệu ứng Banner Hoàn Thành Vòng Đua (Lap Complete Banner)
	if lap_display_timer > 0.0:
		lap_display_timer -= delta
		if lap_display_timer <= 0.0 and lap_banner:
			lap_banner.visible = false

	# 5e. Hiệu ứng Banner Chiến Thắng Về Đích (Victory Celebration Banner)
	if victory_display_timer > 0.0:
		victory_display_timer -= delta

	if wanted_stars_count > 0:
		wanted_flash_timer += delta
		if wanted_panel:
			var flash_red = int(wanted_flash_timer * 6.0) % 2 == 0
			wanted_panel.modulate = Color(1.0, 0.3, 0.3) if flash_red else Color(1.0, 1.0, 1.0)
	else:
		if wanted_panel:
			wanted_panel.modulate = Color(1.0, 1.0, 1.0)

	# Kết nối tín hiệu vòng đua và chiến thắng từ xe
	if car and not car_signals_connected:
		car_signals_connected = true
		if car.has_signal("lap_completed"):
			car.lap_completed.connect(show_lap_complete)
		if car.has_signal("race_finished_victory"):
			car.race_finished_victory.connect(show_victory_banner)

	# 6. Cập nhật Mini-map mỗi frame
	if mini_map_draw:
		mini_map_draw.queue_redraw()

	if not car:
		return

	# 6b. Đồng bộ liên tục Độ Bền Xe & Mức Xăng
	update_vehicle_health(car.vehicle_health)
	update_fuel(car.current_fuel, car.fuel_capacity)

	# 7. Cụm Tốc độ & Vòng tua (Shift Lights)
	lbl_speed.text = str(int(round(car.speed_kmh)))
	lbl_rpm.text = str(int(round(car.rpm)))
	bar_rpm.max_value = car.redline_rpm
	bar_rpm.value = car.rpm

	# Đèn báo sang số thể thao LED
	var rpm_pct = car.rpm / max(car.redline_rpm, 1000.0)
	if rpm_pct > 0.95:
		var flash = int(Time.get_ticks_msec() / 70) % 2 == 0
		bar_rpm.modulate = Color(1.0, 0.1, 0.1) if flash else Color(1.0, 1.0, 1.0)
	elif rpm_pct > 0.85:
		bar_rpm.modulate = Color(1.0, 0.45, 0.1)
	elif rpm_pct > 0.70:
		bar_rpm.modulate = Color(0.95, 0.85, 0.1)
	else:
		bar_rpm.modulate = Color(0.2, 0.85, 0.4)

	# 8. Cần số 5 cấp
	var gears = ["N", "1", "2", "3", "4", "5", "R"]
	var g_idx = car.current_gear
	if g_idx < gears.size():
		lbl_gear.text = gears[g_idx]
		if gears[g_idx] == "R":
			lbl_gear.modulate = Color(1.0, 0.2, 0.2)
		elif gears[g_idx] == "N":
			lbl_gear.modulate = Color(1.0, 0.8, 0.2)
		else:
			lbl_gear.modulate = Color(1.0, 1.0, 1.0)

	# 9. Thanh đo 3 Bàn đạp (Analog 12-bit)
	if is_instance_valid(network):
		bar_clutch.value = network.clutch * 100.0
		bar_brake.value = network.brake * 100.0
		bar_throttle.value = network.throttle * 100.0

		if network.is_hardware_connected:
			var gm = get_node_or_null("/root/GameManager")
			lbl_network.text = "🟢 ETHERNET W5500: ĐÃ KẾT NỐI (" + str(network.pps) + " Hz) | XE: " + (car.car_name if is_instance_valid(car) else "") + " | " + (gm.selected_weather.to_upper() if gm else "CLEAR")
			lbl_network.modulate = Color(0.2, 1.0, 0.4)
		else:
			var gm = get_node_or_null("/root/GameManager")
			lbl_network.text = "🔴 CHỜ RIG • UDP 9999 | XE: %s | %s" % [(car.car_name if is_instance_valid(car) else ""), (gm.selected_weather.to_upper() if gm else "CLEAR")]
			lbl_network.modulate = Color(1.0, 0.85, 0.2)

	# 10. Lực phản hồi FFB
	if is_instance_valid(car):
		lbl_ffb.text = "FFB RS775: " + str(int(round(car.ffb_torque))) + " / 1000"

	# 11. Cập nhật Gương Chiếu Hậu (Rearview Mirror Camera)
	if mirror_cam and is_instance_valid(car):
		var car_trans = car.global_transform
		mirror_cam.global_position = car_trans.origin + car_trans.basis.y * 1.15 - car_trans.basis.z * 0.1
		var look_pos = mirror_cam.global_position - car_trans.basis.z * 25.0 + car_trans.basis.y * 0.1
		mirror_cam.look_at(look_pos, car_trans.basis.y)

	# 12. Cập nhật Chỉ báo Xi nhan & Đèn báo nguy (Hazard) trên Taplo
	var b_state = car.blinker_state if is_instance_valid(car) else false
	var sig_l = is_instance_valid(network) and (network.turn_left or network.hazard)
	var sig_r = is_instance_valid(network) and (network.turn_right or network.hazard)
	var haz = is_instance_valid(network) and network.hazard

	if lbl_turn_left:
		lbl_turn_left.modulate = Color(0.2, 0.95, 0.35, 1.0) if (sig_l and b_state) else Color(0.2, 0.95, 0.35, 0.15)

	if lbl_turn_right:
		lbl_turn_right.modulate = Color(0.2, 0.95, 0.35, 1.0) if (sig_r and b_state) else Color(0.2, 0.95, 0.35, 0.15)

	if lbl_hazard:
		lbl_hazard.modulate = Color(1.0, 0.25, 0.25, 1.0) if (haz and b_state) else Color(1.0, 0.25, 0.25, 0.15)

func trigger_speed_trap(speed: float) -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm and gm.uses_road_rules():
		return
	speed_trap_banner.visible = true
	speed_trap_display_timer = 4.5
	flash_timer = 0.25

	var spd_int = int(round(speed))
	lbl_trap_speed.text = str(spd_int) + " KM/H"

	if spd_int >= 220:
		lbl_trap_stars.text = "★★★ 3 SAO - TỐC ĐỘ SIÊU KHỦNG!"
		lbl_trap_speed.modulate = Color(1.0, 0.85, 0.1)
	elif spd_int >= 170:
		lbl_trap_stars.text = "★★☆ 2 SAO - TỐC ĐỘ TUYỆT VỜI!"
		lbl_trap_speed.modulate = Color(0.2, 0.9, 1.0)
	else:
		lbl_trap_stars.text = "★☆☆ 1 SAO - CẦN TĂNG TỐC THÊM!"
		lbl_trap_speed.modulate = Color(1.0, 1.0, 1.0)

# ═══════════════════════════════════════════════════════
# 🛰️ BẢN ĐỒ RADAR MINIMAP CAO CẤP (PROFESSIONAL MINI-MAP RADAR)
# ═══════════════════════════════════════════════════════
func _on_mini_map_draw() -> void:
	if map_points_2d.size() < 3 or not mini_map_draw:
		return

	var rect_size = mini_map_draw.size
	var center = rect_size * 0.5
	var radius = min(rect_size.x, rect_size.y) * 0.46

	# 1. Khung nền Radar Kính Tối Bo Tròn
	mini_map_draw.draw_circle(center, radius + 4.0, Color(0.04, 0.08, 0.14, 0.92))
	mini_map_draw.draw_arc(center, radius + 2.0, 0, TAU, 64, Color(0.2, 0.75, 1.0, 0.5), 2.0, true)
	mini_map_draw.draw_arc(center, radius * 0.65, 0, TAU, 48, Color(0.2, 0.75, 1.0, 0.18), 1.0, true)

	var range_x = max(map_max.x - map_min.x, 1.0)
	var range_y = max(map_max.y - map_min.y, 1.0)

	var canvas_pts = PackedVector2Array()
	for pt in map_points_2d:
		var norm_x = (pt.x - map_min.x) / range_x
		var norm_y = (pt.y - map_min.y) / range_y
		var screen_pt = Vector2(norm_x * (rect_size.x - 30.0) + 15.0, norm_y * (rect_size.y - 30.0) + 15.0)
		canvas_pts.append(screen_pt)

	if canvas_pts.size() > 0:
		canvas_pts.append(canvas_pts[0])

	# 2. Vẽ Bản đồ Cung đường Đua 3 Lớp (Thick Track + Neon Core)
	mini_map_draw.draw_polyline(canvas_pts, Color(0.08, 0.14, 0.20, 0.95), 8.0, true)
	mini_map_draw.draw_polyline(canvas_pts, Color(0.25, 0.38, 0.52, 0.85), 5.0, true)
	mini_map_draw.draw_polyline(canvas_pts, Color(0.1, 0.85, 1.0, 0.95), 2.2, true)

	# 3. Vị trí Vạch Xuất Phát / Đích (🏁 Start/Finish Marker)
	if canvas_pts.size() > 1:
		var start_pt = canvas_pts[0]
		mini_map_draw.draw_circle(start_pt, 4.5, Color(1.0, 1.0, 1.0, 0.95))
		mini_map_draw.draw_circle(start_pt, 2.5, Color(0.1, 0.1, 0.1))

	# 4. Vị trí Trạm Xăng Festival 24/7 (⛽ Gas Station Marker)
	if circuit and "gas_station_pos" in circuit:
		var g_pos: Vector3 = circuit.gas_station_pos
		var gx = (g_pos.x - map_min.x) / range_x
		var gy = (g_pos.z - map_min.y) / range_y
		var g_screen = Vector2(gx * (rect_size.x - 30.0) + 15.0, gy * (rect_size.y - 30.0) + 15.0)
		mini_map_draw.draw_circle(g_screen, 6.0, Color(0.1, 0.9, 0.3, 0.95))
		mini_map_draw.draw_circle(g_screen, 3.5, Color(1.0, 0.95, 0.2))

	# 5. Vị trí Cổng Bắn Tốc Độ Radar (⚡ Speed Trap)
	if circuit and "speed_trap_pos" in circuit:
		var trap_pos_3d: Vector3 = circuit.speed_trap_pos
		var t_norm_x = (trap_pos_3d.x - map_min.x) / range_x
		var t_norm_y = (trap_pos_3d.z - map_min.y) / range_y
		var trap_screen = Vector2(t_norm_x * (rect_size.x - 30.0) + 15.0, t_norm_y * (rect_size.y - 30.0) + 15.0)
		mini_map_draw.draw_circle(trap_screen, 5.0, Color(1.0, 0.55, 0.1))
		mini_map_draw.draw_circle(trap_screen, 2.5, Color(1.0, 1.0, 1.0))

	# 6. Các Xe Dân Sự AI Đang Lưu Thông Trên Đường (Orange/Amber Dots)
	var traffic_nodes = get_tree().get_nodes_in_group("traffic_vehicles")
	for tv in traffic_nodes:
		if is_instance_valid(tv) and tv != car:
			var t_pos = tv.global_position
			var tx = (t_pos.x - map_min.x) / range_x
			var ty = (t_pos.z - map_min.y) / range_y
			var t_screen = Vector2(tx * (rect_size.x - 30.0) + 15.0, ty * (rect_size.y - 30.0) + 15.0)
			mini_map_draw.draw_circle(t_screen, 3.2, Color(1.0, 0.65, 0.15, 0.95))

	# 7. Xe Cảnh Sát Đang Tuần Tra (🚨 Flashing Blue/Red Dots)
	var police_nodes = get_tree().get_nodes_in_group("police_cars")
	var p_flash = int(Time.get_ticks_msec() / 150) % 2 == 0
	for pc in police_nodes:
		if is_instance_valid(pc):
			var p_pos = pc.global_position
			var px = (p_pos.x - map_min.x) / range_x
			var py = (p_pos.z - map_min.y) / range_y
			var p_screen = Vector2(px * (rect_size.x - 30.0) + 15.0, py * (rect_size.y - 30.0) + 15.0)
			var p_col = Color(0.1, 0.55, 1.0) if p_flash else Color(1.0, 0.15, 0.15)
			mini_map_draw.draw_circle(p_screen, 4.8, p_col)
			mini_map_draw.draw_circle(p_screen, 2.2, Color(1.0, 1.0, 1.0))

	# 8. Xe Người Chơi: Mũi Tên Hướng Dẫn Sắc Nét & Vòng Quét Radar
	if car:
		var car_pos = car.global_position
		var c_norm_x = (car_pos.x - map_min.x) / range_x
		var c_norm_y = (car_pos.z - map_min.y) / range_y
		var car_screen = Vector2(c_norm_x * (rect_size.x - 30.0) + 15.0, c_norm_y * (rect_size.y - 30.0) + 15.0)

		# Hiệu ứng Radar Pulse
		var pulse_rad = 5.0 + fmod(Time.get_ticks_msec() / 100.0, 9.0)
		var pulse_alpha = 1.0 - (pulse_rad - 5.0) / 9.0
		mini_map_draw.draw_arc(car_screen, pulse_rad, 0, TAU, 24, Color(0.2, 1.0, 0.4, pulse_alpha * 0.75), 1.5, true)

		# Mũi tên định hướng (Triangle Arrow)
		var fwd_3d = car.global_transform.basis.z
		var fwd_dir = Vector2(fwd_3d.x, fwd_3d.z).normalized()
		var right_dir = Vector2(-fwd_dir.y, fwd_dir.x)

		var tip = car_screen + fwd_dir * 11.0
		var base_l = car_screen - fwd_dir * 4.5 + right_dir * 5.5
		var base_r = car_screen - fwd_dir * 4.5 - right_dir * 5.5
		var arrow_pts = PackedVector2Array([tip, base_l, car_screen - fwd_dir * 2.0, base_r])

		mini_map_draw.draw_colored_polygon(arrow_pts, Color(0.2, 1.0, 0.4, 0.95))
		mini_map_draw.draw_polyline(PackedVector2Array([tip, base_l, car_screen - fwd_dir * 2.0, base_r, tip]), Color(1.0, 1.0, 1.0), 1.2, true)

	# 9. La Bàn Hướng Bắc 'N'
	mini_map_draw.draw_string(ThemeDB.fallback_font, Vector2(center.x - 4, 18), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color(1.0, 0.25, 0.25))

# ═══════════════════════════════════════════════════════
# 🚦 GIAO DIỆN LUẬT GIAO THÔNG, NHIÊN LIỆU & ĐỘ BỀN XE
# ═══════════════════════════════════════════════════════
func _setup_traffic_ui() -> void:
	# 1. Bảng Sao Truy Nã Cảnh Sát (Wanted Stars ★★★★★)
	wanted_panel = PanelContainer.new()
	wanted_panel.name = "WantedPanel"
	wanted_panel.anchors_preset = Control.PRESET_TOP_RIGHT
	wanted_panel.anchor_left = 1.0
	wanted_panel.anchor_right = 1.0
	wanted_panel.offset_left = -280.0
	wanted_panel.offset_top = 55.0
	wanted_panel.offset_right = -20.0
	wanted_panel.offset_bottom = 115.0
	add_child(wanted_panel)

	var w_vbox = VBoxContainer.new()
	wanted_panel.add_child(w_vbox)

	var lbl_w_title = Label.new()
	lbl_w_title.text = "TRUY NÃ CẢNH SÁT"
	lbl_w_title.add_theme_font_size_override("font_size", 12)
	lbl_w_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_w_title.modulate = Color(1.0, 0.8, 0.2)
	w_vbox.add_child(lbl_w_title)

	lbl_wanted_stars = Label.new()
	lbl_wanted_stars.text = "☆☆☆☆☆"
	lbl_wanted_stars.add_theme_font_size_override("font_size", 22)
	lbl_wanted_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_wanted_stars.modulate = Color(1.0, 0.85, 0.1)
	w_vbox.add_child(lbl_wanted_stars)

	# 2. Biển Báo Giới Hạn Tốc Độ (Speed Limit 80 km/h)
	speed_limit_panel = PanelContainer.new()
	speed_limit_panel.name = "SpeedLimitPanel"
	speed_limit_panel.anchors_preset = Control.PRESET_BOTTOM_RIGHT
	speed_limit_panel.anchor_left = 1.0
	speed_limit_panel.anchor_top = 1.0
	speed_limit_panel.anchor_right = 1.0
	speed_limit_panel.anchor_bottom = 1.0
	speed_limit_panel.offset_left = -110.0
	speed_limit_panel.offset_top = -285.0
	speed_limit_panel.offset_right = -25.0
	speed_limit_panel.offset_bottom = -200.0
	add_child(speed_limit_panel)

	var spd_vbox = VBoxContainer.new()
	speed_limit_panel.add_child(spd_vbox)

	var lbl_spd_title = Label.new()
	lbl_spd_title.text = "GIỚI HẠN"
	lbl_spd_title.add_theme_font_size_override("font_size", 10)
	lbl_spd_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_spd_title.modulate = Color(1.0, 0.3, 0.3)
	spd_vbox.add_child(lbl_spd_title)

	lbl_speed_limit = Label.new()
	lbl_speed_limit.text = "80"
	lbl_speed_limit.add_theme_font_size_override("font_size", 34)
	lbl_speed_limit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_speed_limit.modulate = Color(1.0, 1.0, 1.0)
	spd_vbox.add_child(lbl_speed_limit)

	# 3. Banner Cảnh Báo Vi Phạm Giao Thông
	violation_banner = PanelContainer.new()
	violation_banner.name = "ViolationBanner"
	violation_banner.anchors_preset = Control.PRESET_TOP_WIDE
	violation_banner.anchor_left = 0.5
	violation_banner.anchor_right = 0.5
	violation_banner.offset_left = -350.0
	violation_banner.offset_top = 150.0
	violation_banner.offset_right = 350.0
	violation_banner.offset_bottom = 210.0
	violation_banner.visible = false
	add_child(violation_banner)

	lbl_violation_text = Label.new()
	lbl_violation_text.text = "🚨 VI PHẠM GIAO THÔNG"
	lbl_violation_text.add_theme_font_size_override("font_size", 18)
	lbl_violation_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_violation_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_violation_text.modulate = Color(1.0, 0.2, 0.2)
	violation_banner.add_child(lbl_violation_text)

	# 3b. Banner Tiếp Nhiên Liệu Trạm Xăng (Refueling Banner)
	refuel_banner = PanelContainer.new()
	refuel_banner.name = "RefuelBanner"
	refuel_banner.anchors_preset = Control.PRESET_TOP_WIDE
	refuel_banner.anchor_left = 0.5
	refuel_banner.anchor_right = 0.5
	refuel_banner.offset_left = -320.0
	refuel_banner.offset_top = 220.0
	refuel_banner.offset_right = 320.0
	refuel_banner.offset_bottom = 275.0
	refuel_banner.visible = false
	add_child(refuel_banner)

	lbl_refuel_text = Label.new()
	lbl_refuel_text.text = "⛽ ĐANG TIẾP NHIÊN LIỆU..."
	lbl_refuel_text.add_theme_font_size_override("font_size", 16)
	lbl_refuel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_refuel_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_refuel_text.modulate = Color(0.2, 0.95, 1.0)
	refuel_banner.add_child(lbl_refuel_text)

	# 4. Thanh Đo Độ Bền Xe (Vehicle Health Bar)
	health_panel = PanelContainer.new()
	health_panel.name = "HealthPanel"
	health_panel.anchors_preset = Control.PRESET_BOTTOM_LEFT
	health_panel.anchor_left = 0.0
	health_panel.anchor_top = 1.0
	health_panel.anchor_right = 0.0
	health_panel.anchor_bottom = 1.0
	health_panel.offset_left = 20.0
	health_panel.offset_top = -285.0
	health_panel.offset_right = 230.0
	health_panel.offset_bottom = -230.0
	add_child(health_panel)

	var hp_vbox = VBoxContainer.new()
	health_panel.add_child(hp_vbox)

	var hp_hdr = HBoxContainer.new()
	hp_vbox.add_child(hp_hdr)

	var lbl_hp_title = Label.new()
	lbl_hp_title.text = "🚗 ĐỘ BỀN XE"
	lbl_hp_title.add_theme_font_size_override("font_size", 11)
	lbl_hp_title.modulate = Color(0.3, 0.85, 1.0)
	hp_hdr.add_child(lbl_hp_title)

	lbl_hp_val = Label.new()
	lbl_hp_val.text = "100%"
	lbl_hp_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_hp_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_hp_val.add_theme_font_size_override("font_size", 11)
	lbl_hp_val.modulate = Color(0.2, 0.95, 0.4)
	hp_hdr.add_child(lbl_hp_val)

	hp_bar = ProgressBar.new()
	hp_bar.min_value = 0.0
	hp_bar.max_value = 100.0
	hp_bar.value = 100.0
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(0, 10)
	hp_bar.modulate = Color(0.2, 0.95, 0.4)
	hp_vbox.add_child(hp_bar)

	# 4b. Thanh Đo Nhiên Liệu / Xăng (Fuel Gauge)
	fuel_panel = PanelContainer.new()
	fuel_panel.name = "FuelPanel"
	fuel_panel.anchors_preset = Control.PRESET_BOTTOM_LEFT
	fuel_panel.anchor_left = 0.0
	fuel_panel.anchor_top = 1.0
	fuel_panel.anchor_right = 0.0
	fuel_panel.anchor_bottom = 1.0
	fuel_panel.offset_left = 20.0
	fuel_panel.offset_top = -225.0
	fuel_panel.offset_right = 230.0
	fuel_panel.offset_bottom = -170.0
	add_child(fuel_panel)

	var fuel_vbox = VBoxContainer.new()
	fuel_panel.add_child(fuel_vbox)

	var fuel_hdr = HBoxContainer.new()
	fuel_vbox.add_child(fuel_hdr)

	var lbl_fuel_title = Label.new()
	lbl_fuel_title.text = "⛽ NHIÊN LIỆU"
	lbl_fuel_title.add_theme_font_size_override("font_size", 11)
	lbl_fuel_title.modulate = Color(1.0, 0.85, 0.2)
	fuel_hdr.add_child(lbl_fuel_title)

	lbl_fuel_val = Label.new()
	lbl_fuel_val.text = "60.0L (100%)"
	lbl_fuel_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_fuel_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_fuel_val.add_theme_font_size_override("font_size", 11)
	lbl_fuel_val.modulate = Color(0.2, 0.95, 0.4)
	fuel_hdr.add_child(lbl_fuel_val)

	fuel_bar = ProgressBar.new()
	fuel_bar.min_value = 0.0
	fuel_bar.max_value = 60.0
	fuel_bar.value = 60.0
	fuel_bar.show_percentage = false
	fuel_bar.custom_minimum_size = Vector2(0, 10)
	fuel_bar.modulate = Color(0.2, 0.95, 0.4)
	fuel_vbox.add_child(fuel_bar)

	# 5. Màn Hình Cảnh Báo Tai Nạn Nghiêm Trọng / Phá Hủy Hoàn Toàn (Critical Crash Overlay)
	crash_banner = PanelContainer.new()
	crash_banner.name = "CrashBanner"
	crash_banner.anchors_preset = Control.PRESET_CENTER
	crash_banner.anchor_left = 0.5
	crash_banner.anchor_top = 0.5
	crash_banner.anchor_right = 0.5
	crash_banner.anchor_bottom = 0.5
	crash_banner.offset_left = -380.0
	crash_banner.offset_top = -90.0
	crash_banner.offset_right = 380.0
	crash_banner.offset_bottom = 90.0
	crash_banner.visible = false
	add_child(crash_banner)

	var crash_vbox = VBoxContainer.new()
	crash_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	crash_banner.add_child(crash_vbox)

	lbl_crash = Label.new()
	lbl_crash.text = "🚨 TAI NẠN XE NGHIÊM TRỌNG - XE ĐÃ BỊ PHÁ HỦY HOÀN TOÀN\nDừng xe, nhấn [Space / Backspace] để gọi cứu hộ"
	lbl_crash.add_theme_font_size_override("font_size", 20)
	lbl_crash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_crash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_crash.modulate = Color(1.0, 0.15, 0.15)
	crash_vbox.add_child(lbl_crash)
	rescue_button = Button.new()
	rescue_button.text = "Gọi cứu hộ"
	rescue_button.custom_minimum_size = Vector2(200, 42)
	rescue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rescue_button.focus_mode = Control.FOCUS_NONE
	rescue_button.pressed.connect(func():
		if is_instance_valid(car): car.request_recovery())
	crash_vbox.add_child(rescue_button)

	# 6. Banner Hoàn Thành Vòng Đua (Lap Complete Banner)
	lap_banner = PanelContainer.new()
	lap_banner.name = "LapBanner"
	lap_banner.anchors_preset = Control.PRESET_TOP_WIDE
	lap_banner.anchor_left = 0.5
	lap_banner.anchor_right = 0.5
	lap_banner.offset_left = -340.0
	lap_banner.offset_top = 110.0
	lap_banner.offset_right = 340.0
	lap_banner.offset_bottom = 170.0
	lap_banner.visible = false
	add_child(lap_banner)

	lbl_lap_banner = Label.new()
	lbl_lap_banner.text = "🏁 HOÀN THÀNH VÒNG 1"
	lbl_lap_banner.add_theme_font_size_override("font_size", 20)
	lbl_lap_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_lap_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_lap_banner.modulate = Color(1.0, 0.85, 0.1)
	lap_banner.add_child(lbl_lap_banner)

	# 7. Banner Chiến Thắng Về Đích Hoành Tráng (Victory Celebration Banner)
	victory_banner = PanelContainer.new()
	victory_banner.name = "VictoryBanner"
	victory_banner.anchors_preset = Control.PRESET_CENTER
	victory_banner.anchor_left = 0.5
	victory_banner.anchor_top = 0.5
	victory_banner.anchor_right = 0.5
	victory_banner.anchor_bottom = 0.5
	victory_banner.offset_left = -440.0
	victory_banner.offset_top = -140.0
	victory_banner.offset_right = 440.0
	victory_banner.offset_bottom = 140.0
	victory_banner.visible = false
	add_child(victory_banner)

	var vic_vbox = VBoxContainer.new()
	vic_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	victory_banner.add_child(vic_vbox)

	lbl_victory_title = Label.new()
	lbl_victory_title.text = "🏆 CHÚC MỪNG BẠN ĐÃ VỀ ĐÍCH! 🏁"
	lbl_victory_title.add_theme_font_size_override("font_size", 28)
	lbl_victory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_victory_title.modulate = Color(1.0, 0.85, 0.1)
	vic_vbox.add_child(lbl_victory_title)

	lbl_victory_stats = Label.new()
	lbl_victory_stats.text = "HOÀN THÀNH 3/3 VÒNG ĐUA\nĐang chuẩn bị hiển thị bảng tổng kết..."
	lbl_victory_stats.add_theme_font_size_override("font_size", 18)
	lbl_victory_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_victory_stats.modulate = Color(0.2, 0.95, 1.0)
	vic_vbox.add_child(lbl_victory_stats)

func show_lap_complete(lap_num: int, lap_time: float, is_final_lap: bool) -> void:
	if lap_banner and lbl_lap_banner:
		var time_str = UIHelpers.format_time(lap_time)
		if is_final_lap:
			lbl_lap_banner.text = "⚡ VÒNG %d: %s | BẮT ĐẦU VÒNG CUỐI CÙNG (FINAL LAP)!" % [lap_num, time_str]
			lbl_lap_banner.modulate = Color(1.0, 0.35, 0.1)
		else:
			lbl_lap_banner.text = "🏁 HOÀN THÀNH VÒNG %d: %s ⚡" % [lap_num, time_str]
			lbl_lap_banner.modulate = Color(0.2, 0.95, 0.4)
		lap_banner.visible = true
		lap_display_timer = 5.0

func show_victory_banner(total_time: float, best_lap: float) -> void:
	if victory_banner and lbl_victory_stats:
		var tot_str = UIHelpers.format_time(total_time)
		var best_str = UIHelpers.format_time(best_lap)
		lbl_victory_stats.text = "Tổng thời gian: %s | Vòng nhanh nhất: %s\n🏁 Xin chúc mừng tay đua xuất sắc! 🏁" % [tot_str, best_str]
		victory_banner.visible = true
		victory_display_timer = 6.0
		if lap_banner:
			lap_banner.visible = false

func show_violation(v_text: String) -> void:
	if violation_banner and lbl_violation_text:
		lbl_violation_text.text = v_text
		violation_banner.visible = true
		violation_display_timer = 4.5

func show_refueling(cur_fuel: float, max_fuel: float) -> void:
	if refuel_banner and lbl_refuel_text:
		refuel_banner.visible = true
		refuel_display_timer = 0.8
		var pct = int((cur_fuel / max(max_fuel, 1.0)) * 100.0)
		if cur_fuel >= max_fuel - 0.5:
			lbl_refuel_text.text = "⛽ TRẠM XĂNG 24/7: ĐÃ ĐẦY BÌNH (60.0L) - 100%!"
			lbl_refuel_text.modulate = Color(0.2, 1.0, 0.4)
		else:
			lbl_refuel_text.text = "⛽ ĐANG TIẾP NHIÊN LIỆU: %.1f L / %.1f L (%d%%)..." % [cur_fuel, max_fuel, pct]
			lbl_refuel_text.modulate = Color(0.2, 0.95, 1.0)

func update_wanted_stars(stars: int) -> void:
	wanted_stars_count = stars
	if not lbl_wanted_stars: return
	var star_str = ""
	for i in range(5):
		if i < stars:
			star_str += "★ "
		else:
			star_str += "☆ "
	lbl_wanted_stars.text = star_str.strip_edges()
	if stars > 0:
		lbl_wanted_stars.modulate = Color(1.0, 0.2, 0.2)
	else:
		lbl_wanted_stars.modulate = Color(0.6, 0.6, 0.6)

func show_damage(amount: float) -> void:
	if damage_notice_timer <= 0.0: damage_notice_total = 0.0
	damage_notice_total += amount
	damage_notice_timer = 3.5
	if damage_notice:
		damage_notice.text = "VA CHẠM • −%.1f%% độ bền" % damage_notice_total

func update_vehicle_health(hp: float) -> void:
	if hp_bar:
		hp_bar.value = hp
		if hp > 60.0:
			hp_bar.modulate = Color(0.2, 0.95, 0.4)
		elif hp > 25.0:
			hp_bar.modulate = Color(1.0, 0.85, 0.1)
		else:
			hp_bar.modulate = Color(1.0, 0.15, 0.15)
	if lbl_hp_val:
		lbl_hp_val.text = "%.1f%%" % hp
		if hp > 60.0:
			lbl_hp_val.modulate = Color(0.2, 0.95, 0.4)
		elif hp > 25.0:
			lbl_hp_val.modulate = Color(1.0, 0.85, 0.1)
		else:
			lbl_hp_val.modulate = Color(1.0, 0.15, 0.15)

func update_fuel(fuel: float, max_fuel: float) -> void:
	if fuel_bar:
		fuel_bar.max_value = max_fuel
		fuel_bar.value = fuel
		var pct = fuel / max(max_fuel, 1.0)
		if pct > 0.4:
			fuel_bar.modulate = Color(0.2, 0.95, 0.4)
		elif pct > 0.15:
			fuel_bar.modulate = Color(1.0, 0.85, 0.1)
		else:
			var flash = int(Time.get_ticks_msec() / 200) % 2 == 0
			fuel_bar.modulate = Color(1.0, 0.15, 0.15) if flash else Color(1.0, 0.6, 0.6)
	if lbl_fuel_val:
		var pct_int = int((fuel / max(max_fuel, 1.0)) * 100.0)
		lbl_fuel_val.text = "%.1fL (%d%%)" % [fuel, pct_int]
		if fuel > 20.0:
			lbl_fuel_val.modulate = Color(0.2, 0.95, 0.4)
		elif fuel > 8.0:
			lbl_fuel_val.modulate = Color(1.0, 0.85, 0.1)
		else:
			lbl_fuel_val.modulate = Color(1.0, 0.2, 0.2)

func show_critical_crash(msg: String) -> void:
	if crash_banner:
		crash_banner.visible = true
	if lbl_crash:
		lbl_crash.text = msg

func hide_crash_screen() -> void:
	damage_notice_timer = 0.0
	damage_notice_total = 0.0
	if crash_banner:
		crash_banner.visible = false
		crash_banner.visible = false
