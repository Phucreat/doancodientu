# Tổng Kết Nâng Cấp Game Mô Phỏng Lái Xe (Sim Racing Simulator)

Dự án đã được tái cấu trúc và nâng cấp toàn diện từ nền tảng vật lý, đồ họa, âm thanh đến tích hợp phần cứng theo 2 sơ đồ mạch thực tế.

---

## 1. Thành Quả Đạt Được

### 🎮 Góc Nhìn Tài Xế Chuẩn (First-Person Driver's POV) & Đổi Camera F1..F4
- **Góc nhìn buồng lái (Cockpit POV - Mặc định)**: Đặt trực tiếp tại vị trí mắt người lái xe (bên trái theo tiêu chuẩn LHD), tầm nhìn bao quát toàn bộ mặt đường, vạch kẻ đường phản quang và cảnh quan thiên nhiên.
- **Mô phỏng vật lý chuyển động đầu tài xế (G-Force Head Physics)**:
  - **Trục dọc (Pitch)**: Đầu chúi về trước khi đạp phanh gấp, ngửa ra sau khi tăng tốc đột ngột.
  - **Trục ngang (Roll)**: Đầu nghiêng theo quán tính khi xe ôm cua gắt.
  - **Rung chấn cơ khí (Vibration)**: Tần số rung vi sai mô phỏng mặt đường nhựa và độ gầm của động cơ tỉ lệ theo vận tốc xe.
- **Phím chuyển đổi góc nhìn linh hoạt**:
  - `F1` hoặc `C`: **Góc nhìn tài xế buồng lái (Cockpit POV)**.
  - `F2`: **Góc nhìn nắp capo (Hood POV)**.
  - `F3`: **Góc nhìn cản trước sát mặt đất (Bumper POV)**.
  - `F4`: **Góc nhìn bám đuôi thứ 3 (Chase Cam)**.

![Góc nhìn tài xế buồng lái và giao diện mô phỏng](file:///C:/Users/user/.gemini/antigravity/brain/fb36be65-2e63-4518-8cef-babc95b74346/screenshot_cockpit_view_test.png)

---

### 🔊 Hệ Thống Âm Thanh Động Cơ Thời Gian Thực (`core/audio_engine.py`)
- Sử dụng thư viện `pygame.mixer` kết hợp bộ tổng hợp sóng thời gian thực bằng `NumPy`:
  - **Âm động cơ V8/W16**: Thay đổi cao độ (pitch) và âm lượng liên tục theo RPM và độ mở bướm ga (throttle load).
  - **Tiếng củ đề khởi động (Cranking)** khi khởi động máy.
  - **Tiếng rít lốp (Tire Screech)** khi xe trượt bánh hoặc drift ở tốc độ cao.
  - **Tiếng sang số cơ khí kim loại (Gear Shift Clunk)** khi nhảy số sàn 1-5 hoặc số lùi R.
  - **Tiếng còi xe thể thao 2 tone** khi bấm phím `H` hoặc nút còi vô lăng.
  - **Tiếng rơ-le xi-nhan** khi gạt xi-nhan hoặc bật đèn khẩn cấp hazard.

---

### 🏎️ Động Lực Học Xe & Mô Hình Ma Sát Lốp Pacejka (`core/car_physics.py`)
- **Triệt tiêu hoàn toàn hiện tượng trượt vô tận như sân băng**: Áp dụng công thức lốp Pacejka (Magic Formula) tính toán lực bám dọc (longitudinal) và lực bám ngang (lateral).
- **Chuyển dịch trọng tâm (Load Transfer)**: Thân xe nhún khi phanh, chúi mũi khi ga, và nghiêng thân xe (body roll) theo góc vào cua.
- **Tính toán mô-men tự hồi tâm FFB (Self-Aligning Torque)**: Xuất giá trị FFB chính xác truyền ngược về phần cứng để điều khiển motor BTS7960.
- **Hộp số & Ly hợp (Clutch)**: Hỗ trợ bàn đạp côn thực tế, cơ chế tự ngắt côn và sang số cơ khí.

---

### 📱 Bảng Điều Khiển Cảm Ứng Trung Tâm (`gui/touchscreen_console.py` - Theo Schematic 2)
Mô phỏng màn hình cảm ứng ILI9341 2.8" gắn trên táp-lô xe, có thể chạm/click chuột hoặc kết nối qua cổng UART Serial:
1. **Tab CHẾ ĐỘ LÁI**: Chuyển đổi giữa `COMFORT`, `SPORT`, `TRACK`, `DRIFT`.
2. **Tab LỐP & MÁY**: Theo dõi áp suất (PSI) và nhiệt độ (°C) của 4 bánh xe, vòng tròn lực quán tính G-Force Meter, điện áp ắc-quy, nhiệt độ nước làm mát và dầu máy.
3. **Tab ĐIỀU KHIỂN**: Bật/tắt Đèn pha Cos/Pha, Cần gạt nước kính lái, Đèn cảnh báo nguy hiểm Hazard, Hệ thống chống trượt điện tử ESP/TCS.
4. **Tab BẢN ĐỒ GPS**: Định vị vệ tinh xe trên cung đường đua với mũi tên chỉ hướng thời gian thực.
- Phím tắt `Tab`: Thu gọn hoặc mở rộng màn hình cảm ứng trên giao diện buồng lái.

---

### 🔌 Giao Thức Mạng Phần Cứng ESP32-S3 + W5500 (`network/hardware_receiver.py` - Theo Schematic 1)
- Lắng nghe cổng UDP 9999 qua module Ethernet W5500 SPI:
  - **4 Kênh ADC 12-bit (0-4095)**: Vô lăng (Steering), Chân ga (Throttle), Chân phanh (Brake), Bàn đạp côn (Clutch).
  - **2 Kênh ADC 12-bit Joystick**: Quay góc nhìn tài xế trái/phải/lên/xuống.
  - **MCP23017 16-bit IO Expander**: Đọc Cần số sàn 6 cấp, Khoá điện, Nút Engine Start, Công tắc đèn pha, Cần gạt nước, Còi xe, Cần xi-nhan.
- **Gửi trả gói tin FFB (Force Feedback)**:
  - Xuất mô-men xoắn FFB dạng `int16_t` (-32768 đến +32767) điều khiển mạch công suất BTS7960 tạo độ nặng/nhẹ cho vô lăng.
  - Xuất 8-bit LED Mask hiển thị dải đèn LED báo tua máy (Shift Lights) trên vô lăng.

---

## 2. Bảng Hướng Dẫn Điều Khiển

| Chức Năng | Phím Bàn Phím | Phần Cứng (Schematic 1 & 2) |
|---|---|---|
| **Chân Ga / Tăng Tốc** | `W` | Bàn đạp Ga (ADC 12-bit) |
| **Phanh / Tự Động Lùi** | `S` | Bàn đạp Phanh (ADC 12-bit) |
| **Đánh Lái Trái / Phải** | `A` / `D` | Cốt vô lăng quang học (Encoder / ADC) |
| **Phanh Tay** | `Space` | Công tắc phanh tay |
| **Sang Số Sàn** | `1`, `2`, `3`, `4`, `5`, `R`, `N` | Cần số sàn 6 cấp (MCP23017) |
| **Đổi Góc Nhìn Camera** | `F1` (Cockpit), `F2` (Hood), `F3` (Bumper), `F4` (Chase), `C` | Phím tắt góc nhìn |
| **Quay Đầu Nhìn Xung Quanh** | Chuột / Phím | Joystick 2 trục (ADC GPIO4, GPIO5) |
| **Bật/Tắt Đèn Pha** | `L` (Tắt → Cos → Pha) | Công tắc đèn (MCP23017) hoặc Màn hình cảm ứng |
| **Gạt Nước Kính Lái** | `K` | Cần gạt nước (MCP23017) hoặc Màn hình cảm ứng |
| **Bấm Còi Xe** | `H` (Giữ để bóp còi) | Nút bấm còi vô lăng (MCP23017) |
| **Xi-Nhan Trái / Phải** | `Q` / `E` | Cần xi-nhan (MCP23017) |
| **Đèn Khẩn Cấp Hazard** | `Z` | Nút Hazard hoặc Màn hình cảm ứng |
| **Màn Hình Cảm Ứng Bảng Điều Khiển** | `Tab` (Ẩn / Hiện) | Màn hình cảm ứng 2.8" UART (Schematic 2) |
| **Tạm Dừng / Menu** | `Escape` | Nút Pause |

---

## 3. Cách Chạy Game
Chạy game trực tiếp thông qua file batch hoặc dòng lệnh:
```bash
d:\project\simracing\software\sim_racing\run_game.bat
```
Hoặc:
```bash
cd d:\project\simracing\software\sim_racing
python main.py
```
