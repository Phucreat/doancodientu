/**
 * @file hud.js
 * @brief Quản lý hiển thị Bảng đồng hồ Taplo, Telemetry viễn trắc, G-Force và Buồng lái ảo
 * @author Senior UI/UX & Telemetry Engineer
 */

class SimHUD {
    constructor() {
        // Cache các phần tử DOM
        this.dom = {
            // Trạng thái kết nối
            statusDot: document.getElementById('status-dot'),
            statusLabel: document.getElementById('status-label'),
            statusDetails: document.getElementById('status-details'),

            // Cụm đồng hồ chính
            gear: document.getElementById('hud-gear'),
            speed: document.getElementById('hud-speed'),
            rpm: document.getElementById('hud-rpm'),
            rpmFill: document.getElementById('rpm-bar-fill'),
            shiftLeds: document.querySelectorAll('#shift-lights .led'),

            // Bàn đạp & FFB
            clutchFill: document.getElementById('pedal-clutch-fill'),
            clutchVal: document.getElementById('pedal-clutch-val'),
            brakeFill: document.getElementById('pedal-brake-fill'),
            brakeVal: document.getElementById('pedal-brake-val'),
            throttleFill: document.getElementById('pedal-throttle-fill'),
            throttleVal: document.getElementById('pedal-throttle-val'),
            ffbFill: document.getElementById('ffb-fill'),
            ffbVal: document.getElementById('ffb-val'),

            // Đèn báo
            indIgn: document.getElementById('ind-ign'),
            indEng: document.getElementById('ind-eng'),
            indHaz: document.getElementById('ind-haz'),
            indLight: document.getElementById('ind-light'),
            indTurnL: document.getElementById('ind-turn-l'),
            indTurnR: document.getElementById('ind-turn-r'),
            indWipe: document.getElementById('ind-wipe'),
            indHorn: document.getElementById('ind-horn'),
            indAbs: document.getElementById('ind-abs'),
            indTcs: document.getElementById('ind-tcs'),

            // G-Force & Lap Time
            gDot: document.getElementById('g-dot'),
            gReadout: document.getElementById('g-readout'),
            lapCurrent: document.getElementById('lap-current'),
            lapBest: document.getElementById('lap-best'),
            topSpeed: document.getElementById('hud-topspeed'),

            // Taplo cảm ứng
            tsTemp: document.getElementById('ts-temp'),
            tsFuel: document.getElementById('ts-fuel'),
            tsFfbLevel: document.getElementById('ts-ffb-level'),

            // Virtual Rig
            rigDrawer: document.getElementById('virtual-rig-drawer'),
            vSteer: document.getElementById('v-steer'),
            vSteerVal: document.getElementById('v-steer-val'),
            vThrottle: document.getElementById('v-throttle'),
            vThrottleVal: document.getElementById('v-throttle-val'),
            vBrake: document.getElementById('v-brake'),
            vBrakeVal: document.getElementById('v-brake-val'),
            vClutch: document.getElementById('v-clutch'),
            vClutchVal: document.getElementById('v-clutch-val'),
            btnGears: document.querySelectorAll('.btn-gear'),

            // Toast
            toast: document.getElementById('toast-msg')
        };

        this.initVirtualRigEvents();
    }

    initVirtualRigEvents() {
        // Đồng bộ thanh trượt buồng lái ảo
        if (this.dom.vSteer) {
            this.dom.vSteer.addEventListener('input', (e) => {
                const val = parseFloat(e.target.value);
                this.dom.vSteerVal.textContent = val.toFixed(2);
                window.simNetwork.hardwareState.steer = val;
            });
        }
        if (this.dom.vThrottle) {
            this.dom.vThrottle.addEventListener('input', (e) => {
                const val = parseFloat(e.target.value);
                this.dom.vThrottleVal.textContent = val.toFixed(2);
                window.simNetwork.hardwareState.throttle = val;
            });
        }
        if (this.dom.vBrake) {
            this.dom.vBrake.addEventListener('input', (e) => {
                const val = parseFloat(e.target.value);
                this.dom.vBrakeVal.textContent = val.toFixed(2);
                window.simNetwork.hardwareState.brake = val;
            });
        }
        if (this.dom.vClutch) {
            this.dom.vClutch.addEventListener('input', (e) => {
                const val = parseFloat(e.target.value);
                this.dom.vClutchVal.textContent = val.toFixed(2);
                window.simNetwork.hardwareState.clutch = val;
            });
        }

        // Cần số ảo
        this.dom.btnGears.forEach((btn) => {
            btn.addEventListener('click', () => {
                const gear = parseInt(btn.dataset.gear);
                window.simNetwork.hardwareState.gear = gear;
                if (window.simAudio) window.simAudio.playGearClunk();
            });
        });

        // Nút công tắc ảo
        const bindSwitch = (btnId, key) => {
            const el = document.getElementById(btnId);
            if (el) {
                el.addEventListener('click', () => {
                    window.simNetwork.hardwareState[key] = !window.simNetwork.hardwareState[key];
                    el.classList.toggle('active', window.simNetwork.hardwareState[key]);
                });
            }
        };

        bindSwitch('v-btn-ign', 'ignition');
        bindSwitch('v-btn-haz', 'hazard');
        bindSwitch('v-btn-turn-l', 'turnLeft');
        bindSwitch('v-btn-turn-r', 'turnRight');

        const btnStart = document.getElementById('v-btn-start');
        if (btnStart) {
            btnStart.addEventListener('mousedown', () => { window.simNetwork.hardwareState.engineStart = true; });
            btnStart.addEventListener('mouseup', () => { window.simNetwork.hardwareState.engineStart = false; });
        }

        const btnHorn = document.getElementById('v-btn-horn');
        if (btnHorn) {
            btnHorn.addEventListener('mousedown', () => { window.simNetwork.hardwareState.horn = true; });
            btnHorn.addEventListener('mouseup', () => { window.simNetwork.hardwareState.horn = false; });
        }

        const btnLights = document.getElementById('v-btn-lights');
        if (btnLights) {
            btnLights.addEventListener('click', () => {
                window.simNetwork.hardwareState.headlights = (window.simNetwork.hardwareState.headlights + 1) % 3;
                btnLights.classList.toggle('active', window.simNetwork.hardwareState.headlights > 0);
            });
        }

        const btnWipe = document.getElementById('v-btn-wipe');
        if (btnWipe) {
            btnWipe.addEventListener('click', () => {
                window.simNetwork.hardwareState.wipers = (window.simNetwork.hardwareState.wipers + 1) % 3;
                btnWipe.classList.toggle('active', window.simNetwork.hardwareState.wipers > 0);
            });
        }
    }

    showToast(msg) {
        if (!this.dom.toast) return;
        this.dom.toast.textContent = msg;
        this.dom.toast.classList.add('show');
        setTimeout(() => this.dom.toast.classList.remove('show'), 3000);
    }

    update(physics, hardware) {
        // 1. Trạng thái kết nối phần cứng Ethernet
        if (hardware.connected) {
            this.dom.statusDot.className = 'status-dot connected';
            this.dom.statusLabel.textContent = `ETHERNET: ${hardware.protocol.toUpperCase()}`;
            this.dom.statusDetails.textContent = `Tần số gói: ${hardware.pps} Hz | ESP32-S3 W5500`;
        } else {
            this.dom.statusDot.className = 'status-dot disconnected';
            this.dom.statusLabel.textContent = 'CHẾ ĐỘ BUỒNG LÁI ẢO (VIRTUAL RIG)';
            this.dom.statusDetails.textContent = 'Bàn phím PC (W/A/S/D) | Đang đợi Ethernet UDP...';
        }

        // 2. Tốc độ, Vòng tua & Số
        const gears = ['N', '1', '2', '3', '4', '5', '6', 'R'];
        const gearText = gears[hardware.gear] || 'N';
        this.dom.gear.textContent = gearText;
        if (gearText === 'R') this.dom.gear.style.color = '#e74c3c';
        else if (gearText === 'N') this.dom.gear.style.color = '#f1c40f';
        else this.dom.gear.style.color = '#ffffff';

        const speedVal = Number.isFinite(physics.speedKmh) ? Math.round(physics.speedKmh) : 0;
        const rpmVal = Number.isFinite(physics.rpm) ? Math.round(physics.rpm) : 0;
        this.dom.speed.textContent = speedVal;
        this.dom.rpm.textContent = rpmVal;

        const rpmPercent = Math.min(100, Math.max(0, (rpmVal / 8500) * 100));
        this.dom.rpmFill.style.width = `${rpmPercent}%`;

        // Dải đèn báo sang số Shift Lights (10 LEDs)
        const numLeds = this.dom.shiftLeds.length;
        const litCount = Math.floor((rpmVal / 8500) * numLeds);
        this.dom.shiftLeds.forEach((led, idx) => {
            if (idx < litCount) led.classList.add('lit');
            else led.classList.remove('lit');
        });

        // 3. Thanh đo 3 Bàn đạp (Pedal Inputs)
        const clutchPct = Number.isFinite(hardware.clutch) ? Math.round(hardware.clutch * 100) : 0;
        const brakePct = Number.isFinite(hardware.brake) ? Math.round(hardware.brake * 100) : 0;
        const throttlePct = Number.isFinite(hardware.throttle) ? Math.round(hardware.throttle * 100) : 0;

        this.dom.clutchFill.style.width = `${clutchPct}%`;
        this.dom.clutchVal.textContent = `${clutchPct}%`;

        this.dom.brakeFill.style.width = `${brakePct}%`;
        this.dom.brakeVal.textContent = `${brakePct}%`;

        this.dom.throttleFill.style.width = `${throttlePct}%`;
        this.dom.throttleVal.textContent = `${throttlePct}%`;

        // Lực phản hồi FFB
        const ffbVal = Number.isFinite(physics.ffbTorque) ? physics.ffbTorque : 0;
        this.dom.ffbFill.style.width = `${Math.min(100, Math.abs(ffbVal / 10))}%`;
        this.dom.ffbFill.style.left = ffbVal >= 0 ? '50%' : `${Math.max(0, 50 - Math.abs(ffbVal / 20))}%`;
        this.dom.ffbVal.textContent = `${ffbVal} / 1000`;

        // 4. Đèn báo táp-lô
        this.dom.indIgn.classList.toggle('active', hardware.ignition);
        this.dom.indIgn.classList.toggle('ign', hardware.ignition);

        this.dom.indEng.classList.toggle('active', physics.engineRunning);
        this.dom.indEng.classList.toggle('eng', physics.engineRunning);

        this.dom.indHaz.classList.toggle('active', hardware.hazard);
        this.dom.indHaz.classList.toggle('haz', hardware.hazard);

        this.dom.indLight.classList.toggle('active', hardware.headlights > 0);
        this.dom.indLight.classList.toggle('light', hardware.headlights > 0);

        this.dom.indTurnL.classList.toggle('active', hardware.turnLeft || hardware.hazard);
        this.dom.indTurnL.classList.toggle('turn', hardware.turnLeft || hardware.hazard);

        this.dom.indTurnR.classList.toggle('active', hardware.turnRight || hardware.hazard);
        this.dom.indTurnR.classList.toggle('turn', hardware.turnRight || hardware.hazard);

        this.dom.indWipe.classList.toggle('active', hardware.wipers > 0);
        this.dom.indWipe.classList.toggle('wipe', hardware.wipers > 0);

        this.dom.indHorn.classList.toggle('active', hardware.horn);
        this.dom.indHorn.classList.toggle('horn', hardware.horn);

        const absActive = (brakePct > 60 && speedVal > 15);
        this.dom.indAbs.classList.toggle('active', absActive);
        this.dom.indAbs.classList.toggle('abs', absActive);

        const tcsActive = (physics.maxLongitudinalSlip > 0.3 && throttlePct > 50);
        this.dom.indTcs.classList.toggle('active', tcsActive);
        this.dom.indTcs.classList.toggle('tcs', tcsActive);

        // 5. G-Force Friction Circle
        const gLat = Number.isFinite(physics.accelX) ? physics.accelX / 9.81 : 0;
        const gLong = Number.isFinite(physics.accelZ) ? physics.accelZ / 9.81 : 0;
        const maxG = 1.6; // Thang đo cực đại 1.6G
        const dotX = Math.max(-38, Math.min(38, (gLat / maxG) * 38));
        const dotY = Math.max(-38, Math.min(38, (-gLong / maxG) * 38));
        this.dom.gDot.style.transform = `translate(calc(-50% + ${dotX}px), calc(-50% + ${dotY}px))`;
        this.dom.gReadout.textContent = `LAT: ${Math.abs(gLat).toFixed(2)}G | LON: ${Math.abs(gLong).toFixed(2)}G`;

        // 6. Thời gian vòng đua & Tốc độ đỉnh
        const safeLapTime = Number.isFinite(physics.lapTime) ? physics.lapTime : 0;
        const m = Math.floor(safeLapTime / 60);
        const s = Math.floor(safeLapTime % 60);
        const ms = Math.floor((safeLapTime * 1000) % 1000);
        this.dom.lapCurrent.textContent = `${m}:${s.toString().padStart(2, '0')}.${ms.toString().padStart(3, '0')}`;
        const topSpeedVal = Number.isFinite(physics.topSpeedKmh) ? physics.topSpeedKmh : 0;
        this.dom.topSpeed.textContent = `${topSpeedVal.toFixed(1)} km/h`;

        // 7. Đồng bộ buồng lái ảo (nếu đang mở)
        this.dom.btnGears.forEach((btn) => {
            btn.classList.toggle('active', parseInt(btn.dataset.gear) === hardware.gear);
        });
    }
}
