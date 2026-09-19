/**
 * @file app.js
 * @brief Điểm khởi động chính & Vòng lặp mô phỏng Game 3D Simracing
 * @author Senior Game Architect
 */

window.addEventListener('DOMContentLoaded', () => {
    console.log('[Simracing 3D] Đang khởi động hệ thống...');

    const canvasContainer = document.getElementById('canvas-container');

    // 1. Khởi tạo các phân hệ
    const renderer = new SimRenderer(canvasContainer);
    const cameraManager = new SimCameraManager(renderer.camera, renderer.renderer.domElement);
    const hud = new SimHUD();
    const physics = window.simPhysics;
    const network = window.simNetwork;
    const audio = window.simAudio;

    // 2. Gắn kết sự kiện UI
    // Chọn Camera
    const camButtons = {
        'cockpit': document.getElementById('btn-cam-cockpit'),
        'chase': document.getElementById('btn-cam-chase'),
        'hood': document.getElementById('btn-cam-hood'),
        'orbit': document.getElementById('btn-cam-orbit')
    };

    function setCam(mode) {
        cameraManager.setMode(mode);
        Object.keys(camButtons).forEach(m => {
            if (camButtons[m]) camButtons[m].classList.toggle('active', m === mode);
        });
        hud.showToast(`Camera: ${mode.toUpperCase()}`);
    }

    Object.keys(camButtons).forEach(m => {
        if (camButtons[m]) camButtons[m].addEventListener('click', () => setCam(m));
    });

    // Phím tắt 1, 2, 3, 4 chọn camera
    window.addEventListener('keydown', (e) => {
        if (e.key === '1') setCam('cockpit');
        else if (e.key === '2') setCam('chase');
        else if (e.key === '3') setCam('hood');
        else if (e.key === '4') setCam('orbit');
    });

    // Bật/Tắt Ngày - Đêm
    const btnTod = document.getElementById('btn-tod');
    let isNight = false;
    if (btnTod) {
        btnTod.addEventListener('click', () => {
            isNight = !isNight;
            renderer.setDayNightMode(isNight);
            btnTod.textContent = isNight ? '🌙 ĐÊM' : '☀️ NGÀY';
            hud.showToast(isNight ? 'Chế độ: Đua đêm (Bật đèn pha L)' : 'Chế độ: Đua ban ngày');
        });
    }

    // Bật/Tắt Âm thanh
    const btnAudio = document.getElementById('btn-audio');
    if (btnAudio) {
        btnAudio.addEventListener('click', () => {
            const enabled = audio.toggle();
            btnAudio.textContent = enabled ? '🔊 AUDIO ON' : '🔇 MUTE';
            btnAudio.classList.toggle('active', enabled);
            hud.showToast(enabled ? 'Âm thanh: ĐÃ BẬT' : 'Âm thanh: TẮT');
        });
    }

    // Bật/Tắt Buồng lái ảo (Virtual Rig)
    const btnToggleRig = document.getElementById('btn-toggle-rig');
    const rigDrawer = document.getElementById('virtual-rig-drawer');
    const btnCloseRig = document.getElementById('btn-close-rig');

    function toggleRig() {
        rigDrawer.classList.toggle('active');
        btnToggleRig.classList.toggle('active', rigDrawer.classList.contains('active'));
    }

    if (btnToggleRig) btnToggleRig.addEventListener('click', toggleRig);
    if (btnCloseRig) btnCloseRig.addEventListener('click', toggleRig);

    // Màn hình cảm ứng Taplo (UART Infotainment)
    const tsPanel = document.getElementById('touchscreen-panel');
    const btnCloseTs = document.getElementById('btn-close-ts');
    if (btnCloseTs && tsPanel) {
        btnCloseTs.addEventListener('click', () => { tsPanel.classList.remove('active'); });
    }

    // Mở màn hình taplo khi bấm phím T
    window.addEventListener('keydown', (e) => {
        if (e.key.toLowerCase() === 't' && tsPanel) {
            tsPanel.classList.toggle('active');
        }
    });

    // Click vào đèn IGN / ENG để bật tắt trực tiếp
    const indIgn = document.getElementById('ind-ign');
    if (indIgn) {
        indIgn.style.cursor = 'pointer';
        indIgn.addEventListener('click', () => {
            network.hardwareState.ignition = !network.hardwareState.ignition;
            hud.showToast(network.hardwareState.ignition ? 'Khóa điện: BẬT (IGN ON)' : 'Khóa điện: TẮT');
        });
    }

    const indEng = document.getElementById('ind-eng');
    if (indEng) {
        indEng.style.cursor = 'pointer';
        indEng.addEventListener('click', () => {
            if (!physics.engineRunning) {
                network.hardwareState.ignition = true;
                network.hardwareState.engineStart = true;
                physics.engineRunning = true;
                physics.rpm = 1200;
                audio.init();
                hud.showToast('🚀 ĐỘNG CƠ ĐÃ NỔ! Đạp ga (W) để lăn bánh.');
                setTimeout(() => { network.hardwareState.engineStart = false; }, 300);
            } else {
                physics.engineRunning = false;
                hud.showToast('Động cơ đã tắt.');
            }
        });
    }

    // Tự động kích hoạt âm thanh khi người dùng bấm phím hoặc click bất kỳ đâu
    window.addEventListener('click', () => { if (!audio.initialized) audio.init(); }, { once: true });
    window.addEventListener('keydown', () => { if (!audio.initialized) audio.init(); }, { once: true });

    hud.showToast('Hệ thống Simracing 3D Sẵn Sàng! Bấm ENTER hoặc click nút ENG để nổ máy.');

    // ==========================================
    // 3. VÒNG LẶP MÔ PHỎNG THỜI GIAN THỰC (GAME LOOP)
    // ==========================================
    let lastTime = performance.now();
    const fixedTimeStep = 1 / 100; // 100Hz Physics sub-stepping
    let accumulator = 0;
    let lastFeedbackSend = 0;

    function gameLoop(now) {
        requestAnimationFrame(gameLoop);

        const frameTime = Math.min(0.1, (now - lastTime) / 1000);
        lastTime = now;
        accumulator += frameTime;

        const hw = network.hardwareState;

        // Vòng lặp vật lý cố định (Fixed-timestep physics)
        while (accumulator >= fixedTimeStep) {
            network.update(fixedTimeStep);
            physics.update(fixedTimeStep, hw);
            accumulator -= fixedTimeStep;
        }

        // Cập nhật Camera
        cameraManager.update(frameTime, renderer.carGroup, physics, hw);

        // Cập nhật Đồ họa 3D
        renderer.update(frameTime, physics, hw);

        // Cập nhật Âm thanh Động cơ & Lốp xe
        audio.update(physics, hw);

        // Cập nhật Bảng đồng hồ HUD & Telemetry
        hud.update(physics, hw);

        // Định kỳ gửi FFB Torque & Telemetry ngược về ESP32-S3 (60Hz)
        if (now - lastFeedbackSend > 16.6) {
            lastFeedbackSend = now;

            let flags = 0;
            if (physics.engineRunning) flags |= (1 << 0);
            if (hw.hazard) flags |= (1 << 1);
            if (hw.turnLeft) flags |= (1 << 2);
            if (hw.turnRight) flags |= (1 << 3);
            if (hw.headlights === 1) flags |= (1 << 4);
            if (hw.headlights === 2) flags |= (1 << 5);

            network.sendFeedback({
                ffbTorque: physics.ffbTorque,
                speed: physics.speedKmh,
                rpm: physics.rpm,
                gear: hw.gear,
                waterTemp: physics.waterTemp,
                fuel: physics.fuel,
                flags: flags,
                rumbleFreq: physics.onCurb ? 45 : 0,
                rumbleMag: physics.onCurb ? 200 : 0
            });
        }
    }

    requestAnimationFrame(gameLoop);
});
