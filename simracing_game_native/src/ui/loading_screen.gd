# loading_screen.gd
# Màn hình Chờ Tải Game phong cách Forza Horizon 5 với Mẹo lái xe & Tiến độ nạp tài nguyên
class_name LoadingScreen
extends Control

var progress_bar: ProgressBar
var lbl_status: Label
var lbl_tip: Label
var progress_val: float = 0.0

var tips: Array[String] = [
	"💡 MẸO: Sang số khi thanh đèn LED chuyển sang màu ĐỎ (Redline) để đạt lực kéo tối ưu!",
	"💡 MẸO: Sử dụng phím 1-5 để sang số sàn hoặc cắm Cần Số H-Shifter qua cổng Ethernet W5500.",
	"💡 MẸO: Ở tốc độ cao > 150 km/h, hệ thống Lái Biến Thiên sẽ tự động siết tay lái để xe đầm chắc.",
	"💡 MẸO: Nhấn phím L để bật/tắt đèn pha Xenon và F1-F4 để chuyển đổi 4 góc nhìn Camera.",
	"💡 MẸO: Khi vào cua gấp, nhả ga và phanh dứt khoát trước góc cua để tránh văng đuôi xe!",
	"💡 MẸO: Nhấn phím ESC bất cứ lúc nào để mở Menu Tạm Dừng hoặc đổi xe."
]
var tip_timer: float = 0.0
var tip_index: int = 0

func _ready() -> void:
	_build_ui()
	_update_tip()

func _process(delta: float) -> void:
	# Cập nhật tiến độ tải giả lập mượt mà (chờ nạp tài nguyên shader & mesh)
	progress_val += delta * 65.0
	if progress_bar:
		progress_bar.value = min(progress_val, 100.0)

	tip_timer += delta
	if tip_timer > 2.2:
		tip_timer = 0.0
		tip_index = (tip_index + 1) % tips.size()
		_update_tip()

	if progress_val >= 105.0:
		set_process(false)
		var gm = get_node_or_null("/root/GameManager")
		if gm:
			gm.go_to_race()
		else:
			get_tree().change_scene_to_file("res://src/tracks/race_circuit.tscn")

func _update_tip() -> void:
	if lbl_tip and tips.size() > 0:
		lbl_tip.text = tips[tip_index]

func _build_ui() -> void:
	# 1. Nền
	var bg = UIHelpers.create_fullscreen_bg(Color(0.03, 0.04, 0.07))
	add_child(bg)

	# 2. Thông tin xe & bản đồ đang nạp
	var center_vbox = VBoxContainer.new()
	center_vbox.anchors_preset = Control.PRESET_CENTER
	center_vbox.anchor_left = 0.5
	center_vbox.anchor_top = 0.4
	center_vbox.anchor_right = 0.5
	center_vbox.anchor_bottom = 0.4
	center_vbox.offset_left = -400.0
	center_vbox.offset_top = -100.0
	center_vbox.offset_right = 400.0
	center_vbox.offset_bottom = 100.0
	center_vbox.add_theme_constant_override("separation", 16)
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(center_vbox)

	var title = Label.new()
	title.text = "FORZA HORIZON SIMULATION"
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_vbox.add_child(title)

	var gm = get_node_or_null("/root/GameManager")
	var car_info = "Ferrari F40"
	var track_info = "Đèo Sơn Cước (3.5 km)"
	if gm:
		car_info = gm.get_selected_car_data().name
		track_info = gm.get_selected_track_data().name + " (" + str(gm.get_selected_track_data().length_km) + " km)"

	var lbl_load_details = Label.new()
	lbl_load_details.text = "Đang khởi tạo: " + car_info + "  |  Đường đua: " + track_info
	lbl_load_details.add_theme_font_size_override("font_size", 18)
	lbl_load_details.add_theme_color_override("font_color", UIHelpers.COLOR_ACCENT)
	lbl_load_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_vbox.add_child(lbl_load_details)

	# 3. Thanh tiến trình nạp
	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(800, 16)
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	progress_bar.modulate = UIHelpers.COLOR_PRIMARY
	center_vbox.add_child(progress_bar)

	lbl_status = Label.new()
	lbl_status.text = "Đang tải hệ thống động lực học 120Hz & Môi trường 3D..."
	lbl_status.add_theme_font_size_override("font_size", 14)
	lbl_status.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	lbl_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_vbox.add_child(lbl_status)

	# 4. Mẹo lái xe ở góc dưới
	var tip_panel = PanelContainer.new()
	tip_panel.anchors_preset = Control.PRESET_BOTTOM_WIDE
	tip_panel.anchor_top = 1.0
	tip_panel.anchor_bottom = 1.0
	tip_panel.offset_top = -120.0
	tip_panel.offset_left = 60.0
	tip_panel.offset_right = -60.0
	tip_panel.offset_bottom = -30.0
	tip_panel.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, Color(0.2, 0.25, 0.35, 0.6), 14))
	add_child(tip_panel)

	lbl_tip = Label.new()
	lbl_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_tip.add_theme_font_size_override("font_size", 16)
	lbl_tip.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	lbl_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip_panel.add_child(lbl_tip)
