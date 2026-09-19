# SIMRACING PRO 3D - HỆ THỐNG MÔ PHỎNG LÁI XE VẬT LÝ & TÍCH HỢP PHẦN CỨNG ETHERNET

Chào mừng bạn đến với hệ thống phần mềm mô phỏng buồng lái ô tô 3D chất lượng cao (Sim Racing Simulator) được thiết kế theo kiến trúc chuẩn kỹ sư phần mềm cao cấp (Senior Software & Simulation Engineer).

Hệ thống kết nối trực tiếp với bo mạch phần cứng nhúng (ESP32-S3 + Ethernet W5500) qua mạng LAN Ethernet thời gian thực với độ trễ siêu thấp, hỗ trợ phản hồi lực lái (Force Feedback - FFB) cho motor RS775 qua cầu H BTS7960, và đồng bộ dữ liệu viễn trắc (Telemetry) lên màn hình taplo xe hơi qua UART.

---

## 1. Cấu Trúc Thư Mục Dự Án (`simracing_game_3d`)

```
d:\project\simracing\simracing_game_3d/
├── package.json                   # Cấu hình phụ thuộc Node.js & WebGL
├── server.js                      # Server UDP Ethernet Socket (Port 9999) + WebSocket Bridge
├── run_simulator.bat              # Script 1-click khởi chạy toàn bộ hệ thống trên Windows
├── public/                        # Lớp Giao diện & Đồ họa Game 3D
│   ├── index.html                 # Giao diện buồng lái, HUD viễn trắc & Canvas 3D
│   ├── css/
│   │   └── style.css              # Giao diện thể thao Motorsport Dark Mode
│   └── js/
│       ├── app.js                 # Điều phối chính & Game loop fixed-timestep
│       ├── network.js             # Client WebSocket, lọc tín hiệu EMA & Bàn phím dự phòng
│       ├── physics.js             # Động lực học xe: Pacejka Tire, 6-DOF, Côn sàn, H-Shifter, FFB
│       ├── renderer.js            # Three.js: Đường đua 3D uốn lượn, Xe đua 3D, Đèn pha, Gạt mưa
│       ├── camera.js              # 4 góc nhìn: Cockpit POV, Chase Cam, Hood Cam, Joystick Free Orbit
│       ├── audio.js               # Tổng hợp âm thanh Procedural Web Audio: Pô xe, Rít lốp, Còi
│       └── hud.js                 # Đồng hồ kỹ thuật số, LED Shift-lights, G-Force, Virtual Rig
├── firmware_integration/          # Bộ Kit Tích Hợp Cho Nhóm Firmware ESP32-S3
│   ├── simracing_protocol.h       # C/C++ Header định nghĩa chuẩn struct Little-Endian cho W5500
│   └── esp32_w5500_firmware_sample.ino # Mã nguồn mẫu Arduino / ESP-IDF nạp cho ESP32-S3
└── tools/
    └── rig_emulator.py            # Công cụ Python GUI giả lập buồng lái vật lý & giám sát FFB
```

---

## 2. Đặc Tả Giao Thức Mạng Ethernet UDP

Hệ thống hỗ trợ song song 2 định dạng gói tin đến cổng UDP `9999`:

### A. Gói V1 (Legacy Test - 14 Bytes)
Tương thích hoàn toàn với script test hiện tại của bạn:
- Định dạng struct C++ / Python: `<HHHBBBBI` (Little-Endian)
  - `joyX` (uint16, 0..4095): Vô lăng / Trục X
  - `joyY` (uint16, 0..4095): Trục Y
  - `pedalPR2` (uint16, 0..4095): Bàn đạp Ga / Phanh PR2
  - `btnJoy` (uint8): Nút Joystick
  - `btnU1` (uint8): Cần số U1
  - `btnIgnition` (uint8): Nút đánh lửa
  - `btnHazard` (uint8): Đèn khẩn cấp
  - `timestamp` (uint32): Thời gian millis

### B. Gói V2 (Pro Simracing Comprehensive - 28 Bytes)
Đầy đủ toàn bộ ngoại vi phần cứng theo sơ đồ nguyên lý:
- Header: `magic` (0x5349 = 'SI'), `version` (2), `timestamp` (uint32)
- Cảm biến Analog:
  - `steering_encoder` (int32): Xung quang học từ Encoder E38S6G5
  - `pedal_throttle` (uint16): Bàn đạp Ga PR3 (ADC 0..4095)
  - `pedal_brake` (uint16): Bàn đạp Phanh PR2 (ADC 0..4095)
  - `pedal_clutch` (uint16): Bàn đạp Côn PR1 (ADC 0..4095)
- Cần số H-Pattern: `gear_shifter` (uint8: 0=N, 1..6=Số 1..6, 7=Số lùi)
- Hộp nút điều khiển (MCP23017): `buttons_mask` (uint16)
  - Bit 0: Ignition (GPA6)
  - Bit 1: Engine Start (GPA7)
  - Bit 2: Hazard Lights (GPB0)
  - Bit 3: Headlights Low (GPB1)
  - Bit 4: Headlights High (GPB2)
  - Bit 5: Wipers Low (GPB3)
  - Bit 6: Wipers High (GPB4)
  - Bit 7: Horn Còi (GPB5)
  - Bit 8: Xi-nhan Trái (GPB6)
  - Bit 9: Xi-nhan Phải (GPB7)
- Joystick Camera (CN1): `joy_camera_x`, `joy_camera_y`, `joy_button`

### C. Gói Phản Hồi Lực FFB & Telemetry (PC -> ESP32-S3 - 16 Bytes)
Gửi về IP của ESP32 qua UDP port 9999:
- `magic`: 0x4642 ('FB')
- `ffb_torque` (int16: -1000..+1000): Lực phản hồi vô lăng -> ESP32 map sang PWM cho cầu H BTS7960 (R-PWM GPIO6, L-PWM GPIO7)
- `speed_kmh` (uint16): Vận tốc xe * 10
- `engine_rpm` (uint16): Vòng tua máy
- `current_gear` (uint8): Vị trí số xe
- `water_temp_c` (uint8): Nhiệt độ nước làm mát
- `dash_status_flags` (uint8): Trạng thái đèn báo trên xe
- `rumble_frequency` (uint8), `rumble_magnitude` (uint8): Rung gờ đường & rê lốp

---

## 3. Hướng Dẫn Khởi Chạy

### Cách 1: Khởi chạy 1-click (Windows)
Chỉ cần bấm đúp chuột vào file:
```
d:\project\simracing\simracing_game_3d\run_simulator.bat
```
Trình duyệt sẽ tự động mở trang web: `http://localhost:8080`.

### Cách 2: Khởi chạy bằng lệnh Terminal
```bash
cd d:\project\simracing\simracing_game_3d
node server.js
```
Mở trình duyệt truy cập: `http://localhost:8080`

### Cách 3: Chạy Tool giả lập phần cứng để test (khi chưa cắm Kit)
Dự án có sẵn công cụ Python PyQt6 giả lập phần cứng ESP32:
```bash
python d:\project\simracing\simracing_game_3d\tools\rig_emulator.py
```
Giao diện giả lập cho phép bạn kéo thanh trượt Ga, Phanh, Côn, Vô lăng, gài cần số H-shifter và xem lực cản FFB motor gửi ngược về đồ thị!

---

## 4. Hướng Dẫn Điều Khiển (Phím Tắt Trên PC)

Khi chưa cắm phần cứng, bạn có thể lái xe hoàn toàn bằng bàn phím:
- **W / Mũi tên Lên**: Đạp Ga
- **S / Mũi tên Xuống**: Đạp Phanh
- **A / D hoặc Mũi tên Trái / Phải**: Đánh Vô Lăng
- **Phím C hoặc Spacebar**: Đạp Chân Côn (Clutch)
- **Phím 0..6**: Gài Cần Số (0: Mo / N, 1..6: Số 1 đến 6)
- **Phím R**: Gài Số Lùi
- **Phím I**: Bật / Tắt Khóa Điện (Ignition)
- **Phím Enter**: Bấm Nút Đề Nổ Động Cơ (Engine Start)
- **Phím L**: Bật / Đổi Chế Độ Đèn Pha (Tắt / Chiếu gần / Chiếu xa)
- **Phím H**: Bấm Còi Xe
- **Phím V**: Bật Cần Gạt Nước Kính Lái
- **Phím 1 / 2 / 3 / 4**: Đổi Góc Nhìn Camera (1: Cockpit POV, 2: Đuôi xe Chase, 3: Nắp Capo Hood, 4: Xoay Tự Do Orbit)
- **Phím T**: Mở Màn Hình Cảm Ứng Infotainment (UART Màn hình ô tô)
