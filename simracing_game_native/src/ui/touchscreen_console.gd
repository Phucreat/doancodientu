# touchscreen_console.gd
# Màn hình cảm ứng Bảng điều khiển Trung tâm (Center Console 2.8" UART theo Schematic 2)
class_name TouchscreenConsole
extends PanelContainer

signal mode_changed(new_mode: String)
signal lights_toggled(mode: int)
signal wipers_toggled(active: bool)
signal hazard_toggled(active: bool)
signal esp_toggled(active: bool)

var drive_mode: String = "SPORT"
var headlight_mode: int = 1 # 0: Off, 1: Cos, 2: Pha
var wipers_on: bool = false
var hazard_on: bool = false
var esp_on: bool = true

var lateral_g: float = 0.0
var longitudinal_g: float = 0.0

@onready var lbl_mode: Label = $VBox/TopBar/LblMode
@onready var lbl_fl_psi: Label = $VBox/TireGrid/FL_PSI
@onready var lbl_fr_psi: Label = $VBox/TireGrid/FR_PSI
@onready var lbl_rl_psi: Label = $VBox/TireGrid/RL_PSI
@onready var lbl_rr_psi: Label = $VBox/TireGrid/RR_PSI
@onready var lbl_g_meter: Label = $VBox/LblGMeter

func _ready() -> void:
	custom_minimum_size = Vector2(300, 380)

func update_telemetry(car_speed: float, rpm: float, lat_g: float, long_g: float) -> void:
	lateral_g = lat_g
	longitudinal_g = long_g
	
	var base_psi = 32.0 + (car_speed / 200.0) * 2.5
	var base_temp = 65.0 + (car_speed / 180.0) * 22.0
	
	if lbl_fl_psi: lbl_fl_psi.text = "FL: %0.1f PSI\n%d°C" % [base_psi + abs(lat_g)*0.8, int(base_temp + abs(lat_g)*5)]
	if lbl_fr_psi: lbl_fr_psi.text = "FR: %0.1f PSI\n%d°C" % [base_psi + abs(lat_g)*0.8, int(base_temp + abs(lat_g)*5)]
	if lbl_rl_psi: lbl_rl_psi.text = "RL: %0.1f PSI\n%d°C" % [base_psi, int(base_temp + (rpm/8000.0)*8)]
	if lbl_rr_psi: lbl_rr_psi.text = "RR: %0.1f PSI\n%d°C" % [base_psi, int(base_temp + (rpm/8000.0)*8)]
	if lbl_g_meter: lbl_g_meter.text = "G-FORCE: Lat: %0.2f G | Long: %0.2f G" % [lat_g, long_g]

func set_drive_mode(m: String) -> void:
	drive_mode = m
	if lbl_mode: lbl_mode.text = "CHẾ ĐỘ: " + m
	mode_changed.emit(m)
