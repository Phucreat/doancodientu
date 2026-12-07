# Sửa watchdog và đấu nối S3 — 13/10/2026

## Đã sửa và thử trên board

Đã nạp ứng dụng mới qua COM3 (CH343), tại 0x10000; esptool xác nhận hash dữ liệu nạp. Không thay bootloader, partition table, NVS hoặc bật motor. `ENABLE_FFB=false` được giữ nguyên.

Firmware cũ vẫn gọi `udp.parsePacket()` khi `udp.begin()` chưa thành công. Ethernet 2.0.2 không bảo vệ index socket không hợp lệ trong đường nhận; có vòng chờ không giới hạn. Bản sửa chỉ mở UDP sau khi nhận diện W5500, kiểm tra kết quả begin, chặn đọc/gửi khi chưa sẵn sàng. Không tắt watchdog hoặc tăng timeout để che lỗi.

Thêm log UART0 GPIO43/44 qua CH343, mã công đoạn lưu RTC, đọc VERSIONR W5500 ở 1 MHz và dò ACK I2C 0x20–0x27 lúc boot. Việc không nhận W5500 lúc boot hiện yêu cầu sửa dây và reset S3; không tự retry để tránh vòng reset.

Kết quả giai đoạn trước khi nối bổ sung W5500 (lịch sử):

- Trước sửa: 9 dòng Rebooting trong log, watchdog loopTask sau khoảng 3,6 giây.
- Bản sửa thứ nhất: uptime tăng từ 14 đến 28 giây, không có watchdog trong cửa sổ đo.
- Bản cuối: uptime tăng từ 13 đến 32 giây, không có watchdog trong cửa sổ đo.
- Log cuối: `chip=0 ver=00 i2c=00 link=0 udp=0 mcp=0`. `ver` và `i2c` là kết quả lúc boot; `mcp` là trạng thái đọc cập nhật trong vòng lặp.
- VERSIONR W5500 phải là 0x04, nhưng đọc được 0x00 ngay cả ở 1 MHz. Chưa có giao tiếp SPI hợp lệ, không phải lỗi IP/game. Không đủ bằng chứng kết luận module hỏng.
- Không địa chỉ 0x20–0x27 ACK khi boot. Người dùng xác nhận RESET MCP đang để trống.
- ADC thô ga/phanh/côn khoảng 1175/2270/2970 trong lần đo; không biết vị trí chân đạp khi đo nên chưa dùng chúng làm endpoint hiệu chỉnh.

## Đối chiếu sơ đồ và dây người dùng xác nhận

Sơ đồ: `mạch esp32-control box.png`. Người dùng xác nhận W5500 lấy 3V3/GND từ S3, các chân SPI như bảng dưới; khớp Config.h.

| W5500 | ESP32-S3 |
|---|---|
| SCLK | GPIO12 |
| CS/SCSn | GPIO10 |
| MOSI | GPIO11 |
| MISO | GPIO13 |
| RST | GPIO14 |
| INT | GPIO9, firmware không dùng vì polling |
| VCC / GND | Nguồn đúng theo nhãn module; đang dùng 3V3/GND từ S3 |

Không đảo MISO/MOSI để thử ngẫu nhiên. Tắt nguồn trước khi thay dây. Sau sửa, reset S3 và kiểm tra `chip=1`, `udp=1`, `link=1`.

## Việc cần sửa trên mạch

### MCP23017: RESET đang thả nổi

Trên sơ đồ, RESET chân 18 của MCP package 28 chân được đánh dấu không nối. Người dùng xác nhận thực tế cũng đang để trống. Cần kéo lên mức cao bên ngoài; thêm điện trở khoảng 10 kΩ từ RESET lên 3V3:

```text
3V3 ── 10 kΩ ── RESET MCP23017 (chân 18)
```

Tắt nguồn trước khi sửa. Kiểm tra tiếp:

- VDD chân 9 → 3V3; VSS chân 10 → GND chung.
- SCL chân 12 → S3 GPIO8; SDA chân 13 → S3 GPIO18. Đây là dây thực tế người dùng xác nhận, ngược sơ đồ cũ; Config.h đã sửa và nạp theo mapping này.
- A0/A1/A2 chân 15/16/17 → GND để dùng địa chỉ 0x20.
- SDA và SCL cần pull-up ngoài, ví dụ khoảng 4,7 kΩ lên 3V3 nếu mạch chưa có. Không nhầm pull-up công tắc trong MCP với pull-up bus I2C.
- Tụ 100 nF giữa VDD/GND gần IC theo thiết kế nguồn phù hợp.

Khi MCP=0, firmware cố ý ép ga=0, phanh/côn tối đa, N và ignition/start tắt. Không bỏ điều kiện này để làm xe chạy.

### W5500: kiểm tra ngay tại module

1. Khi cấp nguồn, đo VCC–GND ngay tại W5500, không chỉ ở đầu S3. Đối chiếu điện áp với nhãn/sơ đồ module; không tự chuyển sang 5 V.
2. Đo RST–GND sau khi khởi động: với cấu hình đang dùng, cần lên gần 3,3 V sau xung reset. Nếu vẫn thấp, kiểm tra dây GPIO14/RST và chạm mạch.
3. Tắt nguồn; đo thông mạch từ từng chân module tới đúng GPIO ở bảng, đặc biệt MISO13 và CS10; kiểm tra chạm GND/đứt mối hàn. Rút ngắn dây SPI nếu có thể.
4. Sau khi cấp nguồn lại, đọc log COM3 115200. Mục tiêu boot `ver=04`, `chip=1`, `udp=1`; cắm Ethernet thì `link=1`, `tx` tăng.
5. Nếu điện áp/reset/dây đều đúng mà VERSIONR vẫn 00, thử riêng W5500 với dây ngắn và nguồn phù hợp hoặc module đối chứng. Chưa thể xác nhận lỗi chip chỉ từ LED.

## Chưa cắm màn hình

Không cần màn hình để gửi input, dùng IGNITION/START vật lý qua MCP. Nhưng FFB vẫn khóa do thiếu heartbeat/CENTER/ARM. Sơ đồ UART TFT cũ dùng TX/RX của UART0; firmware hiện dùng GPIO39/40 cho màn hình, GPIO43/44 dành cho CH343. Khi lắp màn hình, phải theo pinout hiện tại, không nối chồng vào đường USB debug.

## Kiểm tra mới nhất sau đổi chân I2C

Đã build thành công và nạp lại qua COM3 với SDA=18, SCL=8; esptool xác nhận hash. Log `i2c_swap_serial.log` từ uptime 41 đến 58 giây: `chip=1 ver=04 link=1 udp=1`, tx tăng 3940→5640, fail=0, không reboot trong cửa sổ đo. Tuy nhiên `i2c=00 mcp=0` vẫn còn. Chưa xác nhận RESET MCP đã được kéo lên; cần xử lý RESET/nguồn/pull-up và kiểm tra lại bus trước khi thử lái. Không xác nhận xe chạy được ở trạng thái này.

## Bằng chứng và bản sao lưu

- `reports/hardware_debug/s3_serial_115200.log`: lỗi trước sửa.
- `reports/hardware_debug/fix1_serial.log`, `fix2_serial.log`: kết quả sau sửa.
- `reports/hardware_debug/fix2_compile.log`, `fix2_upload.log`: build/nạp thành công.
- `reports/hardware_debug/before_fix/s3_first_1MiB.bin`: sao lưu 1 MiB đầu, bao phủ vùng ứng dụng bị ghi trong lần này; không phải bản sao toàn bộ flash 16 MiB.
- Backup SHA256: `48CDB5406E282CCC76B807D92EC589A9789515E6028CA38EE6400D5BC7B9B5B6`.
- App giai đoạn fix2 SHA256 (trước lần đổi I2C): `91A37AE346230E263833191F1FFDCBB82E4FC9D0D5DB0F051A988F0B20276FB9`.

Nguồn: [MCP23017 RESET phải được bias ngoài](https://ww1.microchip.com/downloads/aemDocuments/documents/APID/ProductDocuments/DataSheets/MCP23017-Data-Sheet-DS20001952.pdf), [W5500 VERSIONR tại 0x0039 phải là 0x04](https://docs.wiznet.io/assets/files/W5500_ds_v110e-226ffec190c588b69f88d629789585e1.pdf).
