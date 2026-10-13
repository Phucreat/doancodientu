# race_results.gd
# Bảng Kết Quả Cuộc Đua phong cách Forza Horizon sau khi hoàn thành số vòng đua
class_name RaceResultsScreen
extends Control

func _ready() -> void:
	_apply_progression()
	_build_ui()

func _apply_progression() -> void:
	var gm = get_node_or_null("/root/GameManager")
	var progression = get_node_or_null("/root/ProgressionManager")
	if gm and progression and not gm.last_race_results.is_empty() and not gm.last_race_results.has("rewards"):
		gm.last_race_results["rewards"] = progression.record_race(gm.last_race_results, gm.last_race_results.get("challenge", {}))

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
	center_panel.offset_top = -400.0
	center_panel.offset_right = 340.0
	center_panel.offset_bottom = 400.0
	center_panel.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_SECONDARY, 20))
	add_child(center_panel)

	var scroll := ScrollContainer.new()
	center_panel.add_child(scroll)
	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 16)
	scroll.add_child(vbox)

	# Tiêu đề
	var title = Label.new()
	title.text = "ROAD MASTERY · KẾT QUẢ"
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

	# Đánh giá sao kỹ năng — dùng đúng kết quả mà hệ thống tiến trình đã chấm.
	var top_spd = float(res.get("top_speed", 0.0))
	var rewards: Dictionary = res.get("rewards", {})
	var skill_stars := int(rewards.get("stars", 0))
	var stars_text = "★★★ · HOÀN THÀNH XUẤT SẮC"
	var stars_color = UIHelpers.COLOR_SECONDARY
	if skill_stars == 0:
		stars_text = "☆☆☆ · CHƯA ĐẠT — HÃY THỬ LẠI"
	elif skill_stars == 1:
		stars_text = "★☆☆ · HOÀN THÀNH"
		stars_color = Color(0.8, 0.8, 0.8)
	elif skill_stars == 2:
		stars_text = "★★☆ · LÁI TỐT"
		stars_color = UIHelpers.COLOR_ACCENT

	var lbl_stars = Label.new()
	lbl_stars.text = stars_text
	lbl_stars.add_theme_font_size_override("font_size", 20)
	lbl_stars.add_theme_color_override("font_color", stars_color)
	lbl_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lbl_stars)
	var feedback := Label.new()
	feedback.text = "\n".join(rewards.get("feedback", []))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size", 17)
	vbox.add_child(feedback)

	# Chi tiết thông số
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(grid)

	_add_stat_row(grid, "Thời gian thực hiện:", UIHelpers.format_time(float(res.get("total_time", 0.0))))
	if not res.get("challenge", {}).has("distance_m"):
		_add_stat_row(grid, "Thời gian vòng nhanh nhất:", UIHelpers.format_time(float(res.get("best_lap", 0.0))))
	_add_stat_row(grid, "Tốc độ tối đa đạt được:", str(int(round(top_spd))) + " KM/H")
	var target_laps := int(res.get("target_laps", res.get("laps_completed", 3)))
	if res.get("challenge", {}).has("distance_m"):
		_add_stat_row(grid, "Quãng đường đã lái:", "%.2f km" % float(res.get("distance_km", 0.0)))
	else:
		_add_stat_row(grid, "Số vòng hoàn thành:", str(res.get("laps_completed", target_laps)) + " / " + str(target_laps) + " Vòng")
	_add_stat_row(grid, "Phanh gấp:", str(int(res.get("harsh_brakes", 0))))
	_add_stat_row(grid, "Độ bền còn lại:", str(int(res.get("health", 100.0))) + "%")
	_add_stat_row(grid, "Vi phạm giao thông:", str(int(res.get("violations", 0))))

	vbox.add_child(UIHelpers.create_separator(UIHelpers.COLOR_TEXT_DIM, 1))

	if not rewards.is_empty():
		var reward = Label.new()
		reward.text = "🎓 ĐÁNH GIÁ KỸ NĂNG: " + "★".repeat(int(rewards.get("stars", 1))) + "☆".repeat(3 - int(rewards.get("stars", 1))) + "   |   +%d XP   |   +%d CR   |   Cấp %d" % [int(rewards.get("xp", 0)), int(rewards.get("credits", 0)), int(rewards.get("level", 1))]
		reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var save_manager = get_node_or_null("/root/ProgressionManager")
		if save_manager and not save_manager.save_error.is_empty():
			reward.text += "\n⚠ " + save_manager.save_error
		reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reward.add_theme_font_size_override("font_size", 16)
		reward.add_theme_color_override("font_color", UIHelpers.COLOR_SUCCESS)
		vbox.add_child(reward)
	if bool(res.get("new_ghost", false)):
		var ghost = Label.new()
		ghost.text = "👻 GHOST MỚI: Bóng lượt đua tốt nhất đã được lưu cục bộ."
		ghost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ghost.add_theme_font_size_override("font_size", 14)
		ghost.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
		vbox.add_child(ghost)

	# Các nút hành động
	var btn_vbox = VBoxContainer.new()
	btn_vbox.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_vbox)

	var btn_restart = UIHelpers.create_styled_button("🔄   THỰC HIỆN LẠI", 20, UIHelpers.COLOR_PRIMARY, 460)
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
