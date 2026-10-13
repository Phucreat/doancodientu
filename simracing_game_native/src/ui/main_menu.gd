# main_menu.gd
# Màn hình Menu chính phong cách Forza Horizon 5 với UI thể thao hiện đại
class_name MainMenu
extends Control

func _ready() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm and gm.has_method("start_menu_music"):
		gm.start_menu_music()

	_build_ui()

func _build_ui() -> void:
	# 1. Nền tối thể thao
	var bg = UIHelpers.create_fullscreen_bg(Color(0.04, 0.05, 0.09))
	add_child(bg)

	# 2. Dải màu trang trí phía sau phong cách Horizon (Glow bar)
	var glow_bar = ColorRect.new()
	glow_bar.color = Color(1.0, 0.3, 0.0, 0.25)
	glow_bar.anchors_preset = Control.PRESET_LEFT_WIDE
	glow_bar.anchor_bottom = 1.0
	glow_bar.offset_right = 520.0
	add_child(glow_bar)

	# 3. Khung bên trái chứa Menu và Logo
	var left_margin = MarginContainer.new()
	left_margin.anchors_preset = Control.PRESET_LEFT_WIDE
	left_margin.anchor_bottom = 1.0
	left_margin.offset_right = 580.0
	left_margin.add_theme_constant_override("margin_left", 60)
	left_margin.add_theme_constant_override("margin_top", 40)
	left_margin.add_theme_constant_override("margin_bottom", 30)
	add_child(left_margin)

	var main_vbox = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	left_margin.add_child(main_vbox)

	# Header / Logo
	var title = Label.new()
	title.text = "SIMRACING PRO"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	main_vbox.add_child(title)

	var subtitle = Label.new()
	subtitle.text = "ROAD MASTERY\nLuyện lái · Hành trình · Time Trial"
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	main_vbox.add_child(subtitle)

	var sep = UIHelpers.create_separator(UIHelpers.COLOR_PRIMARY, 4)
	main_vbox.add_child(sep)

	# Khoảng đệm
	var spacer1 = Control.new()
	spacer1.custom_minimum_size = Vector2(0, 8)
	main_vbox.add_child(spacer1)

	# Các nút hành động chính
	var btn_play = UIHelpers.create_styled_button("🏁   TIME TRIAL · ĐƯỜNG ĐÓNG", 22, UIHelpers.COLOR_PRIMARY, 420)
	btn_play.pressed.connect(_on_quick_race_pressed)
	main_vbox.add_child(btn_play)

	var btn_career = UIHelpers.create_styled_button("🎓   ROAD MASTERY CAREER", 22, UIHelpers.COLOR_SUCCESS, 420)
	btn_career.pressed.connect(_on_career_pressed)
	main_vbox.add_child(btn_career)

	var btn_garage = UIHelpers.create_styled_button("🚗   GARAGE (CHỌN XE 3D)", 22, UIHelpers.COLOR_ACCENT, 420)
	btn_garage.pressed.connect(_on_garage_pressed)
	main_vbox.add_child(btn_garage)

	var btn_track = UIHelpers.create_styled_button("🗺️   CHỌN ĐƯỜNG ĐUA (MAPS)", 22, UIHelpers.COLOR_SECONDARY, 420)
	btn_track.pressed.connect(_on_track_pressed)
	main_vbox.add_child(btn_track)

	var btn_settings = UIHelpers.create_styled_button("🎛️   CALIBRATION & FFB", 20, UIHelpers.COLOR_SUCCESS, 420)
	btn_settings.pressed.connect(_on_settings_pressed)
	main_vbox.add_child(btn_settings)

	var btn_quit = UIHelpers.create_styled_button("🚪   THOÁT GAME", 22, UIHelpers.COLOR_DANGER, 420)
	btn_quit.pressed.connect(_on_quit_pressed)
	main_vbox.add_child(btn_quit)

	# Footer / Bản quyền & Thông số kết nối
	var spacer2 = Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(spacer2)

	var footer_lbl = Label.new()
	footer_lbl.text = "Phiên bản 2.0 Native Edition | Động cơ vật lý 120Hz | Hỗ trợ Côn sàn 5 số & E38S6G5 Encoder\nCổng mạng Ethernet UDP 9999"
	footer_lbl.add_theme_font_size_override("font_size", 12)
	footer_lbl.add_theme_color_override("font_color", Color(0.4, 0.45, 0.55))
	main_vbox.add_child(footer_lbl)

	# 4. Panel bên phải giới thiệu xe & đường đua
	var right_panel = PanelContainer.new()
	right_panel.anchors_preset = Control.PRESET_RIGHT_WIDE
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -620.0
	right_panel.offset_top = 100.0
	right_panel.offset_right = -80.0
	right_panel.offset_bottom = -100.0
	right_panel.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, Color(0.25, 0.3, 0.4, 0.7), 18))
	add_child(right_panel)

	var right_vbox = VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 18)
	right_panel.add_child(right_vbox)

	var feat_title = Label.new()
	feat_title.text = "⚡ ĐIỂM NỔI BẬT NÂNG CẤP"
	feat_title.add_theme_font_size_override("font_size", 22)
	feat_title.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	right_vbox.add_child(feat_title)
	var progression = get_node_or_null("/root/ProgressionManager")
	if progression:
		var profile := Label.new()
		profile.text = "🏅 HỒ SƠ TAY LÁI: CẤP %d  •  %d XP  •  %d CR  •  %d ★" % [progression.get_level(), int(progression.profile.get("driver_xp", 0)), progression.get_credits(), progression.get_stars()]
		profile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not progression.save_error.is_empty():
			profile.text += "\n⚠ " + progression.save_error
		elif progression.recovered_backup:
			profile.text += "\nĐã khôi phục hồ sơ từ bản lưu dự phòng."
		profile.add_theme_font_size_override("font_size", 16)
		profile.add_theme_color_override("font_color", UIHelpers.COLOR_SUCCESS)
		right_vbox.add_child(profile)

	var features = [
		"🎓  Career Road Mastery, đánh giá kỹ năng, XP, Credit và thành tích lưu cục bộ",
		"👻  Ghost vòng chạy tốt nhất & bảng kỷ lục theo xe / đường đua",
		"🏎️  3 Siêu Xe Hạng Nặng: Ferrari F40, Mercedes W210, Bugatti Centodieci",
		"🛣️  2 Bản Đồ Tuyệt Đẹp: Đèo Sơn Cước 3.5km & Đại Lộ Ven Biển 2.8km",
		"⏱️  Cổng Bắn Tốc Độ Forza Speed Trap & Đếm Vòng Đua Lap Timer",
		"🎵  Hệ Thống Âm Thanh Đa Tầng: V8/W16 Engine, Turbo BOV, Tiếng Rít Lốp & Gió Lùa",
		"💨  Khí Động Học Downforce, Lửa Ống Xả Backfire & Khói Lốp GPU",
		"🎮  Hỗ Trợ Buồng Lái Mô Phỏng ESP32-S3 W5500 hoặc Bàn Phím Ảo W/A/S/D"
	]

	for f in features:
		var lbl = Label.new()
		lbl.text = f
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT)
		right_vbox.add_child(lbl)

func _on_quick_race_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.start_quick_race()

func _on_career_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_career()

func _on_garage_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_garage()

func _on_track_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_track_select()

func _on_settings_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_rig_settings()

func _on_quit_pressed() -> void:
	get_tree().quit()
