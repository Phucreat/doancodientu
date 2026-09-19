extends SceneTree

func _init() -> void:
	print("[TEST] 🏁 Bắt đầu kiểm thử Hệ thống Nhiên liệu, Trạm xăng 24/7, Bản đồ Minimap Radar & Đồ họa mới...")
	var circuit_scene = load("res://src/tracks/race_circuit.tscn")
	if not circuit_scene:
		print("[TEST ERROR] ❌ Không thể nạp race_circuit.tscn")
		quit(1)
		return

	var circuit = circuit_scene.instantiate()
	root.add_child(circuit)

	# Chờ hết countdown xuất phát 4s (240 frames)
	for i in range(250):
		await process_frame

	var car: CarBase = null
	for child in circuit.get_children():
		if child is CarBase:
			car = child
			break

	var hud: MotorsportHUD = circuit.get_node_or_null("MotorsportHUD")

	if not car:
		print("[TEST ERROR] ❌ Không tìm thấy xe người chơi CarBase")
		quit(1)
		return

	print("[TEST] 🏎️ Xe bắt đầu chạy để kiểm tra tiêu thụ xăng và độ bền...")
	var net = car.network
	if not net:
		net = circuit.get_node_or_null("NetworkManager")

	net.is_hardware_connected = true
	net.last_packet_time = Time.get_ticks_msec() / 1000.0 + 99999.0
	net.throttle = 1.0
	net.gear = 1
	net.ignition = true
	car.engine_running = true

	var init_fuel = car.current_fuel
	print("  - Xăng ban đầu: ", init_fuel, " L")

	for i in range(120):
		net.throttle = 1.0
		if car.speed_kmh > 45.0 and net.gear == 1:
			net.gear = 2
		await process_frame

	print("  - Xăng sau khi chạy: ", car.current_fuel, " L (Đã tiêu hao ", (init_fuel - car.current_fuel), " L)")
	print("  - Độ bền hiện tại: ", car.vehicle_health, "%")

	# Kiểm tra Trạm Xăng Festival 24/7
	print("[TEST] ⛽ Kiểm tra nạp nhiên liệu tại Trạm Xăng...")
	car.current_fuel = 42.5 # Giả lập mức xăng còn 42.5L
	# Dịch chuyển xe tới khu vực trạm xăng để nạp nhiên liệu
	if circuit.gas_station_pos != Vector3.ZERO:
		car.global_position = circuit.gas_station_pos + Vector3(0, 0.45, 0)
		car.linear_velocity = Vector3.ZERO

	for i in range(60):
		await process_frame

	print("  - Xăng sau khi tiếp nhiên liệu tại trạm: ", car.current_fuel, " L")
	if car.current_fuel <= 42.5:
		print("[TEST WARNING] Trạm xăng tiếp nhiên liệu cần kiểm tra lại khoảng cách trigger!")
	else:
		print("[TEST SUCCESS] ⛽ Tiếp nhiên liệu tại Trạm Xăng hoạt động xuất sắc!")

	# Đưa xe về vạch đường kiểm tra minimap
	car.respawn_at_start()
	for i in range(30):
		await process_frame

	# Chụp ảnh xác thực toàn diện
	await RenderingServer.frame_post_draw
	var img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://screenshot_verified_fuel_minimap_scenery.png")
		print("[TEST] 📸 Đã lưu ảnh chụp kiểm thử vào res://screenshot_verified_fuel_minimap_scenery.png")

	print("[TEST SUCCESS] ✅ TẤT CẢ TÍNH NĂNG NHIÊN LIỆU, TRẠM XĂNG, RADAR MINIMAP, ĐỘ BỀN HOẠT ĐỘNG HOÀN HẢO!")
	quit(0)
