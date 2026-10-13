# Tài sản cần bổ sung cho Road Mastery

Ngày lập: 05/10/2026. Đây là thư mục nhận bản gốc, nằm ngoài dự án Godot để tránh tự động nhập các gói dung lượng lớn. Có thể để nguyên ZIP; mỗi gói một thư mục, giữ nguyên texture và giấy phép. Không cần tự chuyển đổi nếu chưa quen công cụ 3D.

## Ưu tiên tải đợt đầu

Mục tiêu mỹ thuật: đường ven biển có khu dân cư, nắng rõ, màu sắc tươi nhưng vật liệu và tỷ lệ thực. Tránh trộn bộ low-poly hoạt hình với bộ photorealistic.

| Thư mục | Nội dung | Số lượng ban đầu | Định dạng ưu tiên |
|---|---|---|---|
| 01_hero_car | Xe người chơi có nội thất đầy đủ: taplo, ghế, vô lăng, kính, gương; bánh xe tách riêng | 1 xe thật tốt; có thể thay thế một xe đang có | GLB; FBX hoặc BLEND kèm texture cũng được |
| 02_traffic | Sedan, hatchback, SUV, xe tải nhỏ; nội thất đơn giản | 3–5 mẫu | GLB/FBX, có LOD càng tốt |
| 03_environment | Bộ cảnh quan đồng bộ: 5–10 nhà/cửa hàng, vỉa hè, hàng rào, đèn đường, biển báo, lan can, cọc tiêu, thùng rác | 1 bộ modular phong cách hiện thực | GLB/FBX + texture |
| 04_vegetation | Cây lá rộng, cây ven biển, bụi, cỏ, đá; lá có alpha và LOD | 4–6 cây, 3 bụi/cỏ, 3 đá | GLB/FBX + texture lá |
| 05_materials | Nhựa đường mới/cũ, bê tông, vỉa hè, đất, cỏ, đá, tường | 8–12 bộ PBR tileable | PNG/TGA/JPG; đủ các map |
| 06_hdri | Trời nắng có mây và trời âm u, ảnh toàn cảnh equirectangular | 2 HDRI 4K | HDR/EXR |
| 07_audio | Động cơ idle/thấp/vừa/cao RPM có vòng lặp, lốp, phanh, va chạm, môi trường | Ưu tiên một bộ động cơ nhất quán | WAV, ưu tiên 48 kHz |
| 08_fx | Khói, bụi, nước bắn, tia lửa dạng sprite sheet/flipbook | Tùy chọn, chưa cần mua | PNG RGBA + thông tin hàng/cột/FPS |
| 09_references | Ảnh tham khảo đường phố, ánh sáng, cockpit và phong cách mong muốn | 5–10 ảnh hoặc đường dẫn | JPG/PNG/TXT |

Nếu chỉ tải được ít: ưu tiên một bộ môi trường đồng nhất, một xe có cockpit, vật liệu đường và một HDRI. Hiện đã có Ferrari F40, Mercedes W210, Bugatti Centodieci và Audi A4; số lượng siêu xe không phải thiếu hụt lớn nhất.

## Yêu cầu quan trọng khi chọn model

- Tìm từ khóa `game ready`, `PBR`, `realistic`, `LOD`, `car interior`, `modular environment`. Model phải có UV và texture, không chỉ đẹp trong ảnh render của người bán.
- Ưu tiên GLB glTF 2.0. GLTF phải kèm BIN và toàn bộ texture. FBX/BLEND dùng được khi có đủ nguồn; BLEND cần Blender để xử lý. OBJ/MTL phù hợp đồ tĩnh đơn giản, kém thuận tiện cho xe nhiều bộ phận.
- STEP/IGES/STL là đầu vào CAD, chưa phải tài sản sẵn sàng cho game. Có thể nhận để chuyển đổi, nhưng cần giảm lưới, làm UV và vật liệu; thêm hàng triệu tam giác không tự làm hình đẹp hơn.
- Không chọn gói chỉ có UASSET, UnityPackage hoặc shader riêng engine nếu không có GLB/FBX và texture gốc xuất kèm.
- Đơn vị mong muốn: 1 đơn vị = 1 mét. Ghi kích thước thật hoặc mẫu xe, hướng đầu xe nếu biết. Tôi sẽ kiểm tra và chuẩn hóa trước khi nhập.
- Xe: tách bốn bánh, vô lăng, cần gạt mưa nếu có; tâm xoay bánh đúng trục. Tách vật liệu sơn, kính, cao su, kim loại và đèn. Nội thất phải nhìn được từ ghế lái, không chỉ một khối đen sau kính.
- Mô hình hỏng/móp là tùy chọn; chưa cần skeleton phức tạp hay mesh biến dạng. Va chạm và độ bền vẫn phải được lập trình riêng.
- Vật nhẹ như cọc/thùng/biển báo nên là vật thể riêng, không gộp chung toàn bộ cảnh vào một mesh.

## Texture và ngân sách đề xuất

- PBR: BaseColor/Albedo, Normal (ưu tiên OpenGL +Y), Roughness, Metallic; AO nếu có. ORM đóng gói được, nhưng ghi rõ kênh; không cần tự ghép. Nếu bộ chỉ có Smoothness hoặc Normal DirectX, giữ nguyên và ghi chú để chuyển đúng.
- Không dùng ảnh preview thay texture gốc. Tránh BaseColor đã vẽ sẵn bóng đổ mạnh của một hướng nắng.
- Đề xuất ban đầu: 2K cho vật liệu môi trường, 4K cho xe chính/bề mặt cận cảnh, 1K cho đồ nhỏ. HDRI 4K đủ để bắt đầu; không cần tải tất cả ở 8K/16K.
- Ngân sách tham khảo, không phải giới hạn engine: xe chính khoảng 80–180 nghìn tam giác ngoại thất; cockpit 30–80 nghìn; xe giao thông 15–40 nghìn ở LOD gần. Cần đánh giá tổng số xe, draw call, VRAM và thời gian GPU trước khi chốt.
- Cây ưu tiên LOD và alpha lá gọn; quá nhiều lớp lá trong suốt có thể nặng dù ít tam giác. Giữ LOD có sẵn, không cần tự tạo.

## Cách giao tài sản

Ví dụ: `01_hero_car/ten_xe/model.glb`, `textures/`, `LICENSE.txt`, `SOURCE.txt`. Có thể đặt ZIP và SOURCE.txt cùng thư mục thay vì giải nén.

Trong SOURCE.txt ghi:

```text
Tên gói:
URL trang gốc:
Tác giả/nhà cung cấp:
Giấy phép (kèm bản sao hoặc hóa đơn nếu mua):
Cho phép dùng trong game thương mại:
Định dạng và kích thước thật nếu biết:
Ghi chú thiếu texture/LOD/nội thất:
```

Chọn giấy phép cho phép nhúng vào game thương mại; giữ điều kiện ghi công nếu có. Không coi nhãn “free download” là giấy phép thương mại. Ưu tiên xe hư cấu/không thương hiệu có quyền sử dụng rõ để chuẩn bị phát hành.

Nguồn phù hợp để bắt đầu: [Poly Haven](https://polyhaven.com/) cung cấp HDRI, texture và model theo [CC0](https://polyhaven.com/license). Giấy phép của một model tải ở nơi khác phải xem riêng.

## Tôi sẽ xử lý sau khi nhận

Kiểm kê → kiểm tra giấy phép/texture → chuẩn hóa tỷ lệ, trục, tâm xoay → vật liệu → LOD → collider đơn giản riêng → thử trong cảnh nắng/mưa/đêm và cockpit → đo FPS/VRAM → đưa vào bản game. Nhà/cây lớn chặn xe; vật nhẹ có khối lượng và bị đẩy; mặt đường/gờ giảm tốc cần collider theo bề mặt, không dùng chung cách gây sát thương với tường.

Tham khảo định dạng chính thức: [Godot 3D import](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html).
