# Kết nối và sử dụng bộ lái thật

## Bản game chỉ lái bằng phần cứng (13/10/2026)

Vô lăng, ga, phanh, côn, số, đề máy, đèn/còi/xi-nhan/gạt mưa chỉ nhận từ rig. Đã bỏ lái bằng WASD/mũi tên, C, Enter, 0–5/R, M và chuyển sang bàn phím bằng F10. Space chỉ còn cứu hộ xe hỏng/hết xăng đã dừng, không còn đạp côn.

Phím hỗ trợ còn dùng: F1–F4/V camera; F5–F7 đổi xe; F8 telemetry; F9 xác nhận rig; F11 hướng dẫn; F12 chụp ảnh; Esc pause/menu; Backspace cứu hộ khi dừng. Bàn phím vẫn có thể chọn mục trong menu.

### Thao tác trên bộ lái

| Điều khiển | Thao tác |
|---|---|
| Vô lăng encoder | Quay trái/phải để lái; CENTER khi thẳng sau mỗi lần bật S3 |
| PR1 / PR2 / PR3 | Côn / phanh / ga; kiểm tra thanh tín hiệu trước khi chạy |
| Cần số | Không tiếp điểm = N; U1–U5 = 1–5; U6 = R |
| IGNITION | Bật công tắc duy trì để cấp điện mô phỏng; tắt để tắt động cơ |
| START | Nhấn nút vật lý hoặc chạm START trên màn hình sau khi bật IGNITION |
| HAZARD | Nhấn một lần bật, nhấn lại tắt |
| LIGHTS | Công tắc OFF / LOW / HIGH |
| WIPERS | Công tắc OFF / SLOW / FAST |
| HORN | Giữ để còi kêu, nhả để tắt |
| Xi-nhan | Gạt trái/phải; trả công tắc về giữa để tắt |
| Joystick | Nghiêng để nhìn quanh; nhấn để đổi camera |
| DATA | Xem ETH/MCP/encoder/ADC/số để kiểm tra tín hiệu |
| CENTER / ARM / STOP | Căn tâm / cho phép lực khi đủ điều kiện / khóa lực; không thay IGNITION hoặc F9 |

**Một lần bắt đầu lái:** bật nguồn → DATA kiểm tra ETH/MCP → CENTER → vào hiệu chỉnh game, kiểm tra và lưu → vào Free Drive → về N, nhả ga, giữ phanh trên nửa hành trình, nhả START → F9 → bật IGNITION → START → đạp hết côn → số 1 → nhả phanh, nhả côn từ từ và tăng ga. Dừng hẳn trước khi vào R. Chuyển số tiến bằng nhả ga, đạp côn, chọn số rồi nhả côn/tăng ga.

Game giữ phanh ngay từ lúc khởi động cho đến khi có rig và F9 hợp lệ. Mất rig sẽ giữ phanh, không tự chuyển sang bàn phím. Khi trở lại từ pause hoặc chuyển cửa sổ, lặp lại bước N/nhả ga/giữ phanh/F9 và đề máy nếu động cơ đã tắt.

## Kết quả kiểm tra ngày 13/10/2026

- Laptop nối trực tiếp với W5500. Lần đọc đầu Ethernet báo disconnected; lần đọc sau cổng Intel I219-LM đã Up, 100 Mbps.
- IP ban đầu của Ethernet là `192.168.2.10/24`. Source ControlBoxS3 dùng S3 `192.168.1.150`, gửi tới PC `192.168.1.100`, UDP 9999. Cấu hình ban đầu không khớp.
- Đã thêm `192.168.1.100/24`, giữ `192.168.2.10` và Wi-Fi. IP mới đã ở trạng thái Preferred.
- Đã thêm rule inbound `SimRacing-S3-UDP9999-Direct`, chỉ trên Ethernet, địa chỉ local `192.168.1.100`, remote `192.168.1.150`, UDP local 9999.
- Sau sửa IP: ping S3 chưa có trả lời; thu thụ động 10 giây nhận 0 gói. Xem `reports/hardware_debug/live_packets.json`. Chưa xác nhận firmware thực tế trên board giống source.
- Test Godot `test_rig_protocol.gd` đạt `[RIG TEST] errors=0`, chạy loopback 19999 ngoài sandbox. Lần chạy trong sandbox bị crash khởi động; không coi đó là lỗi protocol.
- Source đang đặt `ENABLE_FFB=false`. Chưa bật motor, chưa nạp firmware, chưa nghiệm thu vận hành vật lý.

## 1. Làm cho PC nhận được S3

1. Cấp nguồn S3/W5500; cắm RJ45 trực tiếp laptop. Đèn link phải sáng. Ethernet chỉ truyền dữ liệu, không thay nguồn cấp cho board.
2. Trên màn hình bấm **DATA**: ghi lại `ETH`, `MCP`, `Center`, ADC và dòng trạng thái.
   - `UART OFFLINE`: kiểm tra S3 có chạy, TX/RX chéo và GND chung theo README firmware; trạng thái màn hình lúc này không chứng minh S3 đang gửi Ethernet.
   - `ETH:0`: firmware chưa nhận W5500/link. Kiểm tra nguồn, dây SPI/reset/chip select theo pinout đã dùng trong source.
   - `ETH:1` nhưng PC không có gói: kiểm tra firmware thực tế có `localIP(192,168,1,150)` và `pcIP(192,168,1,100)` không. Không suy ra IP từ đèn sáng.
   - `MCP:0`: cần kiểm tra MCP23017; công tắc/số/ignition có thể không đọc được, FFB bị khóa.
3. PC phải có `192.168.1.100`, mask `255.255.255.0` trên Ethernet vật lý. Kết nối trực tiếp không cần gateway/DNS. Không chọn Ethernet 2/3 là card ảo.
4. Nếu cần cấu hình lại máy này, chạy PowerShell **Administrator** tại thư mục dự án:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\setup_rig_ethernet.ps1
   ```

   Script dành cho Intel I219-LM đã kiểm tra, không đổi IP Wi-Fi, không xóa IP cũ. Không cần tắt toàn bộ firewall.
5. Đóng game và mọi chương trình giữ UDP 9999, rồi kiểm tra nhận dữ liệu:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\diagnose_rig.ps1 -Seconds 10
   ```

   Kết quả cần có `Status=received_valid_v2`, `ValidV2` tăng. Công cụ chỉ nhận, không gửi feedback hay ARM. `no_packets` chưa xác định riêng lỗi firmware, dây SPI hay IP board; `socket_error` cần đọc lỗi trong JSON, kiểm tra game có đang giữ cổng không. Công cụ thoát và nhả cổng sau khi thu.

## 2. Hiệu chỉnh trước khi lái

**Nếu chưa cắm màn hình WROOM:** input Ethernet vẫn hoạt động. Bỏ bước DATA/CENTER trên màn hình; đặt vô lăng thẳng rồi lấy tâm trong game, đo range và lưu. Dùng công tắc IGNITION (MCP GPA6) và nút START vật lý (GPA7), không dùng START cảm ứng. MCP phải hoạt động. FFB vẫn khóa vì thiếu heartbeat màn hình; lấy tâm trong game không mở khóa CENTER/ARM của firmware.

1. Mở `Chay_Game_Voi_Phan_Cung.bat`, chọn **HIỆU CHỈNH BUỒNG LÁI**. Menu chính chưa mở socket nhận rig; đừng kết luận lỗi từ GAME OFFLINE khi chỉ đứng ở menu.
2. Phải thấy **ESP32 ĐÃ KẾT NỐI**, số gói/s và dữ liệu encoder/bàn đạp thay đổi. Firmware source gửi khoảng 100 gói/s.
3. Đặt vô lăng thẳng, giữ **CENTER 0,7 giây** trên màn hình khi motor khóa. Làm lại sau reset S3. Trong game bấm **LẤY TÂM HIỆN TẠI**.
4. Bấm **BẮT ĐẦU ĐO RANGE**, xoay tới hai đầu hành trình sử dụng, kết thúc đo và lưu. Encoder 600 PPR x4, vô lăng 900 độ truyền trực tiếp cho khoảng 3000 tick mỗi phía; nếu có truyền động phải đo thực tế.
5. Nhả từng bàn đạp: tín hiệu chuẩn hóa cần gần 0. Đạp hết: gần 4095. DATA trên màn hình cho ADC thô; các trường trong game đã qua chuẩn hóa firmware. Nếu sai đầu-cuối, hiệu chỉnh `*_RELEASED`/`*_PRESSED` trong Config.h S3 rồi nạp đúng board. Không đảo cùng một bàn đạp ở cả firmware và game.
6. Kiểm tra từng vị trí số: N=0; 1–5; R=6. Hai công tắc số cùng đóng gây lỗi và giữ điều khiển.

## 3. Cho xe chạy trong game

1. Chọn Free Drive và vào đường đua; bấm vào cửa sổ game, bỏ pause.
2. Nếu báo **RIG TẠM KHÓA**: dừng xe, nhả ga hoàn toàn, về **N**, giữ phanh trên 50%, nhả START rồi nhấn **F9**. Game chỉ nhận F9 khi dữ liệu mới, số không lỗi và cửa sổ đang được chọn.
3. Bật công tắc **IGNITION**, sau đó nhấn **START** trên phần cứng/màn hình. Với rig thật, đạp ga không tự đề máy. Kiểm tra RPM tăng.
4. Đạp hết côn, vào số 1, nhả phanh, nhả côn từ từ và tăng ga nhẹ. Giữ côn hết hoặc để N thì xe không được truyền lực.
5. Đánh lái và kiểm tra chiều; thử phanh ở tốc độ thấp. Số lùi là R (mã 6), vẫn dùng ga để lùi.
6. Mất rig, chuyển cửa sổ hoặc pause có thể giữ điều khiển. Khi nối lại, thực hiện điều kiện N/phanh/nhả ga và F9; không chỉ đạp ga. F10 đã bị bỏ, không có chế độ lái bằng bàn phím.

## 4. Vô lăng không tự trả lái / phản hồi lực

Đọc được encoder và lái được xe không đồng nghĩa motor được bật. Source hiện có `ENABLE_FFB=false` trong `firmware-Arduino IDE/ControlBoxS3/Config.h`; tăng thanh FFB trong game không mở được khóa này.

Chỉ thử lực sau khi đã xác nhận đầu vào, nguồn/driver, cơ khí, giới hạn hành trình và phương tiện ngắt nguồn motor. Quy trình chi tiết ở README firmware mục 7:

1. Xác minh chiều encoder; chọn hard limit phù hợp cơ cấu thật.
2. Cho phép FFB trong firmware và nạp lại sau kiểm tra; giữ PWM_LIMIT ở 40 hoặc thấp hơn khi thử.
3. CENTER, bật IGNITION, vào đường đua có telemetry, đặt lực game 10–20%, giữ ARM 1,5 giây.
4. Lực phải chống lại độ lệch vô lăng. Nếu kéo mạnh thêm theo chiều lệch, STOP/ngắt nguồn; kiểm tra MOTOR_SIGN khi đã khóa motor.

ARM yêu cầu game phản hồi mới dưới 200 ms, heartbeat màn hình dưới 500 ms, MCP tốt, CENTER xong, ignition bật, không lỗi số và không vượt hard limit. Mất liên kết sẽ khóa lại, không tự ARM. Chưa kiểm chứng được các điều kiện vật lý này trong phiên debug.

## Hoàn tác cấu hình mạng đã thêm

Nếu không cần cấu hình rig nữa, chạy Administrator; chỉ xóa hai mục đã thêm, giữ IP cũ:

```powershell
Remove-NetFirewallRule -Name 'SimRacing-S3-UDP9999-Direct'
Remove-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress '192.168.1.100' -Confirm
```
