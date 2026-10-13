# Road Mastery 0.3.1 — Surface & Weather

Ngày 03/10/2026. Chạy Chay_Ban_Moi.bat hoặc Chay_Game_Voi_Phan_Cung.bat.

Đã lập trình:
- Mesh mặt đường liên tục trên cả hai bản đồ, đồng bộ các đỉnh mép với mặt đường vật lý; bỏ hàng trăm hộp vẽ mặt đường chồng lấn.
- Shader nhựa đường theo tọa độ thế giới, chi tiết hạt giảm dần ở xa để hạn chế nhấp nháy. Khi mưa: màu tối hơn, độ nhám biến đổi theo từng vùng; khô/ướt chuyển dần.
- Trời mưa/sương/đêm đồng bộ màu nền trời, sương và phản xạ môi trường. SSR/SSAO chỉ bật với Forward+; Compatibility dùng phản xạ nền trời. Giữ sky do cảnh quản lý để tránh lỗi giải phóng texture khi nhân bản sky trong Godot 4.3 Compatibility.
- Khoảng dựng bóng mặt trời giảm từ 650 m xuống 180 m, dùng bốn vùng bóng và trộn biên để ưu tiên chi tiết gần xe.
- Giữ vật liệu đã gán trên mesh/surface và các bản đồ PBR có sẵn; fallback không còn nhận nhầm wheel_rim là lốp. Không thay đại trà các vật liệu đã được tác giả thiết kế.
- C/Space giữ nhiệm vụ đạp côn. Đổi camera tuần tự chuyển sang V; F1–F4 giữ nguyên.

Đây là nâng cấp nền tảng hiển thị, chưa phải bộ tài sản môi trường hoàn chỉnh. Cây/nhà procedural hiện có vẫn đơn giản; xe CAD thiếu UV/vật liệu/nội thất cần xử lý theo từng mẫu. Hiệu ứng đường ướt ở bản này là hình ảnh, chưa mô phỏng màng nước/aquaplaning. Không thay công suất motor hay firmware.

Ảnh render và log thực: reports/surface_0_3_1. Không coi ảnh tĩnh hoặc smoke ngắn là xác nhận FPS hay hoàn tất kiểm thử rig thật.
