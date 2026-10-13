# 0.3.5 — Nâng cấp hình ảnh cảnh quan

Bản này thay đổi hình ảnh trong renderer Godot hiện tại, không thay engine và không phải cam kết đạt chất lượng Asphalt/AAA.

- Tán cây cầu/nón được thay bằng cụm lá 3D có khe hở và biến thiên màu. Geometry dùng chung giữa các cây để hạn chế tăng bộ nhớ; collider thân cây giữ nguyên.
- Mặt đất/lề đường đua đồi dùng vật liệu theo tọa độ thế giới, có vùng cỏ/đất và chi tiết giảm dần theo khoảng cách.
- Mặt tiền nhà có vùng cửa kính, khung và độ nhám khác tường; không đổi collider nhà.
- Thêm các lớp địa hình núi xa quanh đường đua đồi, có collider. Bản đồ biển giữ không gian biển.
- Ánh sáng ban ngày ấm hơn, bóng dài hơn; hiệu chỉnh tương phản/màu vừa phải, glow nhẹ trên Forward+. Mưa và đêm vẫn dùng cấu hình riêng.

Ảnh so sánh cùng góc máy ở `reports/art_0_3_5/before` và `after`. Chụp trên cả hai bản đồ với clear/rain/night. Đây là ảnh renderer thật, không phải ảnh quảng cáo tạo bằng AI. Xe trong fixture bị đóng băng ở vị trí spawn để so sánh vật liệu nên không dùng ảnh này để kết luận độ tiếp xúc bánh xe khi lái.

Giới hạn: nhà/cảnh quan vẫn là tài sản procedural, chưa có bộ texture quét thực tế; nội thất và vật liệu CAD chưa được làm lại đầy đủ. Chưa chứng minh hiệu năng ổn định trên cấu hình tối thiểu hay chất lượng phát hành thương mại. Cần tiếp tục thay tài sản và thiết kế cảnh, không chỉ tăng màu và hiệu ứng.

Chạy `Chay_Ban_Moi.bat` sau khi cập nhật launcher để mở `build/SimRacingRig-0.3.5/SimRacingRig.exe`. Bản 0.3.4 được giữ lại.
