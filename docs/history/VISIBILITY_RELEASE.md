# 0.3.2 — Sửa lỗi che tầm nhìn

Lỗi chính được tái hiện từ phản ánh của người dùng: model Bugatti nhập sai đơn vị, hiển thị rộng hơn 1 km và cao khoảng 291 m trong luồng giao thông, trong khi collider vẫn cỡ ô tô. Thân xe khổng lồ che cả kính trước và gương. Các bài kiểm thử trước chưa ép xuất hiện đủ mọi loại xe nên bỏ sót lỗi này.

## Thay đổi

- Chuẩn hóa kích thước và tâm model Bugatti cho xe người chơi và AI: dài 4,65 m, rộng khoảng 2,19 m, cao 1,19 m.
- Camera buồng lái bám vị trí ghế, không trễ xuyên thân xe khi di chuyển hoặc FPS thấp; các chế độ camera còn lại dùng hệ số nội suy không vượt quá 1.
- Đưa gạt mưa về mép dưới kính khi tắt; bỏ hai thanh trụ rời của nội thất tạm.
- Dựng lề và thành nền đường bằng các tam giác nối liên tục, bỏ các khối hộp chồng lên đường ở đoạn dốc.
- Bỏ lớp nhân màu làm nền quá tối; thay cỏ dạng hình chữ nhật không có texture bằng cụm thấp có chiếu sáng. Không hiện bảng quảng cáo, khán đài và ô hoa màu trong chế độ đường công cộng.
- Đặt cây, đá và nhà theo cao độ bề mặt thực tế thay vì dùng cao độ tim đường cho cả vùng ngoài lề.

## Kiểm chứng

Xem `reports/cockpit_0_3_2/QA_SUMMARY.md`, ảnh và log trong cùng thư mục. Bài kiểm thử hiển thị ép tạo đủ năm loại xe AI, kiểm tra ba model xe người chơi, camera ở tám vị trí và các mức thời gian khung hình tới 250 ms. Hồi quy bao gồm vật lý va chạm, giao thông và giao tiếp bộ lái.

Chạy bản đóng gói qua `Chay_Ban_Moi.bat` ở thư mục dự án. Phiên bản và mã băm nguồn nằm trong `build/SimRacingRig/build_manifest.json`.

## Phạm vi còn lại

Đây là bản sửa lỗi hình học và khả năng quan sát. Cây, nhà, nội thất vẫn là tài sản đơn giản; chưa đạt chất lượng đồ họa thương mại. Chưa xác nhận trải nghiệm dài hạn bằng bộ lái cơ khí thật. Kiểm thử giao thức dùng loopback, không kích hoạt động cơ phần cứng.
