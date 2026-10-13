# garage.gd
# Màn hình Garage Chọn Xe 3D phong cách Forza Horizon
class_name GarageScreen
extends Control

var current_index: int = 0
var car_list: Array[Dictionary] = []

# UI references
var lbl_car_name: Label
var lbl_car_subtitle: Label
var lbl_country: Label
var lbl_power: Label
var lbl_torque: Label
var lbl_mass: Label
var lbl_redline: Label
var lbl_top_speed: Label

var stats_container: VBoxContainer
var preview_card: PanelContainer

func _ready() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		car_list = gm.car_database
		# Find current selected car index
		for i in range(car_list.size()):
			if car_list[i].id == gm.selected_car:
				current_index = i
				break
	else:
		car_list = [
			{"id": "ferrari", "name": "Ferrari F40", "subtitle": "Twin-Turbo V8", "country": "🇮🇹 Italia", "power_hp": 478, "torque_nm": 577, "mass": 1250, "redline": 8200, "top_speed": 324, "stats": {"speed": 88, "accel": 82, "handling": 75, "braking": 70}},
			{"id": "mercedes", "name": "Mercedes W210", "subtitle": "V6 Sedan", "country": "🇩🇪 Đức", "power_hp": 224, "torque_nm": 315, "mass": 1540, "redline": 6500, "top_speed": 240, "stats": {"speed": 62, "accel": 55, "handling": 65, "braking": 68}},
			{"id": "bugatti", "name": "Bugatti Centodieci", "subtitle": "W16 Quad-Turbo", "country": "🇫🇷 Pháp", "power_hp": 1600, "torque_nm": 1600, "mass": 1980, "redline": 6700, "top_speed": 380, "stats": {"speed": 99, "accel": 95, "handling": 72, "braking": 85}}
		]

	_build_ui()
	_update_car_display()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and event.keycode == KEY_A):
		_prev_car()
	elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and event.keycode == KEY_D):
		_next_car()
	elif event.is_action_pressed("ui_accept"):
		_select_car()

func _build_ui() -> void:
	# 1. Nền
	var bg = UIHelpers.create_fullscreen_bg(Color(0.05, 0.06, 0.10))
	add_child(bg)

	# 2. Thanh tiêu đề phía trên
	var top_bar = PanelContainer.new()
	top_bar.anchors_preset = Control.PRESET_TOP_WIDE
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 80.0
	top_bar.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(Color(0.08, 0.09, 0.14), UIHelpers.COLOR_PRIMARY, 0))
	add_child(top_bar)

	var top_hbox = HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_hbox)

	var top_title = Label.new()
	top_title.text = "🏎️   FORZA GARAGE - BỘ SƯU TẬP XE ĐUA"
	top_title.add_theme_font_size_override("font_size", 28)
	top_title.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	top_hbox.add_child(top_title)

	# 3. Khu vực trung tâm: Trái là Card xe, Phải là Bảng thông số chi tiết
	var center_hbox = HBoxContainer.new()
	center_hbox.anchors_preset = Control.PRESET_FULL_RECT
	center_hbox.anchor_top = 0.12
	center_hbox.anchor_bottom = 0.82
	center_hbox.anchor_left = 0.05
	center_hbox.anchor_right = 0.95
	center_hbox.add_theme_constant_override("separation", 40)
	add_child(center_hbox)

	# Card hiển thị xe (Bên trái)
	preview_card = PanelContainer.new()
	preview_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_card.size_flags_stretch_ratio = 1.2
	preview_card.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_ACCENT, 20))
	center_hbox.add_child(preview_card)

	var preview_vbox = VBoxContainer.new()
	preview_vbox.add_theme_constant_override("separation", 16)
	preview_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_card.add_child(preview_vbox)

	lbl_country = Label.new()
	lbl_country.add_theme_font_size_override("font_size", 20)
	lbl_country.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	lbl_country.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_vbox.add_child(lbl_country)

	lbl_car_name = Label.new()
	lbl_car_name.add_theme_font_size_override("font_size", 44)
	lbl_car_name.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	lbl_car_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_vbox.add_child(lbl_car_name)

	lbl_car_subtitle = Label.new()
	lbl_car_subtitle.add_theme_font_size_override("font_size", 18)
	lbl_car_subtitle.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
	lbl_car_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_vbox.add_child(lbl_car_subtitle)

	# Nút chuyển xe dạng mũi tên to
	var nav_hbox = HBoxContainer.new()
	nav_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_hbox.add_theme_constant_override("separation", 30)
	preview_vbox.add_child(nav_hbox)

	var btn_prev = UIHelpers.create_styled_button("◀  XE TRƯỚC (A)", 18, UIHelpers.COLOR_SURFACE_ALT, 180)
	btn_prev.pressed.connect(_prev_car)
	nav_hbox.add_child(btn_prev)

	var btn_next = UIHelpers.create_styled_button("XE SAU (D)  ▶", 18, UIHelpers.COLOR_SURFACE_ALT, 180)
	btn_next.pressed.connect(_next_car)
	nav_hbox.add_child(btn_next)

	# Bảng thông số chi tiết (Bên phải)
	var stats_card = PanelContainer.new()
	stats_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_PRIMARY, 20))
	center_hbox.add_child(stats_card)

	var stats_vbox = VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 14)
	stats_card.add_child(stats_vbox)

	var stats_title = Label.new()
	stats_title.text = "📊  CHỈ SỐ HIỆU NĂNG FORZA (PI)"
	stats_title.add_theme_font_size_override("font_size", 22)
	stats_title.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	stats_vbox.add_child(stats_title)

	stats_vbox.add_child(UIHelpers.create_separator(UIHelpers.COLOR_PRIMARY, 2))

	stats_container = VBoxContainer.new()
	stats_container.add_theme_constant_override("separation", 10)
	stats_vbox.add_child(stats_container)

	stats_vbox.add_child(UIHelpers.create_separator(UIHelpers.COLOR_TEXT_DIM, 1))

	var spec_title = Label.new()
	spec_title.text = "🔧  THÔNG SỐ KỸ THUẬT ĐỘNG CƠ"
	spec_title.add_theme_font_size_override("font_size", 18)
	spec_title.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
	stats_vbox.add_child(spec_title)

	lbl_power = Label.new()
	lbl_torque = Label.new()
	lbl_mass = Label.new()
	lbl_redline = Label.new()
	lbl_top_speed = Label.new()

	for l in [lbl_power, lbl_torque, lbl_mass, lbl_redline, lbl_top_speed]:
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT)
		stats_vbox.add_child(l)

	# 4. Thanh điều hướng phía dưới (Chọn xe / Quay lại)
	var bot_panel = PanelContainer.new()
	bot_panel.anchors_preset = Control.PRESET_BOTTOM_WIDE
	bot_panel.anchor_top = 1.0
	bot_panel.anchor_bottom = 1.0
	bot_panel.offset_top = -100.0
	bot_panel.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(Color(0.06, 0.07, 0.11), Color(0.2, 0.2, 0.3), 0))
	add_child(bot_panel)

	var bot_hbox = HBoxContainer.new()
	bot_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hbox.add_theme_constant_override("separation", 40)
	bot_panel.add_child(bot_hbox)

	var btn_back = UIHelpers.create_styled_button("⬅   QUAY LẠI MENU", 20, Color(0.4, 0.4, 0.5), 260)
	btn_back.pressed.connect(_on_back_pressed)
	bot_hbox.add_child(btn_back)

	var btn_select = UIHelpers.create_styled_button("⭐   CHỌN XE NÀY & TIẾP TỤC", 22, UIHelpers.COLOR_PRIMARY, 380)
	btn_select.pressed.connect(_select_car)
	bot_hbox.add_child(btn_select)

func _update_car_display() -> void:
	if car_list.is_empty():
		return
	var c = car_list[current_index]
	var progression = get_node_or_null("/root/ProgressionManager")
	var required_stars := int(c.get("required_stars", 0))
	var unlocked: bool = progression == null or progression.get_stars() >= required_stars

	lbl_country.text = c.country
	lbl_car_name.text = c.name
	lbl_car_subtitle.text = str(c.subtitle) if unlocked else str(c.subtitle) + "  |  🔒 CẦN %d★ CAREER" % required_stars
	lbl_car_name.modulate = Color.WHITE if unlocked else Color(0.55, 0.55, 0.6)

	lbl_power.text = "• Công suất tối đa: " + str(c.power_hp) + " Mã lực (HP)"
	lbl_torque.text = "• Mô-men xoắn: " + str(c.torque_nm) + " Nm"
	lbl_mass.text = "• Trọng lượng xe: " + str(c.mass) + " kg"
	lbl_redline.text = "• Vòng tua cực đại (Redline): " + str(c.redline) + " RPM"
	lbl_top_speed.text = "• Tốc độ tối đa ước tính: " + str(c.top_speed) + " km/h"

	# Cập nhật các thanh Stat Bar
	for ch in stats_container.get_children():
		ch.queue_free()

	var stats = c.stats
	var s_speed = UIHelpers.create_stat_bar("TỐC ĐỘ", stats.speed, 100, UIHelpers.COLOR_SPEED_BAR, 400)
	var s_accel = UIHelpers.create_stat_bar("GIA TỐC", stats.accel, 100, UIHelpers.COLOR_ACCEL_BAR, 400)
	var s_handl = UIHelpers.create_stat_bar("XỬ LÝ CUA", stats.handling, 100, UIHelpers.COLOR_HANDLE_BAR, 400)
	var s_brake = UIHelpers.create_stat_bar("HIỆU QUẢ PHANH", stats.braking, 100, UIHelpers.COLOR_BRAKE_BAR, 400)

	stats_container.add_child(s_speed)
	stats_container.add_child(s_accel)
	stats_container.add_child(s_handl)
	stats_container.add_child(s_brake)

func _prev_car() -> void:
	current_index = (current_index - 1 + car_list.size()) % car_list.size()
	_update_car_display()

func _next_car() -> void:
	current_index = (current_index + 1) % car_list.size()
	_update_car_display()

func _select_car() -> void:
	var chosen = car_list[current_index]
	var gm = get_node_or_null("/root/GameManager")
	var progression = get_node_or_null("/root/ProgressionManager")
	var required_stars := int(chosen.get("required_stars", 0))
	if progression and progression.get_stars() < required_stars:
		lbl_car_subtitle.text = "🔒 Xe chưa mở khóa — cần %d★ Career" % required_stars
		return
	if gm:
		gm.selected_car = chosen.id
		print("[GARAGE] Đã chọn xe: ", chosen.name)
		gm.go_to_track_select()

func _on_back_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_main_menu()
