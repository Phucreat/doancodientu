# Biên bản dọn source và bàn giao — 10/10/2026

## Phạm vi

Giữ Godot 4.3 / 0.3.5-landscape, hai firmware chính, test, model runtime,
CAD/cơ khí, PCB, asset inbox và báo cáo của nhóm. Các thay đổi gameplay và
firmware có sẵn trước lần dọn được giữ nguyên; không reset Git hoặc commit tự động.

Đã gỡ khỏi cây làm việc:

- `simracing_game_3d/`: bản web cũ, firmware sample khác quy ước số và node_modules.
- `run_simracing_python.bat`: trỏ tới source không tồn tại.
- `tools/launcher.py`, `build_launcher.py`, `updater_config.json`: launcher thử,
  cấu hình URL mẫu và script build placeholder.
- `inspect_models.py`: đoạn kiểm tra một lần với đường dẫn cố định.
- `tools/build_road_mastery.ps1`, `Chay_Ban_Moi.bat`: đường build/launcher trùng.
- Các build cũ RoadMastery, SimRacing, SimRacingRig không phiên bản, 0.3.3, 0.3.4;
  firmware build/ZIP sinh tự động; launcher EXE cũ và cấu hình updater mẫu.
- `tools/godot.exe` trùng SHA256 với console engine; cache tools, dữ liệu IDE,
  ảnh test sinh tự động trong project, log và file tải dở `.crdownload`.

Tài liệu release/kế hoạch cũ được chuyển sang `docs/history/`; kế hoạch nâng engine
ở `docs/ENGINE_UPGRADE_PLAN.md`. Báo cáo/QA cũ được giữ làm bằng chứng theo mốc,
có thể còn đường dẫn lịch sử. README gốc và README game/báo cáo đã được thống nhất.

Script chạy dùng đường dẫn tương đối. Build chính tự import và xuất PCK từ source;
runtime được giữ riêng trong `tools/export_templates/` nên không cần build cũ.
`verify_rig.ps1` cho phép truyền đường dẫn Arduino CLI/compiler trên máy nhận.
Không thay đổi logic gameplay hoặc giao thức firmware trong lần dọn này.

## Phục hồi code cũ nếu cần

Bản sao local: `.cleanup-backup/legacy-before-handover-2026-10-10.zip`, **32 file**,
bao gồm source web/firmware sample tại thời điểm dọn (cả thay đổi chưa commit),
launcher cũ và các file README/script trước khi sửa. Không chứa node_modules,
cache, build cũ hoặc ảnh test tự sinh.

SHA256: `5503E773BC9FFF8A5C91739CB09A9BB5DA9010271D3BE9518601594B53D62F51`.

Giải nén vào thư mục riêng để đối chiếu; không ghi đè source đang phát triển.
Archive bị Git ignore và không cần chuyển cho người chỉ tiếp tục bản hiện tại.

## Kiểm chứng sau dọn

- Build `tools/build_rig_game.ps1`: thành công; import + export PCK mới.
- Hash các file source trong manifest của build: khớp.
- Parse các script PowerShell: đạt. `git diff --check`: không có lỗi whitespace.
- Regression bằng renderer thật: **10/10 suite đạt**, xem
  [test_results.json](../reports/handover_regression/test_results.json).
- Kiểm tra gói EXE: xem
  [package_smoke.json](../reports/handover_cleanup/package_smoke.json).
  Đây là smoke headless của menu/hai map, không phải nghiệm thu hình ảnh.
- Không biên dịch/nạp lại firmware, không thử rig/motor thật trong lần dọn này.
- Máy chạy kiểm chứng không có lệnh `python` trên PATH; công cụ Python phụ trợ
  chưa được chạy lại, người nhận cài Python nếu cần dùng.

Lần build đầu bị sandbox chặn ghi cache Godot trong AppData; đã chạy lại với
quyền được cấp và thành công. Smoke EXE dùng `Start-Process -Wait` để lấy mã thoát
thực tế vì EXE Windows không chờ kết thúc khi gọi trực tiếp từ PowerShell.

Smoke đóng gói: **3/3 scene thoát mã 0**, không có lỗi script/parse hoặc thiếu
resource. Headless vẫn ghi lỗi mesh `Parameter "m" is null` của dummy renderer
trong `.err`; kết quả smoke chỉ xác nhận khởi động/nạp scene, không phải không có
mọi loại thông báo ERROR. Regression phía trên dùng renderer thật và đạt đủ 10 suite.
