# track_select.gd
# Màn hình Chọn Đường Đua phong cách Forza Horizon 5
class_name TrackSelectScreen
extends Control

var current_track_id: String = "mountain"
var track_list: Array[Dictionary] = []
var card_panels: Array[PanelContainer] = []
var weather_label: Label
var weather_options: Array[String] = ["clear", "rain", "fog", "night"]

func _ready() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		track_list = gm.track_database
		current_track_id = gm.selected_track
	else:
		track_list = [
			{
				"id": "mountain",
				"name": "Đèo Sơn Cước",
				"description": "Cung đường đèo núi uốn lượn với đỉnh cao +34m, đổ dốc cao tốc, khúc cua hairpin kịch tính",
				"length_km": 3.5,
				"laps": 3,
				"difficulty": "★★★",
				"best_for": "Handling & Drift"
			},
			{
				"id": "coastal",
				"name": "Đại Lộ Ven Biển",
				"description": "Đường ven biển phẳng tốc độ cao, cầu vượt biển, hải đăng, cọ dừa nhiệt đới",
				"length_km": 2.8,
				"laps": 3,
				"difficulty": "★★☆",
				"best_for": "Top Speed & Power"
			}
		]

	_build_ui()
	_update_selection()

func _build_ui() -> void:
	var gm = get_node_or_null("/root/GameManager")
	# 1. Nền
	var bg = UIHelpers.create_fullscreen_bg(Color(0.04, 0.05, 0.09))
	add_child(bg)

	# 2. Thanh tiêu đề phía trên
	var top_bar = PanelContainer.new()
	top_bar.anchors_preset = Control.PRESET_TOP_WIDE
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 80.0
	top_bar.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(Color(0.08, 0.09, 0.14), UIHelpers.COLOR_SECONDARY, 0))
	add_child(top_bar)

	var top_hbox = HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_hbox)

	var top_title = Label.new()
	top_title.text = "🗺️   CHỌN ĐỊA ĐIỂM GIẢI ĐUA (HORIZON TRACKS)"
	top_title.add_theme_font_size_override("font_size", 28)
	top_title.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	top_hbox.add_child(top_title)

	# 3. Khu vực chứa các Card đường đua ở giữa
	var center_hbox = HBoxContainer.new()
	center_hbox.anchors_preset = Control.PRESET_CENTER
	center_hbox.anchor_left = 0.5
	center_hbox.anchor_top = 0.5
	center_hbox.anchor_right = 0.5
	center_hbox.anchor_bottom = 0.5
	center_hbox.offset_left = -580.0
	center_hbox.offset_top = -220.0
	center_hbox.offset_right = 580.0
	center_hbox.offset_bottom = 180.0
	center_hbox.add_theme_constant_override("separation", 40)
	add_child(center_hbox)

	card_panels.clear()
	for i in range(track_list.size()):
		var t = track_list[i]
		var card = PanelContainer.new()
		card.custom_minimum_size = Vector2(540, 400)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		center_hbox.add_child(card)
		card_panels.append(card)

		# Nhấn chuột để chọn đường đua
		var track_idx = i
		card.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				current_track_id = track_list[track_idx].id
				_update_selection()
		)

		var cvbox = VBoxContainer.new()
		cvbox.add_theme_constant_override("separation", 16)
		card.add_child(cvbox)

		# Tên đường đua
		var lbl_name = Label.new()
		lbl_name.text = t.name
		lbl_name.add_theme_font_size_override("font_size", 32)
		lbl_name.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
		lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cvbox.add_child(lbl_name)

		# Badge Best For
		var badge = Label.new()
		badge.text = "PHÙ HỢP: " + t.best_for
		badge.add_theme_font_size_override("font_size", 14)
		badge.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cvbox.add_child(badge)

		cvbox.add_child(UIHelpers.create_separator(UIHelpers.COLOR_PRIMARY, 2))

		# Mô tả
		var lbl_desc = Label.new()
		lbl_desc.text = t.description
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_desc.add_theme_font_size_override("font_size", 16)
		lbl_desc.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT)
		cvbox.add_child(lbl_desc)

		# Chi tiết
		var lbl_len = Label.new()
		lbl_len.text = "• Chiều dài đường đua: " + str(t.length_km) + " km"
		lbl_len.add_theme_font_size_override("font_size", 15)
		lbl_len.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
		cvbox.add_child(lbl_len)

		var lbl_lap = Label.new()
		lbl_lap.text = "• Số vòng tiêu chuẩn: " + str(t.laps) + " Vòng (Laps)"
		lbl_lap.add_theme_font_size_override("font_size", 15)
		lbl_lap.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
		cvbox.add_child(lbl_lap)

		var lbl_diff = Label.new()
		lbl_diff.text = "• Độ khó kỹ thuật: " + t.difficulty
		lbl_diff.add_theme_font_size_override("font_size", 15)
		lbl_diff.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
		cvbox.add_child(lbl_diff)

		var lbl_pb = Label.new()
		var progression = get_node_or_null("/root/ProgressionManager")
		var key = str(t.id) + "_" + (gm.selected_car if gm else "ferrari")
		var best_time = progression.profile.get("best_laps", {}).get(key, 0.0) if progression else 0.0
		lbl_pb.text = "👻 Kỷ lục cục bộ: " + (UIHelpers.format_time(float(best_time)) if float(best_time) > 0.0 else "Chưa có")
		lbl_pb.add_theme_font_size_override("font_size", 14)
		lbl_pb.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
		cvbox.add_child(lbl_pb)

	# 4. Thanh điều hướng phía dưới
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

	var btn_back = UIHelpers.create_styled_button("⬅   VỀ GARAGE CHỌN XE", 20, Color(0.4, 0.4, 0.5), 280)
	btn_back.pressed.connect(_on_back_pressed)
	bot_hbox.add_child(btn_back)

	var btn_start = UIHelpers.create_styled_button("🚀   XUẤT PHÁT ĐUA NGAY", 22, UIHelpers.COLOR_PRIMARY, 380)
	btn_start.pressed.connect(_on_start_pressed)
	bot_hbox.add_child(btn_start)

	var btn_weather = UIHelpers.create_styled_button("🌦️   ĐỔI THỜI TIẾT", 18, UIHelpers.COLOR_ACCENT, 250)
	btn_weather.pressed.connect(_cycle_weather)
	bot_hbox.add_child(btn_weather)
	weather_label = Label.new()
	weather_label.custom_minimum_size = Vector2(150, 0)
	weather_label.add_theme_font_size_override("font_size", 16)
	weather_label.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	bot_hbox.add_child(weather_label)
	_update_weather_label()

	var btn_free = UIHelpers.create_styled_button("🌄   FREE DRIVE", 19, UIHelpers.COLOR_SUCCESS, 260)
	btn_free.pressed.connect(_on_free_drive_pressed)
	bot_hbox.add_child(btn_free)

func _update_selection() -> void:
	for i in range(track_list.size()):
		var t = track_list[i]
		var card = card_panels[i]
		var is_selected = (t.id == current_track_id)
		if is_selected:
			card.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_PRIMARY, 20))
		else:
			card.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(Color(0.08, 0.09, 0.14), Color(0.25, 0.25, 0.35, 0.5), 20))

func _on_back_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_garage()

func _on_start_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.selected_track = current_track_id
		print("[TRACK SELECT] Đã chọn đường đua: ", current_track_id)
		gm.start_quick_race()

func _on_free_drive_pressed() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.start_free_drive(current_track_id)

func _cycle_weather() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		var current_index := weather_options.find(gm.selected_weather)
		gm.selected_weather = weather_options[(current_index + 1) % weather_options.size()]
	_update_weather_label()

func _update_weather_label() -> void:
	if weather_label == null:
		return
	var gm = get_node_or_null("/root/GameManager")
	var current: String = str(gm.selected_weather) if gm else "clear"
	var labels := {"clear": "☀ Quang đãng", "rain": "🌧 Mưa", "fog": "🌫 Sương mù", "night": "🌙 Ban đêm"}
	weather_label.text = str(labels.get(current, current))
