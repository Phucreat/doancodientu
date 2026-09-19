"""
Simracing Hardware Rig Emulator & Telemetry Monitor
Giả lập buồng lái vật lý ESP32-S3 + W5500 qua Ethernet UDP (cả giao thức V1 và V2)
và nhận phản hồi lực FFB + Telemetry từ Game 3D.
"""

import sys
import socket
import struct
import time
from PyQt6.QtWidgets import (QApplication, QMainWindow, QWidget, QVBoxLayout, 
                             QHBoxLayout, QLabel, QSlider, QCheckBox, QPushButton, 
                             QGroupBox, QComboBox, QProgressBar, QTextEdit)
from PyQt6.QtCore import QTimer, Qt, QThread, pyqtSignal
from PyQt6.QtGui import QFont, QColor

# ==========================================
# CẤU HÌNH GIAO THỨC THEO SIMRACING_PROTOCOL.H
# ==========================================
# Gói V1: <HHHBBBBI (14 bytes)
FORMAT_V1 = '<HHHBBBBI'
SIZE_V1 = struct.calcsize(FORMAT_V1)

# Gói V2: <HHIihhhBHhhhh (28 bytes)
# uint16 magic (0x5349), uint16 version (2), uint32 timestamp, int32 encoder,
# uint16 throttle, uint16 brake, uint16 clutch, uint8 gear, uint16 buttons_mask,
# uint16 joyX, uint16 joyY, uint8 joyBtn, uint8 reserved
FORMAT_V2 = '<HHIiHHHBHhhBB'
SIZE_V2 = struct.calcsize(FORMAT_V2)

# Gói Feedback: <HhHHBBBBBHH (16 bytes)
# uint16 magic (0x4642), int16 ffb_torque, uint16 speed, uint16 rpm,
# uint8 gear, uint8 water_temp, uint8 fuel, uint8 flags, uint8 rumble_freq,
# uint8 rumble_mag, uint16 seq
FORMAT_FEEDBACK = '<HhHHBBBBBHH'
SIZE_FEEDBACK = struct.calcsize(FORMAT_FEEDBACK)

class FFBReceiverThread(QThread):
    feedback_received = pyqtSignal(dict)

    def __init__(self, port=9999):
        super().__init__()
        self.port = port
        self.running = True

    def run(self):
        # Lắng nghe phản hồi từ Game
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        # Gán port khác nếu chạy cùng máy, hoặc nhận từ socket client
        try:
            sock.bind(('0.0.0.0', 9998))
        except Exception:
            return

        sock.settimeout(0.5)
        while self.running:
            try:
                data, addr = sock.recvfrom(256)
                if len(data) >= SIZE_FEEDBACK:
                    unpacked = struct.unpack(FORMAT_FEEDBACK, data[:SIZE_FEEDBACK])
                    if unpacked[0] == 0x4642:
                        fb = {
                            'torque': unpacked[1],
                            'speed': unpacked[2] / 10.0,
                            'rpm': unpacked[3],
                            'gear': unpacked[4],
                            'water_temp': unpacked[5],
                            'fuel': unpacked[6],
                            'flags': unpacked[7],
                            'rumble_mag': unpacked[9]
                        }
                        self.feedback_received.emit(fb)
            except socket.timeout:
                continue
            except Exception:
                break
        sock.close()

    def stop(self):
        self.running = False
        self.quit()

class RigEmulatorWindow(QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("Simracing Hardware Rig Emulator & FFB Inspector (ESP32-S3 W5500)")
        self.resize(850, 700)

        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.target_ip = '127.0.0.1'
        self.target_port = 9999
        self.start_time = time.time()

        self.init_ui()

        # Timer gửi UDP 100Hz (10ms)
        self.send_timer = QTimer()
        self.send_timer.timeout.connect(self.send_udp_packet)
        self.send_timer.start(10)

        # Thread nhận FFB
        self.ffb_thread = FFBReceiverThread()
        self.ffb_thread.feedback_received.connect(self.on_feedback_received)
        self.ffb_thread.start()

    def init_ui(self):
        central = QWidget()
        self.setCentralWidget(central)
        layout = QVBoxLayout(central)

        self.setStyleSheet("""
            QMainWindow { background-color: #1a1e24; color: #ecf0f1; font-family: 'Segoe UI', Arial; }
            QGroupBox { border: 2px solid #34495e; border-radius: 8px; margin-top: 10px; font-weight: bold; color: #3498db; }
            QGroupBox::title { subcontrol-origin: margin; left: 10px; padding: 0 5px; }
            QLabel { color: #bdc3c7; font-size: 13px; }
            QSlider::groove:horizontal { height: 8px; background: #2c3e50; border-radius: 4px; }
            QSlider::sub-page:horizontal { background: #3498db; border-radius: 4px; }
            QSlider::handle:horizontal { background: #ecf0f1; width: 18px; margin-top: -5px; margin-bottom: -5px; border-radius: 9px; }
            QProgressBar { border: 1px solid #2c3e50; border-radius: 4px; text-align: center; color: white; background: #2c3e50; }
            QProgressBar::chunk { background-color: #2ecc71; }
        """)

        # 1. Chế độ giao thức
        proto_group = QGroupBox("GIAO THỨC TRUYỀN THÔNG ETHERNET UDP")
        proto_layout = QHBoxLayout()
        self.combo_proto = QComboBox()
        self.combo_proto.addItems(["Giao thức V2 (Pro Simracing - 28 Bytes)", "Giao thức V1 (Legacy Test - 14 Bytes)"])
        proto_layout.addWidget(QLabel("Chế độ truyền:"))
        proto_layout.addWidget(self.combo_proto)
        self.lbl_target = QLabel(f"Đích: {self.target_ip}:{self.target_port} (100Hz)")
        self.lbl_target.setStyleSheet("color: #2ecc71; font-weight: bold;")
        proto_layout.addWidget(self.lbl_target)
        proto_group.setLayout(proto_layout)
        layout.addWidget(proto_group)

        # 2. Vô lăng & 3 Bàn đạp (Analog)
        analog_group = QGroupBox("VÔ LĂNG & 3 BÀN ĐẠP (ANALOG 12-BIT: 0 - 4095)")
        analog_layout = QVBoxLayout()

        # Vô lăng
        self.slider_steering, self.lbl_steer_val = self.create_slider_row("Vô lăng (Encoder / Trục X):", -2048, 2048, 0, analog_layout)
        # Ga (PR3)
        self.slider_throttle, self.lbl_throttle_val = self.create_slider_row("Chân Ga (PR3 / Gas):", 0, 4095, 0, analog_layout)
        # Phanh (PR2)
        self.slider_brake, self.lbl_brake_val = self.create_slider_row("Chân Phanh (PR2 / Brake):", 0, 4095, 0, analog_layout)
        # Côn (PR1)
        self.slider_clutch, self.lbl_clutch_val = self.create_slider_row("Chân Côn (PR1 / Clutch):", 0, 4095, 0, analog_layout)

        analog_group.setLayout(analog_layout)
        layout.addWidget(analog_group)

        # 3. Cần số H-Shifter & Hộp nút
        box_group = QGroupBox("CẦN SỐ H-SHIFTER & HỘP NÚT ĐIỀU KHIỂN (MCP23017)")
        box_layout = QHBoxLayout()

        # Cần số
        gear_layout = QVBoxLayout()
        gear_layout.addWidget(QLabel("Cần số H-Pattern (U1..U6):"))
        self.combo_gear = QComboBox()
        self.combo_gear.addItems(["Số N (Mo / Neutral)", "Số 1", "Số 2", "Số 3", "Số 4", "Số 5", "Số 6", "Số R (Lùi)"])
        gear_layout.addWidget(self.combo_gear)
        box_layout.addLayout(gear_layout)

        # Công tắc
        btn_layout = QVBoxLayout()
        self.chk_ignition = QCheckBox("Công tắc Đánh lửa (Ignition GPA6)")
        self.chk_ignition.setChecked(True)
        self.chk_start = QCheckBox("Nút Đề nổ (Engine Start GPA7)")
        self.chk_hazard = QCheckBox("Đèn khẩn cấp (Hazard GPB0)")
        btn_layout.addWidget(self.chk_ignition)
        btn_layout.addWidget(self.chk_start)
        btn_layout.addWidget(self.chk_hazard)
        box_layout.addLayout(btn_layout)

        btn_layout2 = QVBoxLayout()
        self.chk_lights = QCheckBox("Bật Đèn Pha (Headlights GPB1)")
        self.chk_wipers = QCheckBox("Bật Gạt mưa (Wipers GPB3)")
        self.chk_horn = QCheckBox("Bấm Còi xe (Horn GPB5)")
        btn_layout2.addWidget(self.chk_lights)
        btn_layout2.addWidget(self.chk_wipers)
        btn_layout2.addWidget(self.chk_horn)
        box_layout.addLayout(btn_layout2)

        box_group.setLayout(box_layout)
        layout.addWidget(box_group)

        # 4. Phản hồi Lực FFB & Viễn trắc nhận từ Game
        ffb_group = QGroupBox("PHẢN HỒI LỰC (FFB) & TELEMETRY TỪ GAME GỬI VỀ")
        ffb_layout = QVBoxLayout()
        
        row_fb = QHBoxLayout()
        self.lbl_ffb_val = QLabel("Lực FFB Motor: 0")
        self.bar_ffb = QProgressBar()
        self.bar_ffb.setRange(-1000, 1000)
        self.bar_ffb.setValue(0)
        row_fb.addWidget(self.lbl_ffb_val)
        row_fb.addWidget(self.bar_ffb)
        ffb_layout.addLayout(row_fb)

        self.lbl_telemetry = QLabel("Vận tốc: 0.0 km/h | Vòng tua: 0 RPM | Số xe: N | Nhiệt độ nước: 90°C")
        self.lbl_telemetry.setStyleSheet("font-size: 14px; font-weight: bold; color: #f39c12;")
        ffb_layout.addWidget(self.lbl_telemetry)

        ffb_group.setLayout(ffb_layout)
        layout.addWidget(ffb_group)

    def create_slider_row(self, title, min_val, max_val, default_val, parent_layout):
        row = QHBoxLayout()
        lbl = QLabel(title)
        lbl.setFixedWidth(180)
        slider = QSlider(Qt.Orientation.Horizontal)
        slider.setRange(min_val, max_val)
        slider.setValue(default_val)
        val_lbl = QLabel(str(default_val))
        val_lbl.setFixedWidth(60)
        val_lbl.setAlignment(Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter)
        slider.valueChanged.connect(lambda v: val_lbl.setText(str(v)))

        row.addWidget(lbl)
        row.addWidget(slider)
        row.addWidget(val_lbl)
        parent_layout.addLayout(row)
        return slider, val_lbl

    def send_udp_packet(self):
        now_ms = int((time.time() - self.start_time) * 1000) & 0xFFFFFFFF
        proto_idx = self.combo_proto.currentIndex()

        if proto_idx == 0:
            # Gói V2 (28 bytes)
            magic = 0x5349
            version = 2
            steer = self.slider_steering.value()
            throttle = self.slider_throttle.value()
            brake = self.slider_brake.value()
            clutch = self.slider_clutch.value()
            gear = self.combo_gear.currentIndex() # 0..7

            mask = 0
            if self.chk_ignition.isChecked(): mask |= (1 << 0)
            if self.chk_start.isChecked(): mask |= (1 << 1)
            if self.chk_hazard.isChecked(): mask |= (1 << 2)
            if self.chk_lights.isChecked(): mask |= (1 << 3)
            if self.chk_wipers.isChecked(): mask |= (1 << 5)
            if self.chk_horn.isChecked(): mask |= (1 << 7)

            joyX = 2048
            joyY = 2048
            joyBtn = 0
            reserved = 0

            pkt = struct.pack(FORMAT_V2, magic, version, now_ms, steer, throttle, brake, clutch, gear, mask, joyX, joyY, joyBtn, reserved)
            self.sock.sendto(pkt, (self.target_ip, self.target_port))

        else:
            # Gói V1 (14 bytes)
            # Map steer (-2048..2048) sang joyX (0..4095)
            joyX = int(self.slider_steering.value() + 2048)
            joyY = 2048
            pr2 = self.slider_brake.value() if self.slider_brake.value() > 0 else self.slider_throttle.value()
            btnJoy = 0
            btnU1 = 1 if self.combo_gear.currentIndex() == 1 else 0
            btnIgnition = 1 if self.chk_ignition.isChecked() else 0
            btnHazard = 1 if self.chk_hazard.isChecked() else 0

            pkt = struct.pack(FORMAT_V1, joyX, joyY, pr2, btnJoy, btnU1, btnIgnition, btnHazard, now_ms)
            self.sock.sendto(pkt, (self.target_ip, self.target_port))

    def on_feedback_received(self, fb):
        self.bar_ffb.setValue(fb['torque'])
        self.lbl_ffb_val.setText(f"Lực FFB Motor: {fb['torque']} / 1000")
        gears = ['N', '1', '2', '3', '4', '5', '6', 'R']
        g_str = gears[fb['gear']] if fb['gear'] < len(gears) else 'N'
        self.lbl_telemetry.setText(
            f"Vận tốc: {fb['speed']:.1f} km/h | Vòng tua: {fb['rpm']} RPM | Số: {g_str} | Nước: {fb['water_temp']}°C | Rung: {fb['rumble_mag']}"
        )

    def closeEvent(self, event):
        self.send_timer.stop()
        self.ffb_thread.stop()
        self.sock.close()
        event.accept()

if __name__ == '__main__':
    app = QApplication(sys.argv)
    window = RigEmulatorWindow()
    window.show()
    sys.exit(app.exec())
