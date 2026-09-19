/**
 * @file server.js
 * @brief Máy chủ tích hợp Ethernet UDP Socket & WebSocket Real-Time Bridge cho Game 3D Simracing
 * @author Senior Game Systems Engineer
 */

const dgram = require('dgram');
const http = require('http');
const path = require('path');
const express = require('express');
const { WebSocketServer } = require('ws');

// ==========================================
// CẤU HÌNH HỆ THỐNG
// ==========================================
const HTTP_PORT = process.env.HTTP_PORT || 8080;
const UDP_PORT = process.env.UDP_PORT || 9999;
const UDP_HOST = '0.0.0.0';

const app = express();
app.use(express.static(path.join(__dirname, 'public')));

const server = http.createServer(app);
const wss = new WebSocketServer({ server });

// Thông tin phần cứng ESP32-S3 (được cập nhật động khi nhận gói)
let remoteClient = {
    address: null,
    port: null,
    lastSeen: 0,
    packetCount: 0,
    packetsPerSec: 0,
    protocolVersion: 'Chưa kết nối'
};

let packetCounter = 0;
let lastPpsCheck = Date.now();

// Trạng thái điều khiển hợp nhất
let currentHardwareState = {
    connected: false,
    protocol: 'None',
    steer: 0.0,         // -1.0 .. 1.0
    throttle: 0.0,      // 0.0 .. 1.0
    brake: 0.0,         // 0.0 .. 1.0
    clutch: 0.0,        // 0.0 .. 1.0
    gear: 0,            // 0: N, 1..6: Gears, 7: R
    ignition: true,     // Bật điện
    engineStart: false, // Bấm đề nổ
    hazard: false,      // Đèn cảnh báo
    headlights: 0,      // 0: Tắt, 1: Chiếu gần, 2: Chiếu xa
    wipers: 0,          // 0: Tắt, 1: Chậm, 2: Nhanh
    horn: false,        // Còi
    turnLeft: false,    // Xi-nhan trái
    turnRight: false,   // Xi-nhan phải
    joyCamX: 0.0,       // -1.0 .. 1.0
    joyCamY: 0.0,       // -1.0 .. 1.0
    joyBtn: false,
    timestamp: 0,
    pps: 0
};

// ==========================================
// 1. UDP SOCKET RECEIVER (ETHERNET W5500)
// ==========================================
const udpSocket = dgram.createSocket('udp4');

udpSocket.on('error', (err) => {
    console.error(`[UDP Lỗi] ${err.stack}`);
    udpSocket.close();
});

udpSocket.on('listening', () => {
    const addr = udpSocket.address();
    console.log(`[UDP Ethernet] Đang lắng nghe tại ${addr.address}:${addr.port}`);
});

udpSocket.on('message', (msg, rinfo) => {
    remoteClient.address = rinfo.address;
    remoteClient.port = rinfo.port;
    remoteClient.lastSeen = Date.now();
    packetCounter++;

    const len = msg.length;

    // --- PHÂN TÍCH GÓI V1 (14 BYTES) ---
    if (len === 14) {
        // Struct: <HHHBBBBI (Little Endian)
        const joyX = msg.readUInt16LE(0);
        const joyY = msg.readUInt16LE(2);
        const pedalPR2 = msg.readUInt16LE(4);
        const btnJoy = msg.readUInt8(6);
        const btnU1 = msg.readUInt8(7);
        const btnIgnition = msg.readUInt8(8);
        const btnHazard = msg.readUInt8(9);
        const timestamp = msg.readUInt32LE(10);

        // Chuẩn hóa trục vô lăng từ JoyX (0..4095, tâm ~2048)
        let steerNorm = (joyX - 2048) / 2048;
        steerNorm = Math.max(-1.0, Math.min(1.0, steerNorm));

        // Chuẩn hóa bàn đạp PR2 (0..4095)
        const pedalNorm = Math.max(0.0, Math.min(1.0, pedalPR2 / 4095));

        currentHardwareState.connected = true;
        currentHardwareState.protocol = 'V1 (Legacy 14B)';
        currentHardwareState.steer = steerNorm;
        currentHardwareState.throttle = pedalNorm; // Mặc định map PR2 sang Ga
        currentHardwareState.brake = 0.0;
        currentHardwareState.clutch = 0.0;
        currentHardwareState.gear = (btnU1 === 1) ? 1 : 0;
        currentHardwareState.ignition = (btnIgnition === 1);
        currentHardwareState.hazard = (btnHazard === 1);
        currentHardwareState.joyCamX = (joyX - 2048) / 2048;
        currentHardwareState.joyCamY = (joyY - 2048) / 2048;
        currentHardwareState.joyBtn = (btnJoy === 1);
        currentHardwareState.timestamp = timestamp;
    }

    // --- PHÂN TÍCH GÓI V2 (28 BYTES) ---
    else if (len >= 28) {
        const magic = msg.readUInt16LE(0);
        if (magic === 0x5349) { // 'SI'
            const version = msg.readUInt16LE(2);
            const timestamp = msg.readUInt32LE(4);
            const encoder = msg.readInt32LE(8); // Ticks encoder E38S6G5
            const throttle = msg.readUInt16LE(12); // PR3 (0..4095)
            const brake = msg.readUInt16LE(14);    // PR2 (0..4095)
            const clutch = msg.readUInt16LE(16);   // PR1 (0..4095)
            const gear = msg.readUInt8(18);        // 0: N, 1..6, 7: R
            const buttonsMask = msg.readUInt16LE(19);
            const joyX = msg.readInt16LE(21);
            const joyY = msg.readInt16LE(23);
            const joyBtn = msg.readUInt8(25);

            // Giới hạn xung encoder: ví dụ 2400 xung/vòng, tỷ lệ puly 4.2 = ~10080 xung/vòng
            // Hoặc nếu ESP32 gửi xung tương đối (-2048..2048)
            let steerNorm = 0.0;
            if (Math.abs(encoder) <= 2048) {
                steerNorm = encoder / 2048;
            } else {
                steerNorm = encoder / 10080; // Giới hạn quay ~900 độ
            }
            steerNorm = Math.max(-1.0, Math.min(1.0, steerNorm));

            currentHardwareState.connected = true;
            currentHardwareState.protocol = 'V2 (Pro 28B)';
            currentHardwareState.steer = steerNorm;
            currentHardwareState.throttle = Math.max(0.0, Math.min(1.0, throttle / 4095));
            currentHardwareState.brake = Math.max(0.0, Math.min(1.0, brake / 4095));
            currentHardwareState.clutch = Math.max(0.0, Math.min(1.0, clutch / 4095));
            currentHardwareState.gear = gear;

            // Giải mã bitmask nút bấm
            currentHardwareState.ignition = (buttonsMask & (1 << 0)) !== 0;
            currentHardwareState.engineStart = (buttonsMask & (1 << 1)) !== 0;
            currentHardwareState.hazard = (buttonsMask & (1 << 2)) !== 0;
            currentHardwareState.headlights = (buttonsMask & (1 << 4)) ? 2 : ((buttonsMask & (1 << 3)) ? 1 : 0);
            currentHardwareState.wipers = (buttonsMask & (1 << 6)) ? 2 : ((buttonsMask & (1 << 5)) ? 1 : 0);
            currentHardwareState.horn = (buttonsMask & (1 << 7)) !== 0;
            currentHardwareState.turnLeft = (buttonsMask & (1 << 8)) !== 0;
            currentHardwareState.turnRight = (buttonsMask & (1 << 9)) !== 0;

            currentHardwareState.joyCamX = (joyX - 2048) / 2048;
            currentHardwareState.joyCamY = (joyY - 2048) / 2048;
            currentHardwareState.joyBtn = (joyBtn === 1);
            currentHardwareState.timestamp = timestamp;
        }
    }

    broadcastTelemetryToWebClients();
});

// Tính toán tần số gói tin (Packets Per Second)
setInterval(() => {
    const now = Date.now();
    const elapsedSec = (now - lastPpsCheck) / 1000;
    currentHardwareState.pps = Math.round(packetCounter / elapsedSec);
    packetCounter = 0;
    lastPpsCheck = now;

    // Nếu quá 1.5 giây không có gói UDP -> đánh dấu mất kết nối phần cứng
    if (now - remoteClient.lastSeen > 1500) {
        currentHardwareState.connected = false;
        currentHardwareState.pps = 0;
    }
}, 1000);

udpSocket.bind(UDP_PORT, UDP_HOST);

// ==========================================
// 2. WEBSOCKET BRIDGE (WEB CLIENT <-> SERVER)
// ==========================================
wss.on('connection', (ws) => {
    console.log('[WebSocket] Trình duyệt 3D Client đã kết nối!');

    // Gửi ngay trạng thái hiện tại
    ws.send(JSON.stringify({ type: 'hardware_state', data: currentHardwareState }));

    ws.on('message', (message) => {
        try {
            const data = JSON.parse(message);

            // Nhận phản hồi FFB & Telemetry từ Game 3D để gửi về ESP32-S3
            if (data.type === 'ffb_and_telemetry') {
                sendFeedbackToHardware(data.payload);
            }
            // Nhận lệnh giả lập phần cứng ảo (Virtual Rig) từ web UI
            else if (data.type === 'virtual_hardware_input') {
                Object.assign(currentHardwareState, data.payload);
                broadcastTelemetryToWebClients();
            }
        } catch (e) {
            console.error('[WS Parse Lỗi]', e);
        }
    });

    ws.on('close', () => {
        console.log('[WebSocket] Client đã ngắt kết nối');
    });
});

function broadcastTelemetryToWebClients() {
    const msg = JSON.stringify({ type: 'hardware_state', data: currentHardwareState });
    wss.clients.forEach((client) => {
        if (client.readyState === 1) { // OPEN
            client.send(msg);
        }
    });
}

// ==========================================
// 3. GỬI GÓI PHẢN HỒI LỰC FFB & TELEMETRY VỀ ESP32
// ==========================================
let ffbSeq = 0;

function sendFeedbackToHardware(fb) {
    // fb: { torque, speed, rpm, gear, waterTemp, fuel, flags, rumbleFreq, rumbleMag }
    const buf = Buffer.alloc(16);
    buf.writeUInt16LE(0x4642, 0); // Magic 'FB'
    buf.writeInt16LE(Math.max(-1000, Math.min(1000, Math.round(fb.torque || 0))), 2);
    buf.writeUInt16LE(Math.max(0, Math.min(3500, Math.round((fb.speed || 0) * 10))), 4);
    buf.writeUInt16LE(Math.max(0, Math.min(12000, Math.round(fb.rpm || 0))), 6);
    buf.writeUInt8(Math.max(0, Math.min(7, fb.gear || 0)), 8);
    buf.writeUInt8(Math.max(0, Math.min(130, Math.round(fb.waterTemp || 90))), 9);
    buf.writeUInt8(Math.max(0, Math.min(100, Math.round(fb.fuel || 100))), 10);
    buf.writeUInt8(fb.flags || 0, 11);
    buf.writeUInt8(Math.max(0, Math.min(255, Math.round(fb.rumbleFreq || 0))), 12);
    buf.writeUInt8(Math.max(0, Math.min(255, Math.round(fb.rumbleMag || 0))), 13);
    buf.writeUInt16LE((ffbSeq++) & 0xFFFF, 14);

    // Gửi về kit ESP32-S3 nếu đã biết IP
    if (remoteClient.address && remoteClient.port) {
        udpSocket.send(buf, remoteClient.port, remoteClient.address, (err) => {
            if (err) console.error('[Gửi FFB Lỗi]', err);
        });
    }

    // Đồng thời gửi đến port 9998 (cho tool rig_emulator.py trên localhost)
    udpSocket.send(buf, 9998, '127.0.0.1', () => {});
}

// ==========================================
// 4. KHỞI CHẠY HTTP SERVER
// ==========================================
server.listen(HTTP_PORT, () => {
    console.log(`\n=============================================================`);
    console.log(`  SIMRACING 3D GAME & ETHERNET HARDWARE SERVER ĐÃ KHỞI CHẠY`);
    console.log(`  - Web 3D Interface: http://localhost:${HTTP_PORT}`);
    console.log(`  - Ethernet UDP Receiver: 0.0.0.0:${UDP_PORT}`);
    console.log(`  - FFB / Telemetry Feedback Loop: Đang chạy`);
    console.log(`=============================================================\n`);
});
