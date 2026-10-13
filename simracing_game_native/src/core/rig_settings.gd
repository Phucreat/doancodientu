# rig_settings.gd
# Cấu hình buồng lái được lưu cục bộ và dùng chung cho mọi đường đua.
extends Node

const SAVE_PATH := "user://rig_settings_v1.save"

const SafeSave = preload("res://src/core/safe_save.gd")
var save_path := SAVE_PATH
var save_error := ""
var recovered_backup := false

var steering_center_ticks: float = 0.0
var steering_half_range_ticks: float = 8000.0
var steering_deadzone: float = 0.015
var pedal_deadzone: float = 0.015
var ffb_strength: float = 0.55
var ffb_limit: float = 0.80
var invert_steering: bool = false
var invert_throttle: bool = false
var invert_brake: bool = false
var invert_clutch: bool = false

func _ready() -> void:
	load_settings()

func _settings_data() -> Dictionary:
	return {"steering_center_ticks": steering_center_ticks, "steering_half_range_ticks": steering_half_range_ticks,
		"steering_deadzone": steering_deadzone, "pedal_deadzone": pedal_deadzone,
		"ffb_strength": ffb_strength, "ffb_limit": ffb_limit, "invert_steering": invert_steering,
		"invert_throttle": invert_throttle, "invert_brake": invert_brake, "invert_clutch": invert_clutch}

func load_settings() -> void:
	var result := SafeSave.load_data(save_path, _settings_data(), _valid_settings)
	save_error = result.error
	recovered_backup = result.recovered
	for key in _settings_data():
		set(key, result.data[key])

func save_settings() -> void:
	var error := SafeSave.write_data(save_path, _settings_data(), _valid_settings)
	save_error = "Không lưu được cấu hình rig (%s)." % error_string(error) if error != OK else ""
	if not save_error.is_empty():
		push_warning(save_error)

func _valid_settings(data: Dictionary) -> bool:
	var ranges := {"steering_center_ticks": [-2147483648.0, 2147483647.0], "steering_half_range_ticks": [1000.0, 20000.0],
		"steering_deadzone": [0.0, 0.25], "pedal_deadzone": [0.0, 0.25], "ffb_strength": [0.0, 1.0], "ffb_limit": [0.1, 1.0]}
	for key in ranges:
		if not SafeSave.number(data.get(key), ranges[key][0], ranges[key][1]):
			return false
	for key in ["invert_steering", "invert_throttle", "invert_brake", "invert_clutch"]:
		if not data.get(key) is bool:
			return false
	return true

func reset_defaults() -> void:
	steering_center_ticks = 0.0
	steering_half_range_ticks = 8000.0
	steering_deadzone = 0.015
	pedal_deadzone = 0.015
	ffb_strength = 0.55
	ffb_limit = 0.80
	invert_steering = false
	invert_throttle = false
	invert_brake = false
	invert_clutch = false
	save_settings()

func normalize_encoder(raw_ticks: int) -> float:
	var result := (float(raw_ticks) - steering_center_ticks) / maxf(steering_half_range_ticks, 1.0)
	return _shape_centered_axis(result, invert_steering)

func normalize_legacy_steering(raw_value: int) -> float:
	var result := (float(raw_value) - 2048.0) / 2048.0
	return _shape_centered_axis(result, invert_steering)

func normalize_throttle(raw_value: int) -> float:
	return _shape_pedal(float(raw_value) / 4095.0, invert_throttle)

func normalize_brake(raw_value: int) -> float:
	return _shape_pedal(float(raw_value) / 4095.0, invert_brake)

func normalize_clutch(raw_value: int) -> float:
	return _shape_pedal(float(raw_value) / 4095.0, invert_clutch)

func process_ffb(raw_torque: float) -> float:
	var limit := clampf(ffb_limit, 0.10, 1.0) * 1000.0
	return clampf(raw_torque * clampf(ffb_strength, 0.0, 1.0), -limit, limit)

func _shape_centered_axis(value: float, inverted: bool) -> float:
	var result := clampf(value, -1.0, 1.0)
	if absf(result) <= steering_deadzone:
		result = 0.0
	else:
		var magnitude := (absf(result) - steering_deadzone) / maxf(1.0 - steering_deadzone, 0.001)
		result = signf(result) * magnitude
	return -result if inverted else result

func _shape_pedal(value: float, inverted: bool) -> float:
	var result := 1.0 - value if inverted else value
	result = clampf((result - pedal_deadzone) / maxf(1.0 - pedal_deadzone * 2.0, 0.1), 0.0, 1.0)
	return result
