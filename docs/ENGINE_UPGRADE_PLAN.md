# Đề xuất nền tảng đồ họa và vật lý

Ngày nghiên cứu: 05/10/2026. Trạng thái: đã khảo sát mã cấu hình và tài liệu chính thức; chưa cài addon, chưa nâng runtime, chưa xác nhận tương thích bằng chạy thử. Game hiện là Godot 4.3 Forward+, phiên bản 0.3.5-landscape, physics 120 Hz. Tài sản gốc nhận tại ASSET_INBOX.

## Lựa chọn nền tảng

Ưu tiên nâng nền Godot đang có. Đây là quyết định kỹ thuật cho dự án hiện tại nhằm giữ đường tích hợp ESP32-S3, điều khiển, giao diện và kiểm thử; không phải kết luận Godot có đồ họa tốt hơn mọi engine. Chưa có bằng chứng cần tự viết renderer hoặc chuyển toàn bộ sang engine khác. Nếu cảnh chuẩn vẫn không đạt chất lượng/hiệu năng yêu cầu sau tối ưu, thực hiện so sánh engine bằng cùng bộ tài sản trước khi quyết định chuyển.

| Thành phần | Đề xuất | Giới hạn và điều kiện |
|---|---|---|
| Engine/render | Thử Godot 4.6 Forward+ trong bản sao độc lập | Đọc migration guide; xác minh bản vá và export template khớp, không mở và ghi đè bản 4.3 bằng editor mới |
| Va chạm/rigid body | Jolt tích hợp Godot | Tích hợp từ 4.4; 4.6 dùng mặc định cho dự án 3D mới. Dự án nâng cấp phải chọn và kiểm tra thực tế; không suy ra đã tự đổi physics |
| Địa hình | Terrain3D | Tài liệu 1.0.2 hỗ trợ Godot 4.4–4.6; nếu giữ 4.3 dùng dòng 1.0.0 phù hợp. Chốt bản phát hành, license và native binary trước khi đưa vào build |
| Dựng đường | Godot Road Generator, ứng viên phụ trợ | MIT; kiểm tra bản addon với engine đã chọn. Không thay thế AI giao thông, tính điểm hay logic lane |
| Chiếu sáng/hiệu ứng | WorldEnvironment, ReflectionProbe, decal và particle của Godot | Chọn phản xạ/ánh sáng gián tiếp theo ngân sách; không bật mọi hiệu ứng ở mức cao nhất |
| Mô phỏng xe | Lớp xe riêng trên RigidBody3D sau nguyên mẫu kiểm chứng | VehicleBody3D hiện tại được giữ làm đối chứng; Jolt không tự cung cấp lốp, truyền động hay FFB đúng |

## Mỹ thuật cần thực hiện

1. Một tuyến đường ven biển có khu dân cư đồng bộ, tỷ lệ thật, lề đường và địa hình chuyển tiếp tự nhiên. Phối màu nắng ấm, trời xanh, cây xanh; không bù cảnh thiếu chi tiết bằng tăng saturation quá mức.
2. Chuẩn hóa PBR: sơn xe, cao su, kính, nhựa đường và tường phản ứng khác nhau với ánh sáng. Dùng HDRI/probe tạo phản chiếu, chống cháy sáng sơn xe và tối bệt cockpit.
3. Nắng/mây, bóng mềm và sương xa nhẹ. Đánh giá SSR, SSAO/SSIL hoặc GI theo cấu hình; cần phương án phản xạ thay thế khi SSR không thấy vật ngoài màn hình.
4. Mưa làm đổi độ nhám mặt đường, nước bắn theo bánh; bụi theo mặt đường, khói theo trượt lốp, tia lửa theo va chạm. Vết lốp/decal có giới hạn số lượng và thời gian tồn tại.
5. Cockpit dựa trên model thật, camera theo ghế, kính không che kín tầm nhìn, vô lăng/kim đồng hồ liên kết với trạng thái xe. Hiệu ứng tốc độ và rung có mức giảm/tắt cho người dùng bộ mô phỏng.

## Vật lý cần tách thành các phần có thể kiểm thử

- Lốp: tải pháp tuyến, trượt dọc/ngang, lực bám kết hợp, mặt khô/ướt/đất.
- Treo: hành trình, lò xo, giảm chấn và chống lật; thử gờ ở nhiều tốc độ, không biến tiếp xúc mặt đường thành va chạm tường.
- Truyền động: đường mô-men/RPM, côn, tỷ số truyền, vi sai, mất máy; chống đổi số/lùi gây xung lực vô lý.
- Va chạm: tốc độ tương đối theo pháp tuyến, khối lượng, loại vật; sát thương không cộng lại mỗi tick trong cùng một va chạm. Nhà/cây lớn đứng vững, vật nhẹ bật ra, xe tốc độ cao không xuyên collider.
- FFB: xuất lực có giới hạn từ mô hình lái, lọc rung; giữ timeout, focus-loss, pause và reconnect an toàn. Test phần mềm bằng dữ liệu giả trước, chưa bật motor tự động.

## Trình tự triển khai và tiêu chí nghiệm thu

1. Lưu mốc 4.3 có thể chạy lại; ghi cảnh chuẩn, FPS/frame time và VRAM trên máy mục tiêu. Kiểm kê giấy phép và tài sản.
2. Thử engine mới độc lập: import, shader, camera, UI, xuất Windows. Chạy lại bộ regression hiện có, bổ sung các kiểm tra thực sự bị ảnh hưởng bởi migration.
3. Nhập một xe có cockpit và một đoạn môi trường hoàn chỉnh. Chụp cùng góc nhìn ở nắng/mưa/đêm để duyệt chất lượng trước khi nhân rộng. Kiểm tra scale, normal, kính, wheel pivot và collider.
4. Thử Jolt và nguyên mẫu xe; so đối chứng tăng tốc, phanh, quay vòng, gờ, đâm xiên/tường và vật nhẹ tại nhiều tốc độ. Không coi “không crash” là đủ xác nhận vật lý đúng.
5. Ghép terrain/road/traffic, hiệu ứng và âm thanh. Đo p95/p99 frame time, stutter khi nạp model, số body động; tối ưu LOD, instancing, texture và shadow trước khi tăng mật độ.
6. Xác nhận gói tin S3, số/côn/pedal, mất gói, reconnect và chế độ bàn phím; kiểm tra thiết bị thật có người vận hành rồi mới đóng gói.

Mục tiêu đề xuất: 1080p, 60 FPS trên cấu hình khách hàng thống nhất; đây chưa phải kết quả đạt được. Cần chốt CPU/GPU/VRAM/RAM của máy bán kèm rig. Kiểm tra cả frame time physics 120 Hz, không chỉ FPS trung bình. Chỉ thay launcher sang bản mới sau khi các bước liên quan đạt.

## Nguồn chính thức

- [Godot 4.6: Jolt, SSR và migration](https://godotengine.org/releases/4.6/).
- [Giới hạn VehicleBody3D](https://docs.godotengine.org/en/4.5/classes/class_vehiclebody3d.html): tài liệu nêu không được thiết kế cho mô phỏng xe chân thực; cần tích hợp riêng khi yêu cầu cao.
- [Terrain3D: bảng tương thích và cài đặt](https://terrain3d.readthedocs.io/en/stable/docs/installation.html).
- [Road Generator](https://github.com/TheDuckCow/godot-road-generator), [MIT license](https://github.com/TheDuckCow/godot-road-generator/blob/main/LICENSE).
- [Environment và hậu kỳ Godot 4.6](https://docs.godotengine.org/en/4.6/tutorials/3d/environment_and_post_processing.html).
- [Nhập mô hình 3D](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html).

Không có thư viện đơn lẻ biến cảnh hiện tại thành đồ họa Asphalt: chất lượng phụ thuộc đồng thời tài sản, bố cục, vật liệu, ánh sáng, chuyển động và ngân sách hiệu năng. Các lựa chọn trên là kế hoạch tích hợp có cổng kiểm chứng, chưa phải tính năng đã giao.
