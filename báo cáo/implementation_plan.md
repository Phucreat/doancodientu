# Kế Hoạch Phát Triển Hệ Thống Game Mô Phỏng Lái Xe Chuyên Nghiệp — Góc Nhìn Tài Xế (Cockpit Driver POV)

> **Nhóm Phát Triển Game (Game Development Team)**: Kiến trúc phần mềm mô phỏng lái xe chuẩn thương mại, lấy cảm hứng từ Forza Horizon & Assetto Corsa, tối ưu hoá cho phần cứng vô lăng FFB, 3 bàn đạp, cần số H-shifter và màn hình cảm ứng trung tâm.

---

## 1. Phân Tích Thực Trạng Qua Video Test & 2 Sơ Đồ Mạch Của Bạn

Qua video test thực tế (`Recording 2026-09-15 225539.mp4`) và 2 bản vẽ sơ đồ mạch (`Schematic 1 & 2`):

1. **Lỗi góc nhìn & trải nghiệm lái**:
   - Hiện tại camera đuôi xe (chase cam) nhìn từ xa và trên cao, không tạo được cảm giác đang ngồi sau tay lái.
   - Thiếu **Góc nhìn buồng lái của tài xế (Driver Cockpit POV)**: Ngồi tại ghế lái, mắt nhìn qua kính chắn gió, thấy nắp ca-pô (hood), trụ kính chữ A, gương chiếu hậu và mặt đồng hồ táp-lô nội thất.
2. **Lỗi vật lý & rung lắc (Physics & Handling)**:
   - Xe trượt ngang như trên băng khi bẻ lái ở tốc độ cao, mất bám và bị trượt xoay vòng tròn không dừng.
   - Chưa có mô hình truyền tải trọng (**Load Transfer**) khi tăng ga (xe ngửa ra sau) và phanh (xe chúi đầu về trước).
   - Cần mô hình bám lốp thực tế (**Pacejka Tire Friction Model**) để xe có độ bám đường chắc chắn, có cảm giác trọng lượng xe thực.
3. **Hoàn toàn không có âm thanh (Audio Engine)**:
   - Game hoàn toàn yên lặng, mất đi 50% độ phấn khích và trực giác vòng tua động cơ.
   - Cần hệ thống tổng hợp âm thanh động cơ thời gian thực (**Real-time Dynamic Audio Engine**) bằng `pygame.mixer`: tiếng đề máy (**Crank/Start**), tiếng gầm động cơ thay đổi cao độ và âm lượng theo **RPM & Throttle load**, tiếng còi (**Horn**), tiếng lách cách cần số, tiếng xi-nhan và tiếng rít lốp khi cua gắt.
4. **Phần cứng theo 2 sơ đồ mạch (Hardware Interface)**:
   - **Board 1 (Mainboard ESP32-S3 + W5500 Ethernet)**:
     - Vô lăng Encoder quang `E38S6G5` + Động cơ phản hồi lực FFB `BTS7960`.
     - 3 bàn đạp analog `PR1, PR2, PR3` (Ga, Phanh, Côn) kết nối ADC 12-bit.
     - Cần số 6 microswitch `GPA0-GPA5` qua chip mở rộng `MCP23017`.
     - Nút Chìa khoá `Ignition` (GPA6) & Nút `EngineStart` (GPA7).
     - Công tắc đèn pha `GPB1/GPB2` (Off/Cos/Pha) & Gạt mưa `GPB3/GPB4`.
     - Còi `GPB5`, Xi-nhan gạt trái/phải `GPB6/GPB7`, Đèn Hazard `GPB0`.
     - Cần gạt `Joystick Camera View` (GPIO4, 5, 21) để tài xế liếc nhìn trái/phải/sau.
   - **Board 2 (Màn hình cảm ứng UART 2.8" ILI9341)**:
     - Màn hình phụ đóng vai trò **Trung tâm điều khiển xe (Center Console / Infotainment)**: Chế độ lái (Eco, Sport, Race), bản đồ GPS, bật/tắt ESP, điều hoà, trạng thái lốp xe.

---

## 2. Kịch Bản & Thiết Kế Kiến Trúc Game (System Architecture)

```mermaid
graph TD
    subgraph Hardware [Phần Cứng Lái Xe Của Bạn]
        MB[Mainboard ESP32-S3] -->|W5500 Ethernet UDP 9999| NET[Hardware Receiver]
        TS[Màn hình cảm ứng UART] -->|Serial COM/UDP| INF[Infotainment Controller]
    end

    subgraph Core [Lõi Mô Phỏng]
        NET --> CTRL[Vehicle Control State Machine]
        KB[Bàn phím WASD / Chuột] --> CTRL
        CTRL --> PHYS[Physics Engine - Pacejka + Suspension + Load Transfer]
        PHYS --> AUDIO[Dynamic Sound Synthesizer - Engine/Tire/Gear/Horn]
        PHYS --> TRAFFIC[Traffic AI Manager - Xe NPC thông minh]
    end

    subgraph Graphics [Đồ Hoạ & Trải Nghiệm]
        PHYS --> CAM[Driver Cockpit POV Camera + G-Force Motion]
        CAM --> RENDER[PyVista 3D PBR Engine - Đường đua + Nội thất xe + Đèn pha + Cảnh quan]
        PHYS --> DASH[In-Cockpit Cluster + Transparent Telemetry HUD]
        INF --> DASH
    end
```

---

## 3. Các Tính Năng Chi Tiết Sẽ Phát Triển

### A. Góc Nhìn Tài Xế Chuẩn Xác (Driver Cockpit POV & Camera System)
- **Cockpit Camera**: Vị trí camera đặt chính xác tại đầu tài xế (bên trái xe, cao 1.1m, lùi 0.3m sau vô lăng), nhìn qua kính chắn gió.
- **Hiệu ứng quán tính đầu tài xế (Driver Head Dynamics)**:
  - Khi đạp ga tăng tốc: Đầu tài xế bị ép nhẹ về sau.
  - Khi đạp phanh gấp: Đầu và trọng tâm hơi chúi về phía trước.
  - Khi ôm cua trái/phải: Đầu nghiêng nhẹ theo lực quán tính ly tâm (G-force roll tilt).
  - Độ rung động cơ khi nổ galanti (Idle vibration).
- **Liếc nhìn đa hướng (Look-around)**: Sử dụng Joystick phần cứng (hoặc di chuột/phím mũi tên) để tài xế xoay đầu nhìn gương chiếu hậu, nhìn sang cửa sổ trái/phải hoặc quay đầu nhìn ra sau khi lùi xe.
- **Hệ thống nhiều góc nhìn (F1-F4)**:
  - `F1`: Góc nhìn tài xế trong khoang lái (Driver Cockpit POV - Mặc định).
  - `F2`: Góc nhìn nắp ca-pô (Hood Cam).
  - `F3`: Góc nhìn cản trước (Bumper Cam).
  - `F4`: Góc nhìn đuôi xe (Chase Cam).

### B. Hệ Thống Âm Thanh Động Cơ & Tương Tác Thời Gian Thực (Audio Engine)
- **Module `core/audio_engine.py`**:
  - Dùng `pygame.mixer` phát âm thanh đa kênh thời gian thực (không delay).
  - **Khởi động động cơ**: Tiếng củ đề quay `xập... xập... xình... bùm` khi nhấn nút `EngineStart`, sau đó nổ rền về mức galanti (~900 RPM).
  - **Âm thanh gầm động cơ V8/W16**: Thay đổi liên tục tần số (pitch shift) và cường độ âm (gain) theo hàm RPM và tải động cơ (throttle load).
  - **Tiếng cắt côn & sang số**: Tiếng cơ khí kim loại `clunk` khi gạt cần số.
  - **Tiếng rít lốp (Tire Screech)**: Phát ra khi bánh xe bị trượt ngang hoặc phanh bó cứng.
  - **Tiếng còi (Horn)**: Kêu to khi bấm nút còi trên vô lăng (GPB5).
  - **Tiếng xi-nhan**: Âm thanh `tách... tách...` đồng bộ với đèn nhấp nháy.

### C. Nâng Cấp Vật Lý Xe Thực Tế (Advanced Vehicle Dynamics)
- **Mô hình ma sát lốp Pacejka (Magic Formula)**: Phân biệt rõ lực bám dọc (Longitudinal grip - tăng tốc/phanh) và lực bám ngang (Lateral cornering stiffness - vào cua). Khi vào cua ở tốc độ hợp lý xe bám đường cực chắc, không còn tình trạng trượt nổi như băng.
- **Hệ thống truyền tải trọng & giảm xóc (Suspension & Weight Transfer)**: 4 phuộc nhún hoạt động độc lập, thân xe nhấp nhô và dằn xóc theo mặt đường.
- **Hệ thống phanh ABS & kiểm soát lực kéo TCS cơ bản**: Chống trượt khi thốc ga ở số 1.
- **Quy trình vận hành xe chuẩn thực tế**:
  1. `Ignition ON`: Bật hệ thống điện táp-lô.
  2. Đạp côn / về Mo (N) + Nhấn giữ `EngineStart`: Đề nổ máy.
  3. Đạp côn + Vào số 1 + Mớm ga: Xe từ từ lăn bánh.

### D. Hệ Thống Đồ Hoạ Đẹp Mắt & Môi Trường Phong Phú
- **Đường đua uốn lượn liên tục**: Mặt đường nhựa sẫm màu với vạch sơn, gờ giảm tốc (rumble strips) hai bên khúc cua, rào chắn hộ lan kim loại (guard rails).
- **Hệ thống đèn pha chiếu sáng thời gian thực (Dynamic Headlights)**: Đèn cốt (Low beam) và đèn pha (High beam) chiếu vệt sáng dài xuống mặt đường khi trời tối hoặc đi qua hầm.
- **Cần gạt mưa (Animated Wipers)**: Chuyển động gạt trên kính chắn gió khi bật công tắc gạt mưa.
- **Cảnh quan tự nhiên**: Hàng cây xanh, biển báo giao thông, cột đèn đường, vạch người đi bộ.

### E. Giao Tiếp Phần Cứng Toàn Diện (Ethernet + UART Touchscreen)
- **Gói tin Ethernet UDP Port 9999**:
  - Nhận: Vô lăng encoder (hoặc ADC), Bàn đạp Ga/Phanh/Côn (ADC 12-bit), Cần số 6 nấc, Chìa khoá, Đề nổ, Xi-nhan, Còi, Đèn, Gạt mưa, Joystick nhìn.
  - Gửi ngược lại cho ESP32-S3: Lực phản hồi vô lăng FFB (để lái mô-tơ RS775 qua BTS7960), Tốc độ xe, RPM để hiển thị lên màn hình phần cứng.
- **Màn hình cảm ứng phụ (Virtual Touchscreen / UART Interface)**:
  - Thiết kế giao diện trung tâm hiển thị táp-lô cảm ứng: Bản đồ hành trình, điều hoà, chuyển chế độ lái (Comfort / Sport / Drift), bật tắt đèn và kiểm tra thông số kỹ thuật xe.

---

## 4. Kế Hoạch Triển Khai Chi Tiết (Implementation Plan)

### Bước 1: Bộ Tổng Hợp Âm Thanh (`core/audio_engine.py`)
- Tạo bộ phát sóng âm thanh động cơ động (Engine RPM Synthesizer) và hiệu ứng còi, đề máy, sang số, xi-nhan, rít lốp.

### Bước 2: Nâng Cấp Vật Lý Xe & Động Học Lái (`core/car_physics.py`)
- Triển khai mô hình bám lốp Pacejka, truyền tải trọng, giảm xóc 4 bánh và quy trình khởi động xe (Ignition -> Crank -> Idle).

### Bước 3: Góc Nhìn Cockpit Tài Xế & Camera Đa Hướng (`gui/cockpit_camera.py`, `gui/game_widget.py`)
- Đặt camera tại vị trí mắt tài xế bên trong xe.
- Dựng bảng táp-lô phía trước, vô lăng, kính chắn gió và nắp ca-pô.
- Tích hợp hiệu ứng lắc lư theo gia tốc và lực quán tính.
- Thêm đèn pha chiếu sáng mặt đường và cần gạt mưa.

### Bước 4: Tích Hợp Giao Thức Phần Cứng Ethernet & UART (`network/hardware_protocol.py`)
- Hoàn thiện parser giải mã đúng toàn bộ các chân từ `Schematic 1` (ESP32-S3 + MCP23017 + ADC + Encoder + BTS7960).
- Tạo luồng phản hồi FFB và hiển thị trạng thái kết nối phần cứng.

### Bước 5: Màn Hình Cảm Ứng Bảng Điều Khiển Trung Tâm (`gui/touchscreen_console.py`)
- Xây dựng giao diện mô phỏng màn hình cảm ứng trung tâm xe theo đúng `Schematic 2`.

### Bước 6: Kiểm Thử Toàn Diện & Đóng Gói Trực Quan
- Chạy thử nghiệm 60 FPS, quay clip kiểm chứng khả năng lái, âm thanh và góc nhìn buồng lái.

---

## 5. Kế Hoạch Xác Minh (Verification Plan)

### Kiểm thử tự động & Bán tự động
- Kiểm tra tính toán âm thanh và bộ đệm audio không bị nghẽn (Audio buffer underrun check).
- Kiểm tra ma sát lốp: Xe cua ở 60 km/h giữ quỹ đạo đường đua không văng bừa bãi.
- Kiểm tra góc nhìn camera tài xế: Nhìn rõ đường đi, bảng đồng hồ và nắp ca-pô.
- Kiểm tra truyền nhận gói UDP từ phần cứng cổng 9999.

### Kiểm thử trải nghiệm người dùng
- Chạy trực tiếp qua file launcher `run_simracing_python.bat`.
- Nghe âm thanh động cơ gầm rú khi đạp ga, tiếng sang số và tiếng còi.
- Đổi các góc nhìn `F1` (Tài xế), `F2` (Nắp ca-pô), `F4` (Đuôi xe).
