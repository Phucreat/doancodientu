extends RefCounted

static func message(car, network) -> String:
	if not is_instance_valid(car): return ""
	if is_instance_valid(network) and network.control_hold: return network.control_status()
	if car.in_countdown: return ""
	if car.is_wrecked: return ""
	if car.is_out_of_fuel:
		return "HẾT NHIÊN LIỆU • Dừng xe rồi nhấn Space hoặc Backspace để cứu hộ"
	if not is_instance_valid(network): return ""
	if car.linear_velocity.length() < 0.6:
		if not car.engine_running:
			if network.is_hardware_connected:
				return "ĐỘNG CƠ TẮT • Bật khóa điện trên controlbox" if not network.ignition else "SẴN SÀNG ĐỀ • Dùng nút START trên controlbox"
			return "CHỜ RIG • Kiểm tra Ethernet và nguồn controlbox"
		if network.gear == 0: return "ĐANG Ở SỐ N • Chọn số 1 để tiến hoặc R để lùi"
		if network.clutch > 0.8 and network.throttle > 0.1:
			return "ĐANG ĐẠP CÔN • Nhả côn từ từ để truyền lực tới bánh xe"
		if network.brake > 0.3 and network.throttle > 0.1:
			return "ĐANG GIỮ PHANH • Nhả phanh trước khi tăng ga"
	if car.current_fuel < car.fuel_capacity * 0.15:
		return "NHIÊN LIỆU THẤP • Còn %.1f L • Tìm trạm xăng" % car.current_fuel
	return ""

static func recovery_message(car) -> String:
	var title := "XE ĐÃ HỎNG • CẦN CỨU HỘ" if not car.is_in_water else "XE BỊ NGẬP NƯỚC • CẦN TRỤC VỚT"
	if not car.can_request_recovery():
		return title + "\nChờ xe dừng • Tốc độ thực %.0f km/h" % (car.linear_velocity.length() * 3.6)
	return title + "\nNhấn Space / Backspace hoặc chọn Gọi cứu hộ"
