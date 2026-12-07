#pragma once
// Pin map from schematic + existing W5500 sample. Verify module SILK labels.
constexpr int PEDAL_CLUTCH=1, PEDAL_BRAKE=2, PEDAL_THROTTLE=3;
constexpr int ENCODER_A=15, ENCODER_B=16;
constexpr int RPWM=6, LPWM=7, REN=41, LEN=42;
constexpr int JOY_X=4, JOY_Y=5, JOY_BUTTON=17;
// Actual rig wiring confirmed 2026-10-13 (differs from the original schematic).
constexpr int I2C_SDA=18, I2C_SCL=8;
constexpr int ETH_MOSI=11, ETH_MISO=13, ETH_SCK=12, ETH_CS=10, ETH_RST=14;
constexpr int DASH_TX=39, DASH_RX=40; // Adjacent GPIOs on S3; GPIO17 is already in use.
// Debug uses UART0 GPIO43/44 (CH343) at 115200, independent of USB CDC.
// Dashboard UART uses 39/40; leave UART0 pins 43/44 for the USB-UART bridge.
// Do not attach an external GPIO JTAG probe or another peripheral to 39/40.
constexpr bool ENABLE_FFB=true;  // Enabled 2026-12-04 after direction checks (motor still needs ARM from screen + game link).
constexpr int MOTOR_SIGN=1;     // Test at low force: must oppose wheel displacement.
constexpr int ENCODER_SIGN=1;   // Godot convention: positive ticks = wheel LEFT. (verified 2026-12-04: left=+, right=-)
// Encoder de-glitch filter (2026-12-04): A/B are sampled by a hardware timer every ENCODER_SAMPLE_US
// and a new level is accepted only after ENCODER_STABLE_SAMPLES equal samples (25us x 4 = 100us).
// Rejects the contact bounce / noise on channel B that made the old edge-ISR drift.
constexpr uint32_t ENCODER_SAMPLE_US=25;
constexpr uint8_t ENCODER_STABLE_SAMPLES=4;
constexpr uint8_t GEAR_PIN[6] = {0, 1, 2, 3, 4, 5};
// 2026-12-04 motor commissioning: wheel breaks away at ~40-50/255 duty; 50/255 for 150 ms turns it ~45 deg.
// Spring test confirmed MOTOR_SIGN=1 pulls the wheel back toward center.
constexpr uint8_t PWM_LIMIT=64;          // max duty, 25% (was 40 = barely above static friction; 64 is the static_assert cap below).
constexpr uint8_t FFB_FRICTION_DUTY=40;  // friction compensation: any non-zero torque starts at this duty (bench 2026-12-04: 30 left the wheel stuck ~30 deg off center, 40 returns it within ~9 deg).
constexpr uint32_t FEEDBACK_TIMEOUT=200, SCREEN_TIMEOUT=500;
// Auto-arm (2026-12-04): the dashboard screen is display-only (touch is broken) and never sends CENTER/ARM,
// so the motor was never armed in game. The box now arms itself once every ARM condition has held for
// FFB_AUTO_ARM_MS with the wheel within FFB_AUTO_ARM_TICKS of the boot position (wheel straight at power-on).
constexpr bool FFB_AUTO_ARM=true;
constexpr uint32_t FFB_AUTO_ARM_MS=1000;
constexpr int32_t FFB_AUTO_ARM_TICKS=300; // 45 deg
constexpr int32_t STEERING_HARD_LIMIT=3300; // Example: 600 PPR x4, direct drive, +/-495deg.
// Raw released/pressed ADC endpoints. Change after checking dashboard diagnostics.
// Output is normalized 0..4095; leave game pedal inversion OFF after calibrating here.
constexpr int THROTTLE_RELEASED=4095, THROTTLE_PRESSED=4045;
constexpr int BRAKE_RELEASED=3350, BRAKE_PRESSED=2850;
constexpr int CLUTCH_RELEASED=3070, CLUTCH_PRESSED=2630;
static_assert(THROTTLE_RELEASED!=THROTTLE_PRESSED && BRAKE_RELEASED!=BRAKE_PRESSED && CLUTCH_RELEASED!=CLUTCH_PRESSED,"Invalid pedal endpoints");
static_assert(PWM_LIMIT<=64,"Commission at <=25 percent PWM; review mechanics before increasing");
