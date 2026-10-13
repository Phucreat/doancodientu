# 0.3.3 — Điều khiển và va chạm cảnh vật

## Những lỗi đã sửa

- Space từng đạp côn đồng thời kích `ui_accept`, khiến lệnh đề máy cũng bật. Lệnh đề nay chỉ nhận Enter hoặc Enter bàn phím số.
- Space cứu hộ khi xe hỏng/hết nhiên liệu và tốc độ thực dưới 5 km/h. Khi xe bình thường Space vẫn là côn, không dịch chuyển xe. Backspace vẫn cứu hộ khi dừng. R chỉ chọn số lùi.
- Game đọc cờ lỗi cần số S3 ở byte 26, bit 0. Khi nhiều công tắc số cùng bật, game giữ phanh, khóa ga/FFB, hiển thị lỗi và yêu cầu về N, nhả ga, giữ phanh rồi F9 sau khi lỗi đã hết.
- Thêm collider cho thân cây, đá, cột đèn, hải đăng, trụ cầu, xe đỗ và tường khu pit. Cả cây/đá dựng bằng MultiMesh cũng có collider riêng. Nhà và trạm xăng tiếp tục dùng collider vật lý.
- Biển báo và bảng khoảng cách là vật nhẹ có thể bị hất đổ. Hư hại xe được giảm theo khối lượng vật; không coi biển nhẹ như tường bê tông. Cỏ và tán lá vẫn không cản xe.
- Va chạm vật cứng bắt đầu gây hư hại nhẹ từ vận tốc ép vào bề mặt trên khoảng 5,4 km/h; tăng theo bình phương vận tốc. Cú đâm chính diện 100 km/h vào nhà trong kiểm thử phá hủy xe. Đây là mô hình gameplay, không phải tính toán tai nạn xe thực.

## Bàn phím

| Phím | Chức năng |
| --- | --- |
| W/S hoặc ↑/↓ | Ga/phanh; ở Auto, S chuyển lùi khi gần dừng |
| A/D hoặc ←/→ | Lái trái/phải |
| C hoặc Space | Côn; Space cứu hộ xe hỏng/hết xăng khi dừng |
| Backspace | Cứu hộ khi dừng, kể cả xe chưa hỏng |
| Enter / Enter bàn phím số | Đề máy |
| M | Auto/Manual |
| 0, 1–5, R | N, số tiến, số lùi; chuyển sang Manual |
| Q/E, Z | Xi nhan trái/phải, đèn cảnh báo |
| H, L | Còi, bật/tắt đèn khi dùng bàn phím |
| F1–F4 hoặc V | Góc camera; C không đổi camera |
| F5–F7 | Đổi xe |
| Escape | Tạm dừng |
| F8, F11, F12 | Chẩn đoán rig, trợ giúp, chụp ảnh |
| F9 | Xác nhận lại rig sau khi xe dừng, ga nhả, N, phanh giữ, không đề |
| F10 | Chuyển bàn phím khi rig đã ngắt, xe dừng, nhả W/S |

## Gói ESP32-S3 ControlBox

Đối chiếu trực tiếp `firmware-Arduino IDE/ControlBoxS3/RigProtocol.h` và `ControlBoxS3.ino`. UDP cổng 9999, little-endian, 28 byte (tương thích mẫu cũ 27 byte).

| Offset | Trường |
| --- | --- |
| 0 / 2 | uint16 magic 0x5349 / version 2 |
| 4 / 8 | uint32 timestamp / int32 encoder |
| 12 / 14 / 16 | uint16 ga PR3 / phanh PR2 / côn PR1, 0–4095 |
| 18 | uint8 số: 0=N, 1–5, 6=R |
| 19 | uint16 nút: bit 0 khóa điện; 1 đề; 2 hazard; 3/4 đèn gần/xa; 5/6 gạt chậm/nhanh; 7 còi; 8/9 xi nhan |
| 21 / 23 / 25 | joystick X / Y / nút nhấn đổi camera |
| 26 / 27 | bit 0 lỗi nhiều công tắc số / dự phòng |

Không có nút cứu hộ riêng trong giao thức S3 hiện tại; không gán cứu hộ vào nút đề hay nút joystick. Chưa thay hoặc nạp firmware. Phản hồi game là khung 16 byte magic 0x4642. Gói sai, trùng, cũ không gia hạn kết nối; quá 250 ms khóa điều khiển.

Các kiểm thử UDP chạy trên cổng loopback riêng, không điều khiển motor. Công cụ `tools/capture_rig_input.py` chỉ nhận gói, không gửi phản hồi; cần thoát game để giải phóng 9999 rồi bật controlbox. Kết quả thực tế và kiểm thử nằm trong `reports/controls_collision_0_3_3`.

Chạy bản mới bằng `Chay_Ban_Moi.bat`. Đóng game cũ trước khi mở để tránh chiếm cùng cổng UDP.
