/**
 * @file camera.js
 * @brief Quản lý 4 góc nhìn Camera: Cockpit POV, Chase Cam, Hood Cam & Joystick Orbit
 * @author Senior Graphics & Camera Systems Engineer
 */

class SimCameraManager {
    constructor(camera, domElement) {
        this.camera = camera;
        this.domElement = domElement;

        this.currentMode = 'cockpit'; // 'cockpit', 'chase', 'hood', 'orbit'

        // Trọng tâm quán tính đầu người lái (Head G-Force Inertia)
        this.headOffset = new THREE.Vector3(0, 0, 0);
        this.headPitch = 0;
        this.headRoll = 0;

        // Góc xoay tự do (Orbit mode từ Joystick hoặc chuột)
        this.orbitYaw = 0;
        this.orbitPitch = 0.3;
        this.orbitDistance = 7.0;

        // Vị trí mượt mà cho Chase Camera
        this.smoothCamPos = new THREE.Vector3(0, 5, -10);
        this.smoothLookAt = new THREE.Vector3(0, 1, 0);
    }

    setMode(mode) {
        this.currentMode = mode;
        console.log(`[Camera] Đã chuyển sang chế độ: ${mode.toUpperCase()}`);
    }

    update(dt, vehicleMesh, physics, hardware) {
        if (!vehicleMesh) return;

        const carPos = vehicleMesh.position;
        const carRot = vehicleMesh.rotation;
        const yaw = physics.yaw;

        // Xử lý góc xoay Joystick tự do (CN1: JoyX, JoyY, JoyBtn)
        if (hardware) {
            if (Math.abs(hardware.joyCamX) > 0.05) {
                this.orbitYaw += hardware.joyCamX * 2.5 * dt;
            }
            if (Math.abs(hardware.joyCamY) > 0.05) {
                this.orbitPitch = Math.max(0.05, Math.min(1.4, this.orbitPitch + hardware.joyCamY * 1.8 * dt));
            }
            if (hardware.joyBtn) {
                this.orbitYaw = 0;
                this.orbitPitch = 0.3;
            }
        }

        // ==========================================
        // 1. COCKPIT POV (GÓC NHÌN BUỒNG LÁI CHÂN THỰC)
        // ==========================================
        if (this.currentMode === 'cockpit') {
            // Tọa độ đầu người lái bên trong cabin (ghế lái bên trái LHD)
            const baseCockpitOffset = new THREE.Vector3(-0.35, 0.98, -0.15);
            baseCockpitOffset.applyEuler(new THREE.Euler(0, yaw, 0));

            // Quán tính đầu người lái theo lực G (G-Force Head Lag)
            const targetHeadRoll = -physics.accelX * 0.008;
            const targetHeadPitch = physics.accelZ * 0.006;
            this.headRoll += (targetHeadRoll - this.headRoll) * 0.15;
            this.headPitch += (targetHeadPitch - this.headPitch) * 0.15;

            // Rung lắc nhẹ khi xe đi nhanh hoặc chém gờ
            let shake = 0;
            if (physics.onCurb) shake = (Math.random() - 0.5) * 0.015;

            this.camera.position.set(
                carPos.x + baseCockpitOffset.x,
                carPos.y + baseCockpitOffset.y + shake,
                carPos.z + baseCockpitOffset.z
            );

            // Hướng nhìn ra kính lái phía trước
            const lookTargetOffset = new THREE.Vector3(-0.35, 0.95 + this.headPitch, 8.0);
            lookTargetOffset.applyEuler(new THREE.Euler(0, yaw, 0));

            this.camera.lookAt(
                carPos.x + lookTargetOffset.x,
                carPos.y + lookTargetOffset.y,
                carPos.z + lookTargetOffset.z
            );
            this.camera.rotation.z += this.headRoll;

            // FOV tăng nhẹ theo tốc độ
            this.camera.fov = 68 + (physics.speedKmh / 250) * 12;
            this.camera.updateProjectionMatrix();
        }

        // ==========================================
        // 2. CHASE CAM (GÓC NHÌN ĐUÔI XE THỨ 3)
        // ==========================================
        else if (this.currentMode === 'chase') {
            // Vị trí lý tưởng sau đuôi xe
            const chaseDist = 5.6 + (physics.speedKmh / 200) * 1.5;
            const chaseHeight = 2.1;

            const idealOffset = new THREE.Vector3(
                -Math.sin(yaw) * chaseDist,
                chaseHeight,
                -Math.cos(yaw) * chaseDist
            );

            const targetCamPos = new THREE.Vector3(
                carPos.x + idealOffset.x,
                carPos.y + idealOffset.y,
                carPos.z + idealOffset.z
            );

            // Nội suy mượt mà để có độ trễ tự nhiên khi drift
            const lerpSpeed = Math.min(1.0, 7.5 * dt);
            this.smoothCamPos.lerp(targetCamPos, lerpSpeed);
            this.camera.position.copy(this.smoothCamPos);

            const lookTarget = new THREE.Vector3(
                carPos.x + Math.sin(yaw) * 4,
                carPos.y + 1.2,
                carPos.z + Math.cos(yaw) * 4
            );
            this.smoothLookAt.lerp(lookTarget, lerpSpeed * 1.5);
            this.camera.lookAt(this.smoothLookAt);

            this.camera.fov = 60 + (physics.speedKmh / 250) * 15;
            this.camera.updateProjectionMatrix();
        }

        // ==========================================
        // 3. HOOD / BUMPER CAM (GÓC NHÌN NẮP CAPO)
        // ==========================================
        else if (this.currentMode === 'hood') {
            const hoodOffset = new THREE.Vector3(0, 0.72, 1.4);
            hoodOffset.applyEuler(new THREE.Euler(0, yaw, 0));

            this.camera.position.set(
                carPos.x + hoodOffset.x,
                carPos.y + hoodOffset.y,
                carPos.z + hoodOffset.z
            );

            const lookAhead = new THREE.Vector3(0, 0.65, 12.0);
            lookAhead.applyEuler(new THREE.Euler(0, yaw, 0));

            this.camera.lookAt(
                carPos.x + lookAhead.x,
                carPos.y + lookAhead.y,
                carPos.z + lookAhead.z
            );

            this.camera.fov = 75 + (physics.speedKmh / 250) * 10;
            this.camera.updateProjectionMatrix();
        }

        // ==========================================
        // 4. FREE ORBIT CAM (XOAY TỰ DO BẰNG JOYSTICK)
        // ==========================================
        else if (this.currentMode === 'orbit') {
            const camX = carPos.x + this.orbitDistance * Math.cos(this.orbitPitch) * Math.sin(yaw + this.orbitYaw);
            const camY = carPos.y + this.orbitDistance * Math.sin(this.orbitPitch);
            const camZ = carPos.z + this.orbitDistance * Math.cos(this.orbitPitch) * Math.cos(yaw + this.orbitYaw);

            this.camera.position.set(camX, Math.max(0.5, camY), camZ);
            this.camera.lookAt(carPos.x, carPos.y + 0.8, carPos.z);
            this.camera.fov = 60;
            this.camera.updateProjectionMatrix();
        }
    }
}
