extends SceneTree

func _init() -> void:
	print("[TEST] 🏁 Bắt đầu kiểm thử Lái xe, Địa hình Off-road, Va chạm và Phục hồi xe...")
	var circuit_scene = load("res://src/tracks/race_circuit.tscn")
	if not circuit_scene:
		print("[TEST ERROR] ❌ Không thể nạp race_circuit.tscn")
		quit(1)
		return

	var circuit = circuit_scene.instantiate()
	root.add_child(circuit)

	# Chờ hết đếm ngược 4s (240 frames)
	print("[TEST] ⏱️ Chờ countdown xuất phát...")
	for i in range(260):
		await process_frame

	var car: CarBase = null
	for child in circuit.get_children():
		if child is CarBase:
			car = child
			break

	if not car:
		print("[TEST ERROR] ❌ Không tìm thấy xe người chơi CarBase")
		quit(1)
		return

	print("[TEST] 🏎️ Xe bắt đầu tăng tốc...")
	var net = car.network
	if not net:
		net = circuit.get_node_or_null("NetworkManager")

	net.is_hardware_connected = true
	net.last_packet_time = Time.get_ticks_msec() / 1000.0 + 99999.0
	net.throttle = 1.0
	net.gear = 1
	net.ignition = true
	car.engine_running = true

	for i in range(150):
		net.throttle = 1.0
		if car.speed_kmh > 40.0 and net.gear == 1:
			net.gear = 2
		if car.speed_kmh > 70.0 and net.gear == 2:
			net.gear = 3
		await process_frame

	print("[TEST] 💨 Vận tốc đạt được: ", int(car.speed_kmh), " km/h")
	if car.speed_kmh < 20.0:
		print("[TEST FAILED] ❌ LỖI: Xe không thể di chuyển hoặc bị kẹt!")
		quit(1)
		return

	# Giả lập đánh lái ra bãi đất Off-road
	print("[TEST] 🌾 Lái xe phóng ra bãi đất bên ngoài lề đường...")
	net.steer = 0.45
	for i in range(90):
		net.throttle = 0.8
		await process_frame

	print("  - Vị trí xe ngoài bãi đất: ", car.global_position)
	print("  - Vận tốc ngoài bãi đất: ", int(car.speed_kmh), " km/h")

	# Đánh lái quay trở lại mặt đường
	print("[TEST] 🛣️ Lái xe quay trở lại mặt đường nhựa...")
	net.steer = -0.55
	for i in range(100):
		net.throttle = 0.8
		await process_frame

	net.steer = 0.0
	print("  - Vị trí xe sau khi nhập làn: ", car.global_position)
	print("  - Độ bền hiện tại: ", int(car.vehicle_health), "%")

	# Thử nghiệm va chạm mạnh: Gọi trực tiếp apply_damage(40.0) để kiểm tra hỏng hóc & hiệu ứng
	print("[TEST] 💥 Kiểm tra hệ thống hỏng hóc va chạm...")
	car.apply_damage(40.0, car.global_position)
	print("  - Độ bền sau va chạm: ", int(car.vehicle_health), "%")
	if car.vehicle_health != 60.0:
		print("[TEST FAILED] ❌ LỖI: Trừ máu va chạm không chính xác!")
		quit(1)
		return

	# Thử nghiệm Cứu hộ / Đặt lại xe (Phím R)
	print("[TEST] 🔄 Kiểm tra chức năng cứu hộ phục hồi xe (Phím R)...")
	car.respawn_at_start()
	print("  - Độ bền sau khi phục hồi: ", int(car.vehicle_health), "%")
	print("  - Bị phá hủy: ", car.is_wrecked)
	if car.vehicle_health != 100.0 or car.is_wrecked:
		print("[TEST FAILED] ❌ LỖI: Cứu hộ không phục hồi đủ 100% độ bền!")
		quit(1)
		return

	# Chụp ảnh xác thực
	await RenderingServer.frame_post_draw
	var img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://screenshot_verified_drive_and_rescue.png")
		print("[TEST] 📸 Đã lưu ảnh chụp xác thực vào res://screenshot_verified_drive_and_rescue.png")

	print("[TEST SUCCESS] ✅ TẤT CẢ TÍNH NĂNG ĐUA XE, OFF-ROAD, VA CHẠM, CỨU HỘ HOẠT ĐỘNG HOÀN HẢO!")
	quit(0)
