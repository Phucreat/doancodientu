# Nghiên cứu và hướng phát triển — 03/10/2026

## Vì sao các game thương mại đẹp?

Chất lượng đến từ một quy trình đồng bộ: tỉ lệ và silhouette đúng, topology/normal sạch, UV và bản đồ vật liệu, ánh sáng/phản xạ, bố cục môi trường, camera, âm thanh và tối ưu. Tăng số polygon hoặc thêm độ bóng không thay thế các bước này. Godot có StandardMaterial3D PBR với metallic/roughness/normal; model CAD chỉ cung cấp một phần của đầu vào.

Asphalt 8 được chính Gameloft mô tả là arcade, có stunt và va chạm trình diễn. Ta có thể tham khảo độ rõ hình ảnh và cảm giác tốc độ, nhưng không lấy hành vi xe trong Asphalt làm chuẩn vật lý rig.

Nguồn: [Gameloft](https://www.gameloft.com/blog/players/eight-years-at-the-top-asphalt-8-airborne), [vật liệu Godot 4.3](https://docs.godotengine.org/en/4.3/tutorials/3d/standard_material_3d.html), [normal map](https://docs.godotengine.org/en/4.3/tutorials/assets_pipeline/importing_images.html).

## Bộ lái thật làm được gì?

Vô lăng/pedal cung cấp đầu vào, còn phản hồi lực là đầu ra của game tới motor. Phải tách đường tín hiệu input, mô hình lực, giới hạn đầu ra và watchdog. Microsoft mô tả force feedback dưới dạng các effect như constant, condition, periodic và ramp; đây là tài liệu kiến trúc tham khảo, không phải bằng chứng Asphalt 8 hỗ trợ bộ rig cụ thể nào. Dự án này đang dùng giao thức UDP riêng nên không tự nhiên nhận được toàn bộ tích hợp của các vô lăng thương mại.

Nguồn: [Microsoft — racing wheel and force feedback](https://learn.microsoft.com/en-us/windows/uwp/gaming/racing-wheel-and-force-feedback).

## Quyết định kỹ thuật đợt này

Giữ Godot hiện tại để sửa pipeline trước. Dùng shader mặt đường thế giới và mesh liên tục, sửa bảo toàn vật liệu CAD, đồng bộ thời tiết với sky và ánh sáng. SSR bị giới hạn thông tin trên màn hình; probe có thể bổ sung vật thể ngoài màn hình nhưng phải đặt có chủ đích và đo chi phí. Chưa thêm probe cập nhật mọi frame hay bộ hiệu ứng nặng khi chưa có ngân sách GPU.

Nguồn: [Reflection probes](https://docs.godotengine.org/en/4.3/tutorials/3d/global_illumination/reflection_probes.html), [chống răng cưa/specular shimmer](https://docs.godotengine.org/en/4.3/tutorials/3d/3d_antialiasing.html).

## Thứ tự đầu tư tiếp theo

1. Một xe chủ lực: kiểm tra quyền phân phối, tỉ lệ thật, tên bộ phận, UV, normal, PBR và nội thất. Tạo LOD và đo chi phí GPU trước khi nhân rộng.
2. Một đoạn đường mẫu: thay cây hình nón và nhà khối bằng bộ cảnh quan có UV/texture, thống nhất thước đo, nền đất và vật liệu lề đường. Đặt reflection probe cho khu vực phù hợp; hiệu chỉnh ánh sáng từ ảnh chụp trong game.
3. Đo frame time CPU/GPU, p95/p99 trên PC bán kèm và cockpit/gương; xây Low/Medium/High với ngân sách 16.7 ms nếu mục tiêu 60 FPS. Chưa khẳng định đạt chỉ từ ảnh tĩnh.
4. Tách FFB thành lực tự trả theo trạng thái xe, damping theo tốc độ quay và rung mặt đường; giới hạn tốc độ thay đổi lực. Kiểm thử bằng mô phỏng/loopback trước HIL thực với motor.
5. Đo độ trễ rig → input → vật lý → ảnh/FFB; kiểm tra mất gói, focus, pause và reconnect. Giữ fail-safe Foundation trong các đợt đồ họa.

Ảnh kiểm tra hiện tại vẫn cho thấy cảnh quan và vật liệu một số xe còn đơn giản. Bản 0.3.1 cải thiện cấu trúc mặt đường, thời tiết và pipeline; chưa đạt chất lượng nghệ thuật tương đương Asphalt 8.
