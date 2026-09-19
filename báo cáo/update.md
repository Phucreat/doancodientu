# Báo Cáo Nâng Cấp: Tính Năng Giao Thông Thực Tế & Đồ Họa Môi Trường

## 1. Hướng Dẫn Điều Khiển Mới: Lùi Xe & Xi Nhan Bằng Bàn Phím

| Phím bấm | Chức năng thực tế | Chi tiết vận hành |
|---|---|---|
| **W** hoặc **▲** | **Đạp ga / Tiến** | Khi đang lùi, nhấn W sẽ phanh dừng rồi tự động chuyển sang số 1 để tiến |
| **S** hoặc **▼** | **Phanh / TỰ ĐỘNG LÙI** | • Xe đang chạy nhanh: Phanh giảm tốc.<br>• **Xe dừng lại (<3.5 km/h) & giữ S: Tự động vào số R (Số lùi) và đạp ga lùi mượt mà!** |
| **Q** | **Xi nhan Trái** | Bật / tắt đèn xi nhan LED vàng góc trái trước & sau xe + tiếng tích tắc + icon **◄** trên taplo. **Tự động tắt khi bạn đánh lái trả thẳng!** |
| **E** | **Xi nhan Phải** | Bật / tắt đèn xi nhan LED góc phải + icon **►** trên taplo. **Tự động ngắt khi trả lái!** |
| **Z** | **Đèn Khẩn Cấp (Hazard)** | Nháy cả 2 bên xi nhan + đèn cảnh báo **▲ HAZARD ▲** trên taplo |
| **R** | **Reset Vị trí Xe (Respawn)** | Khôi phục xe ngay về vạch xuất phát nếu va chạm hoặc kẹt |
| **L** | **Đèn Pha Xenon** | Bật / tắt đèn chiếu sáng ban đêm |
| **1 — 5** | **Số sàn thủ công** | Bạn có thể bấm số thủ công bất cứ lúc nào, hoặc thả tay để hệ thống **Auto-shift tự động sang số** |

---

## 2. Các Tính Năng Giao Thông Thực Tế Mới

### 🪞 Gương Chiếu Hậu Kỹ Thuật Số (Digital Rearview Mirror)
- Đặt ở mép trên giữa màn hình mô phỏng gương chiếu hậu chống chói của xe thể thao.
- Sử dụng **SubViewport** kết hợp camera góc rộng bám sát nóc và đuôi xe quay 180° về sau, giúp bạn quan sát toàn bộ cung đường và xe phía sau trong thời gian thực khi lùi xe hoặc chuyển làn.

### 💡 Đèn Lùi Màu Trắng Sáng & Đèn Xi Nhan 4 Góc
- Khi xe cài số lùi (**R**), cụm đèn hậu chuyển sang **đèn lùi màu trắng phát sáng rực rỡ** kèm đèn rọi `SpotLight3D` soi sáng mặt đường phía sau.
- Đèn xi nhan bố trí chuẩn xác ở cả 4 góc (FL, FR, RL, RR) với màu vàng hổ phách, phát ánh sáng xung quanh kèm âm thanh rơ-le tích tắc chân thực.

### 🚸 Biển Báo Giao Thông Tiêu Chuẩn Quốc Tế
- **Biển giới hạn tốc độ** (60, 80, 100, 120 km/h): hình tròn nền trắng viền đỏ phản quang với số vận tốc sắc nét đặt trước các đoạn đường thẳng và đèo dốc.
- **Biển cảnh báo khúc cua nguy hiểm**: hình thoi vàng phản quang cảnh báo trước các khúc cua gắt để người lái giảm tốc.

### 🏮 Cột Đèn Đường Kim Loại Chiếu Sáng Đô Thị
- Dọc theo đường đua bố trí các cột đèn đường kim loại cao 7.2m với cần đèn cong vươn ra lòng đường, chụp đèn LED trắng ấm chiếu sáng mặt đường tạo cảm giác như lái xe trên đại lộ ngoài đời thực.

### ⛽ Trạm Xăng Festival 24/7 & Nhà Cửa Ven Đường
- **Trạm xăng ven đường**: Có mái che lớn màu đỏ, 4 cột trụ thép, 2 trụ bơm xăng phát sáng có màn hình và biển hiệu LED `⛽ PETROL 24/7 ⛽`.
- **Dãy nhà phố 2 tầng hiện đại**: Có cửa kính phản quang, mái dốc và đèn hiên chiếu sáng ấm cúng.
- **Xe ô tô đỗ ven đường**: Các mẫu xe Sedan, SUV đa dạng màu sắc đỗ ở lề đường tạo cảm giác có dân cư và giao thông sinh động.
- **Hoa dại rực rỡ**: Bụi hoa vàng, tím, đỏ rải rác ven lề đường tạo cảm giác thiên nhiên hữu tình.

---

## 3. Hình Ảnh Nghiệm Thu Thực Tế (GPU Capture)

![Giao diện đua xe thực tế có gương chiếu hậu, đèn xi nhan và hiệu ứng](C:\Users\user\.gemini\antigravity\brain\fb36be65-2e63-4518-8cef-babc95b74346\screenshot_traffic_features.png)

---

## 4. Tệp Tin Đã Cập Nhật

1. [network_manager.gd](file:///d:/project/simracing/simracing_game_native/src/core/network_manager.gd): Cơ chế lùi xe tự động khi dừng + nhấn S; phím xi nhan Q/E, Hazard Z.
2. [car_base.gd](file:///d:/project/simracing/simracing_game_native/src/vehicles/car_base.gd): Đèn lùi trắng khi vào số R, hệ thống xi nhan LED 4 góc xe, âm thanh rơ-le xi nhan, camera gương chiếu hậu, tự ngắt xi nhan khi trả lái.
3. [hud.tscn](file:///d:/project/simracing/simracing_game_native/src/ui/hud.tscn) & [hud.gd](file:///d:/project/simracing/simracing_game_native/src/ui/hud.gd): Gương chiếu hậu SubViewport, icon xi nhan ◄ ►, icon Hazard, bảng hướng dẫn phím tắt cập nhật.
4. [race_circuit.gd](file:///d:/project/simracing/simracing_game_native/src/tracks/race_circuit.gd): Thêm đèn đường, biển báo tốc độ & cảnh báo cua, nhà phố 2 tầng, trạm xăng 24/7, xe đỗ ven đường, hoa dại.
5. [coastal_track.gd](file:///d:/project/simracing/simracing_game_native/src/tracks/coastal_track.gd): Thêm đèn đường ven biển, biển báo giao thông và xe đỗ ngắm cảnh.
