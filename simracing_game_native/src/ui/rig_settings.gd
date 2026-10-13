# rig_settings.gd
class_name RigSettingsScreen
extends Control

const NetworkManagerScript = preload("res://src/core/network_manager.gd")

var settings: Node
var network: NetworkManager
var values_box: VBoxContainer
var status_label: Label
var telemetry_label: Label
var center_slider: HSlider
var range_slider: HSlider
var range_button: Button
var range_capture_active := false
var captured_half_range := 0.0

func _ready() -> void:
	settings = get_node_or_null("/root/RigSettings")
	network = NetworkManagerScript.new()
	network.name = "CalibrationNetwork"
	add_child(network)
	_build_ui()
	if not settings.save_error.is_empty():
		status_label.text = settings.save_error
	elif settings.recovered_backup:
		status_label.text = "Đã khôi phục cấu hình rig từ bản dự phòng. Hãy kiểm tra trước khi lái."

func _process(_delta: float) -> void:
	if telemetry_label == null or network == null:
		return
	var connection := "ESP32 ĐÃ KẾT NỐI • %d gói/s" % network.pps if network.is_hardware_connected else "CHỜ TÍN HIỆU ESP32 UDP :9999"
	telemetry_label.text = "%s\nEncoder: %d tick   |   Ga: %d   Phanh: %d   Côn: %d" % [connection, network.raw_encoder_ticks, network.raw_throttle_adc, network.raw_brake_adc, network.raw_clutch_adc]
	telemetry_label.add_theme_color_override("font_color", UIHelpers.COLOR_SUCCESS if network.is_hardware_connected else UIHelpers.COLOR_TEXT_DIM)
	if range_capture_active and network.is_hardware_connected:
		captured_half_range = maxf(captured_half_range, absf(float(network.raw_encoder_ticks) - settings.steering_center_ticks))
		settings.steering_half_range_ticks = clampf(captured_half_range, 1000.0, 20000.0)
		if range_slider:
			range_slider.value = settings.steering_half_range_ticks

func _build_ui() -> void:
	add_child(UIHelpers.create_fullscreen_bg(Color(0.035, 0.045, 0.075)))
	var title := UIHelpers.create_title("🎛️  HIỆU CHỈNH BUỒNG LÁI", 38, UIHelpers.COLOR_SECONDARY)
	title.position = Vector2(80, 40)
	add_child(title)

	var info := Label.new()
	info.position = Vector2(84, 95)
	info.text = "Cấu hình được lưu trên máy và áp dụng cho Encoder, 3 bàn đạp và motor FFB ở mọi chế độ chơi."
	info.add_theme_font_size_override("font_size", 16)
	info.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	add_child(info)

	var panel := PanelContainer.new()
	panel.position = Vector2(80, 140)
	panel.size = Vector2(1440, 610)
	panel.add_theme_stylebox_override("panel", UIHelpers.create_styled_panel(UIHelpers.COLOR_SURFACE, UIHelpers.COLOR_ACCENT, 16))
	add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	panel.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 15)
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 15)
	columns.add_child(right)

	_add_heading(left, "VÔ LĂNG E38S6G5")
	center_slider = _add_slider(left, "Điểm giữa Encoder", -4000.0, 4000.0, 10.0, settings.steering_center_ticks, func(v): settings.steering_center_ticks = v)
	range_slider = _add_slider(left, "Nửa hành trình Encoder", 1000.0, 20000.0, 100.0, settings.steering_half_range_ticks, func(v): settings.steering_half_range_ticks = v)
	_add_slider(left, "Deadzone vô lăng", 0.0, 0.15, 0.005, settings.steering_deadzone, func(v): settings.steering_deadzone = v, true)
	_add_toggle(left, "Đảo chiều vô lăng", settings.invert_steering, func(v): settings.invert_steering = v)
	var calibrate_actions := HBoxContainer.new()
	calibrate_actions.add_theme_constant_override("separation", 12)
	left.add_child(calibrate_actions)
	var center_button := UIHelpers.create_styled_button("◎  LẤY TÂM HIỆN TẠI", 14, UIHelpers.COLOR_ACCENT, 230)
	center_button.pressed.connect(_capture_center)
	calibrate_actions.add_child(center_button)
	range_button = UIHelpers.create_styled_button("↔  BẮT ĐẦU ĐO RANGE", 14, UIHelpers.COLOR_PRIMARY, 245)
	range_button.pressed.connect(_toggle_range_capture)
	calibrate_actions.add_child(range_button)

	_add_heading(left, "BÀN ĐẠP")
	_add_slider(left, "Deadzone bàn đạp", 0.0, 0.15, 0.005, settings.pedal_deadzone, func(v): settings.pedal_deadzone = v, true)
	_add_toggle(left, "Đảo chiều chân ga", settings.invert_throttle, func(v): settings.invert_throttle = v)
	_add_toggle(left, "Đảo chiều chân phanh", settings.invert_brake, func(v): settings.invert_brake = v)
	_add_toggle(left, "Đảo chiều chân côn", settings.invert_clutch, func(v): settings.invert_clutch = v)

	_add_heading(right, "FORCE FEEDBACK — AN TOÀN MOTOR")
	_add_slider(right, "Cường độ FFB", 0.0, 1.0, 0.05, settings.ffb_strength, func(v): settings.ffb_strength = v, true)
	_add_slider(right, "Giới hạn lực tối đa", 0.10, 1.0, 0.05, settings.ffb_limit, func(v): settings.ffb_limit = v, true)
	var warning := Label.new()
	warning.text = "⚠ Khuyến nghị chạy thử ở 30–55%. Game và firmware đều tự nhả motor khi mất gói điều khiển."
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.add_theme_font_size_override("font_size", 15)
	warning.add_theme_color_override("font_color", Color(1.0, 0.65, 0.15))
	right.add_child(warning)

	_add_heading(right, "QUY TRÌNH CALIBRATION")
	var steps := Label.new()
	steps.text = "1. Đặt vô lăng thẳng, ghi số tick làm Điểm giữa.\n2. Quay hết trái/phải, lấy trị tuyệt đối lớn nhất làm Nửa hành trình.\n3. Nhả từng bàn đạp; nếu thanh tín hiệu đang đầy, bật Đảo chiều.\n4. Lưu cấu hình rồi chạy Free Drive ở tốc độ thấp."
	steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	steps.add_theme_font_size_override("font_size", 16)
	steps.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT)
	right.add_child(steps)
	telemetry_label = Label.new()
	telemetry_label.text = "CHỜ TÍN HIỆU ESP32 UDP :9999"
	telemetry_label.add_theme_font_size_override("font_size", 15)
	telemetry_label.add_theme_color_override("font_color", UIHelpers.COLOR_TEXT_DIM)
	right.add_child(telemetry_label)

	status_label = Label.new()
	status_label.text = ""
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", UIHelpers.COLOR_SUCCESS)
	right.add_child(status_label)

	var actions := HBoxContainer.new()
	actions.position = Vector2(80, 785)
	actions.add_theme_constant_override("separation", 24)
	add_child(actions)
	var back := UIHelpers.create_styled_button("⬅  VỀ MENU", 18, UIHelpers.COLOR_SURFACE_ALT, 230)
	back.pressed.connect(_back)
	actions.add_child(back)
	var reset := UIHelpers.create_styled_button("↺  MẶC ĐỊNH AN TOÀN", 18, UIHelpers.COLOR_DANGER, 290)
	reset.pressed.connect(_reset)
	actions.add_child(reset)
	var save := UIHelpers.create_styled_button("💾  LƯU CẤU HÌNH", 18, UIHelpers.COLOR_SUCCESS, 290)
	save.pressed.connect(_save)
	actions.add_child(save)

func _add_heading(parent: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", UIHelpers.COLOR_SECONDARY)
	parent.add_child(label)

func _add_slider(parent: VBoxContainer, text: String, minimum: float, maximum: float, step: float, value: float, setter: Callable, percent := false) -> HSlider:
	var box := VBoxContainer.new()
	parent.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var value_label := Label.new()
	value_label.text = ("%d%%" % int(value * 100.0)) if percent else str(int(value))
	header.add_child(value_label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(0, 28)
	slider.value_changed.connect(func(v):
		setter.call(v)
		value_label.text = ("%d%%" % int(v * 100.0)) if percent else str(int(v)))
	box.add_child(slider)
	return slider

func _add_toggle(parent: VBoxContainer, text: String, value: bool, setter: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = text
	toggle.button_pressed = value
	toggle.toggled.connect(func(v): setter.call(v))
	parent.add_child(toggle)

func _save() -> void:
	settings.save_settings()
	status_label.text = settings.save_error if not settings.save_error.is_empty() else "✅ Đã lưu cấu hình buồng lái."

func _capture_center() -> void:
	if not network.is_hardware_connected:
		status_label.text = "⚠ Chưa nhận được tín hiệu ESP32."
		return
	settings.steering_center_ticks = float(network.raw_encoder_ticks)
	center_slider.value = settings.steering_center_ticks
	status_label.text = "✅ Đã lấy tâm tại %d tick." % network.raw_encoder_ticks

func _toggle_range_capture() -> void:
	if not network.is_hardware_connected:
		status_label.text = "⚠ Chưa nhận được tín hiệu ESP32."
		return
	range_capture_active = not range_capture_active
	if range_capture_active:
		captured_half_range = 0.0
		range_button.text = "■  DỪNG & CHỐT RANGE"
		status_label.text = "Quay vô lăng hết trái rồi hết phải, sau đó bấm Dừng."
	else:
		range_button.text = "↔  BẮT ĐẦU ĐO RANGE"
		status_label.text = "✅ Nửa hành trình đã đo: %d tick." % int(settings.steering_half_range_ticks)

func _reset() -> void:
	settings.reset_defaults()
	get_tree().reload_current_scene()

func _back() -> void:
	settings.save_settings()
	if not settings.save_error.is_empty():
		status_label.text = settings.save_error
		return
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.go_to_main_menu()
