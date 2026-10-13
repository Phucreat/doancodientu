# Nghiệm thu Surface 0.3.1 — 03/10/2026

- 32 kiểm tra trên Forward+ và 32 trên Compatibility: vật liệu override được giữ; vành/lốp được phân loại đúng; C không đổi camera, V đổi camera; mesh mặt đường liên tục hiện diện; thời tiết/wetness và cờ phản xạ đúng; chụp sáu cảnh mỗi backend.
- Kết quả chính thức: `visual_results.json`, `accepted_forward_plus.log`, `accepted_gl_compatibility.log`. Các log có tên probe hoặc final trước đó ghi lại quá trình phát hiện lỗi, không phải kết quả nghiệm thu cuối.
- 8 bộ hồi quy có kết quả tại `regression_final/test_results.json`. Ca checkpoint được chạy lại sau sửa vòng đời sky; các bộ còn lại đạt, gồm vật lý va chạm/gờ/nhà, rig và AI. Thời lượng cũ trong mục checkpoint là lần chạy bộ tổng trước retest; cờ retest ghi rõ việc chạy lại.
- Đã kiểm tra trực tiếp ảnh ngoại thất trời quang, mưa và đêm. Ảnh trên thư mục gốc dùng Forward+; thư mục `compatibility/` dùng OpenGL. Đây là góc camera kiểm thử, không phải bằng chứng một lượt chơi hoàn chỉnh.
- Lỗi mới đã xử lý trong quá trình nghiệm thu: fixture chỉ có collider không có metadata vật liệu; tái sử dụng InputEvent trong cùng frame; clone/local-to-scene Sky gây lỗi giải phóng radiance texture ở Compatibility 4.3; chờ frame_post_draw khi cửa sổ không vẽ. Cơ chế chụp hiện gọi force_draw.
- Kiểm tra gói EXE: `package_smoke.json`, `package_*.log` và `package_*.err.log`; chạy menu/hai map bằng backend mặc định. Manifest có SHA-256 nguồn, shader và PCK. Gói chính nằm trong `build/SimRacingRig`.

Chưa nghiệm thu: FPS/frame-time, chơi bền, HIL/FFB trên motor thật, quyền phân phối bộ tài sản CAD, toàn bộ mỹ thuật. Các cảnh vẫn dùng cây/nhà procedural đơn giản; sơn/kính/nội thất một số model còn cần authoring riêng. Cảnh đêm tối và phản xạ/đèn pha cần tiếp tục review trong góc lái thực. ObjectDB có thể còn cảnh báo khi thoát nhanh; không coi đây là release thương mại hoàn chỉnh.

Bản này nâng phần nhìn và sửa xung đột côn/camera; không thay đổi cấu hình motor, firmware hay mô hình bám lốp khi trời mưa. Xem `RESEARCH.md` để biết cơ sở kỹ thuật và kế hoạch tiếp theo.
