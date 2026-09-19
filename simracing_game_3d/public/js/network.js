/**
 * @file network.js
 * @brief Quản lý kết nối mạng WebSocket / Ethernet UDP và xử lý tín hiệu đầu vào phần cứng
 * @author Senior Systems & Network Engineer
 */

class SimNetworkManager {
    constructor() {
        this.ws = null;
        this.connected = false;

        // Trạng thái phần cứng đã qua lọc (Filtered State)
        this.hardwareState = {
            connected: false,
            protocol: 'None',
            steer: 0.0,         // -1.0 .. 1.0
            throttle: 0.0,      // 0.0 .. 1.0
            brake: 0.0,         // 0.0 .. 1.0
            clutch: 0.0,        // 0.0 .. 1.0
            gear: 0,            // 0: N, 1..6: Gears, 7: R
            ignition: true,
            engineStart: false,
            hazard: false,
            headlights: 0,
            wipers: 0,
            horn: false,
            turnLeft: false,
            turnRight: false,
            joyCamX: 0.0,
            joyCamY: 0.0,
            joyBtn: false,
            timestamp: 0,
            pps: 0
        };

        // Bàn phím dự phòng (Keyboard Fallback)
        this.keys = {};
        this.virtualRigActive = false;

        this.initWebSocket();
        this.initKeyboardListeners();
    }

    initWebSocket() {
        const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:';
        const wsUrl = `${protocol}//${window.location.hostname || 'localhost'}:${window.location.port || 8080}`;

        console.log(`[Network] Đang kết nối WebSocket tới ${wsUrl}...`);
        this.ws = new WebSocket(wsUrl);

        this.ws.onopen = () => {
            console.log('[Network] WebSocket đã kết nối thành công!');
            this.connected = true;
        };

        this.ws.onmessage = (event) => {
            try {
                const msg = JSON.parse(event.data);
                if (msg.type === 'hardware_state') {
                    // Lọc tín hiệu bằng EMA (Exponential Moving Average) để giảm nhiễu ADC
                    this.applyFilter(msg.data);
                }
            } catch (e) {
                console.error('[Network Parse Error]', e);
            }
        };

        this.ws.onclose = () => {
            console.warn('[Network] WebSocket ngắt kết nối. Đang thử kết nối lại sau 2 giây...');
            this.connected = false;
            setTimeout(() => this.initWebSocket(), 2000);
        };

        this.ws.onerror = (err) => {
            console.error('[Network Error]', err);
        };
    }

    applyFilter(raw) {
        const alpha = 0.6; // Hệ số lọc EMA

        // Nếu phần cứng vật lý gửi gói tin, ưu tiên phần cứng
        if (raw.connected) {
            this.hardwareState.connected = true;
            this.hardwareState.protocol = raw.protocol;
            this.hardwareState.pps = raw.pps;
            this.hardwareState.timestamp = raw.timestamp;

            // Lọc trục vô lăng (Deadzone 1% ở tâm)
            let rawSteer = raw.steer;
            if (Math.abs(rawSteer) < 0.01) rawSteer = 0;
            this.hardwareState.steer = this.hardwareState.steer * (1 - alpha) + rawSteer * alpha;

            // Lọc bàn đạp
            this.hardwareState.throttle = this.hardwareState.throttle * (1 - alpha) + raw.throttle * alpha;
            this.hardwareState.brake = this.hardwareState.brake * (1 - alpha) + raw.brake * alpha;
            this.hardwareState.clutch = this.hardwareState.clutch * (1 - alpha) + raw.clutch * alpha;

            // Nút bấm & Cần số
            this.hardwareState.gear = raw.gear;
            this.hardwareState.ignition = raw.ignition;
            this.hardwareState.engineStart = raw.engineStart;
            this.hardwareState.hazard = raw.hazard;
            this.hardwareState.headlights = raw.headlights;
            this.hardwareState.wipers = raw.wipers;
            this.hardwareState.horn = raw.horn;
            this.hardwareState.turnLeft = raw.turnLeft;
            this.hardwareState.turnRight = raw.turnRight;
            this.hardwareState.joyCamX = raw.joyCamX;
            this.hardwareState.joyCamY = raw.joyCamY;
            this.hardwareState.joyBtn = raw.joyBtn;
        } else {
            // Không có phần cứng cắm -> Chuyển sang chế độ bàn phím / buồng lái ảo
            this.hardwareState.connected = false;
            this.hardwareState.protocol = 'Bàn phím & Buồng Lái Ảo';
            this.hardwareState.pps = 0;
        }
    }

    initKeyboardListeners() {
        window.addEventListener('keydown', (e) => {
            if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', ' '].includes(e.key)) {
                e.preventDefault();
            }
            this.keys[e.key.toLowerCase()] = true;
            this.keys[e.code] = true;

            // Phím tắt đổi số: 0 = N, 1..6 = Số 1..6, R = Lùi
            if (e.key >= '0' && e.key <= '6') {
                this.hardwareState.gear = parseInt(e.key);
                if (window.simAudio) window.simAudio.playGearClunk();
            } else if (e.key.toLowerCase() === 'r') {
                this.hardwareState.gear = 7; // Số lùi
                if (window.simAudio) window.simAudio.playGearClunk();
            }

            // Phím tắt chức năng
            if (e.key.toLowerCase() === 'i') {
                this.hardwareState.ignition = !this.hardwareState.ignition;
            }
            if (e.key === 'Enter') {
                this.hardwareState.engineStart = true;
            }
            if (e.key.toLowerCase() === 'l') {
                this.hardwareState.headlights = (this.hardwareState.headlights + 1) % 3;
            }
            if (e.key.toLowerCase() === 'h') {
                this.hardwareState.horn = true;
            }
            if (e.key.toLowerCase() === 'v') {
                this.hardwareState.wipers = (this.hardwareState.wipers + 1) % 3;
            }
        });

        window.addEventListener('keyup', (e) => {
            this.keys[e.key.toLowerCase()] = false;
            this.keys[e.code] = false;

            if (e.key === 'Enter') {
                this.hardwareState.engineStart = false;
            }
            if (e.key.toLowerCase() === 'h') {
                this.hardwareState.horn = false;
            }
        });
    }

    update(dt) {
        // Nếu không có phần cứng cắm mạng, đọc liên tục từ bàn phím mỗi frame
        if (!this.hardwareState.connected) {
            this.updateFromKeyboard(dt);
        }
    }

    updateFromKeyboard(dt) {
        const safeDt = (typeof dt === 'number' && !isNaN(dt) && dt > 0) ? dt : 0.01;
        const rate = Math.min(1.0, 8.0 * safeDt);

        // Vô lăng (A / D hoặc Mũi tên Trái / Phải)
        let targetSteer = 0;
        if (this.keys['a'] || this.keys['arrowleft']) targetSteer -= 1.0;
        if (this.keys['d'] || this.keys['arrowright']) targetSteer += 1.0;
        const currentSteer = Number.isFinite(this.hardwareState.steer) ? this.hardwareState.steer : 0;
        this.hardwareState.steer = currentSteer + (targetSteer - currentSteer) * Math.min(1.0, 18.0 * safeDt);

        // Ga (W hoặc Mũi tên Lên)
        let targetThrottle = (this.keys['w'] || this.keys['arrowup']) ? 1.0 : 0.0;
        const currentThrottle = Number.isFinite(this.hardwareState.throttle) ? this.hardwareState.throttle : 0;
        this.hardwareState.throttle = Math.max(0.0, Math.min(1.0, currentThrottle + (targetThrottle - currentThrottle) * rate));

        // Phanh (S hoặc Mũi tên Xuống)
        let targetBrake = (this.keys['s'] || this.keys['arrowdown']) ? 1.0 : 0.0;
        const currentBrake = Number.isFinite(this.hardwareState.brake) ? this.hardwareState.brake : 0;
        this.hardwareState.brake = Math.max(0.0, Math.min(1.0, currentBrake + (targetBrake - currentBrake) * rate));

        // Côn (Phím C hoặc Space)
        const currentClutch = Number.isFinite(this.hardwareState.clutch) ? this.hardwareState.clutch : 0;
        if (this.keys['c'] || this.keys[' '] || this.keys['space']) {
            this.hardwareState.clutch = Math.min(1.0, currentClutch + 10.0 * safeDt);
        } else {
            this.hardwareState.clutch = Math.max(0.0, currentClutch - 8.0 * safeDt);
        }

        // Đề nổ: phím Enter
        if (this.keys['enter']) {
            this.hardwareState.engineStart = true;
        }
    }

    // Gửi FFB & Telemetry về ESP32-S3 qua Ethernet UDP
    sendFeedback(telemetry) {
        if (!this.connected || !this.ws || this.ws.readyState !== WebSocket.OPEN) return;

        this.ws.send(JSON.stringify({
            type: 'ffb_and_telemetry',
            payload: {
                torque: telemetry.ffbTorque || 0,
                speed: telemetry.speed || 0,
                rpm: telemetry.rpm || 0,
                gear: telemetry.gear || 0,
                waterTemp: telemetry.waterTemp || 90,
                fuel: telemetry.fuel || 100,
                flags: telemetry.flags || 0,
                rumbleFreq: telemetry.rumbleFreq || 0,
                rumbleMag: telemetry.rumbleMag || 0
            }
        }));
    }
}

window.simNetwork = new SimNetworkManager();
