# Đánh giá BA & QA và kế hoạch thương mại hóa phần mềm

**Dự án:** Simracing Pro 3D / Road Mastery  
**Đợt đánh giá:** 29–30/09/2026  
**Hướng kinh doanh đã được chủ dự án xác nhận:** game bán kèm bộ mô phỏng riêng.  
**Kết luận:** chưa đủ điều kiện bán đại trà. Hiện phù hợp làm bản alpha nội bộ; thử nghiệm khách hàng có giám sát chỉ sau khi đóng các điều kiện an toàn/tích hợp và quyền sử dụng tài nguyên liên quan.

## 1. Quyết định phát hành

| Mục đích | Quyết định hiện tại | Điều kiện |
|---|---|---|
| Phát triển, trình diễn nội bộ | Có thể tiếp tục | Phân biệt bản thử nghiệm; giữ cấu hình FFB đã được xác nhận an toàn cho từng rig |
| Thử với khách hàng mục tiêu | Chưa phê duyệt ngay | Qua Gate A bên dưới, có người hỗ trợ, có quy trình ngừng thử và ghi nhận sự cố |
| Bán kèm rig như sản phẩm hoàn chỉnh | NO-GO | Phải qua Gate A, B, C; có bộ cài và hỗ trợ sau bán |
| Quảng bá là mô phỏng tương đương xe thật hoặc phần mềm sát hạch | Chưa có cơ sở | Chưa có phép đo đối chiếu/đánh giá chuyên môn tương ứng; không lấy test gameplay làm chứng nhận |

Điểm mạnh hiện tại là bộ khung trải nghiệm lái xe gắn với điều khiển vật lý: ba mẫu xe, hai bản đồ, năm thử thách Career, Free Drive/Quick Race, thời tiết, hồ sơ offline, ghost cá nhân, UDP và các ngoại vi. Đây là nền để phát triển sản phẩm, chưa phải bằng chứng sản phẩm đã đáp ứng kỳ vọng của người mua.

Không dùng một tỷ lệ “hoàn thành 70%” để quyết định bán. Một sản phẩm có nhiều tính năng nhưng còn lỗi điều khiển, chưa xác minh FFB trên rig thật hoặc chưa chứng minh quyền phân phối tài nguyên vẫn có thể phải dừng phát hành.

## 2. Phạm vi và độ tin cậy của đánh giá

Đã đọc mã nguồn game native Godot 4.3, cấu hình xuất bản, script build, tài liệu xác minh firmware; đối chiếu hai gói `RoadMastery` và `SimRacingRig`. Đã chạy lại sáu bộ test phần mềm và ba phép thử BA/QA riêng. Không sửa mã gameplay hoặc build lại bản giao khách trong đợt đánh giá này.

Mã băm SHA-256 và dấu thời gian của các tệp trọng yếu được lưu trong [baseline_manifest.json](D:/project/simracing/reports/commercial_readiness_2026-09-29/baseline_manifest.json). Git hiện chứa nhiều thay đổi chưa commit; cần thiết lập bản chuẩn có thể tái tạo, nhưng trạng thái Git này tự nó không phải lỗi gameplay.

Phân biệt ba loại bằng chứng:

- **Đã tái hiện:** hành vi quan sát được trong các test mới; có log và cách chạy.
- **Rà mã/tài liệu:** cấu trúc hoặc thiếu sót nhìn thấy trong phạm vi đã đọc; chưa đồng nghĩa mọi tình huống người dùng đều đã được thử.
- **Chưa xác minh:** HIL với rig thật, đo lực/độ trễ vật lý, chạy lâu, đa cấu hình, người dùng mới, máy sạch và quyền sử dụng từng asset. Những phần này là điều kiện nghiệm thu còn thiếu, không được ghi là đã đạt.

Hai ảnh cockpit/exterior dùng để nhận xét mỹ thuật được tạo ngày 20/09/2026. Không coi đó là ảnh chụp mới của phiên bản ngày 30/09. Cần nghiệm thu hình ảnh trực tiếp trên bản release sau khi tích hợp thay đổi.

## 3. Kết quả kiểm thử thực hiện trong đợt này

Môi trường: Windows trên máy hiện tại, Godot 4.3, OpenGL Compatibility, NVIDIA RTX A2000 Laptop GPU; audio Dummy. Test vật lý dùng cấu hình 120 Hz. Đây không phải benchmark FPS và không chứng minh chất lượng ở renderer Forward+ mặc định trên mọi máy.

| Bộ test | Kết quả | Phạm vi chứng minh |
|---|---|---|
| `test_rig_protocol` | PASS, errors=0 | UDP loopback, định dạng gói, trường dữ liệu, peer, timestamp, timeout và feedback bằng 0 khi mất liên lạc |
| `test_rig_engine` | PASS, errors=0 | Khóa điện/START/ga khi dùng rig, hành vi đề máy và tiếp nhiên liệu |
| `test_rig_accessories` | PASS, errors=0 | Đèn, còi, gạt mưa và trạng thái khi mất rig |
| `test_physics_regressions` | PASS, errors=0 | Va chạm, gờ, phanh, tiếp đất, cứu hộ, xe AI và nhà làng |
| `test_traffic_lanes` | PASS | Hướng xe, làn, cảm biến và dừng trước chướng ngại |
| `test_traffic_following` | PASS, 0 failures | Nhận xe dẫn đầu trên đường cong và mô hình bám xe/phanh |

Log nằm cùng thư mục báo cáo; [test_results.json](D:/project/simracing/reports/commercial_readiness_2026-09-29/test_results.json) ghi mã thoát của các lượt chạy. `qa_probes_observations` là chương trình thu bằng chứng, **không phải một bộ acceptance test đã PASS**. Kết quả probe cuối có thẩm quyền nằm trong [qa_probes_final.log](D:/project/simracing/reports/commercial_readiness_2026-09-29/qa_probes_final.log); log probe đầu được giữ để truy vết lỗi phát sự kiện trong test, đã được điều chỉnh trước lượt cuối.

Một số lượt có cảnh báo `ObjectDB instances leaked at exit`. Chưa phân tích đủ để kết luận có rò rỉ tăng dần khi chơi lâu. Cần thử vòng đời scene và soak test; không bỏ qua cảnh báo này nhưng cũng không tự quy nó thành crash đã xảy ra.

### Ba vấn đề đã xác nhận bằng probe

| ID | Hiện trạng và cách tái hiện | Tác động | Yêu cầu nghiệm thu |
|---|---|---|---|
| QA-01 | Trên xe thử ở cách điểm cứu hộ khoảng 100 m, phát một lần nhấn R; `NetworkManager` nhận số 6 nhưng `CarBase` đồng thời cứu hộ. Log ghi dịch chuyển 100,04 m | Người dùng bàn phím/fallback không vào số lùi bình thường; có thể mất tiến trình bài học | Tách action số lùi/cứu hộ; hỗ trợ đổi phím; kiểm tra toàn bộ action trùng; cứu hộ khi đang chạy phải có thao tác có chủ ý |
| QA-02 | Probe trạng thái đặt quãng đường đã đi 220 m rồi cắt vạch đích đúng chiều; số vòng tăng từ 1 lên 2 dù không có điều kiện đi đủ tuyến | Thành tích và nhiệm vụ vòng đua có thể không phản ánh việc hoàn thành đường chạy | Checkpoint có thứ tự, kiểm tra hướng, tiến độ tuyến và reset; đi tắt/quay đầu/cắt vạch nhiều lần không hoàn thành vòng |
| QA-03 | Cho kết nối rig hết hạn, không nhấn phím. Phanh được đặt về 1 rồi bị cập nhật bàn phím kéo xuống 0,872 ngay lượt đầu, về 0 sau tổng 336 ms | Chính sách xử lý mất rig không giữ trạng thái dừng an toàn trong game; chuyển nguồn điều khiển ngầm | Trạng thái DISCONNECTED có kiểm soát; giữ/dừng phiên; chỉ tiếp tục sau xác nhận và kiểm tra chân ga/cần số; feedback lực phải được thử riêng |

QA-02 là phép thử logic cô lập, chưa phải video người chơi hoàn thành exploit trong toàn bộ map. QA-03 chứng minh giá trị điều khiển phần mềm, **không chứng minh motor vật lý đang giữ lực hoặc phát lực nguy hiểm**. Test feedback bằng 0 vẫn đạt; kiểm chứng motor thuộc HIL.

Nguồn đối chiếu: [network_manager.gd](D:/project/simracing/simracing_game_native/src/core/network_manager.gd), [car_base.gd](D:/project/simracing/simracing_game_native/src/vehicles/car_base.gd), [qa_probes.gd](D:/project/simracing/reports/commercial_readiness_2026-09-29/qa_probes.gd).

## 4. Các khoảng trống cản trở bán kèm rig

| Lĩnh vực | Đánh giá | Bằng chứng/giới hạn | Ưu tiên |
|---|---|---|---|
| An toàn và tích hợp FFB | Chưa đủ bằng chứng phát hành | Có watchdog/kiểm gói và giới hạn lực; tài liệu xác minh ghi chưa thử rig thật, bản firmware bàn giao để `ENABLE_FFB=false` | P0: điều kiện chặn phát hành, không phải cáo buộc đã có sự cố |
| Tính đúng của điều khiển | Có lỗi xác nhận | QA-01 và QA-03; cần kiểm tra thêm pause, Alt-Tab, crash, reconnect và chuyển scene | P1, bắt buộc trước pilot khách hàng |
| Luật hoàn thành và chấm điểm | Chưa đáng tin cậy toàn diện | QA-02; bài khởi hành hiện nhận biết đã dùng côn và đạt tốc độ, chưa đủ để đánh giá kỹ thuật phối hợp côn-ga | P1 |
| Cảm giác lái/FFB | Có mô hình chơi được, chưa có chuẩn đo | FFB hiện suy ra từ vận tốc ngang và góc input; chưa có bằng chứng so sánh theo bài test cảm giác lái | P1 |
| Hiệu chỉnh từng bộ rig | Có nền, thiếu quy trình giao khách | Game có lấy tâm/range, deadzone, đảo chiều. Endpoints pedal đã có ở firmware nhưng nằm trong Config.h; chưa có luồng đồng bộ hiệu chỉnh theo từng bộ trong app | P1 |
| Dữ liệu người dùng | Cần gia cố | Profile/settings ghi trực tiếp JSON; chưa thấy ghi nguyên tử, backup/khôi phục, kiểm schema/migration đầy đủ trong các hàm đã đọc | P1 |
| Đồ họa/âm thanh | Chưa đồng nhất để tạo cảm giác sản phẩm hoàn thiện | CAD tương đối chi tiết nhưng cảnh quan/cockpit đơn giản; Audi dùng vật liệu thay thế vì thiếu MTL/texture; âm thanh nhiều phần tổng hợp | P1 cho khu vực/xe chủ lực |
| Hiệu năng | Chưa có chuẩn cấu hình và báo cáo đo | Audi sau tối ưu vẫn có 353.863 tam giác ở mesh nguồn; chưa có số đo draw call/VRAM/frame-time trong cảnh đông xe | P1; số tam giác không tự chứng minh FPS thấp |
| UX và khả năng tiếp cận | Còn thiên về công cụ kỹ thuật | Chưa thấy trình hướng dẫn lần đầu, bộ cài tự chẩn đoán, cấu hình đồ họa/âm thanh/phím tập trung và nghiệm thu nhiều DPI | P1 |
| Nội dung và lý do chơi lại | Đủ demo, giá trị sử dụng lâu dài chưa được kiểm chứng | Năm bài Career, hai map; chưa có dữ liệu người dùng quay lại hoặc mức sẵn sàng trả tiền cho gói rig | P1/P2 |
| Quy trình release/hỗ trợ | Chưa thống nhất | Có nhiều launcher/gói; build copy runtime từ bản EXE cũ; chưa thấy manifest tương thích game/firmware, CI và bộ cài có rollback trong phạm vi rà | P1 |
| Quyền sử dụng tài nguyên | Chưa được chứng minh trong hồ sơ dự án | Không tìm thấy sổ đăng ký quyền sử dụng asset trong phạm vi tìm kiếm; chưa mở kiểm toán mọi archive CAD | P0 trước phân phối tài nguyên tương ứng |

Godot cho phép làm game thương mại, nhưng vẫn phải đáp ứng điều kiện giấy phép engine/thành phần đi kèm và giấy phép riêng của asset. Cần lập hồ sơ nguồn, tác giả, quyền sửa đổi/phân phối/thương mại, bằng chứng mua hoặc văn bản cho phép. Không kết luận “vi phạm bản quyền” chỉ vì chưa tìm thấy hồ sơ. Tham chiếu: [hướng dẫn giấy phép chính thức Godot](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html).

`VehicleBody3D` có giới hạn được chính tài liệu engine nêu: không được thiết kế cho mô phỏng xe 3D có độ chân thực cao. Vì vậy cần benchmark và thử nguyên mẫu trước khi hứa mức mô phỏng cao hoặc quyết định thay hệ vật lý; không mặc định phải đổi engine. [Tài liệu VehicleBody3D](https://docs.godotengine.org/en/stable/classes/class_vehiclebody3d.html).

## 5. Định vị và phạm vi bản thương mại đầu tiên

**Định vị đề xuất:** bộ mô phỏng lái xe giải trí và làm quen thao tác buồng lái, có phần mềm tiếng Việt offline, nhận đủ vô lăng–pedal–cần số–công tắc của chính bộ rig. Lợi thế cần bán là sự liền mạch của cả bộ, không phải số lượng siêu xe hay lời hứa “chuẩn Forza/Assetto Corsa”. Cần sửa cách mô tả quá mức đang có trong README trước khi dùng làm tài liệu bán hàng.

**Khách hàng ưu tiên:** người mua rig muốn cắm vào trải nghiệm và luyện thao tác tại nhà. Cần phỏng vấn 8–12 người thuộc nhóm này; xác nhận 3 điều: họ muốn làm gì trong 20 phút đầu, điều gì khiến họ bỏ chơi, yếu tố nào làm họ thấy gói rig đáng tiền. Đây là kế hoạch nghiên cứu, chưa phải kết quả thị trường.

**MVP phải có:**

1. Một cấu hình rig được hỗ trợ chính thức; một bộ cài Windows, chạy offline, kiểm tra tương thích game/firmware.
2. Luồng kết nối và hiệu chỉnh có hướng dẫn; kiểm đủ tất cả input; xác nhận trạng thái sẵn sàng; thông báo mất kết nối dễ hiểu.
3. Một xe chủ lực có quyền sử dụng rõ, cabin hoàn chỉnh, đồng bộ thao tác vật lý và camera. Giữ các xe khác chỉ nếu đạt cùng tiêu chuẩn và đủ quyền phân phối.
4. Một khu vực chất lượng gồm sân thao tác, đoạn đường giao thông nhẹ và tuyến chạy tính giờ. Tái sử dụng bản đồ hiện tại nếu đạt nghiệm thu; không mở thêm thế giới lớn trong giai đoạn này.
5. Tám bài ngắn: kết nối/đề máy; khởi hành-dừng; phối hợp côn-ga; sang số; phanh chính xác; vào cua/giữ làn; lùi-đỗ; chuyến tổng hợp. Mỗi bài có hướng dẫn, điều kiện đạt và phản hồi lỗi cụ thể.
6. Free Drive và Time Trial có checkpoint đúng; hồ sơ lưu bền vững; cho chơi lại và thấy tiến bộ.
7. Settings đồ họa/âm thanh/phím/camera; tài liệu sử dụng; xuất gói chẩn đoán để hỗ trợ sau bán.

**Chưa làm trong v1:** multiplayer, thế giới mở lớn, VR, nhiều hãng vô lăng bên thứ ba, kinh tế game phức tạp, DLC, cloud bắt buộc, mô phỏng hư hỏng cơ khí chi tiết và tuyên bố sát hạch chính thức. Những việc này tăng chi phí kiểm thử nhưng chưa giải quyết các lý do hiện tại khiến người mua không dùng được trọn bộ.

## 6. Yêu cầu BA và luồng sử dụng

| Luồng | Người dùng cần đạt | Điều kiện nghiệm thu đề xuất |
|---|---|---|
| Cài lần đầu | Biết máy có chạy được và tìm được rig | Báo đúng thiếu runtime, cổng bận, firewall hoặc phiên bản không phù hợp; không chỉ in log kỹ thuật |
| Hiệu chỉnh | Đủ tâm/góc vô lăng, hành trình pedal, cần số, nút | Lưu theo định danh/revision rig; kiểm lại sau reboot; thay bộ rig không âm thầm dùng nhầm profile |
| Bắt đầu chơi | Vào bài phù hợp mà không cần người phát triển giúp | Mặc định tải bài đầu; hiển thị thao tác tiếp theo; không bật lực trước bước xác nhận quy định |
| Đang chơi | Xe phản ứng nhất quán, lỗi có nguyên nhân hiểu được | Tách hỗ trợ lái khỏi chế độ manual; giải thích vì sao tắt máy, trượt hoặc không đạt bài |
| Mất kết nối | Dừng/giữ phiên và biết cách khôi phục | Không đổi sang nguồn điều khiển khác một cách ngầm; không tự tiếp tục với ga đang đạp |
| Kết thúc | Thấy mình làm tốt/chưa tốt ở đâu | Phản hồi theo tiêu chí; kết quả chỉ ghi một lần; không mất hồ sơ khi tắt đột ngột |
| Cần hỗ trợ | Cung cấp thông tin mà không mò thư mục | Nút xuất log gồm phiên bản, cấu hình, trạng thái lỗi; người dùng xem/chấp nhận trước khi gửi |

Nên chốt thêm trước Sprint 1: rig revision nào được bán, máy đi kèm hay khách tự chuẩn bị, độ tuổi/kinh nghiệm khách chính, thời hạn hỗ trợ phần mềm và giá trị nào nằm trong gói cơ bản. Đây là quyết định sản phẩm cần chủ dự án chịu trách nhiệm, không tự suy thành cam kết bán hàng.

## 7. Hướng nâng cấp kỹ thuật và nội dung

### Điều khiển, rig và vật lý

- Tách bàn phím, rig UDP và thiết bị tương lai thành các adapter cùng giao diện. Dùng InputMap/action tập trung thay cho mỗi script tự đọc phím.
- Định nghĩa trạng thái `DISCONNECTED → DETECTED → CALIBRATED → READY → DRIVING`, kèm `PAUSED/FAULT`. Lỗi hoặc reconnect phải đi qua điều kiện khôi phục rõ ràng; phản hồi lực chỉ được phép trong các trạng thái đã định nghĩa.
- Bổ sung định danh thiết bị, phiên bản, pairing hoặc cơ chế xác nhận peer phù hợp với môi trường mạng triển khai; giới hạn tần suất và loại gói. Không coi magic/version hoặc khóa peer tạm thời là xác thực thiết bị hoàn chỉnh.
- Tách mô hình động cơ–hộp số–côn, điều khiển xe, sát thương, FFB và hiệu ứng khỏi một script xe lớn. Không viết lại đồng loạt; bọc bằng test và chuyển từng phần.
- Xây bộ bài đo tăng tốc, phanh, quay vòng, slalom, dốc, gờ và tiếp đất. So sánh hai nguyên mẫu vật lý nếu bản hiện tại không đáp ứng chuẩn đã chốt. Quyết định giữ/thay dựa trên số đo và UAT.
- Hiệu chỉnh từng kênh FFB: tự trả lái, giảm chấn, rung mặt đường và va chạm; hạn chế đột biến. Đo trên rig thật, không coi giá trị phần trăm trong UI là lực Nm đã biết.

### Giao thông, nhiệm vụ và tiến trình

- Dùng mạng làn/đường có hướng rõ ràng cho đường hai chiều, giao lộ, điểm dừng và giới hạn tốc độ; quy tắc phạt/chấm điểm đọc cùng một nguồn dữ liệu với biển báo.
- Tách chế độ tập thao tác, đường công cộng trong game và thể thao. Không dùng cùng một bộ luật cho ba chế độ.
- Checkpoint tuần tự cho vòng đua; lưu tiến trình nhiệm vụ độc lập với HUD; phát sự kiện hoàn thành một lần.
- Bài manual kiểm tra chuỗi thao tác côn–ga–số và kết quả, thay vì chỉ ghi nhận người chơi từng đạp côn.
- Phản hồi kết quả có hành động sửa: ví dụ phanh quá muộn, nhả côn quá nhanh, lệch làn. Chỉ thêm economy khi nó phục vụ động lực chơi lại đã được xác minh.

### Đồ họa và âm thanh

- Chốt phong cách “tả thực vừa phải, dễ đọc đường”. Làm một đoạn đường và một cockpit chuẩn để kiểm duyệt trước khi nhân rộng.
- CAD phải qua chuẩn hóa kích thước/trục/pivot, vật liệu, UV, texture bake, collider riêng và LOD. Không dùng độ nặng file CAD làm thước đo chất lượng game.
- Ưu tiên góc nhìn người lái: vật liệu cabin, kính, đồng hồ, gương, góc ngồi/FOV, vô lăng và cần gạt không che đường sai thực tế.
- Cải thiện ánh sáng/exposure, tỷ lệ cây/nhà, mép đường, điểm nhận biết cua, bóng đổ và chuyển tiếp địa hình; giảm cảm giác môi trường rỗng.
- Tách ngân sách xe người chơi và traffic; kiểm tra LOD nhập tự động đang hoạt động trước khi bổ sung LOD thủ công. Godot có cơ chế LOD tự tạo khi import; cần đo hiệu quả chứ không kết luận “chưa có LOD” chỉ vì không thấy code. [Tài liệu LOD](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html).
- Bổ sung âm thanh động cơ theo tải/vòng tua, lốp, đường và cabin bằng nguồn có quyền sử dụng; mixer âm lượng riêng, không để hiệu ứng che hướng dẫn.

### Dữ liệu, release và vận hành

- Schema/version, kiểm kiểu, ghi file tạm rồi thay thế, bản backup và migration cho profile/rig settings. Lỗi đọc/ghi phải được thông báo có hướng khôi phục.
- Một dòng release chính cho gói rig; manifest gồm game, firmware, revision rig, asset pack và cấu hình đã nghiệm thu. Runtime/export tool phải được khóa phiên bản, không phụ thuộc EXE cũ không truy vết.
- Bộ cài có nâng cấp/gỡ cài, bảo toàn save, rollback và log. Ký mã cho kênh phát hành khi triển khai; có ghi chú thay đổi và checksum gói.
- CI chạy test logic/protocol mỗi thay đổi; runner có GPU chạy test vật lý/hình ảnh theo lịch và trước phát hành. Mỗi lỗi khách hàng phải được biến thành một ca hồi quy phù hợp.
- Hỗ trợ offline là mặc định. Chỉ thu/gửi chẩn đoán theo sự đồng ý; không thêm tài khoản hoặc DRM phức tạp trước khi có nhu cầu kinh doanh rõ.

## 8. Lộ trình triển khai đề xuất

Ước lượng lập kế hoạch, không phải cam kết: **16 tuần làm việc và khoảng 4 tuần dự phòng**, với hai lập trình viên game, một artist/technical artist, một QA; BA/PO và kỹ sư firmware/rig tham gia bán thời gian. Một người kiêm tất cả vai trò không thể lấy cùng lịch này; cần giảm scope và ước lượng lại sau hai sprint đầu. Các hạng mục cần nhà cung cấp asset hoặc rig thật có thể kéo dài đường găng.

| Giai đoạn | Thời gian | Kết quả bàn giao | Điều kiện chuyển giai đoạn |
|---|---|---|---|
| 0. Chốt sản phẩm và bản chuẩn | Tuần 1–2 | PRD gọn, thiết bị/PC mục tiêu, baseline tái tạo, danh mục asset, bộ test lỗi đã thấy, kế hoạch HIL | Scope/owner rõ; hồ sơ rủi ro và backlog được duyệt; có rig/máy thử |
| 1. Làm đúng và ổn định | Tuần 3–5 | Sửa QA-01..03, checkpoint, save, trạng thái rig, calibration; đo bản vật lý hiện tại | Các ca hồi quy đạt; quyết định giữ/thay vật lý có bằng chứng; HIL thiết yếu đạt trước pilot có FFB |
| 2. Hoàn thiện trải nghiệm mẫu | Tuần 6–9 | Một xe/cabin, một khu vực, onboarding, ba bài đầu, UI và âm thanh đạt chuẩn mẫu | Người mới hoàn thành luồng đầu; chất lượng hình ảnh/điều khiển được chấp nhận; không còn tài nguyên thiếu quyền trong phần mẫu |
| 3. Hoàn thiện bản ứng viên | Tuần 10–12 | Tám bài, profile, settings, tối ưu, bộ cài/rollback, chẩn đoán, tài liệu | Gate B đạt trên cấu hình PC/rig đã công bố |
| 4. Pilot có kiểm soát | Tuần 13–16 | Đợt thử 10–20 người dùng mục tiêu, số liệu trải nghiệm, sửa lỗi, release candidate | Gate C đạt; không có lỗi mở chặn phát hành; chủ dự án ký quyết định bán |
| Dự phòng | Khoảng 4 tuần | Lỗi từ pilot, tối ưu hoặc thay asset | Không dùng thời gian dự phòng để mở thêm tính năng |

Luồng song song hợp lý: kiểm toán asset và chuẩn mỹ thuật đi cùng sửa nền tảng; HIL đi cùng trạng thái rig. Không tối ưu/bake toàn bộ kho CAD trước khi biết asset nào được giữ và cấu hình hiệu năng cần đạt.

Chi phí cần lập theo từng vai trò và từng giai đoạn, cộng mua/thuê asset, âm thanh, máy QA, thiết bị đo, ký mã và hỗ trợ pilot. Chưa có đơn giá và ngân sách nên báo cáo không đưa số tiền giả chính xác. Trước khi bán, tính cả chi phí hỗ trợ mỗi bộ rig, thời hạn cập nhật và chính sách đổi/trả của gói sản phẩm.

## 9. Cổng nghiệm thu thương mại

Các ngưỡng sau là **mục tiêu đề xuất cần chốt trong giai đoạn 0**, không phải số đo đã đạt hoặc tiêu chuẩn pháp lý.

**Gate A — đủ điều kiện thử với khách:** quyền dùng/phân phối tài nguyên của gói thử rõ; QA-01..03 đã sửa; không có lỗi có thể phát lực trái trạng thái; kiểm HIL về timeout, pause, mất focus, kill game, restart rig, reconnect; rig có quy trình dừng độc lập. Đề xuất phản hồi FFB về trạng thái an toàn trong tối đa 250 ms ở tình huống mất điều khiển, phải được kỹ sư rig xác nhận giới hạn và đo bằng thiết bị; không chỉ quan sát biến torque trong game. Không tự ARM lại khi chân ga đang đạp.

**Gate B — đủ điều kiện tạo release candidate:**

- 100% test bắt buộc đạt; không còn P0/P1 mở; từng yêu cầu trọng yếu có test tương ứng.
- Ba nhóm máy đại diện cho cấu hình tối thiểu/khuyến nghị/máy đi kèm được xác định và chạy thử. Với preset 1080p đã chốt: mục tiêu trung bình ít nhất 60 FPS, frame-time p95 không quá 22 ms, p99 không quá 33 ms trong cảnh chuẩn. Không công bố cấu hình tối thiểu trước khi đo.
- Độ trễ input đến phản hồi hình ảnh: mục tiêu p95 không quá 50 ms trên bộ chuẩn; đo cả chuỗi, không suy từ việc gửi UDP 120 Hz.
- Soak tối thiểu 8 giờ trên mỗi cấu hình nghiệm thu; 50 chu kỳ vào/ra/restart scene; không crash/hang, không tăng bộ nhớ vô hạn, không cần khởi động lại để khôi phục chức năng.
- Ít nhất 100 tình huống mất kết nối/kết nối lại ở các trạng thái; tất cả đều về trạng thái dự kiến, không tự lái hoặc tự bật lực ngoài luồng.
- Ít nhất 200 chu kỳ lưu/tải, thử file hỏng và dừng đột ngột; không mất bản save hợp lệ cuối cùng; nâng cấp/rollback được xác minh.
- Cài/gỡ/nâng cấp trên Windows sạch không có Godot/Arduino IDE; chạy offline, đường dẫn có dấu, tài khoản tiêu chuẩn và DPI 100/125/150% được thử.

**Gate C — đủ điều kiện bán:** pilot đạt ít nhất 50 phiên và 100 giờ tổng, không có sự cố nghiêm trọng; ít nhất 90% người mới hoàn thành kết nối/hiệu chỉnh trong 10 phút mà không cần lập trình viên hỗ trợ; ít nhất 80% hoàn thành bài đầu trong 15 phút. Ghi nhận lỗi trên mỗi phiên, yêu cầu hỗ trợ trên mỗi bộ rig và phản hồi cảm giác lái. Không suy ra nhu cầu thị trường chỉ từ mẫu pilot nhỏ; cần chủ dự án xác nhận mức sẵn sàng trả tiền và mô hình hỗ trợ có khả thi.

Điều kiện dừng pilot: phát lực sai trạng thái, mất input không được phát hiện, mất dữ liệu không khôi phục, crash lặp lại hoặc lỗi khiến khách không thể hoàn thành luồng đầu. Quay lại xử lý và tái nghiệm thu phần liên quan; không giải quyết bằng cách ghi một cảnh báo trong hướng dẫn rồi tiếp tục bán.

## 10. Việc cần làm ngay trong hai tuần đầu

1. Chọn đúng một gói phát hành chính cho rig và tạo baseline có thể build lại; giữ nguyên các bản cũ để đối chiếu.
2. Chuyển QA-01..03 thành test bắt buộc; sửa theo thứ tự mất kết nối, trùng input, tính vòng; thêm ca pause/reconnect/held throttle.
3. Chốt danh sách input/phản hồi của từng thiết bị và manifest tương thích; lên lịch đo với rig thật.
4. Lập sổ quyền sử dụng toàn bộ tài nguyên dự kiến xuất bản. Asset chưa đủ bằng chứng không đưa vào gói giao khách.
5. Chọn xe/khu vực chủ lực; thống nhất mẫu chất lượng hình ảnh và ngân sách render bằng đo thực tế.
6. Phỏng vấn nhóm khách mục tiêu; chốt PRD, tám bài v1, phạm vi ngoài v1 và người chịu trách nhiệm từng gate.

Backlog có owner, phụ thuộc và điều kiện hoàn thành nằm ở [UPGRADE_BACKLOG.csv](D:/project/simracing/reports/commercial_readiness_2026-09-29/UPGRADE_BACKLOG.csv). Ma trận kiểm thử chi tiết nằm ở [QA_RELEASE_MATRIX.md](D:/project/simracing/reports/commercial_readiness_2026-09-29/QA_RELEASE_MATRIX.md).

## Nguồn chính

- [README phần mềm hiện tại](D:/project/simracing/simracing_game_native/README.md), [GameManager và nội dung Career](D:/project/simracing/simracing_game_native/src/core/game_manager.gd).
- [Xác minh firmware/rig trước đợt đánh giá](<D:/project/simracing/firmware-Arduino IDE/VERIFICATION.md>): ghi rõ giới hạn chưa đo trên rig thật.
- [Profile](D:/project/simracing/simracing_game_native/src/core/progression_manager.gd), [hiệu chỉnh rig](D:/project/simracing/simracing_game_native/src/core/rig_settings.gd), [màn hình hiệu chỉnh](D:/project/simracing/simracing_game_native/src/ui/rig_settings.gd).
- [Script build rig](D:/project/simracing/tools/build_rig_game.ps1), [preset xuất bản](D:/project/simracing/simracing_game_native/export_presets.cfg), [báo cáo chuyển đổi Audi](D:/project/simracing/simracing_game_native/assets/models/audi_a4_traffic.report.json).
- Tài liệu chính thức Godot đã dẫn cạnh các nhận định về engine, LOD và giấy phép; các ngưỡng nghiệm thu/lộ trình là đề xuất BA/QA cho dự án này.
