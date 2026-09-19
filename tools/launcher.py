# -*- coding: utf-8 -*-
"""
SimRacing Pro 3D - Dedicated Launcher & Remote Auto-Updater
Khởi động game độc lập và tự động kiểm tra/tải bản cập nhật từ xa
"""

import os
import sys
import json
import socket
import threading
import time
import subprocess
import urllib.request
import urllib.error
import tkinter as tk
from tkinter import ttk, messagebox

CONFIG_FILE = "updater_config.json"
DEFAULT_CONFIG = {
    "version": "1.0.0",
    "update_url": "https://raw.githubusercontent.com/your-username/simracing/main/version.json",
    "game_exe": "SimRacing.exe",
    "game_pck": "SimRacing.pck",
    "auto_launch_delay": 3
}

def get_base_dir():
    if getattr(sys, 'frozen', False):
        return os.path.dirname(sys.executable)
    return os.path.dirname(os.path.abspath(__file__))

BASE_DIR = get_base_dir()

def load_config():
    cfg_path = os.path.join(BASE_DIR, CONFIG_FILE)
    if os.path.exists(cfg_path):
        try:
            with open(cfg_path, 'r', encoding='utf-8') as f:
                cfg = json.load(f)
                for k, v in DEFAULT_CONFIG.items():
                    if k not in cfg:
                        cfg[k] = v
                return cfg
        except Exception:
            pass
    save_config(DEFAULT_CONFIG)
    return DEFAULT_CONFIG.copy()

def save_config(cfg):
    cfg_path = os.path.join(BASE_DIR, CONFIG_FILE)
    try:
        with open(cfg_path, 'w', encoding='utf-8') as f:
            json.dump(cfg, f, indent=4, ensure_ascii=False)
    except Exception as e:
        print("Lỗi lưu config:", e)

class SimRacingLauncher(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title("SimRacing Pro 3D - Auto Launcher")
        self.geometry("680x450")
        self.resizable(False, False)
        self.configure(bg="#141414")

        self.cfg = load_config()
        self.countdown = self.cfg.get("auto_launch_delay", 3)
        self.is_updating = False
        self.auto_launch_active = True

        self._init_ui()
        self.after(300, self._start_background_checks)

    def _init_ui(self):
        header = tk.Frame(self, bg="#1E1E1E", height=75)
        header.pack(fill="x", side="top")

        title_lbl = tk.Label(header, text="🏎️ SIMRACING PRO 3D", font=("Segoe UI", 18, "bold"), fg="#E63946", bg="#1E1E1E")
        title_lbl.pack(anchor="w", padx=25, pady=(12, 2))

        sub_lbl = tk.Label(header, text="Hệ Thống Mô Phỏng Lái Xe Chuyên Nghiệp | Tích Hợp Ethernet ESP32 W5500", font=("Segoe UI", 9), fg="#A0A0A0", bg="#1E1E1E")
        sub_lbl.pack(anchor="w", padx=25, pady=(0, 10))

        body = tk.Frame(self, bg="#141414", padx=25, pady=15)
        body.pack(fill="both", expand=True)

        info_frame = tk.Frame(body, bg="#222222", bd=1, relief="flat", padx=15, pady=10)
        info_frame.pack(fill="x", pady=(0, 12))

        self.ver_lbl = tk.Label(info_frame, text="Phiên bản cài đặt: v" + str(self.cfg.get("version", "1.0.0")), font=("Segoe UI", 11, "bold"), fg="#FFFFFF", bg="#222222")
        self.ver_lbl.pack(anchor="w")

        self.status_lbl = tk.Label(info_frame, text="Đang khởi động kiểm tra hệ thống...", font=("Segoe UI", 10), fg="#F4A261", bg="#222222")
        self.status_lbl.pack(anchor="w", pady=(4, 0))

        self.log_text = tk.Text(body, bg="#1A1A1A", fg="#CCCCCC", font=("Consolas", 9), height=6, bd=0, padx=10, pady=8)
        self.log_text.pack(fill="both", expand=True, pady=(0, 12))
        self.log_text.insert("1.0", "[HỆ THỐNG] Sẵn sàng kiểm tra cập nhật và kết nối phần cứng...")
        self.log_text.configure(state="disabled")

        self.progress_var = tk.DoubleVar(value=0.0)
        self.progress_bar = ttk.Progressbar(body, variable=self.progress_var, maximum=100.0)
        self.progress_bar.pack(fill="x", pady=(0, 12))

        footer = tk.Frame(self, bg="#141414", padx=25)
        footer.pack(fill="x", side="bottom", pady=(0, 15))

        self.btn_play = tk.Button(footer, text="BẮT ĐẦU CHƠI (" + str(self.countdown) + "s)", font=("Segoe UI", 12, "bold"), bg="#E63946", fg="#FFFFFF", activebackground="#D62839", activeforeground="#FFFFFF", bd=0, padx=22, pady=8, cursor="hand2", command=self.launch_game)
        self.btn_play.pack(side="right")

        self.btn_update = tk.Button(footer, text="🔄 Kiểm tra Cập nhật", font=("Segoe UI", 9), bg="#333333", fg="#E0E0E0", activebackground="#444444", activeforeground="#FFFFFF", bd=0, padx=12, pady=8, cursor="hand2", command=self.manual_check_update)
        self.btn_update.pack(side="left", padx=(0, 10))

        self.btn_hardware = tk.Button(footer, text="🔌 Test ESP32 Ethernet", font=("Segoe UI", 9), bg="#333333", fg="#E0E0E0", activebackground="#444444", activeforeground="#FFFFFF", bd=0, padx=12, pady=8, cursor="hand2", command=self.test_esp32_connection)
        self.btn_hardware.pack(side="left")

    def log(self, message):
        self.log_text.configure(state="normal")
        self.log_text.insert("end", "\n" + message)
        self.log_text.see("end")
        self.log_text.configure(state="disabled")

    def _start_background_checks(self):
        t = threading.Thread(target=self._check_for_updates, daemon=True)
        t.start()
        self._start_countdown_timer()

    def _start_countdown_timer(self):
        if self.countdown > 0 and self.auto_launch_active and not self.is_updating:
            self.btn_play.config(text="BẮT ĐẦU CHƠI (" + str(self.countdown) + "s)")
            self.countdown -= 1
            self.after(1000, self._start_countdown_timer)
        elif self.countdown == 0 and self.auto_launch_active and not self.is_updating:
            self.launch_game()

    def stop_countdown(self):
        self.auto_launch_active = False
        self.btn_play.config(text="BẮT ĐẦU CHƠI NGAY")

    def manual_check_update(self):
        self.stop_countdown()
        self.status_lbl.config(text="Đang kiểm tra máy chủ cập nhật...", fg="#F4A261")
        t = threading.Thread(target=self._check_for_updates, args=(True,), daemon=True)
        t.start()

    def _check_for_updates(self, manual=False):
        update_url = self.cfg.get("update_url", "")
        current_ver = self.cfg.get("version", "1.0.0")

        if not update_url or "your-username" in update_url:
            self.status_lbl.config(text="✅ Phiên bản v" + current_ver + " (Sẵn Sàng)", fg="#2A9D8F")
            self.log("[INFO] Trò chơi đã sẵn sàng khởi động.")
            return

        try:
            req = urllib.request.Request(update_url, headers={"User-Agent": "SimRacingLauncher/1.0"})
            with urllib.request.urlopen(req, timeout=5) as response:
                if response.status == 200:
                    data = json.loads(response.read().decode("utf-8"))
                    latest_ver = data.get("latest_version", current_ver)
                    pck_url = data.get("pck_url", "")
                    changelog = data.get("changelog", "")

                    if self._version_tuple(latest_ver) > self._version_tuple(current_ver):
                        self.stop_countdown()
                        self.status_lbl.config(text="⭐ Có bản cập nhật mới: v" + latest_ver + "!", fg="#E76F51")
                        self.log("[CẬP NHẬT] Đã có phiên bản mới: v" + latest_ver)
                        if changelog:
                            self.log("[GHI CHÚ]:\n" + changelog)
                        self._prompt_and_download_update(latest_ver, pck_url)
                    else:
                        self.status_lbl.config(text="✅ Đang ở phiên bản mới nhất: v" + current_ver, fg="#2A9D8F")
                        self.log("[INFO] Trò chơi đã ở phiên bản mới nhất.")
        except Exception as e:
            self.status_lbl.config(text="✅ Chơi Ngoại Tuyến (Offline) | v" + current_ver, fg="#2A9D8F")
            self.log("[OFFLINE] Không có kết nối mạng tới máy chủ. Vào game bình thường.")

    def _version_tuple(self, ver_str):
        try:
            return tuple(map(int, ver_str.replace("v", "").split(".")))
        except:
            return (0, 0, 0)

    def _prompt_and_download_update(self, new_ver, pck_url):
        if not pck_url:
            self.log("[LỖI] Link tải pck_url trống!")
            return

        self.is_updating = True
        self.stop_countdown()
        self.btn_play.config(state="disabled", text="ĐANG TẢI BẢN MỚI...")
        self.log("[DOWNLOAD] Đang tải gói tài nguyên SimRacing.pck v" + new_ver + "...")

        def download_worker():
            target_pck = os.path.join(BASE_DIR, self.cfg.get("game_pck", "SimRacing.pck"))
            tmp_pck = target_pck + ".tmp"
            try:
                req = urllib.request.Request(pck_url, headers={"User-Agent": "SimRacingLauncher/1.0"})
                with urllib.request.urlopen(req) as resp:
                    total_size = int(resp.headers.get('Content-Length', 0))
                    downloaded = 0
                    chunk_size = 1024 * 512

                    with open(tmp_pck, 'wb') as f_out:
                        while True:
                            chunk = resp.read(chunk_size)
                            if not chunk:
                                break
                            f_out.write(chunk)
                            downloaded += len(chunk)
                            if total_size > 0:
                                percent = (downloaded / total_size) * 100.0
                                self.progress_var.set(percent)
                                mb_down = downloaded / (1024*1024)
                                mb_tot = total_size / (1024*1024)
                                self.status_lbl.config(text="Đang tải: {:.1f}MB / {:.1f}MB ({:.1f}%)".format(mb_down, mb_tot, percent))

                if os.path.exists(target_pck):
                    backup_pck = target_pck + ".bak"
                    if os.path.exists(backup_pck):
                        os.remove(backup_pck)
                    os.rename(target_pck, backup_pck)

                os.rename(tmp_pck, target_pck)

                self.cfg["version"] = new_ver
                save_config(self.cfg)
                self.ver_lbl.config(text="Phiên bản cài đặt: v" + new_ver)
                self.status_lbl.config(text="🎉 Cập nhật thành công lên v" + new_ver + "!", fg="#2A9D8F")
                self.log("[SUCCESS] Đã cập nhật thành công SimRacing.pck!")
            except Exception as ex:
                self.status_lbl.config(text="❌ Lỗi tải bản cập nhật!", fg="#E63946")
                self.log("[LỖI CẬP NHẬT] " + str(ex))
                if os.path.exists(tmp_pck):
                    try: os.remove(tmp_pck)
                    except: pass
            finally:
                self.is_updating = False
                self.btn_play.config(state="normal", text="BẮT ĐẦU CHƠI NGAY")

        t = threading.Thread(target=download_worker, daemon=True)
        t.start()

    def test_esp32_connection(self):
        self.stop_countdown()
        self.log("[TEST HARDWARE] Đang lắng nghe UDP 9999 từ ESP32...")

        def test_worker():
            sock = None
            try:
                sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
                sock.settimeout(2.0)
                sock.bind(("0.0.0.0", 9999))

                data, addr = sock.recvfrom(256)
                self.log("[HARDWARE OK] 🟢 ĐÃ NHẬN TÍN HIỆU TỪ ESP32: {}:{} ({} bytes)".format(addr[0], addr[1], len(data)))
                messagebox.showinfo("Kết Nối Phần Cứng", "🟢 KẾT NỐI THÀNH CÔNG!\n\nĐã nhận gói tin UDP từ ESP32 tại: " + str(addr[0]) + "\nVô lăng, bàn đạp, cần số đã sẵn sàng!")
            except socket.timeout:
                self.log("[HARDWARE WARNING] 🟡 Chưa nhận được dữ liệu UDP 9999 trong 2 giây.")
                messagebox.showwarning("Kết Nối Phần Cứng", "🟡 CHƯA THẤY TÍN HIỆU TỪ ESP32!\n\n1. Kiểm tra dây mạng LAN kết nối máy tính.\n2. Đảm bảo mạch ESP32 W5500 đã cấp nguồn.\n(Bạn vẫn có thể chơi bằng bàn phím W/A/S/D bình thường)")
            except Exception as e:
                self.log("[HARDWARE ERROR] Lỗi: " + str(e))
            finally:
                if sock:
                    sock.close()

        t = threading.Thread(target=test_worker, daemon=True)
        t.start()

    def launch_game(self):
        self.stop_countdown()
        game_exe = os.path.join(BASE_DIR, self.cfg.get("game_exe", "SimRacing.exe"))

        if not os.path.exists(game_exe):
            self.log("[LỖI] Không tìm thấy file: " + game_exe)
            messagebox.showerror("Lỗi Khởi Động", "Không tìm thấy file " + self.cfg.get("game_exe", "SimRacing.exe"))
            return

        self.log("[LAUNCH] Đang mở SimRacing Pro 3D...")
        try:
            subprocess.Popen([game_exe], cwd=BASE_DIR)
            self.destroy()
        except Exception as e:
            self.log("[LỖI] Không thể mở game: " + str(e))

if __name__ == '__main__':
    app = SimRacingLauncher()
    app.mainloop()
