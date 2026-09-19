extends SceneTree

func _init() -> void:
	print("[TEST] 🚗 Bắt đầu kiểm thử Hệ thống Khởi động, CAD Models, Địa hình và Độ bền xe...")
	var circuit_scene = load("res://src/tracks/race_circuit.tscn")
	if not circuit_scene:
		print("[TEST ERROR] ❌ Không thể nạp race_circuit.tscn")
		quit(1)
		return

	var circuit = circuit_scene.instantiate()
	root.add_child(circuit)

	# Chạy mô phỏng 60 frames (~1.0s) để vật lý ổn định
	for i in range(60):
		await process_frame

	var car = circuit.get_node_or_null("CarBase")
	if not car:
		# Tìm trong children
		for child in circuit.get_children():
			if child is CarBase:
				car = child
				break

	if not car:
		print("[TEST ERROR] ❌ Không tìm thấy xe người chơi CarBase")
		quit(1)
		return

	print("[TEST] 🚘 Tình trạng xe người chơi:")
	print("  - Tên xe: ", car.car_name)
	print("  - Vị trí: ", car.global_position)
	print("  - Độ bền: ", car.vehicle_health, "%")
	print("  - Bị phá hủy (is_wrecked): ", car.is_wrecked)
	print("  - Rơi xuống nước (is_in_water): ", car.is_in_water)

	if car.is_wrecked or car.is_in_water or car.vehicle_health < 95.0:
		print("[TEST FAILED] ❌ LỖI: Xe người chơi bị hỏng ngay khi vào game!")
		quit(1)
		return

	# Kiểm tra Traffic Vehicles
	var traffic_vehicles = root.get_tree().get_nodes_in_group("traffic_vehicles")
	print("[TEST] 🚙 Số lượng xe giao thông AI tìm thấy: ", traffic_vehicles.size())
	var wrecked_ai_count = 0
	for tv in traffic_vehicles:
		if "is_wrecked" in tv and tv.is_wrecked:
			wrecked_ai_count += 1

	print("  - Số xe AI bị hỏng: ", wrecked_ai_count, " / ", traffic_vehicles.size())
	if wrecked_ai_count > 0:
		print("[TEST FAILED] ❌ LỖI: Có xe giao thông AI bị hỏng ngay khi vào game!")
		quit(1)
		return

	# Chờ thêm 30 frames và chụp ảnh màn hình
	for i in range(30):
		await process_frame

	await RenderingServer.frame_post_draw
	var img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://screenshot_verified_clean_startup.png")
		print("[TEST] 📸 Đã lưu ảnh chụp màn hình kiểm thử vào res://screenshot_verified_clean_startup.png")

	print("[TEST SUCCESS] ✅ TẤT CẢ KIỂM THỬ ĐÃ THÀNH CÔNG! Không còn lỗi tự hỏng xe, xe AI CAD hoạt động mượt mà!")
	quit(0)
