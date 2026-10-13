# Đối chiếu firmware và game — 13/10/2026

## Kết luận từ source

Không phát hiện lệch bố cục UDP V2 hoặc UART giữa hai sketch chính và game hiện tại. Điều này không chứng minh board đang nạp đúng các sketch này.

| Hạng mục | Firmware | Game / PC | Kết quả |
|---|---|---|---|
| Ethernet | S3 192.168.1.150/24, PC đích 192.168.1.100 | PC đã có 192.168.1.100/24; game bind 0.0.0.0 | Địa chỉ cấu hình khớp |
| UDP | Nguồn/đích 9999 | Nhận 9999, trả về peer từ socket 9999 | Khớp |
| Input | Packed 28 byte, little-endian, magic 0x5349, version 2 | Nhận đúng kích thước/offset/range | Khớp |
| Encoder / bàn đạp | Encoder int32 @8; ga/phanh/côn uint16 @12/14/16 | Cùng offset và 0..4095 | Khớp |
| Cần số | 0=N, 1..5, 6=R; conflict bit0 @26 | Cùng mã; conflict khóa điều khiển | Khớp |
| Nút | ignition/start/hazard/light low/high/wiper slow/fast/horn/left/right = bit0..9 | Cùng thứ tự bit | Khớp |
| Feedback | Packed 16 byte, magic 0x4642 | Gửi 16 byte, cùng offsets, km/h x10, torque -1000..1000 | Khớp |
| UART | S3 TX39/RX40, 115200 8N1 | WROOM RX27/TX22, 115200 8N1 | Cấu hình khớp, cần đấu chéo đúng |
| UART payload | Dashboard 39 byte, CRC16, commands 1..5 | Hai RigProtocol.h cùng SHA256 | Khớp |
| Tần số/timeout | Input 100 Hz; feedback timeout 200 ms | Input timeout 250 ms; feedback từ game | Không có mâu thuẫn cấu hình |

## Những điểm chưa sẵn sàng vận hành

1. Tiến trình PID 122472 đang chạy `build/SimRacingRig-0.3.5/SimRacingRig.exe`, không phải thư mục hardware-only. Không thể kết luận nội dung PCK đã được tiến trình cũ nạp chỉ từ file hiện tại trên ổ đĩa. Đóng game cũ và mở lại launcher.
2. Bản `build/SimRacingRig-0.3.5-hardware-only` có hash PCK đúng manifest, toàn bộ source trong manifest khớp file hiện tại (0 mismatch).
3. Ethernet thay đổi trạng thái trong lúc kiểm tra: ban đầu adapter báo Up nhưng IP interface báo Disconnected; lần đọc sau cả adapter đều Disconnected/0 bps. S3 trong bảng neighbor là Unreachable. IP Deprecated đi cùng interface disconnected; không phải bằng chứng IP bị cấu hình hết hạn (lifetime vẫn vô hạn).
4. Không tìm thấy file `rig_settings_v1.save` ở user-data mặc định. Game dùng giá trị mặc định nếu không có cấu hình hợp lệ: half range 8000, invert pedals false, FFB strength 55%, limit 80%. Firmware hard limit 3300 không tương ứng full range mặc định 8000. Phải đo range thực tế trước khi chỉnh; không tự tăng giới hạn firmware.
5. `ENABLE_FFB=false` chủ động chặn motor. Không làm mất input Ethernet. Thanh FFB của game không vượt được khóa này.
6. ADC released/pressed đang để ví dụ 0/4095 ở cả ba bàn đạp. Nếu phần cứng dùng chiều ngược/hành trình ADC nhỏ hơn, ga không về 0 hoặc phanh không lên 50% có thể làm F9 không nhận. Cần số N và START nhả cũng là điều kiện F9.
7. MCP không hoạt động thì firmware vẫn gửi UDP khi Ethernet tốt, nhưng cố định ga=0, phanh/côn=4095, N và ignition/start=0. Vì vậy MCP=0 giải thích không đề/chạy dù có gói; không giải thích mất mọi gói UDP.
8. Màn hình mất UART/heartbeat chặn START cảm ứng và ARM. Nút START vật lý qua MCP vẫn là đường input riêng. Không nên suy ra mất màn hình sẽ ngừng toàn bộ Ethernet.
9. Firmware mẫu V1 14 byte có thể được parser đọc nhưng thiếu phanh/côn/START. Bản hardware-only không thể đáp ứng F9/đề máy với mẫu đó; phải dùng ControlBoxS3 V2 trong thư mục chính.
10. `arduino-cli board list` không tìm thấy board USB. Ethernet không cho biết sketch nào đang nạp. Chưa flash hay xác nhận firmware trên thiết bị.

## Cách phân biệt lỗi

- Không thấy gói/s: kiểm tra link vật lý, ETH trên DATA, IP/firmware đang nạp; việc bấm F9 không sửa được mất mạng.
- Có gói/s nhưng không đề: xem MCP=1, ignition bật và START; nếu đang giữ điều khiển, về N/nhả ga/giữ phanh rồi F9 trước.
- Encoder/ADC thay đổi nhưng F9 không nhận: kiểm tra chiều/calibration bàn đạp, START nhả, N và cửa sổ game đang được chọn, xe dừng.
- Xe chạy nhưng không trả lái: kiểm tra FFB build/ARM/CENTER và điều kiện lực theo README firmware, tách khỏi lỗi input.

Script verify_rig.ps1 đã được sửa để các test Godot dùng loopback 19999, tránh chiếm cổng game 9999 hoặc nhận rig thật khi kiểm thử. Không thay pinout, IP board hoặc bật motor trong lần đối chiếu này.

## Người dùng xác nhận: nạp ControlBoxS3, chưa cắm màn hình

Không cần WROOM để gửi input UDP. `loop()` chỉ yêu cầu `ethernetOK` để gửi; `scanInputs()` đọc MCP/encoder/ADC độc lập với màn hình.

- Dùng IGNITION ở MCP GPA6 và START ở GPA7, công tắc/nút đóng xuống GND. Firmware bật pull-up.
- Khi MCP không đọc được: ga bị ép 0 và ignition/start bị xóa; không thể đề xe. Kiểm tra nguồn/reset/I2C MCP trước khi kết luận game không nhận bàn đạp.
- Không có màn hình: không dùng được lệnh CENTER/START cảm ứng/ARM. Encoder vẫn gửi tick nhưng cần lấy tâm/đo range trong game cho input lái.
- Không có heartbeat màn hình: FFB khóa theo thiết kế, kể cả đổi ENABLE_FFB thành true. Không bỏ khóa này để thử motor.
- Trình tự không màn hình: mở Hiệu chỉnh game, lấy tâm và đo range → vào đường đua → N, nhả ga, giữ phanh, nhả START → F9 → bật IGNITION → nhấn START vật lý → đạp côn, số 1, nhả phanh/côn và tăng ga.
- Nếu chưa lắp IGNITION/START vật lý thì cấu hình hiện tại không có thao tác để đề máy. Không tự thay bằng bàn phím vì người dùng đã yêu cầu chỉ lái bằng phần cứng.
- Đọc lại mạng sau xác nhận này: Ethernet vẫn Disconnected/0 bps; game cũ PID 122472 vẫn giữ UDP 9999.
- Người dùng xác nhận đã có đầy đủ IGNITION/START vật lý và đã cắm/cấp nguồn; đọc lại adapter vật lý vẫn Disconnected. Cần kiểm tra link tại hai cổng/cáp/nguồn W5500, không tự đổi IP để chữa lỗi mất link.

## Biên dịch lại trong phiên audit

- ControlBoxS3 USB CDC ON: thành công, flash 369921 byte, RAM tĩnh 25544 byte.
- ControlBoxS3 USB CDC OFF: thành công, flash 365305 byte, RAM tĩnh 25352 byte.
- TFT_eSPI User_Setup đang cài có cùng các define driver/pin/tốc độ SPI với bản tham khảo trong thư mục firmware; hash file khác nhưng nội dung cấu hình đọc được giống nhau.
- TouchscreenWroom: thành công, flash 306444 byte, RAM tĩnh 23532 byte.
- Test C++ protocol: PASS (layout/CRC/sequence/gear/encoder/debounce).
- Godot protocol, accessories và engine: errors=0. Test headless có cảnh báo/lỗi dummy mesh `Parameter m is null` khi giải phóng mesh; đây không phải xác nhận hình ảnh/phần cứng. Toàn bộ verify_rig.ps1 kết thúc exit 0.
- Không nạp lại board trong lần này. Các file build chứng minh source biên dịch được, không chứng minh phiên bản đang nằm trong flash của S3.
