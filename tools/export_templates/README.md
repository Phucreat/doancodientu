# Windows runtime cho đóng gói

`windows_release_x86_64.exe` là runtime được giữ từ `build/SimRacing.exe` trước khi
dọn các build cũ; script xuất PCK mới từ source và đặt runtime cạnh PCK.
File EXE bị Git ignore, cần chép kèm khi bàn giao nguyên thư mục.

Trên máy clone mới, lấy `windows_release_x86_64.exe` từ bộ export templates
**Godot 4.3 stable** và đặt vào đây. Không dùng runtime khác phiên bản engine.
Nếu export trực tiếp từ Godot Editor, cài bộ export templates 4.3 trong Editor.
