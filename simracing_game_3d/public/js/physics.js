/**
 * @file physics.js
 * @brief Động lực học xe đua 6-DOF (Vehicle Dynamics, Pacejka Tires, Drivetrain, Clutch & FFB)
 * @author Senior Vehicle Dynamics & Simulation Engineer
 */

class SimVehiclePhysics {
    constructor() {
        // --- THÔNG SỐ VẬT LÝ XE (GT3 SPEC) ---
        this.mass = 1250;                 // Khối lượng xe (kg)
        this.wheelbase = 2.65;            // Chiều dài cơ sở (m)
        this.trackWidth = 1.62;           // Chiều rộng vết bánh (m)
        this.cgHeight = 0.38;             // Trọng tâm (m)
        this.weightDistFront = 0.48;      // Phân bổ tải trọng trước 48%
        this.inertiaZ = 1850;             // Mô-men quán tính trục đứng Iz (kg.m^2)
        this.dragCoeff = 0.35;            // Hệ số cản không khí Cd
        this.frontalArea = 2.1;           // Diện tích cản gió (m^2)
        this.downforceCoeff = 0.85;       // Hệ số lực ép mặt đường (Downforce)

        // --- ĐỘNG CƠ & HỘP SỐ ---
        this.idleRpm = 850;
        this.redlineRpm = 8200;
        this.maxRpm = 8600;
        this.peakTorque = 460;            // Nm @ 5600 RPM
        this.engineInertia = 0.22;        // Quán tính bánh đà
        this.engineRunning = false;
        this.isCranking = false;
        this.rpm = 0;

        // Tỷ số truyền (Gear Ratios)
        this.gearRatios = [0, 3.55, 2.18, 1.54, 1.18, 0.94, 0.78, -3.38]; // 0: N, 1..6, 7: R
        this.finalDrive = 3.75;
        this.tireRadius = 0.33;           // Bán kính lốp (m)

        // --- TRẠNG THÁI ĐỘNG HỌC (KINEMATICS) ---
        this.position = { x: 0, y: 0.33, z: 0 };
        this.velocity = { x: 0, y: 0, z: 0 }; // Hệ tọa độ thế giới (m/s)
        this.localVelocity = { x: 0, z: 0 };  // Vận tốc cục bộ xe (x: ngang, z: dọc)
        this.yaw = 0;                         // Góc hướng xe (radians)
        this.yawRate = 0;                     // Tốc độ góc quay thân xe (rad/s)
        this.speedKmh = 0;
        this.accelX = 0;                      // Gia tốc ngang (m/s^2)
        this.accelZ = 0;                      // Gia tốc dọc (m/s^2)
        this.steerAngle = 0;                  // Góc lái bánh trước (rad)

        // Bánh xe độc lập: FL, FR, RL, RR
        this.wheels = [
            { id: 'FL', angularVel: 0, slipAngle: 0, slipRatio: 0, normalLoad: 0, fx: 0, fy: 0, suspensionTravel: 0 },
            { id: 'FR', angularVel: 0, slipAngle: 0, slipRatio: 0, normalLoad: 0, fx: 0, fy: 0, suspensionTravel: 0 },
            { id: 'RL', angularVel: 0, slipAngle: 0, slipRatio: 0, normalLoad: 0, fx: 0, fy: 0, suspensionTravel: 0 },
            { id: 'RR', angularVel: 0, slipAngle: 0, slipRatio: 0, normalLoad: 0, fx: 0, fy: 0, suspensionTravel: 0 }
        ];

        // Telemetry & FFB
        this.ffbTorque = 0;               // -1000 .. +1000
        this.onCurb = false;
        this.maxLateralSlip = 0;
        this.maxLongitudinalSlip = 0;
        this.waterTemp = 90;
        this.fuel = 100;
        this.lapTime = 0;
        this.bestLapTime = null;
        this.topSpeedKmh = 0;

        // Reset về vạch xuất phát
        this.resetToGrid();
    }

    resetToGrid() {
        this.position = { x: 0, y: 0.33, z: 0 };
        this.velocity = { x: 0, y: 0, z: 0 };
        this.localVelocity = { x: 0, z: 0 };
        this.yaw = 0;
        this.yawRate = 0;
        this.speedKmh = 0;
        this.rpm = 0;
        this.engineRunning = false;
    }

    // --- MÔ HÌNH MA SÁT LỐP PACEJKA MAGIC FORMULA ---
    pacejkaMagicFormula(slip, normalForce, isLateral) {
        // Tham số Pacejka tiêu chuẩn cho lốp đua Slick
        const B = isLateral ? 10.0 : 12.0; // Stiffness factor
        const C = 1.45;                    // Shape factor
        const D = normalForce * 1.15;      // Peak factor (hệ số ma sát ~1.15)
        const E = -0.2;                    // Curvature factor

        const Bx = B * slip;
        const force = D * Math.sin(C * Math.atan(Bx - E * (Bx - Math.atan(Bx))));
        return force;
    }

    // --- ĐƯỜNG CONG MÔ-MEN XOẮN ĐỘNG CƠ THEO RPM ---
    getEngineTorque(rpm) {
        if (rpm < 600) return 100;
        // Đường cong mô men cực đại tại 5600 RPM
        const x = (rpm - 1000) / 7000;
        const curve = Math.sin(Math.max(0, Math.min(Math.PI, x * Math.PI)));
        return this.peakTorque * (0.6 + 0.4 * curve);
    }

    // --- VÒNG LẶP VẬT LÝ CHÍNH (FIXED TIMESTEP DT) ---
    update(dt, input) {
        dt = (typeof dt === 'number' && !isNaN(dt) && dt > 0) ? dt : 0.01;
        input = input || {};
        input.steer = Number.isFinite(input.steer) ? input.steer : 0;
        input.throttle = Number.isFinite(input.throttle) ? input.throttle : 0;
        input.brake = Number.isFinite(input.brake) ? input.brake : 0;
        input.clutch = Number.isFinite(input.clutch) ? input.clutch : 0;
        input.gear = (typeof input.gear === 'number' && input.gear >= 0 && input.gear <= 7) ? input.gear : 0;

        // 1. Quản lý Đề nổ & Đánh lửa (Ignition & Starter)
        if (input.ignition) {
            if (input.engineStart || (input.throttle > 0.05 && !this.engineRunning)) {
                this.isCranking = true;
                this.engineRunning = true;
                if (this.rpm < this.idleRpm) {
                    this.rpm = this.idleRpm + 400; // Tiếng rồ ga khởi động
                }
            } else {
                this.isCranking = false;
            }
        } else {
            this.engineRunning = false;
            this.isCranking = false;
        }

        // 2. Góc lái bánh trước (Steering Angle)
        const maxSteerAngle = 0.55; // ~31.5 độ bánh xe
        this.steerAngle = input.steer * maxSteerAngle;

        // 3. Vận tốc cục bộ xe (Local Body Frame)
        const cosYaw = Math.cos(this.yaw);
        const sinYaw = Math.sin(this.yaw);
        this.localVelocity.z = this.velocity.x * sinYaw + this.velocity.z * cosYaw; // Dọc
        this.localVelocity.x = this.velocity.x * cosYaw - this.velocity.z * sinYaw; // Ngang
        const forwardSpeed = this.localVelocity.z;
        this.speedKmh = Math.abs(forwardSpeed) * 3.6;
        if (this.speedKmh > this.topSpeedKmh) this.topSpeedKmh = this.speedKmh;

        // 4. Phân bổ Tải trọng (Weight Transfer 4 Bánh)
        const g = 9.81;
        const staticFrontLoad = (this.mass * g * (1 - this.weightDistFront)) / 2;
        const staticRearLoad = (this.mass * g * this.weightDistFront) / 2;

        // Lực cản không khí & Downforce
        const speedSq = forwardSpeed * forwardSpeed;
        const totalDownforce = 0.5 * 1.225 * this.downforceCoeff * this.frontalArea * speedSq;
        const totalDrag = 0.5 * 1.225 * this.dragCoeff * this.frontalArea * speedSq * Math.sign(forwardSpeed);

        const deltaLongLoad = (this.mass * this.accelZ * this.cgHeight) / (this.wheelbase * 2);
        const deltaLatLoad = (this.mass * this.accelX * this.cgHeight) / (this.trackWidth * 2);

        this.wheels[0].normalLoad = Math.max(100, staticFrontLoad - deltaLongLoad - deltaLatLoad + totalDownforce * 0.25);
        this.wheels[1].normalLoad = Math.max(100, staticFrontLoad - deltaLongLoad + deltaLatLoad + totalDownforce * 0.25);
        this.wheels[2].normalLoad = Math.max(100, staticRearLoad + deltaLongLoad - deltaLatLoad + totalDownforce * 0.25);
        this.wheels[3].normalLoad = Math.max(100, staticRearLoad + deltaLongLoad + deltaLatLoad + totalDownforce * 0.25);

        // 5. Mô phỏng Động cơ, Côn & Hộp số (Powertrain)
        const gearRatio = this.gearRatios[input.gear] || 0;

        // Auto-Clutch thông minh: Khi người dùng lái bằng bàn phím, tự động trượt côn ở tốc độ thấp
        let effectiveClutch = input.clutch;
        if (!input.connected && input.clutch < 0.05 && this.speedKmh < 15 && input.gear !== 0) {
            effectiveClutch = Math.max(0.0, 1.0 - (input.throttle * 0.85 + this.speedKmh / 15));
        }
        const clutchEngagement = 1.0 - effectiveClutch; // 0 = ngắt côn hoàn toàn, 1 = bám côn

        let wheelRpm = (forwardSpeed / (2 * Math.PI * this.tireRadius)) * 60;
        let driveShaftRpm = Math.abs(wheelRpm * gearRatio * this.finalDrive);

        if (this.engineRunning) {
            if (input.gear === 0 || clutchEngagement < 0.15) {
                // Số N hoặc cắt côn: Ga tự do
                const targetRpm = this.idleRpm + input.throttle * (this.redlineRpm - this.idleRpm);
                const rate = input.throttle > 0.1 ? 7500 : 4000;
                this.rpm += (targetRpm - this.rpm) * Math.min(1.0, rate * dt / 1000);
            } else {
                // Gài số có bám côn
                const targetRpm = Math.max(this.idleRpm, driveShaftRpm);
                this.rpm += (targetRpm - this.rpm) * clutchEngagement * 0.5;
                this.rpm += input.throttle * 800 * dt;

                // Chỉ chết máy nếu trên phần cứng thật đạp phanh đứng im mà không cắt côn
                if (input.connected && this.rpm < 350 && this.speedKmh < 3 && clutchEngagement > 0.85) {
                    this.engineRunning = false;
                }
            }
            if (this.rpm < this.idleRpm) this.rpm = this.idleRpm;

            // Rev Limiter cắt ga
            if (this.rpm > this.redlineRpm) {
                this.rpm = this.redlineRpm - Math.random() * 200;
            }
        } else {
            this.rpm = Math.max(0, this.rpm - 1500 * dt);
        }

        // Mô-men xoắn truyền xuống bánh dẫn động (Cầu sau RWD: bánh 2, 3)
        let driveTorque = 0;
        if (this.engineRunning && input.gear !== 0) {
            const rawEngineTorque = this.getEngineTorque(this.rpm) * input.throttle;
            driveTorque = rawEngineTorque * gearRatio * this.finalDrive * clutchEngagement;
            if (input.gear === 7) driveTorque = -driveTorque; // Số lùi
        }

        // Lực phanh (Braking Force) phân bổ 60% trước / 40% sau
        const maxBrakeTorque = 3200; // Nm
        const brakeTorqueFront = input.brake * maxBrakeTorque * 0.6;
        const brakeTorqueRear = input.brake * maxBrakeTorque * 0.4;

        // 6. Tính toán lực ma sát lốp (Pacejka Tires) & Phản lực
        let totalFx = -totalDrag;
        let totalFy = 0;
        let totalMz = 0; // Mô-men xoay quanh trục đứng

        this.maxLateralSlip = 0;
        this.maxLongitudinalSlip = 0;

        for (let i = 0; i < 4; i++) {
            const w = this.wheels[i];
            const isFront = (i < 2);
            const isRight = (i % 2 === 1);

            // Góc lái
            const wheelSteer = isFront ? this.steerAngle : 0;

            // Vận tốc tại vị trí tiếp xúc lốp
            const posX = isRight ? this.trackWidth / 2 : -this.trackWidth / 2;
            const posZ = isFront ? this.wheelbase * (1 - this.weightDistFront) : -this.wheelbase * this.weightDistFront;

            const wheelVx = this.localVelocity.x + this.yawRate * posZ;
            const wheelVz = this.localVelocity.z - this.yawRate * posX;

            // Vận tốc lốp theo trục quay bánh
            const cosS = Math.cos(wheelSteer);
            const sinS = Math.sin(wheelSteer);
            const vLong = wheelVz * cosS + wheelVx * sinS;
            const vLat = -wheelVz * sinS + wheelVx * cosS;

            // Góc trượt ngang (Slip Angle) & Độ trượt dọc (Slip Ratio)
            const slipAngle = Math.atan2(vLat, Math.max(1.0, Math.abs(vLong)));
            w.slipAngle = slipAngle;
            if (Math.abs(slipAngle) > this.maxLateralSlip) this.maxLateralSlip = Math.abs(slipAngle);

            // Lực ma sát ngang (Cornering Force Fy)
            let fy = -this.pacejkaMagicFormula(slipAngle, w.normalLoad, true);

            // Lực ma sát dọc (Traction / Braking Force Fx)
            let fx = 0;
            const bTorque = isFront ? brakeTorqueFront : brakeTorqueRear;
            if (input.brake > 0.05) {
                fx = -Math.sign(vLong) * Math.min(w.normalLoad * 1.1, bTorque / this.tireRadius);
            } else if (!isFront && driveTorque !== 0) {
                fx = (driveTorque * 0.5) / this.tireRadius;
            }

            // Giới hạn ma sát hình elip (Friction Ellipse)
            const maxFriction = w.normalLoad * 1.15;
            const totalF = Math.sqrt(fx * fx + fy * fy);
            if (totalF > maxFriction) {
                const scale = maxFriction / totalF;
                fx *= scale;
                fy *= scale;
            }

            w.fx = fx;
            w.fy = fy;

            // Chuyển lực về hệ tọa độ thân xe
            const forceX = fx * sinS + fy * cosS;
            const forceZ = fx * cosS - fy * sinS;

            totalFx += forceZ;
            totalFy += forceX;

            // Mô-men xoắn tạo góc quay thân xe
            totalMz += forceX * posZ - forceZ * posX;

            // Tốc độ góc bánh xe
            w.angularVel = vLong / this.tireRadius;
        }

        // 7. Tích phân Động học 6-DOF (Euler Integration)
        this.accelX = totalFy / this.mass;
        this.accelZ = totalFx / this.mass;

        // Gia tốc góc
        const yawAccel = totalMz / this.inertiaZ;
        this.yawRate += yawAccel * dt;
        this.yawRate *= 0.95; // Giảm chấn khí động

        this.yaw += this.yawRate * dt;

        // Vận tốc trong hệ tọa độ thế giới (World Frame)
        const accelWorldX = totalFy * cosYaw + totalFx * sinYaw;
        const accelWorldZ = -totalFy * sinYaw + totalFx * cosYaw;

        this.velocity.x += (accelWorldX / this.mass) * dt;
        this.velocity.z += (accelWorldZ / this.mass) * dt;

        // Ma sát lăn dừng xe khi tốc độ cực thấp
        if (this.speedKmh < 1.0 && input.throttle < 0.05) {
            this.velocity.x *= 0.8;
            this.velocity.z *= 0.8;
            this.yawRate *= 0.8;
        }

        this.position.x += this.velocity.x * dt;
        this.position.z += this.velocity.z * dt;

        // 8. Tính toán phản hồi lực FFB (Force Feedback) cho Motor RS775
        // FFB gồm: Lực tự trả lái (Self-aligning torque) từ 2 bánh trước + Độ rung gờ + Rung rê lốp
        const frontLateralForce = (this.wheels[0].fy + this.wheels[1].fy) * 0.5;
        const pneumaticTrail = 0.035 * Math.max(0.1, 1.0 - this.maxLateralSlip * 1.5); // Giảm dần khi trượt
        let satTorque = -frontLateralForce * pneumaticTrail; // Nm

        // Thêm lực đàn hồi tự căn tâm (Caster effect)
        satTorque -= input.steer * 4.0;

        // Kiểm tra vị trí có chạm gờ giảm tốc không
        this.checkCurbCollision();

        let rumble = 0;
        if (this.onCurb && this.speedKmh > 10) {
            rumble = (Math.sin(Date.now() * 0.04) > 0 ? 1 : -1) * 350;
        }

        // Rung khi khóa bánh hoặc trượt lốp
        if (this.maxLateralSlip > 0.35 || (input.brake > 0.7 && this.speedKmh > 20)) {
            rumble += (Math.random() - 0.5) * 200;
        }

        // Giới hạn trong khoảng -1000 .. +1000 cho firmware ESP32
        const rawFfb = (satTorque * 120) + rumble;
        this.ffbTorque = Math.max(-1000, Math.min(1000, Math.round(rawFfb)));

        // 9. Cập nhật thời gian vòng đua (Lap Timing)
        if (this.engineRunning) {
            this.lapTime += dt;
        }

        // Bảo vệ an toàn tuyệt đối chống NaN
        if (!Number.isFinite(this.position.x) || !Number.isFinite(this.position.z)) {
            this.position.x = 0;
            this.position.z = 0;
            this.velocity.x = 0;
            this.velocity.z = 0;
            this.yaw = 0;
            this.yawRate = 0;
        }
        if (!Number.isFinite(this.rpm)) this.rpm = this.idleRpm;
        if (!Number.isFinite(this.speedKmh)) this.speedKmh = 0;
        if (!Number.isFinite(this.ffbTorque)) this.ffbTorque = 0;
    }

    checkCurbCollision() {
        // Kiểm tra bán kính cung đường để phát hiện xe đang chém gờ giảm tốc
        const distFromCenter = Math.sqrt(this.position.x * this.position.x + this.position.z * this.position.z);
        // Giả sử đường đua có bán kính gờ trong ~140m và gờ ngoài ~160m
        const inInnerCurb = Math.abs(distFromCenter - 140) < 1.5;
        const inOuterCurb = Math.abs(distFromCenter - 160) < 1.5;
        this.onCurb = (inInnerCurb || inOuterCurb);
    }
}

window.simPhysics = new SimVehiclePhysics();
