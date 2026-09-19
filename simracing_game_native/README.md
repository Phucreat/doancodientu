# SIMRACING PRO 3D - FORZA EDITION (NATIVE DESKTOP GAME)

Hệ thống phần mềm Game Đua Xe Mô Phỏng 3D Native độc lập (chuẩn Forza Horizon / Assetto Corsa) được phát triển bằng **Godot Engine 4.3 Stable (Bản Native 64-bit cho Windows)**, tích hợp sẵn các mô hình xe 3D thực tế với hộp số sàn 5 cấp, và giao tiếp trực tiếp với bo mạch điều khiển buồng lái nhúng (ESP32-S3 + Ethernet W5500 + BTS7960 FFB).

---

## 1. Cấu Trúc Dự Án (`simracing_game_native`)

```
d:\project\simracing\simracing_game_native/
├── project.godot                  # File cấu hình dự án Godot 4.3 (Physics 120Hz, Vulkan/Forward+)
├── run_game.bat                   # File 1-click khởi chạy game desktop toàn màn hình
├── src/
│   ├── core/
│   │   └── network_manager.gd     # Socket Ethernet UDP 120Hz giao tiếp với W5500 và FFB
│   ├── vehicles/
│   │   ├── car_base.gd            # Động lực học xe 5 số sàn, côn, động cơ, FFB
│   │   ├── ferrari_f40.tscn       # Scene xe Ferrari F40 (Twin-Turbo V8, 5 số sàn)
│   │   └── mercedes_w210.tscn     # Scene xe Mercedes-Benz E-Class W210 (5 số sàn)
│   ├── tracks/
│   │   ├── race_circuit.tscn      # Đường đua 3D mặt nhựa cao cấp, gờ giảm tốc (Curbs), cỏ, bầu trời
│   │   └── race_circuit.gd        # Quản lý đường đua, đổi xe và môi trường
│   ├── ui/
│   │   ├── hud.tscn               # Bảng đồng hồ Taplo xe đua (Motorsport HUD)
│   │   └── hud.gd                 # Cập nhật kim tốc độ, vòng tua, số 1..5, thanh bàn đạp, FFB
│   └── camera/
│       └── car_camera.gd          # 4 Camera: Cockpit POV trong cabin, Chase sau đuôi, Bumper, Orbit
└── assets/
    └── models/
        ├── ferrari_f40.glb        # Mô hình 3D xe Ferrari F40 (15.28 MB)
        ├── mercedes_w210.glb      # Mô hình 3D xe Mercedes-Benz E-Class W210 (133.58 MB)
        └── bugatti_centodieci.glb # Mô hình 3D xe Bugatti Centodieci (7.16 MB)
```

---

## 2. Đặc Tả Hộp Số Sàn 5 Cấp (5-Speed Manual Transmission)

Khớp chuẩn 1:1 với cụm cơ khí cần số H-Shifter 6 công tắc hành trình (U1..U6 qua MCP23017 GPA0..GPA5):

- **Công tắc U1 (GPA0)**: Số 1 (1st Gear)
- **Công tắc U2 (GPA1)**: Số 2 (2nd Gear)
- **Công tắc U3 (GPA2)**: Số 3 (3rd Gear)
- **Công tắc U4 (GPA3)**: Số 4 (4th Gear)
- **Công tắc U5 (GPA4)**: Số 5 (5th Gear)
- **Công tắc U6 (GPA5)**: Số Lùi (Reverse R)
- **Không công tắc nào chạm**: Số Mo (Neutral N)

**Đặc tính xe Ferrari F40 5 số sàn**:
- Động cơ: 2.9L Twin-Turbo V8
- Công suất cực đại: 478 HP @ 7000 RPM
- Mô-men xoắn cực đại: 577 Nm @ 4000 RPM
- Tỷ số truyền 5 cấp: 1st: 3.82 | 2nd: 2.15 | 3rd: 1.48 | 4th: 1.10 | 5th: 0.88 | R: -3.50 | Final: 3.77

---

## 3. Giao Thức Mạng Ethernet UDP Native

Game mở trực tiếp Socket UDP tầng OS trên cổng `9999` thông qua `PacketPeerUDP` (độ trễ < 2ms):
- **Đọc từ W5500**:
  - Vô lăng Encoder quang E38S6G5 (xung int32)
  - 3 Bàn đạp: Ga PR3, Phanh PR2, Côn PR1 (ADC 12-bit: 0..4095)
  - Cần số 5 cấp: U1..U6
  - Hộp nút Control Box: Ignition, Starter, Hazard, Headlights, Wipers, Horn, Xi-nhan
- **Gửi ngược về ESP32-S3 (16 Bytes)**:
  - Lực phản hồi FFB torque (-1000..+1000) để ESP32 điều khiển PWM motor RS775 qua cầu H BTS7960
  - Thông số viễn trắc (Tốc độ, Vòng tua, Vị trí số) để ESP32 gửi qua UART hiển thị lên màn hình Taplo cảm ứng.

---

## 4. Hướng Dẫn Khởi Chạy

Chỉ cần nhấp đúp vào file:
👉 **`d:\project\simracing\simracing_game_native\run_game.bat`**

Trò chơi sẽ khởi chạy trực tiếp trên Windows dưới dạng một ứng dụng game 3D native độc lập với hiệu năng cao!

### Phím tắt điều khiển (Khi chưa cắm bộ vô lăng vật lý):
- **W / Mũi tên Lên**: Đạp Ga
- **S / Mũi tên Xuống**: Đạp Phanh
- **A / D hoặc Mũi tên Trái / Phải**: Đánh Vô Lăng
- **Phím C hoặc Space**: Đạp Côn (Clutch)
- **Phím 0..5**: Gài Cần Số (0: Mo/N, 1..5: Số 1 đến 5)
- **Phím R**: Gài Số Lùi
- **Phím Enter**: Đề nổ máy
- **Phím F1, F2, F3, F4**: Đổi góc nhìn Camera (F1: Cockpit POV trong cabin, F2: Đuôi xe Chase, F3: Nắp Capo, F4: Xoay tự do)
