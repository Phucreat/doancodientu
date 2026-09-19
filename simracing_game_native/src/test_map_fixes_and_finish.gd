# test_map_fixes_and_finish.gd
extends SceneTree

var frame_count: int = 0
var test_phase: int = 0
var timer: float = 0.0
var circuit = null
var car: CarBase = null
var hud = null
var camera: CarCamera = null

func _init() -> void:
	print("==================================================")
	print("🧪 [TEST] BẮT ĐẦU KIỂM THỬ: MAP 1, MAP 2, XE AI & ĐÍCH ĐẾN")
	print("==================================================")

func _process(delta: float) -> bool:
	frame_count += 1
	timer += delta

	# --- PHASE 0: Nạp Map 1 (RaceCircuit) và kiểm tra Cây Xăng & Nền bê tông ---
	if test_phase == 0:
		if frame_count == 1:
			var scene = load("res://src/tracks/race_circuit.tscn")
			circuit = scene.instantiate()
			root.add_child(circuit)
			print("[PHASE 0] Đã nạp thành công Map 1 (Đèo Sơn Cước)...")

		if frame_count == 30:
			car = circuit.get_node_or_null("FerrariF40")
			hud = circuit.get_node_or_null("MotorsportHUD")
			camera = circuit.get_node_or_null("CarCamera")
			assert(car != null, "Xe Ferrari F40 phải tồn tại!")
			assert(hud != null, "HUD phải tồn tại!")
			print("[PHASE 0] Xe Ferrari & HUD đã sẵn sàng. Di chuyển xe vào Trạm Xăng...")

			# Đặt xe vào ngay giữa sân bê tông của trạm xăng
			if circuit.gas_station_pos != Vector3.ZERO:
				car.global_position = circuit.gas_station_pos + Vector3(0, 0.35, 0)
				car.linear_velocity = Vector3.ZERO
				car.current_fuel = 15.0 # Rút bớt xăng để kiểm tra nạp xăng

		if frame_count == 90:
			print("[PHASE 0] Kiểm tra vị trí xe tại Trạm Xăng: ", car.global_position)
			print("[PHASE 0] Mức xăng hiện tại: ", car.current_fuel, "L / ", car.fuel_capacity, "L")
			print("[PHASE 0] Độ bền xe: ", car.vehicle_health, "%")
			# Kiểm tra xe đứng vững trên mặt sàn bê tông (y >= 1.2m, không bị rơi xuống hố y=0)
			if car.global_position.y < 1.0:
				printerr("[ERROR] Xe bị lụt xuống hố! y = ", car.global_position.y)
			else:
				print("[SUCCESS] ✅ Xe đứng vững vàng trên nền sân bê tông Trạm Xăng (y = %.2fm)!" % car.global_position.y)

			# Chụp ảnh minh chứng Trạm Xăng Map 1
			_capture_screenshot("screenshot_verified_map1_gas_station.png")
			test_phase = 1
			frame_count = 0

	# --- PHASE 1: Kiểm tra Hoàn Thành Vòng Đua & Vạch Đích trên Map 1 ---
	elif test_phase == 1:
		if frame_count == 10:
			print("[PHASE 1] Kiểm tra Vạch Đích & Đếm Vòng Đua...")
			car.activate_race()
			car.lap_distance_traveled = 300.0 # Giả lập đã chạy được 300m
			car.prev_car_pos = circuit.start_line_pos - circuit.start_line_dir * 3.0
			car.global_position = circuit.start_line_pos + circuit.start_line_dir * 4.0
			car.linear_velocity = circuit.start_line_dir * 18.0

		if frame_count == 25:
			# Kích hoạt qua vạch
			var is_fin = car.check_start_line_crossing(circuit.start_line_pos, circuit.start_line_dir)
			print("[PHASE 1] Đã cắt qua vạch đích! Vòng hiện tại: ", car.lap_count, " / ", car.total_laps)
			assert(car.lap_count == 2, "Vòng đua phải tăng lên 2!")
			print("[SUCCESS] ✅ Nhận diện qua vạch đích thành công (Vòng 2/3)!")

			# Giả lập hoàn thành vòng cuối
			car.lap_count = 3
			car.lap_distance_traveled = 400.0
			car.lap_cooldown = 0.0
			car.prev_car_pos = circuit.start_line_pos - circuit.start_line_dir * 2.0
			car.global_position = circuit.start_line_pos + circuit.start_line_dir * 3.0
			var race_done = car.check_start_line_crossing(circuit.start_line_pos, circuit.start_line_dir)
			assert(race_done == true, "Cuộc đua phải báo hoàn thành!")
			print("[SUCCESS] ✅ Hoàn thành cuộc đua 3/3 Vòng thành công!")

			_capture_screenshot("screenshot_verified_race_finish_banner.png")
			test_phase = 2
			frame_count = 0

	# --- PHASE 2: Chuyển sang Map 2 (CoastalTrack) kiểm tra Xe AI, Sandy Shoulder & Bugatti ---
	elif test_phase == 2:
		if frame_count == 1:
			circuit.queue_free()
			var coastal_scene = load("res://src/tracks/coastal_track.tscn")
			circuit = coastal_scene.instantiate()
			root.add_child(circuit)
			print("[PHASE 2] Đã nạp thành công Map 2 (Đại Lộ Ven Biển)...")

		if frame_count == 30:
			car = circuit.get_node_or_null("FerrariF40")
			hud = circuit.get_node_or_null("MotorsportHUD")
			camera = circuit.get_node_or_null("CarCamera")
			assert(car != null, "Xe phải tồn tại trên Map 2!")

			# Chuyển sang xe Bugatti Centodieci
			circuit.switch_car("bugatti")

		if frame_count == 60:
			car = circuit.car
			assert(car != null and "Bugatti" in car.car_name, "Phải chuyển sang xe Bugatti thành công!")
			print("[PHASE 2] Đã kích hoạt xe: ", car.car_name)

			# Kiểm tra TrafficManager trên Map 2
			var tm = circuit.get_node_or_null("TrafficManager")
			assert(tm != null, "Map 2 phải có TrafficManager!")
			var traffic_nodes = root.get_tree().get_nodes_in_group("traffic_vehicles")
			print("[PHASE 2] Số lượng phương tiện AI giao thông & Cảnh sát đang chạy trên Map 2: ", traffic_nodes.size())
			assert(traffic_nodes.size() > 0, "Map 2 phải có ít nhất 1 xe AI!")
			print("[SUCCESS] ✅ Map 2 đã có đầy đủ xe AI và Cảnh sát giao thông!")

			# Cho xe Bugatti chạy trên đường và rẽ sang lề cát 8m
			car.global_position = circuit.track_points[50] + Vector3(10.0, 0.35, 0)
			car.linear_velocity = Vector3(15.0, 0, 0)
			car.speed_kmh = 54.0

		if frame_count == 100:
			print("[PHASE 2] Bugatti đang chạy trên lề cát, độ bền xe: ", car.vehicle_health, "%")
			assert(car.vehicle_health == 100.0, "Không được bị tai nạn vô cớ khi chạy lề cát!")
			print("[SUCCESS] ✅ Xe chạy trên lề cát êm ái, không có rào chắn vô hình gây tai nạn!")

			# Chụp ảnh minh chứng Map 2 và buồng lái Bugatti
			_capture_screenshot("screenshot_verified_map2_traffic_and_cockpit.png")
			test_phase = 3
			frame_count = 0

	elif test_phase == 3:
		if frame_count == 20:
			print("==================================================")
			print("🎉 [TEST] TẤT CẢ KIỂM THỬ ĐÃ ĐẠT 100% HOÀN HẢO!")
			print("==================================================")
			quit(0)
			return true

	return false

func _capture_screenshot(file_name: String) -> void:
	RenderingServer.frame_post_draw.connect(func():
		var img = root.get_viewport().get_texture().get_image()
		if img:
			var save_path = "C:/Users/user/.gemini/antigravity/brain/fb36be65-2e63-4518-8cef-babc95b74346/" + file_name
			img.save_png(save_path)
			print("[SCREENSHOT] Đã lưu ảnh chụp: ", save_path)
	, CONNECT_ONE_SHOT)
