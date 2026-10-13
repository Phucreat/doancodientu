# Rà soát vật lý — 21/09/2026

## Lỗi đã sửa

- Sát thương cũ chỉ nhìn mức tụt tốc giữa hai khung hình, không cần có va chạm thật. Thay bằng tiếp xúc từ bộ giải vật lý và vận tốc tương đối theo hướng va chạm. Phanh gấp, vận tốc chạy dọc mặt đường và rung gầm không được tính như đâm tường.
- Bỏ điều kiện một lần mất từ 60 điểm độ bền sẽ tự động phá hủy toàn bộ xe. Xe chỉ bị phá hủy khi độ bền thực sự về 0.
- Mỗi lần tiếp xúc chỉ tính phần tăng của mức va chạm mạnh nhất; nhiều điểm tiếp xúc hoặc đứng tì vào tường không trừ lặp toàn bộ sát thương. Tiếp xúc nền và hộ lan được theo dõi riêng dù cùng một StaticBody3D.
- Bật báo cáo tiếp xúc và phát hiện va chạm liên tục cho cả ba xe người chơi. Cú đâm ngang và lùi cũng gây sát thương.
- Thay collider từng hộp đường chồng nhau bằng mặt đường nối liền ở cả hai bản đồ; nối lề/gờ thấp bằng tiết diện thoải.
- Sửa điểm nối đường đèo có cao độ nhảy gần 18 m. Các đoạn lên/xuống đèo hiện nối liên tục.
- Bổ sung collider cho nhà phố và hộ lan vốn chỉ có mesh. Nhà làng đã có collider; lỗi không mất độ bền ở đó thuộc bộ phát hiện sát thương cũ.
- Chỉ xe AI thực sự bị chạm mới nhận sát thương. Va chạm nhẹ không tự động phá hủy xe AI. Va chạm do xe AI/cảnh sát chủ động di chuyển cũng được báo về xe người chơi.
- Giữ phanh khi xe hỏng; ngăn hiệu ứng cháy tự bật lại khi xe đã chìm. Bỏ hệ số tăng lực lùi 1,6 lần; chặn giá trị chân ga/phanh/côn và chỉ số số truyền ngoài phạm vi.
- Không áp lực ép khí động học khi xe đang rơi hoặc lật ngửa.
- Vùng nước chỉ theo dõi lớp phương tiện, tránh theo dõi các khối tĩnh và lỗi gỡ kết nối khi đóng bản đồ.

## Kiểm chứng

`simracing_game_native/src/test_physics_regressions.gd` dùng VehicleBody3D và collider thật, không chỉ gọi trực tiếp hàm trừ độ bền. Các kịch bản chính:

| Kịch bản | Độ bền quan sát được |
|---|---:|
| Gờ cao 12 cm, vận tốc khởi đầu 40 km/h | 100% |
| Phanh gấp từ 100 km/h | 100% |
| Đâm tường từ 20 km/h | Khoảng 99% |
| Đâm tường/nhà làng từ 50 km/h | Khoảng 79% |
| Đâm tường từ 100 km/h | 0% |
| Xe khác đứng cạnh điểm va chạm, không bị chạm | 100% |

Đã kiểm tra Ferrari, Mercedes và Bugatti; va chạm ngang/lùi, tiếp đất mạnh, cứu hộ, phanh xe hỏng, xe AI đâm từ phía sau và ảnh hưởng của tần số vật lý 60/120 Hz. Các con số là kết quả cân chỉnh gameplay trong kịch bản thử, không phải dự đoán an toàn của xe ngoài đời.

`src/test_road_mastery.gd` kiểm tra hai bản đồ, bề mặt liên tục, collider nhà, độ dốc không đột biến và tích hợp nhiệm vụ. `src/test_traffic_lanes.gd` kiểm tra làn xe, hướng xuất phát và phanh trước chướng ngại.

Chạy bộ kiểm thử chính từ thư mục dự án:

```powershell
.\tools\Godot_v4.3-stable_win64_console.exe --path simracing_game_native --script res://src/test_physics_regressions.gd --audio-driver Dummy
# Thêm -- --60hz để thử tại 60 Hz.
```

Mở bản đóng gói bằng `Chay_Ban_Moi.bat`. Cần đóng phiên game cũ và mở lại để nạp bản sửa.
