# traffic_system.gd
# Quản lý Luật Giao Thông, Giám sát Vi Phạm và Hệ thống Truy Nã Cảnh Sát (Wanted System)
class_name TrafficSystem
extends Node

signal violation_triggered(violation_text: String, fine_amount: int, current_stars: int)
signal wanted_level_changed(stars: int)
signal police_pursuit_started()
signal police_pursuit_ended()

var enabled := true
var pursuit_enabled := false
var speeding_reported := false

var wanted_stars: int = 0 # 0 đến 5 Sao
var total_fines_vnd: int = 0
var violation_count: int = 0
var speed_limit_kmh: float = 80.0

var last_violation_text: String = ""
var violation_timer: float = 0.0

# Thời gian thoát khỏi tầm mắt cảnh sát để xóa sao
var escape_timer: float = 0.0
var wrong_way_timer: float = 0.0
var speeding_timer: float = 0.0

var player_vehicle: Node = null
var police_units: Array = []

func _ready() -> void:
	pass

func register_police(police: Node) -> void:
	if not police_units.has(police):
		police_units.append(police)

func set_player(player: Node) -> void:
	player_vehicle = player

func trigger_violation(violation_type: String, fine_vnd: int, stars_to_add: int = 1) -> void:
	if not enabled: return
	total_fines_vnd += fine_vnd
	violation_count += 1
	wanted_stars = clampi(wanted_stars + stars_to_add, 1, 5) if pursuit_enabled else 0
	escape_timer = 0.0

	var v_text = ""
	match violation_type:
		"RED_LIGHT":
			v_text = "🚨 VI PHẠM: VƯỢT ĐÈN ĐỎ! (Phạt %s VNĐ)" % _format_money(fine_vnd)
		"SPEEDING":
			var cur_spd = int(player_vehicle.speed_kmh) if player_vehicle else 0
			v_text = "⚡ VI PHẠM: CHẠY QUÁ TỐC ĐỘ %d/%d KM/H! (Phạt %s VNĐ)" % [cur_spd, int(speed_limit_kmh), _format_money(fine_vnd)]
		"COLLISION":
			v_text = "💥 VI PHẠM: GÂY TAI NẠN VA CHẠM! (Phạt %s VNĐ)" % _format_money(fine_vnd)
		"WRONG_WAY":
			v_text = "⚠️ VI PHẠM: ĐI NGƯỢC CHIỀU ĐƯỜNG MỘT CHIỀU! (Phạt %s VNĐ)" % _format_money(fine_vnd)

	last_violation_text = v_text
	violation_timer = 4.5
	print("[TRAFFIC SYSTEM] ", v_text, " | MỨC TRUY NÃ: ", wanted_stars, " SAO ★")

	violation_triggered.emit(v_text, fine_vnd, wanted_stars)
	wanted_level_changed.emit(wanted_stars)

	# Lệnh cho tất cả các đơn vị Cảnh Sát bật còi hú rượt đuổi
	if wanted_stars > 0 and player_vehicle:
		for p in police_units:
			if is_instance_valid(p):
				p.set_pursuit_target(player_vehicle)
		police_pursuit_started.emit()

func _process(delta: float) -> void:
	if violation_timer > 0.0:
		violation_timer -= delta

	if not enabled or not player_vehicle:
		return

	# 1. Giám sát Tốc độ người chơi
	var spd = player_vehicle.speed_kmh
	if spd > (speed_limit_kmh + 5.0) and player_vehicle.race_active:
		speeding_timer += delta
		if speeding_timer >= 2.2 and not speeding_reported:
			speeding_timer = 0.0
			speeding_reported = true
			trigger_violation("SPEEDING", 2500000, 1)
	else:
		speeding_timer = max(0.0, speeding_timer - delta)
		if spd <= speed_limit_kmh: speeding_reported = false

	# 2. Xử lý thời gian Tẩu thoát (Escape Timer khi xa Cảnh sát > 120m)
	if wanted_stars > 0:
		var closest_police_dist = 9999.0
		for p in police_units:
			if is_instance_valid(p):
				var d = p.global_position.distance_to(player_vehicle.global_position)
				if d < closest_police_dist:
					closest_police_dist = d

		if closest_police_dist > 85.0:
			escape_timer += delta
			if escape_timer >= 12.0:
				# Tẩu thoát thành công - Xóa sạch lệnh truy nã!
				_clear_wanted_level()
		else:
			escape_timer = 0.0

func _clear_wanted_level() -> void:
	wanted_stars = 0
	escape_timer = 0.0
	for p in police_units:
		if is_instance_valid(p):
			p.cancel_pursuit()
	print("[TRAFFIC SYSTEM] 🟢 TẨU THOÁT THÀNH CÔNG! Hủy bỏ lệnh truy nã.")
	wanted_level_changed.emit(0)
	police_pursuit_ended.emit()

func _format_money(amount: int) -> String:
	var s = str(amount)
	var res = ""
	var cnt = 0
	for i in range(s.length() - 1, -1, -1):
		res = s[i] + res
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			res = "," + res
	return res
