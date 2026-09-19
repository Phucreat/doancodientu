/**
 * @file audio.js
 * @brief Bộ tổng hợp âm thanh động lực học thời gian thực (Procedural Web Audio Engine)
 * @author Senior Audio & Game Systems Engineer
 */

class SimAudioEngine {
    constructor() {
        this.ctx = null;
        this.enabled = false;

        // Động cơ
        this.engineOsc1 = null;
        this.engineOsc2 = null;
        this.engineGain = null;
        this.engineFilter = null;

        // Tiếng rít lốp (Tire Screech)
        this.screechNode = null;
        this.screechGain = null;
        this.screechFilter = null;

        // Tiếng gờ giảm tốc (Curb Rumble)
        this.rumbleOsc = null;
        this.rumbleGain = null;

        // Tiếng còi xe (Horn)
        this.hornOsc1 = null;
        this.hornOsc2 = null;
        this.hornGain = null;

        this.initialized = false;
    }

    init() {
        if (this.initialized) return;

        try {
            const AudioContext = window.AudioContext || window.webkitAudioContext;
            this.ctx = new AudioContext();

            // 1. Synth Động cơ
            this.engineOsc1 = this.ctx.createOscillator();
            this.engineOsc2 = this.ctx.createOscillator();
            this.engineGain = this.ctx.createGain();
            this.engineFilter = this.ctx.createBiquadFilter();

            this.engineOsc1.type = 'sawtooth';
            this.engineOsc2.type = 'triangle';
            this.engineOsc1.frequency.setValueAtTime(45, this.ctx.currentTime);
            this.engineOsc2.frequency.setValueAtTime(22.5, this.ctx.currentTime);

            this.engineFilter.type = 'lowpass';
            this.engineFilter.frequency.setValueAtTime(350, this.ctx.currentTime);

            this.engineGain.gain.setValueAtTime(0, this.ctx.currentTime);

            this.engineOsc1.connect(this.engineFilter);
            this.engineOsc2.connect(this.engineFilter);
            this.engineFilter.connect(this.engineGain);
            this.engineGain.connect(this.ctx.destination);

            this.engineOsc1.start();
            this.engineOsc2.start();

            // 2. Synth Tiếng rít lốp (White Noise + Bandpass)
            const bufferSize = this.ctx.sampleRate * 2;
            const noiseBuffer = this.ctx.createBuffer(1, bufferSize, this.ctx.sampleRate);
            const output = noiseBuffer.getChannelData(0);
            for (let i = 0; i < bufferSize; i++) {
                output[i] = Math.random() * 2 - 1;
            }

            this.screechNode = this.ctx.createBufferSource();
            this.screechNode.buffer = noiseBuffer;
            this.screechNode.loop = true;

            this.screechFilter = this.ctx.createBiquadFilter();
            this.screechFilter.type = 'bandpass';
            this.screechFilter.frequency.setValueAtTime(1100, this.ctx.currentTime);
            this.screechFilter.Q.setValueAtTime(4.0, this.ctx.currentTime);

            this.screechGain = this.ctx.createGain();
            this.screechGain.gain.setValueAtTime(0, this.ctx.currentTime);

            this.screechNode.connect(this.screechFilter);
            this.screechFilter.connect(this.screechGain);
            this.screechGain.connect(this.ctx.destination);
            this.screechNode.start();

            // 3. Synth Tiếng gờ giảm tốc (Curb Rumble)
            this.rumbleOsc = this.ctx.createOscillator();
            this.rumbleGain = this.ctx.createGain();
            this.rumbleOsc.type = 'sine';
            this.rumbleOsc.frequency.setValueAtTime(40, this.ctx.currentTime);
            this.rumbleGain.gain.setValueAtTime(0, this.ctx.currentTime);
            this.rumbleOsc.connect(this.rumbleGain);
            this.rumbleGain.connect(this.ctx.destination);
            this.rumbleOsc.start();

            // 4. Synth Còi xe
            this.hornOsc1 = this.ctx.createOscillator();
            this.hornOsc2 = this.ctx.createOscillator();
            this.hornGain = this.ctx.createGain();
            this.hornOsc1.type = 'sawtooth';
            this.hornOsc2.type = 'sawtooth';
            this.hornOsc1.frequency.setValueAtTime(415, this.ctx.currentTime);
            this.hornOsc2.frequency.setValueAtTime(495, this.ctx.currentTime);
            this.hornGain.gain.setValueAtTime(0, this.ctx.currentTime);
            this.hornOsc1.connect(this.hornGain);
            this.hornOsc2.connect(this.hornGain);
            this.hornGain.connect(this.ctx.destination);
            this.hornOsc1.start();
            this.hornOsc2.start();

            this.initialized = true;
            this.enabled = true;
        } catch (e) {
            console.warn('[Audio] Trình duyệt chưa cho phép phát âm thanh:', e);
        }
    }

    toggle() {
        if (!this.initialized) {
            this.init();
            return true;
        }
        if (this.ctx.state === 'suspended') {
            this.ctx.resume();
            this.enabled = true;
        } else if (this.enabled) {
            this.enabled = false;
            this.muteAll();
        } else {
            this.enabled = true;
        }
        return this.enabled;
    }

    muteAll() {
        if (!this.initialized) return;
        const now = this.ctx.currentTime;
        this.engineGain.gain.setTargetAtTime(0, now, 0.05);
        this.screechGain.gain.setTargetAtTime(0, now, 0.05);
        this.rumbleGain.gain.setTargetAtTime(0, now, 0.05);
        this.hornGain.gain.setTargetAtTime(0, now, 0.05);
    }

    update(physicsState, hardwareState) {
        if (!this.initialized || !this.enabled || !this.ctx) return;
        const now = this.ctx.currentTime;

        // 1. Cập nhật Âm thanh Động cơ
        if (physicsState.engineRunning) {
            // Tần số tỉ lệ với RPM: 800 RPM ~ 30Hz, 8000 RPM ~ 280Hz
            const baseFreq = 25 + (physicsState.rpm / 8000) * 260;
            this.engineOsc1.frequency.setTargetAtTime(baseFreq, now, 0.04);
            this.engineOsc2.frequency.setTargetAtTime(baseFreq * 0.5, now, 0.04);

            // Mở bộ lọc khi đạp ga
            const cutoff = 300 + (physicsState.rpm / 8000) * 1400 + (physicsState.throttle * 800);
            this.engineFilter.frequency.setTargetAtTime(cutoff, now, 0.05);

            // Âm lượng theo tải ga
            const vol = 0.15 + (physicsState.throttle * 0.25) + (physicsState.rpm / 8000) * 0.2;
            this.engineGain.gain.setTargetAtTime(vol, now, 0.04);
        } else {
            this.engineGain.gain.setTargetAtTime(0, now, 0.05);
        }

        // 2. Cập nhật Âm thanh Rít Lốp (Tire Screech)
        // Kích hoạt khi độ trượt ngang (slipAngle) hoặc trượt dọc (slipRatio) vượt ngưỡng bám
        const slip = Math.max(physicsState.maxLateralSlip || 0, physicsState.maxLongitudinalSlip || 0);
        if (slip > 0.2 && physicsState.speed > 5) {
            const screechVol = Math.min(0.4, (slip - 0.2) * 0.6);
            this.screechGain.gain.setTargetAtTime(screechVol, now, 0.03);
            const freq = 900 + Math.min(600, physicsState.speed * 8);
            this.screechFilter.frequency.setTargetAtTime(freq, now, 0.05);
        } else {
            this.screechGain.gain.setTargetAtTime(0, now, 0.05);
        }

        // 3. Cập nhật Âm thanh Gờ giảm tốc (Curb Rumble)
        if (physicsState.onCurb && physicsState.speed > 8) {
            const rumbleVol = Math.min(0.35, (physicsState.speed / 120) * 0.35);
            this.rumbleGain.gain.setTargetAtTime(rumbleVol, now, 0.02);
            this.rumbleOsc.frequency.setTargetAtTime(30 + physicsState.speed * 0.6, now, 0.02);
        } else {
            this.rumbleGain.gain.setTargetAtTime(0, now, 0.05);
        }

        // 4. Còi xe (GPB5)
        if (hardwareState && hardwareState.horn) {
            this.hornGain.gain.setTargetAtTime(0.3, now, 0.02);
        } else {
            this.hornGain.gain.setTargetAtTime(0, now, 0.04);
        }
    }

    playGearClunk() {
        if (!this.initialized || !this.enabled || !this.ctx) return;
        const now = this.ctx.currentTime;
        const osc = this.ctx.createOscillator();
        const gain = this.ctx.createGain();
        osc.type = 'triangle';
        osc.frequency.setValueAtTime(140, now);
        osc.frequency.exponentialRampToValueAtTime(40, now + 0.08);

        gain.gain.setValueAtTime(0.25, now);
        gain.gain.exponentialRampToValueAtTime(0.01, now + 0.08);

        osc.connect(gain);
        gain.connect(this.ctx.destination);
        osc.start(now);
        osc.stop(now + 0.08);
    }
}

window.simAudio = new SimAudioEngine();
