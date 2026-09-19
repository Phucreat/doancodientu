# race_results.gd
# Bảng Kết Quả Cuộc Đua phong cách Forza Horizon sau khi hoàn thành số vòng đua
class_name RaceResultsScreen
extends Control

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	# 1. Nền
	var bg = UIHelpers.create_fullscreen_bg(Color(0.04, 0.05, 0.09))
	add_child(bg)

	# Lấy dữ liệu từ GameManager
	var gm = get_node_or_null("/root/GameManager")
	var res: Dictionary = {}
	if gm and not gm.last_race_results.is_empty():
		res = gm.last_race_results
	else:
		res = {
			"car_name": "Ferrari F40",
			"track_name": "Đèo Sơn Cước",
			"total_time": 215.42,
			"best_lap": 68.35,
			"top_speed": 242.0,
			"laps_completed": 3
		}

	# 2. Panel trung tâm
	var center_panel = PanelContainer.new()
	center_panel.anchors_preset = Control.PRESET_CENTER
	center_panel.anchor_left = 0.5
	center_panel.anchor_top = 0.5
	center_panel.anchor_right = 0.5
	center_panel.anchor_bottom = 0.5
	center_panel.offset_left = -340.0
	center_panel.offset_top = -280.0
	center_panel.offset_right = 340.0
	center_panel.offset_bottom = 280.0
	center_panel.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_SECONDARY, 20))
	add_child(center_panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	center_panel.add_child(vbox)

	# Tiêu đề
	var title = Label.new()
	title.text = "🏁   KẾT QUẢ CUỘC ĐUA FORZA   🏁"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub = Label.new()
	sub.text = res.get("car_name", "Xe Đua") + "  •  " + res.get("track_name", "Đường Đua")
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	vbox.add_child(UIHelpers.create_separator(UIHelpers.COLOR_PRIMARY, 2))

	# Đánh giá sao (Stars rating)
	var top_spd = float(res.get("top_speed", 0.0))
	var stars_text = "★★★ 3 SAO - TAY ĐUA HUYỀN THOẠI!"
	var stars_color = UIHelpers.COLOR_SECONDARY
	if top_spd < 180.0:
		stars_text = "★☆☆ 1 SAO - HOÀN THÀNH CHẶNG ĐUA"
		stars_color = Color(0.8, 0.8, 0.8)
	elif top_spd < 220.0:
		stars_text = "★★☆ 2 SAO - TỐC ĐỘ XUẤT SẮC!"
		stars_color = UIHelpers.COLOR_ACCENT

	var lbl_stars = Label.new()
	lbl_stars.text = stars_text
	lbl_stars.add_theme_font_size_override("font_size", 20)
	lbl_stars.add_theme_color_override("font_color", stars_color)
	lbl_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lbl_stars)

	# Chi tiết thông số
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(grid)

	_add_stat_row(grid, "Tổng thời gian đua:", UIHelpers.format_time(float(res.get("total_time", 0.0))))
	_add_stat_row(grid, "Thời gian vòng nhanh nhất:", UIHelpers.format_time(float(res.get("best_lap", 0.0))))
	_add_stat_row(grid, "Tốc độ tối đa đạt được:", str(int(round(top_spd))) + " KM/H")
	_add_stat_row(grid, "Số vòng hoàn thành:", str(res.get("laps_completed", 3)) + " / 3 Vòng")

	vbox.add_child(UIHelpers.create_separator(UIHelpers.COLOR_TEXT_DIM, 1))

	# Các nút hành động
	var btn_vbox = VBoxContainer.new()
	btn_vbox.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_vbox)

	var btn_restart = UIHelpers.create_styled_button("🔄   ĐUA LẠI ĐƯỜNG NÀY", 20, UIHelpers.COLOR_PRIMARY, 460)
	btn_restart.pressed.connect(_on_restart_pressed)
	btn_vbox.add_child(btn_restart)

	var btn_garage = UIHelpers.create_styled_button("🚗   VỀ GARAGE ĐỔI XE", 20, UIHelpers.COLOR_ACCENT, 460)
	btn_garage.pressed.connect(_on_garage_pressed)
	btn_vbox.add_child(btn_garage)

	var btn_menu = UIHelpers.create_styled_button("🏠   VỀ MENU CHÍNH", 20, UIHelpers.COLOR_SURFACE_ALT, 460)
	btn_menu.pressed.connect(_on_menu_pressed)
	btn_vbox.add_child(btn_menu)

func _add_stat_row(grid: GridContainer, label_text: String, value_text: String) -> void:
	var l = Label.new()
	l.text = label_text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	grid.add_child(l)

	var v = Label.new()
	v.text = value_text
	v.add_theme_font_size_override("font_size", 18)
	v.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT)
	grid.add_child(v)

func _on_restart_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_loading()

func _on_garage_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_garage()

func _on_menu_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_main_menu()
