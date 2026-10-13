# Road Mastery 0.3.0 — Foundation

Bản dành cho kiểm thử nội bộ của gói game + rig. Chạy `Chay_Game_Voi_Phan_Cung.bat`, hoặc `build/SimRacingRig/SimRacingRig.exe`. EXE phải nằm cạnh PCK.

## Thay đổi

- R chỉ vào số lùi. Backspace cứu hộ khi vận tốc thực của xe dưới khoảng 5 km/h; không thể nhảy về điểm đầu khi đang phóng nhanh. H bấm còi; F11 mở trợ giúp.
- Rig trong màn lái yêu cầu xác nhận khi kết nối: dừng xe dưới 1 km/h, nhả ga, về N, giữ phanh trên 50%, thả nút đề rồi nhấn F9. Sau đó bật khóa và đề như bình thường.
- Mất rig quá 250 ms: khóa ga, giữ phanh, về N và gửi lực/rung bằng 0. Gói tin nối lại không tự mở điều khiển. Nối lại và làm thao tác F9; hoặc khi không còn rig, dừng xe, nhả W/S, nhấn F10 để chuyển bàn phím ở số N. Gài số để tiếp tục.
- Chuyển cửa sổ hoặc tạm dừng khi dùng rig cũng khóa điều khiển; khi quay lại cần xác nhận F9. FFB gửi 0 trong khi pause và khi thoát scene. Watchdog firmware vẫn cần kiểm thử thực trên rig.
- Hai bản đồ yêu cầu đi qua các checkpoint theo thứ tự và đúng chiều trước khi qua vạch đích. Cứu hộ hoặc dịch chuyển bất thường xóa tiến độ checkpoint. Không còn nhận vòng chỉ vì chạy trên 200 m.
- Hồ sơ Career và cấu hình rig dùng ghi tệp tạm và một bản lưu trước (`.bak`). Tệp hỏng được phục hồi từ bản hợp lệ. Dữ liệu sai kiểu hoặc giá trị ngoài miền bị từ chối; lỗi lưu được hiện trên UI tương ứng.
- Có `build_manifest.json` ghi phiên bản và SHA-256 của gói/mã để hỗ trợ chẩn đoán đúng bản.

## Giới hạn nghiệm thu

Kiểm thử phần mềm và UDP loopback không thay thế kiểm thử motor/rig thật. Bản này chưa thay toàn bộ đồ họa CAD/PBR, chưa hoàn tất installer, quyền tài sản, cân chỉnh xe bằng dữ liệu thực hay pilot khách hàng. Các việc đó nằm trong UPDATE_PLAN.md.

Kiểm thử: `tools/verify_foundation.ps1`; kết quả tại `reports/foundation_0_3/test_results.json`. Đóng gói: `tools/build_rig_game.ps1`.
