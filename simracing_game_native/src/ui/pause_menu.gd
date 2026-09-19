# pause_menu.gd
# Menu tạm dừng khi người chơi nhấn ESC trong đường đua
class_name PauseMenu
extends CanvasLayer

var overlay: ColorRect
var center_panel: PanelContainer
var is_paused: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func _build_ui() -> void:
	# 1. Overlay nền tối làm mờ màn hình đua
	overlay = ColorRect.new()
	overlay.color = Color(0.02, 0.02, 0.05, 0.85)
	overlay.anchors_preset = Control.PRESET_FULL_RECT
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	add_child(overlay)

	# 2. Khung điều khiển trung tâm
	center_panel = PanelContainer.new()
	center_panel.anchors_preset = Control.PRESET_CENTER
	center_panel.anchor_left = 0.5
	center_panel.anchor_top = 0.5
	center_panel.anchor_right = 0.5
	center_panel.anchor_bottom = 0.5
	center_panel.offset_left = -220.0
	center_panel.offset_top = -240.0
	center_panel.offset_right = 220.0
	center_panel.offset_bottom = 240.0
	center_panel.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_PRIMARY, 16))
	add_child(center_panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	center_panel.add_child(vbox)

	var title = UIHelpers.create_title("TẠM DỪNG", 38, UIHelpers.COLOR_SECONDARY)
	vbox.add_child(title)

	var sep = UIHelpers.create_separator(UIHelpers.COLOR_PRIMARY, 3)
	vbox.add_child(sep)

	var btn_resume = UIHelpers.create_styled_button("▶  TIẾP TỤC ĐUA", 20, UIHelpers.COLOR_SUCCESS, 380)
	btn_resume.pressed.connect(_on_resume_pressed)
	vbox.add_child(btn_resume)

	var btn_restart = UIHelpers.create_styled_button("🔄  ĐUA LẠI TỪ ĐẦU", 20, UIHelpers.COLOR_PRIMARY, 380)
	btn_restart.pressed.connect(_on_restart_pressed)
	vbox.add_child(btn_restart)

	var btn_garage = UIHelpers.create_styled_button("🚗  CHỌN LẠI XE (GARAGE)", 20, UIHelpers.COLOR_ACCENT, 380)
	btn_garage.pressed.connect(_on_garage_pressed)
	vbox.add_child(btn_garage)

	var btn_menu = UIHelpers.create_styled_button("🏠  VỀ MENU CHÍNH", 20, UIHelpers.COLOR_DANGER, 380)
	btn_menu.pressed.connect(_on_menu_pressed)
	vbox.add_child(btn_menu)

func toggle_pause() -> void:
	is_paused = !is_paused
	visible = is_paused
	get_tree().paused = is_paused

func _on_resume_pressed() -> void:
	toggle_pause()

func _on_restart_pressed() -> void:
	get_tree().paused = false
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_loading()
	else:
		get_tree().reload_current_scene()

func _on_garage_pressed() -> void:
	get_tree().paused = false
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_garage()

func _on_menu_pressed() -> void:
	get_tree().paused = false
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_main_menu()
