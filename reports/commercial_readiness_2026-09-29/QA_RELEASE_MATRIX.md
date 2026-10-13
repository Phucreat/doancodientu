# Ma trận nghiệm thu phần mềm bán kèm rig

Đợt đánh giá 29–30/09/2026. Đây là **kế hoạch kiểm thử release**, không phải danh sách mọi mục đã đạt. Kết quả sáu suite được chạy trong đợt này nằm ở `test_results.json`; các phạm vi chưa chạy dưới đây vẫn phải được thực hiện.

## Quy ước và cách dùng backlog

- P0: chặn phân phối/đưa lực vào thử nghiệm khách hàng cho đến khi rủi ro thiết yếu được giải quyết và xác nhận. Một thiếu sót bằng chứng HIL hoặc giấy phép có thể là P0 dù chưa có lỗi xảy ra.
- P1: chức năng hoặc chất lượng quan trọng; bắt buộc đóng trước mốc phát hành liên quan.
- P2: có thể hoãn với phạm vi rõ, owner và chấp thuận của PO; không được đổi nhãn để né lỗi nghiêm trọng.
- Cỡ công việc CSV: S khoảng 1–3, M 4–8, L 9–15, XL 16–25 ngày-người thực hiện. Đây là khoảng lập kế hoạch thô, không phải báo giá. Không cộng thành thời gian lịch vì có phụ thuộc và nhiều vai trò. Ước lượng lại sau Sprint 1–2 và dành khoảng 25% dự phòng; hạng mục asset/HIL có thể vượt khoảng khi phải làm lại phần cứng hoặc thay tài nguyên.
- Owner trong backlog là vai trò đề xuất; PO phải chỉ định người cụ thể. Trạng thái Planned không có nghĩa đã được triển khai.

## Ma trận yêu cầu → kiểm thử

| ID | Yêu cầu/kịch bản | Phương pháp và tiêu chí | Backlog | Tình trạng bằng chứng |
|---|---|---|---|---|
| T01 | Phím R không cứu hộ khi chọn lùi | Nhấn/nhả/giữ; đổi keybinding; đồng thời pedal; chỉ một action có tác dụng | BL-05 | Probe xác nhận lỗi hiện tại |
| T02 | Mất rig không âm thầm chuyển sang lái bàn phím | Cắt gói khi xe đứng/chạy/lùi; giữ phanh hoặc pause theo đặc tả; thông báo và xác nhận khôi phục | BL-06 | Probe xác nhận phanh về 0 sau 336 ms |
| T03 | FFB về trạng thái an toàn | Rút Ethernet; tắt game; treo game; restart controller; mất màn hình điều khiển; đo tín hiệu/lực bằng rig và thiết bị phù hợp | BL-04;BL-06 | Chưa HIL; chỉ feedback loopback đã PASS |
| T04 | Pause/mất focus/chuyển scene | Pause/Alt-Tab/minimize/menu/loading/game exit; không còn lực cũ hoặc phát xung khi quay lại; không tự ARM | BL-04;BL-06 | Cần thử phần mềm và HIL |
| T05 | Reconnect khi ga đang đạp hoặc cần số đang gài | Không tự tiếp tục xe/lực; cần chuỗi nhả input/xác nhận đã định nghĩa | BL-06;BL-13 | Chưa chạy nghiệm thu |
| T06 | Gói sai, cũ, lặp, khác peer | Fuzz trường/độ dài/thứ tự và giới hạn tốc độ; không crash; không đổi peer trái quy trình | BL-13;BL-25 | Các ca cơ bản trong test_rig_protocol PASS; chưa fuzz/stress đầy đủ |
| T07 | Hiệu chỉnh từng bộ rig | Hai rig khác endpoints/encoder direction; disconnect giữa hiệu chỉnh; reboot; sai phiên bản | BL-09;BL-13 | Có test normalize/giao thức; chưa HIL đầy đủ |
| T08 | Đề máy và ngoại vi | Ignition/START/ga; đèn/còi/gạt mưa/xi nhan; nhả công tắc; mất nguồn input | BL-09;BL-19 | test_rig_engine và test_rig_accessories PASS; chưa cảm nhận cơ khí |
| T09 | Lùi, số tay và côn | Khởi hành, dừng, lên dốc, sang số, vào R khi đang tiến; kiểm policy trợ lái và stall | BL-11;BL-21 | Chưa có đầy đủ test chuỗi thao tác |
| T10 | Hoàn thành vòng đúng | Full lap; đi tắt; quay đầu; chạy gần đích >200m; cắt vạch sai chiều; reset | BL-07 | Probe logic xác nhận lỗ hổng; full-route exploit chưa chạy |
| T11 | Nhiệm vụ và phần thưởng | Đạt/trượt/cancel/retry; kết thúc trùng; đúng car/map/mode; save trước/sau kết quả | BL-07;BL-21;BL-22 | Có test cũ một số bài; chưa chạy lại toàn Career trong đợt này |
| T12 | Va chạm và địa hình | Gờ 12cm/40kmh; phanh gấp; tường/nhà; ngang/lùi; hard landing; xe gần không bị chạm | BL-10;BL-11 | test_physics_regressions PASS 120Hz trên máy hiện tại |
| T13 | Nhất quán theo bước vật lý và FPS | 60/120Hz; 30/60/120 FPS render; tải CPU/GPU; so quãng phanh/điểm va chạm trong dung sai chốt trước | BL-10;BL-23 | Có kết quả lịch sử 60/120Hz; đợt này chỉ chạy 120Hz |
| T14 | Nước/rơi khỏi map/cứu hộ | Rơi trong grace period; vào Area rồi mới đủ sâu; respawn khi đang chạm; thoát nước; không thưởng nhờ reset | BL-10;BL-25 | Hàm plunge/cứu hộ đã thử; chưa hết vòng đời Area |
| T15 | AI đi đúng làn và dừng | Cong/dốc/hàng xe/người chơi đứng yên/xe cắt ngang; nhiều xe 30 phút | BL-20 | test_traffic_lanes và test_traffic_following PASS; chưa soak traffic |
| T16 | Luật/biển/HUD nhất quán | Cùng dữ liệu giới hạn; theo chiều đường; ranh vùng; mode thể thao không phạt như đường công cộng | BL-20;BL-21 | Cần mở rộng nghiệm thu |
| T17 | Save và khôi phục | File mất/hỏng/sai kiểu/phiên bản cũ/ổ đầy/mất quyền; dừng đúng lúc ghi; backup/migration/rollback | BL-08 | Rà mã cho thấy còn thiếu bảo vệ; chưa chạy fault injection save |
| T18 | UI trên cấu hình giao khách | 720p/1080p/1440p khi được hỗ trợ; DPI 100/125/150%; tiếng Việt; bàn phím/rig; không che đồng hồ | BL-17;BL-18 | Chỉ xem ảnh cũ 20/09; cần nghiệm thu ảnh mới |
| T19 | Hình ảnh và âm thanh chuẩn | Ba camera cần hỗ trợ; ngày/đêm/mưa; gương; exposure; clipping; mức âm; nguồn asset | BL-14;BL-15;BL-19 | Chưa visual/audio acceptance release |
| T20 | Hiệu năng cảnh chuẩn | Đo FPS/frame-time p95/p99, CPU/GPU/VRAM/RAM, draw calls, load time; cảnh đông xe/mưa/gương | BL-23 | Chưa benchmark; test PASS không thay thế đo FPS |
| T21 | Vòng đời scene và chơi lâu | 50 vòng scene; 8 giờ mỗi PC nghiệm thu; đo RSS/object count theo thời gian sau warm-up; restart/resume | BL-27 | Có cảnh báo ObjectDB lúc thoát; chưa xác minh live leak |
| T22 | Cài đặt/nâng cấp máy sạch | Không có Godot/IDE; tài khoản tiêu chuẩn; thư mục có dấu; offline/firewall/cổng bận; gỡ/rollback | BL-24 | Chưa chạy trên máy sạch |
| T23 | Asset và gói phát hành | Đối chiếu mọi asset trong PCK với danh mục quyền; engine notices; version/hash/firmware compatibility | BL-03;BL-24 | Thiếu hồ sơ tập trung; chưa kết luận asset trái phép |
| T24 | Hỗ trợ và chẩn đoán | Giả lập 10 lỗi hay gặp; người hỗ trợ tìm nguyên nhân từ gói log; không cần quyền admin tùy tiện | BL-26 | Chưa nghiệm thu |
| T25 | Người mới sử dụng được | 10–20 khách mục tiêu, quan sát lần đầu; tỷ lệ tự hiệu chỉnh/hoàn thành bài; ghi lỗi và thời gian | BL-17;BL-28 | Chưa UAT |
| T26 | Giá trị của gói bán | Phỏng vấn nhu cầu, kỳ vọng và sẵn sàng trả tiền; thử giá trị cả gói rig; đo nhu cầu hỗ trợ | BL-01;BL-28;BL-29 | Chưa nghiên cứu thị trường, không suy từ đánh giá kỹ thuật |

## Mỗi ca cần lưu gì

Build/hash nguồn và PCK; firmware/revision rig; cấu hình PC/renderer/độ phân giải/preset; dữ liệu đầu vào và seed; precondition; thao tác; kết quả mong đợi; kết quả thực tế; ảnh/video/log/số đo; trạng thái PASS/FAIL/BLOCKED/NOT RUN; người thử và ngày thử. Test thất bại vì môi trường không được ghi PASS hoặc tự quy thành lỗi sản phẩm khi chưa phân tích.

Test HIL phải có người phụ trách rig và quy trình kiểm soát lực. Kế hoạch này không thay cho nghiệm thu điện/cơ hoặc chứng nhận an toàn thiết bị.

## Quy tắc phát hành và tái thử

1. Mỗi yêu cầu trọng yếu phải có ít nhất một ca bình thường và một ca lỗi/biên. Sáu suite cũ không đại diện toàn bộ ma trận.
2. P0/P1 phải có bằng chứng sửa và ca hồi quy tương ứng. QA kiểm tra lại phần bị ảnh hưởng, không chỉ yêu cầu dev nói đã sửa.
3. Gate A/B/C trong báo cáo chính là quyết định phát hành; PO ký với QA và người chịu trách nhiệm rig. Test runner exit=0 chỉ xác nhận chương trình đã kết thúc, không tự chứng nhận sản phẩm.
4. Lỗi phiên bản ngoài thị trường phải có cách tái hiện, phân loại và kế hoạch hotfix/rollback; không vá trực tiếp vào một EXE không truy vết được.
