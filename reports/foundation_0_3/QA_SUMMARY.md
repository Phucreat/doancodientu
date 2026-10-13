# Nghiệm thu kỹ thuật — Foundation 0.3.0

Ngày: 30/09/2026. Phạm vi: cập nhật nền tảng cho game bán kèm rig riêng.

## Kết quả thực chạy

- 8/8 bộ hồi quy đạt: Foundation, checkpoint trên bản đồ thật, giao thức UDP, động cơ rig, phụ kiện rig, vật lý va chạm, phân làn và bám xe AI. Chi tiết: `test_results.json` và log cùng thư mục.
- Foundation: 46 kiểm tra, 0 thất bại. Kiểm tra số lùi không cứu hộ; cấm cứu hộ lúc chạy; timeout giữ phanh dù W đang giữ; ga rig đang đạp không mở khóa; xác nhận khi dừng và N/phanh; trượt ngang; focus; pause; FFB zero qua UDP loopback; phục hồi tệp hỏng và báo lỗi ghi.
- Checkpoint: 240 điểm ven biển và 320 điểm đèo. Đi liên tục theo toàn bộ đường giữa nhận đúng một vòng; vòng nhỏ 250 m không được công nhận. Đây là kiểm thử logic bằng vị trí xe, không phải tự lái vòng đua bằng mô phỏng lốp.
- Bộ vật lý hiện có vẫn đạt, gồm qua gờ thấp, đâm tường/nhà, va chạm xe thật và không trừ máu xe chỉ ở gần. Log chứa số đo từng ca.
- EXE/PCK đóng gói chạy thành công menu, ven biển và đèo; exit code 0, không có SCRIPT ERROR/ERROR. Chi tiết: `package_smoke.json` và `package_*.log`.
- Hồi quy dùng Godot 4.3, OpenGL Compatibility; kiểm tra EXE dùng Vulkan Forward+ mặc định, NVIDIA RTX A2000 Laptop GPU. Smoke 240 frame mỗi cảnh không phải đo hiệu năng hoặc chạy bền.

## Cảnh báo và phạm vi chưa xác nhận

- Một số lần thoát vẫn có cảnh báo `ObjectDB instances leaked at exit`, kể cả menu bản đóng gói. Chưa xác định đầy đủ nguồn tài nguyên còn giữ; cần theo dõi và xử lý trước release candidate. Không có lỗi script tương ứng trong smoke.
- Cảnh báo SSR/SSAO trong Compatibility là do bộ test dùng backend này. Smoke gói dùng Forward+.
- Cảnh báo không ghi được hồ sơ trong Foundation là ca thử đường dẫn không tồn tại, được kiểm tra rằng UI có trạng thái lỗi. Không ghi đè hồ sơ khách hàng: bài test lưu dùng thư mục riêng và dọn sau kiểm thử.
- Chưa kiểm thử hardware-in-loop, motor lực, dừng khẩn, mất nguồn giữa ghi thật, chơi thủ công toàn luồng, soak test hoặc hiệu năng 60 FPS. Không suy diễn các kiểm tra phần mềm thành chứng nhận an toàn hay sẵn sàng bán rộng.
- Bản này bảo vệ dữ liệu Career và cấu hình rig; định dạng/lưu ghost vẫn thuộc đợt hoàn thiện dữ liệu tiếp theo.

## Quyết định

Đủ bàn giao cập nhật Foundation để kiểm thử nội bộ tiếp. Chưa đạt điều kiện thương mại hóa rộng. Các đợt chất lượng lái, đồ họa chuẩn, onboarding và release/pilot tiếp tục theo `../../UPDATE_PLAN.md`.

Gói: `../../build/SimRacingRig/SimRacingRig.exe` và PCK cùng thư mục. Manifest chứa SHA-256 để đối chiếu chính xác nguồn và gói đã xuất.
