# Road Mastery — kế hoạch cập nhật cho game bán kèm rig

Ngày: 30/09/2026. Mục tiêu: một bộ mô phỏng có thể lắp đặt, sử dụng và hỗ trợ ổn định.
Đánh giá BA/QA chi tiết: reports/commercial_readiness_2026-09-29/BA_QA_COMMERCIAL_PLAN.md.

## 1. Foundation 0.3 — đang triển khai trong đợt này

- Điều khiển: tách số lùi và cứu hộ; tách còi và trợ giúp; cứu hộ chỉ khi xe gần dừng.
- Rig: mất gói phải giữ phanh, ngắt ga và FFB; nối lại không tự chạy; xác nhận với ga nhả, số N, phanh giữ, xe dừng. Hiện thông báo thường trực.
- Đua: checkpoint đúng thứ tự trên cả hai bản đồ; cấm hoàn thành vòng bằng chạy vòng nhỏ qua vạch; cứu hộ xóa tiến độ checkpoint.
- Dữ liệu: xác thực schema hồ sơ/cấu hình, ghi tệp tạm, giữ bản trước, khôi phục dự phòng; phản ánh lỗi lưu.
- Bàn giao: kiểm thử hồi quy, bản Windows kèm mã phiên bản và manifest để truy lại đúng build.

Điều kiện nghiệm thu: các ca lỗi BA/QA có kiểm thử chống tái phát; các bộ kiểm thử vật lý/giao thông/giao thức đang có vẫn đạt; smoke bản đóng gói.

## 2. Driving quality — đợt kế tiếp

Đo phanh, bám đường, chuyển tải, va chạm sườn và gầm ở 30/60/120 FPS. Chuẩn hóa kích thước, trọng tâm, bánh xe và collider theo từng xe. Hoàn thiện AI nhường đường, giữ khoảng cách, vượt xe và tránh người chơi. Tiêu chí: không spawn trong vùng phanh, không đâm ngược làn, các lỗi vật lý đã báo có kịch bản tái lập. Ghi telemetry phục vụ cân chỉnh, không coi mô phỏng hiện tại là kiểm định thực tế.

## 3. Visual vertical slice

Chọn một xe CAD có quyền phân phối, một cockpit và một đoạn đường làm chuẩn chất lượng. Xử lý UV, normal, PBR, LOD, kính, đèn, bánh quay và nội thất. Cân lại ánh sáng, tông màu, mặt đường, cây/nhà, âm thanh động cơ/lốp. Đo frame time trên PC bán kèm trước khi nhân rộng. Tiêu chí: góc nhìn buồng lái đọc rõ, không cháy sáng, không xuyên mesh; mục tiêu 60 FPS 1080p theo cấu hình chốt, cần số đo p95/p99.

## 4. Trải nghiệm sản phẩm

Wizard lắp rig và calibration, kiểm tra pedal/encoder, bài học có phản hồi cụ thể; tám bài học, Free Drive và Time Trial. Thiết lập đồ họa/âm thanh/phím, tạm dừng và tiếp tục rõ ràng; chẩn đoán hỗ trợ; lưu/khôi phục kiểm chứng qua nâng cấp phiên bản.

## 5. Release candidate và pilot

Installer, manifest tài sản/bản quyền, rollback, log chẩn đoán; kiểm thử cài mới và nâng cấp, ngắt nguồn, USB/Ethernet, focus, chạy bền và nhiệt trên đúng rig. HIL phải xác nhận watchdog, giới hạn lực và dừng khẩn thực. Pilot có giám sát 10–20 người; xử lý lỗi P0/P1 trước bán rộng.

Ước lượng cho studio: 12–16 tuần cộng dự phòng, với 2 lập trình viên game, 1 artist, 1 QA và hỗ trợ firmware/BA bán thời gian. Đây là khung nguồn lực, không phải cam kết toàn bộ hoàn tất trong một lượt lập trình. Bản Foundation không đồng nghĩa đã đủ điều kiện thương mại hóa.
