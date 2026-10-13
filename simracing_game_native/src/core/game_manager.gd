# game_manager.gd
# Singleton Autoload quản lý toàn bộ Game State, Scene Flow & Transition
# Main Menu → Garage → Track Select → Loading → Race → Results
class_name GameManagerClass
extends Node

enum GameState {
	MAIN_MENU,
	GARAGE,
	TRACK_SELECT,
	LOADING,
	RACING,
	COUNTDOWN,
	PAUSED,
	RESULTS
}

enum GameMode {
	QUICK_RACE,
	CAREER,
	FREE_DRIVE
}

var current_state: GameState = GameState.MAIN_MENU
var current_mode: GameMode = GameMode.QUICK_RACE
var active_challenge: Dictionary = {}

# Lựa chọn của người chơi
var selected_car: String = "ferrari"      # "ferrari", "mercedes", "bugatti"
var selected_track: String = "mountain"   # "mountain", "coastal"
var selected_weather: String = "clear"     # clear, rain, fog, night

# Dữ liệu xe
var car_database: Array[Dictionary] = [
	{
		"id": "ferrari",
		"name": "Ferrari F40",
		"subtitle": "5-Speed Manual | RWD | Twin-Turbo V8",
		"country": "🇮🇹 Italia",
		"scene_path": "res://src/vehicles/ferrari_f40.tscn",
		"mass": 1250,
		"power_hp": 478,
		"torque_nm": 577,
		"redline": 8200,
		"top_speed": 324,
		"required_stars": 0,
		"stats": {"speed": 88, "accel": 82, "handling": 75, "braking": 70}
	},
	{
		"id": "mercedes",
		"name": "Mercedes-Benz W210",
		"subtitle": "5-Speed Manual | RWD | V6 Sedan",
		"country": "🇩🇪 Đức",
		"scene_path": "res://src/vehicles/mercedes_w210.tscn",
		"mass": 1540,
		"power_hp": 224,
		"torque_nm": 315,
		"redline": 6500,
		"top_speed": 240,
		"required_stars": 0,
		"stats": {"speed": 62, "accel": 55, "handling": 65, "braking": 68}
	},
	{
		"id": "bugatti",
		"name": "Bugatti Centodieci",
		"subtitle": "5-Speed Manual | AWD | W16 Quad-Turbo",
		"country": "🇫🇷 Pháp",
		"scene_path": "res://src/vehicles/bugatti_centodieci.tscn",
		"mass": 1980,
		"power_hp": 1600,
		"torque_nm": 1600,
		"redline": 6700,
		"top_speed": 380,
		"required_stars": 7,
		"stats": {"speed": 99, "accel": 95, "handling": 72, "braking": 85}
	}
]

# Dữ liệu đường đua
var track_database: Array[Dictionary] = [
	{
		"id": "mountain",
		"name": "Đèo Sơn Cước",
		"description": "Cung đường đèo núi uốn lượn với đỉnh cao +34m, đổ dốc cao tốc, khúc cua hairpin",
		"length_km": 3.5,
		"scene_path": "res://src/tracks/race_circuit.tscn",
		"laps": 3,
		"difficulty": "★★★",
		"best_for": "Handling & Drift"
	},
	{
		"id": "coastal",
		"name": "Đại Lộ Ven Biển",
		"description": "Đường ven biển phẳng tốc độ cao, cầu vượt biển, hải đăng, cọ dừa nhiệt đới",
		"length_km": 2.8,
		"scene_path": "res://src/tracks/coastal_track.tscn",
		"laps": 3,
		"difficulty": "★★☆",
		"best_for": "Top Speed & Power"
	}
]

# Các bài Career ngắn, tập trung vào việc làm chủ rig thật thay vì chỉ chạy nhanh.
var career_challenges: Array[Dictionary] = [
	{"id": "manual_start", "name": "Khởi hành và dừng xe", "description": "Sedan, đường vắng, thực hành ga và côn.", "objective": "Số tay, đi 180 m và dừng trong vòng xanh", "track": "coastal", "car": "mercedes", "laps": 1, "requires_stars": 0, "distance_m": 180.0, "speed_limit": 40.0, "manual_required": true, "min_health": 95.0, "rules": "training", "traffic_count": 0},
	{"id": "clean_coast", "name": "Chuyến đi ven biển", "description": "Lái êm cùng xe dân sinh.", "objective": "Đi 1.2 km và dừng tại điểm đến; lái sạch để đạt 3 sao", "track": "coastal", "car": "mercedes", "laps": 1, "requires_stars": 1, "distance_m": 1200.0, "speed_limit": 60.0, "min_health": 85.0, "max_harsh_brakes": 1, "rules": "road", "traffic_count": 8},
	{"id": "mountain_line", "name": "Hành trình lên đèo", "description": "Đọc cua, chọn số và kiểm soát tốc độ.", "objective": "Đi 1.6 km và dừng tại điểm đến", "track": "mountain", "car": "mercedes", "laps": 1, "requires_stars": 3, "distance_m": 1600.0, "speed_limit": 60.0, "min_health": 85.0, "rules": "road", "traffic_count": 10},
	{"id": "speed_master", "name": "Coastal Time Trial", "description": "Tuyến đóng dành riêng cho thử thách thể thao.", "objective": "Hoàn thành 1 vòng; dưới 180 giây để lấy sao thời gian", "track": "coastal", "car": "ferrari", "laps": 1, "requires_stars": 5, "target_time": 180.0, "rules": "closed"},
	{"id": "road_master", "name": "Mountain Time Trial", "description": "Hai vòng đèo trên tuyến đóng.", "objective": "Hoàn thành 2 vòng; dưới 420 giây để lấy sao thời gian", "track": "mountain", "car": "ferrari", "laps": 2, "requires_stars": 8, "target_time": 420.0, "rules": "closed"}
]

# Race results storage
var last_race_results: Dictionary = {}

# Transition
var transition_overlay: ColorRect
var is_transitioning: bool = false

# Menu music
var menu_music: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_transition_overlay()
	_setup_menu_music()

func _setup_transition_overlay() -> void:
	transition_overlay = ColorRect.new()
	transition_overlay.color = Color(0.02, 0.02, 0.06, 0.0)
	transition_overlay.anchors_preset = Control.PRESET_FULL_RECT
	transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_overlay.z_index = 100
	# Sẽ được thêm vào scene tree khi cần

func _setup_menu_music() -> void:
	menu_music = AudioStreamPlayer.new()
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var sample_count = 22050 * 4 # 4 giây loop
	wav.loop_begin = 0
	wav.loop_end = sample_count
	var data = PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t = float(i) / 22050.0
		# Ambient pad: low bass + sine chord + subtle rhythm
		var bass = sin(TAU * 55.0 * t) * 0.15
		var pad1 = sin(TAU * 110.0 * t) * 0.08
		var pad2 = sin(TAU * 165.0 * t) * 0.05
		var pad3 = sin(TAU * 220.0 * t) * 0.04
		# Subtle pulse rhythm
		var beat_phase = fmod(t, 1.0)
		var pulse = exp(-beat_phase * 8.0) * 0.08
		var s = bass + pad1 + pad2 + pad3 + pulse
		s = tanh(s * 1.5)
		var val = int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	wav.data = data
	menu_music.stream = wav
	menu_music.volume_db = -12.0
	add_child(menu_music)

func start_menu_music() -> void:
	if not menu_music.playing:
		menu_music.play()

func stop_menu_music() -> void:
	menu_music.stop()

func _exit_tree() -> void:
	# The transition overlay is detached between screens; release it on shutdown too.
	if is_instance_valid(transition_overlay) and transition_overlay.get_parent() == null:
		transition_overlay.free()

func get_car_data(car_id: String) -> Dictionary:
	for c in car_database:
		if c.id == car_id:
			return c
	return car_database[0]

func get_track_data(track_id: String) -> Dictionary:
	for t in track_database:
		if t.id == track_id:
			return t
	return track_database[0]

func get_selected_car_data() -> Dictionary:
	return get_car_data(selected_car)

func get_selected_track_data() -> Dictionary:
	return get_track_data(selected_track)

func change_scene(scene_path: String, new_state: GameState = GameState.MAIN_MENU) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	current_state = new_state

	# Fade out
	var tree = get_tree()
	var root = tree.root
	# Đảm bảo overlay trên scene hiện tại
	if transition_overlay.get_parent():
		transition_overlay.get_parent().remove_child(transition_overlay)
	root.add_child(transition_overlay)
	transition_overlay.color.a = 0.0

	var tween_out = create_tween()
	tween_out.tween_property(transition_overlay, "color:a", 1.0, 0.4)
	await tween_out.finished

	# Đổi scene
	tree.change_scene_to_file(scene_path)

	# Đợi 1 frame cho scene mới load
	await tree.process_frame
	await tree.process_frame

	# Re-attach overlay vào scene mới
	if transition_overlay.get_parent():
		transition_overlay.get_parent().remove_child(transition_overlay)
	root.add_child(transition_overlay)

	# Fade in
	var tween_in = create_tween()
	tween_in.tween_property(transition_overlay, "color:a", 0.0, 0.4)
	await tween_in.finished

	if transition_overlay.get_parent():
		transition_overlay.get_parent().remove_child(transition_overlay)
	is_transitioning = false

func go_to_main_menu() -> void:
	start_menu_music()
	change_scene("res://src/ui/main_menu.tscn", GameState.MAIN_MENU)

func go_to_garage() -> void:
	change_scene("res://src/ui/garage.tscn", GameState.GARAGE)

func go_to_career() -> void:
	change_scene("res://src/ui/career_menu.tscn", GameState.GARAGE)

func go_to_rig_settings() -> void:
	change_scene("res://src/ui/rig_settings.tscn", GameState.MAIN_MENU)

func start_career_challenge(challenge_id: String) -> void:
	for challenge in career_challenges:
		if str(challenge.id) == challenge_id:
			var progression = get_node_or_null("/root/ProgressionManager")
			if progression and progression.get_stars() < int(challenge.get("requires_stars", 0)):
				return
			active_challenge = challenge.duplicate(true)
			selected_car = str(challenge.car)
			selected_track = str(challenge.track)
			current_mode = GameMode.CAREER
			go_to_loading()
			return

func start_free_drive(track_id: String) -> void:
	selected_track = track_id
	active_challenge = {}
	current_mode = GameMode.FREE_DRIVE
	go_to_loading()

func start_quick_race() -> void:
	active_challenge = {}
	current_mode = GameMode.QUICK_RACE
	go_to_loading()

func get_active_laps() -> int:
	if current_mode == GameMode.CAREER:
		return int(active_challenge.get("laps", 1))
	return int(get_selected_track_data().get("laps", 3))

func uses_road_rules() -> bool:
	return current_mode == GameMode.FREE_DRIVE or (current_mode == GameMode.CAREER and active_challenge.get("rules", "road") != "closed")

func is_distance_challenge() -> bool:
	return current_mode == GameMode.CAREER and active_challenge.has("distance_m")

func is_free_drive() -> bool:
	return current_mode == GameMode.FREE_DRIVE

func go_to_track_select() -> void:
	change_scene("res://src/ui/track_select.tscn", GameState.TRACK_SELECT)

func go_to_loading() -> void:
	stop_menu_music()
	change_scene("res://src/ui/loading_screen.tscn", GameState.LOADING)

func go_to_race() -> void:
	var track_data = get_selected_track_data()
	change_scene(track_data.scene_path, GameState.RACING)

func go_to_results(results: Dictionary) -> void:
	last_race_results = results
	change_scene("res://src/ui/race_results.tscn", GameState.RESULTS)

func store_race_results(total_time: float, best_lap: float, top_speed: float, laps_completed: int) -> void:
	last_race_results = {
		"car_name": get_selected_car_data().name,
		"track_name": get_selected_track_data().name,
		"total_time": total_time,
		"best_lap": best_lap,
		"top_speed": top_speed,
		"laps_completed": laps_completed,
		"target_laps": get_active_laps(),
		"track_id": selected_track,
		"car_id": selected_car,
		"mode": current_mode,
		"challenge": active_challenge.duplicate(true)
	}
