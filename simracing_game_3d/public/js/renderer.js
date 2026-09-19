/**
 * @file renderer.js
 * @brief Đồ họa 3D Three.js: Mô phỏng Đường đua, Xe đua chi tiết, Đèn xe, Buồng lái & Hiệu ứng
 * @author Senior 3D Graphics & Engine Architect
 */

class SimRenderer {
    constructor(container) {
        this.container = container;

        // Khởi tạo Three.js Core
        this.scene = new THREE.Scene();
        this.scene.background = new THREE.Color(0x87ceeb); // Bầu trời xanh ban ngày
        this.scene.fog = new THREE.FogExp2(0x87ceeb, 0.0018);

        this.camera = new THREE.PerspectiveCamera(65, window.innerWidth / window.innerHeight, 0.1, 1500);

        this.renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
        this.renderer.setSize(window.innerWidth, window.innerHeight);
        this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
        this.renderer.shadowMap.enabled = true;
        this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
        this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
        this.renderer.toneMappingExposure = 1.0;
        this.container.appendChild(this.renderer.domElement);

        // Quản lý ánh sáng
        this.ambientLight = null;
        this.sunLight = null;
        this.isNightMode = false;

        // Đối tượng 3D xe đua
        this.carGroup = new THREE.Group();
        this.wheelMeshes = [];
        this.cockpitSteeringWheel = null;
        this.wiperArm = null;

        // Hệ thống đèn xe
        this.headlightL = null;
        this.headlightR = null;
        this.headlightLMesh = null;
        this.headlightRMesh = null;
        this.taillightLMesh = null;
        this.taillightRMesh = null;
        this.turnLightMeshes = [];

        // Hệ thống khói lốp (Tire Smoke Particles)
        this.smokeParticles = [];

        this.initLighting();
        this.buildRaceTrack();
        this.buildCarModel();

        window.addEventListener('resize', () => this.onWindowResize());
    }

    // ==========================================
    // 1. HỆ THỐNG ÁNH SÁNG & CHU KỲ NGÀY / ĐÊM
    // ==========================================
    initLighting() {
        this.ambientLight = new THREE.AmbientLight(0xffffff, 0.65);
        this.scene.add(this.ambientLight);

        this.sunLight = new THREE.DirectionalLight(0xfff5e6, 1.2);
        this.sunLight.position.set(100, 150, 50);
        this.sunLight.castShadow = true;
        this.sunLight.shadow.mapSize.width = 2048;
        this.sunLight.shadow.mapSize.height = 2048;
        this.sunLight.shadow.camera.near = 10;
        this.sunLight.shadow.camera.far = 400;
        const d = 60;
        this.sunLight.shadow.camera.left = -d;
        this.sunLight.shadow.camera.right = d;
        this.sunLight.shadow.camera.top = d;
        this.sunLight.shadow.camera.bottom = -d;
        this.scene.add(this.sunLight);
    }

    setDayNightMode(isNight) {
        this.isNightMode = isNight;
        if (isNight) {
            this.scene.background.setHex(0x050811);
            this.scene.fog.color.setHex(0x050811);
            this.ambientLight.intensity = 0.08;
            this.sunLight.intensity = 0.05;
        } else {
            this.scene.background.setHex(0x87ceeb);
            this.scene.fog.color.setHex(0x87ceeb);
            this.ambientLight.intensity = 0.65;
            this.sunLight.intensity = 1.2;
        }
    }

    // ==========================================
    // 2. XÂY DỰNG ĐƯỜNG ĐUA 3D CHUYÊN NGHIỆP
    // ==========================================
    buildRaceTrack() {
        // Mặt đất / Cỏ nền xung quanh
        const terrainGeo = new THREE.PlaneGeometry(1200, 1200, 32, 32);
        const terrainMat = new THREE.MeshLambertMaterial({ color: 0x274d28 });
        const terrain = new THREE.Mesh(terrainGeo, terrainMat);
        terrain.rotation.x = -Math.PI / 2;
        terrain.receiveShadow = true;
        this.scene.add(terrain);

        // Tạo đường đua hình số 8 / elip có uốn lượn phong phú
        const trackPoints = [];
        const numPoints = 120;
        const radiusX = 150;
        const radiusZ = 90;

        for (let i = 0; i < numPoints; i++) {
            const t = (i / numPoints) * Math.PI * 2;
            const x = Math.sin(t) * radiusX + Math.sin(t * 3) * 25;
            const z = Math.cos(t) * radiusZ + Math.cos(t * 2) * 15;
            trackPoints.push(new THREE.Vector3(x, 0.05, z));
        }

        const curve = new THREE.CatmullRomCurve3(trackPoints, true);
        this.trackCurve = curve;

        // Tạo dải mặt đường nhựa (Asphalt Ribbon)
        const trackWidth = 14;
        const samples = 400;
        const pts = curve.getSpacedPoints(samples);

        const roadGeo = new THREE.BufferGeometry();
        const roadVertices = [];
        const roadUVs = [];
        const roadIndices = [];

        // Gờ giảm tốc (Curbs) bên trong và bên ngoài
        const curbWidth = 1.2;
        const innerCurbVertices = [];
        const outerCurbVertices = [];

        for (let i = 0; i <= samples; i++) {
            const p = pts[i % samples];
            const nextP = pts[(i + 1) % samples];
            const dir = new THREE.Vector3().subVectors(nextP, p).normalize();
            const normal = new THREE.Vector3(-dir.z, 0, dir.x).normalize();

            // Mặt đường nhựa
            const left = new THREE.Vector3().copy(p).addScaledVector(normal, trackWidth / 2);
            const right = new THREE.Vector3().copy(p).addScaledVector(normal, -trackWidth / 2);

            roadVertices.push(left.x, left.y, left.z);
            roadVertices.push(right.x, right.y, right.z);

            const v = i / samples * 40;
            roadUVs.push(0, v, 1, v);

            if (i < samples) {
                const base = i * 2;
                roadIndices.push(base, base + 1, base + 2);
                roadIndices.push(base + 1, base + 3, base + 2);
            }
        }

        roadGeo.setAttribute('position', new THREE.Float32BufferAttribute(roadVertices, 3));
        roadGeo.setAttribute('uv', new THREE.Float32BufferAttribute(roadUVs, 2));
        roadGeo.setIndex(roadIndices);
        roadGeo.computeVertexNormals();

        const roadMat = new THREE.MeshStandardMaterial({
            color: 0x222428,
            roughness: 0.85,
            metalness: 0.1
        });
        const roadMesh = new THREE.Mesh(roadGeo, roadMat);
        roadMesh.receiveShadow = true;
        this.scene.add(roadMesh);

        // Vạch sơn tâm đường trắng đứt nét
        const lineGeo = new THREE.BufferGeometry();
        const lineVertices = [];
        for (let i = 0; i <= samples; i++) {
            const p = pts[i % samples];
            lineVertices.push(p.x, p.y + 0.01, p.z);
        }
        lineGeo.setAttribute('position', new THREE.Float32BufferAttribute(lineVertices, 3));
        const lineMat = new THREE.LineDashedMaterial({ color: 0xffffff, dashSize: 4, gapSize: 3, linewidth: 2 });
        const centerLine = new THREE.Line(lineGeo, lineMat);
        centerLine.computeLineDistances();
        this.scene.add(centerLine);

        // Cổng vạch xuất phát / Đích (Start / Finish Gantry)
        this.buildStartGantry(pts[0]);

        // Hàng rào bảo vệ Armco Guardrails và Cây cối
        this.buildEnvironmentProps(pts, trackWidth);
    }

    buildStartGantry(pos) {
        const gantryGroup = new THREE.Group();
        const pillarMat = new THREE.MeshStandardMaterial({ color: 0x333333, metalness: 0.8, roughness: 0.3 });
        const bannerMat = new THREE.MeshStandardMaterial({ color: 0x00d2ff, roughness: 0.4 });

        const pillarL = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.3, 8, 16), pillarMat);
        pillarL.position.set(-8, 4, 0);
        const pillarR = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.3, 8, 16), pillarMat);
        pillarR.position.set(8, 4, 0);

        const banner = new THREE.Mesh(new THREE.BoxGeometry(16.6, 1.6, 0.6), bannerMat);
        banner.position.set(0, 7.2, 0);

        gantryGroup.add(pillarL);
        gantryGroup.add(pillarR);
        gantryGroup.add(banner);
        gantryGroup.position.copy(pos);
        this.scene.add(gantryGroup);
    }

    buildEnvironmentProps(pts, trackWidth) {
        // Trồng cây cảnh quan xung quanh
        const treeGeo = new THREE.ConeGeometry(3, 7, 6);
        const treeMat = new THREE.MeshLambertMaterial({ color: 0x1b431e });
        const trunkGeo = new THREE.CylinderGeometry(0.4, 0.6, 2, 6);
        const trunkMat = new THREE.MeshLambertMaterial({ color: 0x4a2e18 });

        for (let i = 0; i < pts.length; i += 8) {
            const p = pts[i];
            // Đặt cây cách đường đua 18m - 40m
            const offset = (Math.random() > 0.5 ? 1 : -1) * (trackWidth / 2 + 18 + Math.random() * 25);
            const tree = new THREE.Group();
            const leaves = new THREE.Mesh(treeGeo, treeMat);
            leaves.position.y = 4.5;
            leaves.castShadow = true;
            const trunk = new THREE.Mesh(trunkGeo, trunkMat);
            trunk.position.y = 1;
            trunk.castShadow = true;

            tree.add(trunk);
            tree.add(leaves);
            tree.position.set(p.x + offset, 0, p.z + (Math.random() - 0.5) * 20);
            this.scene.add(tree);
        }
    }

    // ==========================================
    // 3. XÂY DỰNG MÔ HÌNH XE ĐUA 3D CHI TIẾT
    // ==========================================
    buildCarModel() {
        // Thân xe (Body Shell)
        const bodyMat = new THREE.MeshStandardMaterial({
            color: 0x0070f3, // Xanh thể thao rực rỡ
            metalness: 0.7,
            roughness: 0.2
        });
        const glassMat = new THREE.MeshStandardMaterial({
            color: 0x111625,
            metalness: 0.9,
            roughness: 0.1,
            transparent: true,
            opacity: 0.75
        });
        const carbonMat = new THREE.MeshStandardMaterial({
            color: 0x1a1a1a,
            roughness: 0.6,
            metalness: 0.3
        });

        // 1. Khung chính xe (Main Chassis)
        const chassis = new THREE.Mesh(new THREE.BoxGeometry(1.85, 0.55, 4.4), bodyMat);
        chassis.position.y = 0.45;
        chassis.castShadow = true;
        chassis.receiveShadow = true;
        this.carGroup.add(chassis);

        // Nắp capo dốc khí động học
        const hood = new THREE.Mesh(new THREE.BoxGeometry(1.82, 0.22, 1.5), bodyMat);
        hood.position.set(0, 0.52, 1.3);
        hood.rotation.x = 0.08;
        this.carGroup.add(hood);

        // Mui xe & Kính lái (Cockpit Cabin & Glass)
        const cabin = new THREE.Mesh(new THREE.BoxGeometry(1.45, 0.58, 1.8), glassMat);
        cabin.position.set(0, 0.95, -0.2);
        cabin.castShadow = true;
        this.carGroup.add(cabin);

        // Cánh gió đuôi thể thao GT3 (Rear Wing)
        const wing = new THREE.Mesh(new THREE.BoxGeometry(1.9, 0.06, 0.4), carbonMat);
        wing.position.set(0, 1.15, -2.1);
        wing.castShadow = true;
        const wingPostL = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.5, 0.2), carbonMat);
        wingPostL.position.set(-0.65, 0.9, -2.1);
        const wingPostR = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.5, 0.2), carbonMat);
        wingPostR.position.set(0.65, 0.9, -2.1);
        this.carGroup.add(wing);
        this.carGroup.add(wingPostL);
        this.carGroup.add(wingPostR);

        // Cần gạt nước (Wiper)
        const wiperGeo = new THREE.BoxGeometry(0.03, 0.03, 0.6);
        this.wiperArm = new THREE.Mesh(wiperGeo, carbonMat);
        this.wiperArm.position.set(-0.2, 0.76, 0.6);
        this.wiperArm.rotation.set(-0.6, 0, 0.4);
        this.carGroup.add(this.wiperArm);

        // 2. Nội thất buồng lái & Vô lăng quay (Cockpit Steering Wheel)
        const wheelRingGeo = new THREE.TorusGeometry(0.18, 0.022, 12, 24);
        const wheelRingMat = new THREE.MeshStandardMaterial({ color: 0x1a1a1a, roughness: 0.9 });
        this.cockpitSteeringWheel = new THREE.Mesh(wheelRingGeo, wheelRingMat);
        // Vị trí ghế lái bên trái LHD
        this.cockpitSteeringWheel.position.set(-0.35, 0.82, 0.15);
        this.cockpitSteeringWheel.rotation.x = -0.35;
        this.carGroup.add(this.cockpitSteeringWheel);

        // 3. Hệ thống 4 Bánh xe độc lập (FL, FR, RL, RR)
        const tireGeo = new THREE.CylinderGeometry(0.33, 0.33, 0.28, 24);
        tireGeo.rotateZ(Math.PI / 2);
        const tireMat = new THREE.MeshStandardMaterial({ color: 0x1e2022, roughness: 0.9 });
        const rimMat = new THREE.MeshStandardMaterial({ color: 0xcccccc, metalness: 0.9, roughness: 0.2 });
        const rimGeo = new THREE.CylinderGeometry(0.22, 0.22, 0.282, 16);
        rimGeo.rotateZ(Math.PI / 2);

        const wheelPositions = [
            { x: -0.88, y: 0.33, z: 1.35, isFront: true },  // FL
            { x: 0.88, y: 0.33, z: 1.35, isFront: true },   // FR
            { x: -0.88, y: 0.33, z: -1.35, isFront: false },// RL
            { x: 0.88, y: 0.33, z: -1.35, isFront: false }  // RR
        ];

        for (let i = 0; i < 4; i++) {
            const wp = wheelPositions[i];
            const wheelPivot = new THREE.Group();
            wheelPivot.position.set(wp.x, wp.y, wp.z);

            const wheelMesh = new THREE.Group();
            const tire = new THREE.Mesh(tireGeo, tireMat);
            tire.castShadow = true;
            const rim = new THREE.Mesh(rimGeo, rimMat);
            wheelMesh.add(tire);
            wheelMesh.add(rim);

            wheelPivot.add(wheelMesh);
            this.carGroup.add(wheelPivot);

            this.wheelMeshes.push({
                pivot: wheelPivot,
                mesh: wheelMesh,
                isFront: wp.isFront
            });
        }

        // 4. Hệ thống Đèn xe (Lighting Subsystem)
        // Đèn pha trước (Headlights)
        this.headlightL = new THREE.SpotLight(0xffffff, 0, 90, Math.PI / 6, 0.4, 1.5);
        this.headlightL.position.set(-0.65, 0.52, 2.2);
        this.headlightL.target.position.set(-0.65, 0, 30);
        this.carGroup.add(this.headlightL);
        this.carGroup.add(this.headlightL.target);

        this.headlightR = new THREE.SpotLight(0xffffff, 0, 90, Math.PI / 6, 0.4, 1.5);
        this.headlightR.position.set(0.65, 0.52, 2.2);
        this.headlightR.target.position.set(0.65, 0, 30);
        this.carGroup.add(this.headlightR);
        this.carGroup.add(this.headlightR.target);

        const lightGlassMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
        this.headlightLMesh = new THREE.Mesh(new THREE.BoxGeometry(0.3, 0.12, 0.05), lightGlassMat);
        this.headlightLMesh.position.set(-0.65, 0.52, 2.2);
        this.headlightRMesh = new THREE.Mesh(new THREE.BoxGeometry(0.3, 0.12, 0.05), lightGlassMat);
        this.headlightRMesh.position.set(0.65, 0.52, 2.2);
        this.carGroup.add(this.headlightLMesh);
        this.carGroup.add(this.headlightRMesh);

        // Đèn hậu & Đèn phanh (Tail & Brake Lights)
        const tailMat = new THREE.MeshStandardMaterial({ color: 0x440000, roughness: 0.5 });
        this.taillightLMesh = new THREE.Mesh(new THREE.BoxGeometry(0.35, 0.1, 0.05), tailMat);
        this.taillightLMesh.position.set(-0.65, 0.55, -2.2);
        this.taillightRMesh = new THREE.Mesh(new THREE.BoxGeometry(0.35, 0.1, 0.05), tailMat);
        this.taillightRMesh.position.set(0.65, 0.55, -2.2);
        this.carGroup.add(this.taillightLMesh);
        this.carGroup.add(this.taillightRMesh);

        this.scene.add(this.carGroup);
    }

    // ==========================================
    // 4. VÒNG LẶP CẬP NHẬT RENDER (FRAME UPDATE)
    // ==========================================
    update(dt, physics, hardware) {
        // 1. Cập nhật vị trí & góc xoay thân xe
        this.carGroup.position.set(physics.position.x, physics.position.y, physics.position.z);
        this.carGroup.rotation.y = physics.yaw;

        // Thân xe hơi nghiêng theo lực G (Body Roll & Pitch)
        this.carGroup.rotation.z = -physics.accelX * 0.003;
        this.carGroup.rotation.x = physics.accelZ * 0.002;

        // Mặt trời bám theo xe để bóng đổ luôn sắc nét
        this.sunLight.position.set(physics.position.x + 80, 140, physics.position.z + 40);
        this.sunLight.target = this.carGroup;

        // 2. Quay và bẻ lái 4 Bánh xe
        for (let i = 0; i < 4; i++) {
            const wm = this.wheelMeshes[i];
            const pw = physics.wheels[i];

            // Bẻ lái bánh trước
            if (wm.isFront) {
                wm.pivot.rotation.y = physics.steerAngle;
            }

            // Quay bánh theo tốc độ lăn
            wm.mesh.rotation.x += pw.angularVel * dt;
        }

        // 3. Quay vô lăng buồng lái đồng bộ với góc đánh lái
        if (this.cockpitSteeringWheel) {
            // Vô lăng quay tối đa ~450 độ mỗi bên
            this.cockpitSteeringWheel.rotation.z = -hardware.steer * Math.PI * 2.5;
        }

        // 4. Cần gạt nước kính lái (Wipers GPB3/GPB4)
        if (this.wiperArm && hardware.wipers > 0) {
            const speed = hardware.wipers === 2 ? 14 : 7;
            const angle = Math.sin(Date.now() * 0.001 * speed) * 0.8;
            this.wiperArm.rotation.y = angle;
        }

        // 5. Cập nhật hệ thống đèn chiếu sáng & đèn phanh
        // Đèn pha (Headlights GPB1/GPB2)
        if (hardware.headlights > 0) {
            const intensity = hardware.headlights === 2 ? 4.5 : 2.5;
            this.headlightL.intensity = intensity;
            this.headlightR.intensity = intensity;
            this.headlightLMesh.material.color.setHex(0xffffff);
            this.headlightRMesh.material.color.setHex(0xffffff);
        } else {
            this.headlightL.intensity = 0;
            this.headlightR.intensity = 0;
            this.headlightLMesh.material.color.setHex(0x333333);
            this.headlightRMesh.material.color.setHex(0x333333);
        }

        // Đèn phanh (sáng đỏ rực khi đạp phanh)
        if (hardware.brake > 0.05) {
            this.taillightLMesh.material.color.setHex(0xff0000);
            this.taillightRMesh.material.color.setHex(0xff0000);
            this.taillightLMesh.material.emissive.setHex(0xff0000);
            this.taillightRMesh.material.emissive.setHex(0xff0000);
        } else {
            this.taillightLMesh.material.color.setHex(0x440000);
            this.taillightRMesh.material.color.setHex(0x440000);
            this.taillightLMesh.material.emissive.setHex(0x000000);
            this.taillightRMesh.material.emissive.setHex(0x000000);
        }

        // Render Frame
        this.renderer.render(this.scene, this.camera);
    }

    onWindowResize() {
        this.camera.aspect = window.innerWidth / window.innerHeight;
        this.camera.updateProjectionMatrix();
        this.renderer.setSize(window.innerWidth, window.innerHeight);
    }
}
