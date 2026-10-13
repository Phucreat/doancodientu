# Làm việc cùng nhóm

## Lấy source và chạy

Cài Git, Git LFS và Godot **4.3 stable** trước khi bắt đầu.

```powershell
git lfs install
git clone https://github.com/Phucreat/doancodientu.git
cd doancodientu
git lfs pull
git lfs fsck
```

Mở `simracing_game_native/project.godot` bằng Godot 4.3 và chờ import,
sau đó nhấn F5. Xem [README](README.md) để cài engine cho các script,
đóng gói và kết nối rig. Khi chưa có rig, game giữ phanh.

## Mỗi công việc dùng một nhánh

Chạy các lệnh dưới đây khi cây làm việc sạch; thay `ten-cong-viec` bằng tên ngắn
cho tính năng hoặc lỗi đang sửa.

```powershell
git switch main
git pull --ff-only
git switch -c feature/ten-cong-viec
```

Sau khi sửa, kiểm tra diff và chỉ stage các file thuộc công việc của mình:

```powershell
git diff --check
git status --short
git add duong/dan/file-da-sua
git commit -m "Mo ta thay doi"
git push -u origin feature/ten-cong-viec
```

Tạo Pull Request vào `main`, ghi mục đích, cách kiểm tra và nhờ thành viên khác
review trước khi merge. Không force-push `main`. Tránh cùng sửa một scene hoặc
model 3D trong hai nhánh vì các file này khó ghép xung đột.

## Kiểm tra và file cần giữ ngoài Git

- Khi sửa gameplay/protocol, chạy `tools/verify_foundation.ps1` theo README;
  sửa firmware thì xem `firmware-Arduino IDE/VERIFICATION.md`.
- Model runtime dùng Git LFS; luôn commit cùng file `.import` tương ứng nếu có.
- Không commit `.godot/`, build, engine EXE, log, mật khẩu hay token.
- Phân biệt test phần mềm với test rig thật; ghi rõ phần chưa kiểm tra.
- Các báo cáo có ngày cũ chỉ phản ánh trạng thái tại thời điểm ghi báo cáo.

Chủ repo mời từng tài khoản GitHub trong **Settings → Collaborators** và cấp
quyền ghi phù hợp. Thành viên cần chấp nhận lời mời trước khi push nhánh.
