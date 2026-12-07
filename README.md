# SimRacing — README bàn giao

Repo nhóm: https://github.com/Phucreat/doancodientu.
Xem [hướng dẫn clone, tạo nhánh và Pull Request](CONTRIBUTING.md) trước khi làm việc.

Ngày cập nhật: **10/10/2026**. Source chính: **Godot 4.3 stable**, phiên bản
**0.3.5-landscape**, Windows x64, Forward+, vật lý 120 Hz.

Dự án gồm game mô phỏng lái xe và bộ điều khiển ESP32-S3/W5500, kết nối màn hình
ESP32-WROOM32 qua UART. Game có Career, Time Trial/Quick Race, Free Drive,
hai tuyến đèo/ven biển, traffic, thời tiết, lưu tiến trình và hiệu chỉnh rig.
Chất lượng hình ảnh/vật lý còn đang phát triển; xem mục công việc tiếp theo.

## 1. Tiếp nhận và chạy lần đầu

1. Nhận toàn bộ source, đặc biệt `simracing_game_native/assets/models/*.glb`.
   Nếu clone Git, cài Git LFS rồi chạy `git lfs install` và `git lfs pull`;
   `.gitattributes` dùng LFS cho model. File GLB phải là dữ liệu thật, không phải
   file văn bản chứa LFS pointer. Nếu remote thiếu model, lấy từ người bàn giao.
2. Dùng **Godot 4.3 stable Windows x64**. Thư mục local hiện có engine trong
   `tools`; EXE không được Git theo dõi. Trên máy mới giải nén cả
   `Godot_v4.3-stable_win64.exe` và `Godot_v4.3-stable_win64_console.exe` vào `tools/`.
3. Mở `simracing_game_native/project.godot` bằng editor và chờ import tài nguyên,
   hoặc chạy lệnh import dưới đây. Cache `.godot/` tự tạo, không cần bàn giao.
4. Nhấp `Chay_Game.bat` để chạy source; nhấn F6/F5 trong editor theo nhu cầu.
   F5 chạy scene chính `src/ui/main_menu.tscn`. Cần rig để lái xe; chưa có rig game giữ phanh.

Chạy PowerShell tại thư mục gốc dự án (không phụ thuộc ổ D:):

```powershell
& .\tools\Godot_v4.3-stable_win64_console.exe --headless --path .\simracing_game_native --editor --import
.\Chay_Game.bat
```

Không cần Node.js/server web. Python chỉ cần cho công cụ phụ trợ, không cần để chạy game.
Không tự mở/lưu dự án bằng Godot mới hơn trước khi kiểm chứng migration.

## 2. Cấu trúc và điểm bắt đầu đọc code

| Đường dẫn | Vai trò |
|---|---|
| `simracing_game_native/project.godot` | Scene khởi động, autoload, renderer, physics tick |
| `simracing_game_native/src/core/` | Trạng thái game, UDP, career, lưu dữ liệu, ghost, thời tiết, cấu hình rig |
| `simracing_game_native/src/vehicles/` | `car_base.gd`: vật lý/động cơ/hộp số/FFB; cockpit, phụ kiện và sát thương |
| `simracing_game_native/src/tracks/` | Hai bản đồ, mặt đường, terrain, cảnh quan và shader |
| `simracing_game_native/src/traffic/` | Xe giao thông, theo làn/theo xe và logic cảnh sát |
| `simracing_game_native/src/ui/`, `src/camera/` | Menu, HUD, career, calibration và camera |
| `simracing_game_native/src/test_*.gd` | Kiểm thử; giữ để bảo trì, được loại khỏi gói export |
| `simracing_game_native/assets/models/` | Model GLB dùng trực tiếp trong game |
| `firmware-Arduino IDE/` | Hai sketch chính, cấu hình, protocol và test C++ |
| `software-unity/` | Submodule: bản game Unity 6 (Software), repo riêng, xem mục 9 |
| `tools/` | Build, regression, giả lập/thu UDP và chuyển model CAD |
| `mechanical/`, `pcb/` | Thiết kế cơ khí, file in 3D/CAD, Gerber PCB; giữ cho nhóm phần cứng |
| `ASSET_INBOX/` | Nơi nhận asset gốc và yêu cầu bổ sung tài sản, chưa phải asset runtime |
| `docs/history/` | Ghi chú phát hành và kế hoạch cũ theo mốc |
| `docs/ENGINE_UPGRADE_PLAN.md` | Đề xuất nâng engine, chưa triển khai |
| `reports/`, `báo cáo/` | Bằng chứng QA, báo cáo và concept của nhóm |
| `build/SimRacingRig-0.3.5-hardware-only/` | Gói chạy local hiện tại, có thể tạo lại |

Luồng chính: `main_menu` → chọn xe/chế độ/tuyến → scene đường đua → `car_base`.
`network_manager.gd` nhận input lái từ rig; game tính chuyển động/telemetry
và gửi feedback về S3. Autoload gồm `GameManager`, `ProgressionManager`,
`GhostManager`, `RigSettings`. Khi sửa protocol, đọc đồng thời
`src/core/network_manager.gd` và hai file `RigProtocol.h` của firmware.

## 3. Lái bằng phần cứng, bàn phím chỉ hỗ trợ

Game chỉ nhận vô lăng, ga/phanh/côn, cần số, IGNITION/START và phụ kiện từ rig.
Không có lái bằng WASD, mũi tên, C, Enter, 0–5/R, M hoặc fallback F10.
Chưa có rig/mất rig: xe giữ phanh. Về N, nhả ga, giữ phanh, nhả START và nhấn F9 để nhận rig.
Sau đó bật IGNITION, START, đạp côn, số 1, nhả phanh/côn và tăng ga.

| Phím hỗ trợ | Chức năng |
|---|---|
| F1–F4 / V | Camera |
| F5–F7 | Đổi xe |
| F8 / F11 | Telemetry / hướng dẫn |
| F9 | Xác nhận rig khi đủ điều kiện |
| Esc / F12 | Pause/menu / chụp ảnh |
| Backspace | Cứu hộ khi dừng |
| Space | Cứu hộ xe hỏng/hết xăng khi dừng |

Xem [hướng dẫn thao tác phần cứng chi tiết](docs/HUONG_DAN_PHAN_CUNG.md).

## 4. Đóng gói và chạy bản EXE

Một đường build chính: `tools/build_rig_game.ps1`. Script import tài nguyên,
xuất PCK từ source, ghép runtime và tạo `build_manifest.json` chứa hash source/PCK/EXE.
Không còn phụ thuộc vào bản build cũ `build/SimRacing.exe`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\build_rig_game.ps1
.\Chay_Game_Voi_Phan_Cung.bat
```

Hoặc nhấp `Dong_Goi_Game.bat`. Kết quả mặc định:
`build/SimRacingRig-0.3.5-hardware-only/SimRacingRig.exe` và `SimRacingRig.pck`; luôn chép cả hai.
Tên launcher phần cứng không bắt buộc phải có rig để mở game.

Script cần `tools/export_templates/windows_release_x86_64.exe` từ Godot 4.3 stable.
Bản local giữ runtime của gói đã có; trên máy clone mới lấy file này từ bộ export
templates Godot 4.3. Xem [hướng dẫn runtime](tools/export_templates/README.md).
Nếu xuất bằng editor, cài export templates 4.3 trong editor và dùng preset
`Windows Desktop`. Khi nâng phiên bản, đồng bộ `project.godot`, preset, script
build và đường dẫn trong launcher phần cứng.

## 5. Firmware và kết nối thiết bị

Đọc [README firmware](firmware-Arduino%20IDE/README.md) trước khi nạp: có pinout,
cấu hình màn hình, điều kiện ARM/STOP, timeout và quy trình thử thiết bị.

- Sketch chính: `ControlBoxS3/ControlBoxS3.ino` và `TouchscreenWroom/TouchscreenWroom.ino`.
- Core đã dùng: ESP32 **3.3.11**; Ethernet **2.0.2**, TFT_eSPI **2.5.43**,
  XPT2046_Touchscreen **1.4**. Cấu hình TFT nằm trong `config/`.
- Mặc định S3 `192.168.1.150/24`, PC `192.168.1.100/24`, UDP **9999**.
- Input V2 **28 byte**, feedback **16 byte**, little-endian; số **6 = R**.
- Giữ hai bản `RigProtocol.h` giống nhau. Sửa UART protocol phải cập nhật cả hai board.
- `manhinhcamung.ino` là mẫu màn hình gốc để đối chiếu, không phải sketch triển khai chính.

Firmware có tài liệu kiểm chứng riêng; các kết quả phần mềm không thay thế nghiệm
thu phần cứng. Giữ quy trình thử FFB mức thấp, xác nhận chiều motor và mất kết nối
như README firmware. Không bật lực chỉ vì game đã chạy được.

## 6. Kiểm thử và chẩn đoán

Khi đã cắm Ethernet nhưng xe không nhận thao tác, xem
[hướng dẫn phần cứng và kết quả debug](docs/HUONG_DAN_PHAN_CUNG.md).
Công cụ `tools/diagnose_rig.ps1` thu UDP thụ động, không cần Python; đóng game trước khi chạy.

Regression chính (10 suite, có mở cửa sổ renderer; đóng game đang chạy trước):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\verify_foundation.ps1 -ReportDirectory reports/handover_regression
```

Các test chạy tuần tự vì có fixture UDP chung; kết quả JSON/log ở thư mục report.
Kiểm nhanh protocol không cần giao diện:

```powershell
& .\tools\Godot_v4.3-stable_win64_console.exe --headless --path .\simracing_game_native --script res://src/test_rig_protocol.gd -- --rig-test-port=19999
```

`tools/verify_rig.ps1` biên dịch cả firmware, test C++ và test Godot. Script nhận
tham số `-ArduinoCli`, `-CppCompiler` nếu đường cài công cụ khác mặc định. Cài core/
thư viện theo README firmware trước khi chạy. Không tự nạp board.

Python 3 trên PATH dùng cho hai công cụ UDP (thư viện chuẩn):

```powershell
# Game đang ở scene lái, rig thật đã ngắt kết nối:
python tools/rig_udp_smoke.py --duration 15
# Đóng game trước khi thu vì công cụ này giữ cổng 9999:
python tools/capture_rig_input.py --seconds 10
```

Test render/ảnh cần GPU thật; dummy renderer headless có thể báo mesh, không dùng
kết quả headless để kết luận chất lượng đồ họa. Bằng chứng cũ gần nhất:
[QA 0.3.5](reports/art_0_3_5/QA_SUMMARY.md). Kết quả lần dọn source:
[biên bản bàn giao](docs/HANDOVER_CLEANUP.md).

## 7. Dữ liệu, asset và đóng gói bàn giao

Save nằm tại `user://` của Godot, trên Windows mặc định dưới
`%APPDATA%\Godot\app_userdata\Simracing Pro 3D - Road Mastery\`:
`simracing_profile_v1.save`, `simracing_ghosts_v1.save`, `rig_settings_v1.save`.
Sao lưu trước khi thử reset; calibration là theo từng bộ phần cứng.

Không xóa CAD trong `mechanical/`: có thiết kế phần cứng và nguồn model Audi.
Chuyển lại Audi cần Python + NumPy:

```powershell
python tools/prepare_traffic_cad.py mechanical/audi-a4-avant-21-1.snapshot.1.zip simracing_game_native/assets/models/audi_a4_traffic.glb --reverse --grid 0.04
```

Model Audi hiện dùng vật liệu thay thế vì nguồn OBJ thiếu MTL/texture.
`audi_a4_traffic.report.json` ghi thông tin chuyển đổi. Cần kiểm kê giấy phép asset
trước khi phân phối sản phẩm.

Git ignore EXE, build, cache, video và ZIP CAD. **Clone Git không đồng nghĩa nhận đủ
bộ bàn giao local**: chuyển riêng engine/runtime, ZIP CAD gốc, video demo nếu cần,
và xác nhận người nhận có đủ GLB. Các file source mới chưa commit cũng phải được
đưa vào lần bàn giao; kiểm tra `git status --short` trước khi commit/push hoặc zip.
`.cleanup-backup/` chỉ để phục hồi code cũ trên máy này, không cần cho game.

## 8. Việc thành viên tiếp theo cần làm

1. Chạy source và regression trên máy nhận; kiểm tra menu, hai map, bàn phím,
   Career và gói EXE. Chốt cấu hình máy mục tiêu, đo FPS/frame time thực tế.
2. Thử rig thật theo README firmware: pedal/côn/số, UART, mất gói/reconnect,
   hiệu chỉnh và FFB. Chưa có xác nhận đầy đủ phần cứng trong lần bàn giao này.
3. Tiếp tục chất lượng cockpit/terrain/cây/nhà và ánh sáng đêm. QA hiện tại ghi
   nhận cảnh còn đơn giản, chưa có benchmark máy tối thiểu hoặc chạy rig dài hạn.
4. Nếu nâng engine/physics, làm theo [kế hoạch nâng cấp](docs/ENGINE_UPGRADE_PLAN.md)
   trên nhánh riêng, giữ bản 4.3 làm đối chứng. Kế hoạch chưa phải tính năng đã làm.
5. Bổ sung nguồn/giấy phép asset, quản lý file lớn và quy trình phát hành thống nhất.

Lịch sử trong `docs/history/`, `reports/` và `báo cáo/` có thể nhắc tên build/đường dẫn
đã bỏ. README này là điểm bắt đầu hiện tại; code/config là căn cứ khi có khác biệt.

## 9. Phần Software bản Unity (`software-unity/`)

<p align="center">
  <img src="docs/images/unity-main-menu.jpg" alt="Menu chính bản Unity" width="80%">
</p>

`software-unity/` là **git submodule** trỏ tới repo
`nguyenhoangkhanh19082005-collab/Unity3D-SimRacing`. Đây là bản game viết lại bằng
**Unity 6000.6.5f1**, dùng cùng giao thức rig (input 28 byte, feedback 16 byte,
UDP 9999, S3 `192.168.1.150`, PC `192.168.1.100`). Không gộp file vào repo nhóm
vì project có khoảng 1,9 GB asset Git LFS (gói đường đua và mesh), cộng bản build
Windows đã đóng gói sẵn.

Repo Unity là **private**: chủ repo mời tài khoản GitHub của thành viên làm
collaborator trước. Clone repo nhóm không tự tải submodule; ai cần mới chạy:

```powershell
git lfs install
git submodule update --init software-unity
cd software-unity
git lfs pull
```

- Chạy ngay không cần Unity: `software-unity/SimRacing-Windows/SimRacing.exe`
  hoặc `Chay_SimRacing_Unity.bat`.
- Mở source: `Mo_Du_An_Unity.bat` (Unity Hub, bản 6000.6.5f1).
- Cấu hình mạng buồng lái: `Thiet_Lap_Mang_Buong_Lai.bat` (chạy quyền admin).
- Hướng dẫn: `README.md`, `HUONG_DAN_BUONG_LAI.md`, `VERIFICATION.md` trong submodule.
- Kiểm thử tự động: `SimRacing.exe --verify` ghi kết quả vào `Verification/`.

Sửa game Unity thì commit/push trong repo Unity, sau đó cập nhật con trỏ submodule
ở repo nhóm bằng một nhánh + Pull Request như mục CONTRIBUTING:

```powershell
cd software-unity; git pull; cd ..
git add software-unity
git commit -m "Update Unity software"
```
