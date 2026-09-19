/**
 * @file simracing_protocol.h
 * @brief Định nghĩa giao thức truyền thông nhị phân Ethernet UDP giữa ESP32-S3 và Game 3D Simracing
 * @author Senior Embedded & Game Systems Engineer
 * @date 2026-09-13
 */

#ifndef SIMRACING_PROTOCOL_H
#define SIMRACING_PROTOCOL_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#pragma pack(push, 1)

/* ========================================================================== */
/* 1. GÓI TIN V1 (LEGACY COMPATIBILITY - 14 BYTES)                            */
/* Khớp chính xác với script Python test hiện có của hệ thống                 */
/* ========================================================================== */
typedef struct {
    uint16_t joyX;          /**< Trục Joystick X (ADC 0..4095) */
    uint16_t joyY;          /**< Trục Joystick Y (ADC 0..4095) */
    uint16_t pedalPR2;      /**< Bàn đạp Phanh / Ga PR2 (ADC 0..4095) */
    uint8_t  btnJoy;        /**< Nút nhấn Joystick (0 hoặc 1) */
    uint8_t  btnU1;         /**< Công tắc cần số U1 (0 hoặc 1) */
    uint8_t  btnIgnition;   /**< Nút đánh lửa Ignition (0 hoặc 1) */
    uint8_t  btnHazard;     /**< Nút đèn khẩn cấp Hazard (0 hoặc 1) */
    uint32_t timestamp;     /**< Thời gian vi điều khiển millis() (ms) */
} SimTelemetryPacketV1_t;

#define SIM_PACKET_V1_SIZE (sizeof(SimTelemetryPacketV1_t)) // 14 bytes

/* ========================================================================== */
/* 2. GÓI TIN V2 (PRO SIMRACING COMPREHENSIVE - 28 BYTES)                     */
/* Hỗ trợ đầy đủ 3 bàn đạp, Encoder vô lăng, Cần số 6 cấp, Hộp nút đầy đủ     */
/* ========================================================================== */
#define SIM_PACKET_V2_MAGIC 0x5349  // 'S','I' (Simracing Input)

typedef struct {
    uint16_t magic;             /**< Mã nhận dạng gói tin: 0x5349 ('SI') */
    uint16_t version;           /**< Phiên bản giao thức: 2 */
    uint32_t timestamp;         /**< Thời gian ESP32 millis() (ms) */

    /* Cảm biến chuyển động chính */
    int32_t  steering_encoder;  /**< Xung từ encoder E38S6G5 (âm: trái, dương: phải) */
    uint16_t pedal_throttle;    /**< Bàn đạp Ga PR3 (ADC 0..4095) */
    uint16_t pedal_brake;       /**< Bàn đạp Phanh PR2 (ADC 0..4095) */
    uint16_t pedal_clutch;      /**< Bàn đạp Côn PR1 (ADC 0..4095) */

    /* Cần số H-Shifter (Microswitches U1..U6 qua MCP23017 GPA0..GPA5) */
    uint8_t  gear_shifter;      /**< 0: Neutral, 1..6: Số 1..6, 7: Số lùi (Reverse) */

    /* Hộp nút điều khiển Control Box (Bitmask MCP23017) */
    uint16_t buttons_mask;      /**< Bitmask các công tắc:
                                     Bit 0: Ignition (GPA6)
                                     Bit 1: Engine Start (GPA7)
                                     Bit 2: Hazard Lights (GPB0)
                                     Bit 3: Headlights Pos 1 (GPB1)
                                     Bit 4: Headlights Pos 2 (GPB2)
                                     Bit 5: Wipers Pos 1 (GPB3)
                                     Bit 6: Wipers Pos 2 (GPB4)
                                     Bit 7: Horn Còi (GPB5)
                                     Bit 8: Xi-nhan Trái (GPB6)
                                     Bit 9: Xi-nhan Phải (GPB7)
                                 */

    /* Joystick góc nhìn Camera (CN1) */
    uint16_t joy_camera_x;      /**< Trục Joystick X nhìn quanh (GPIO4) */
    uint16_t joy_camera_y;      /**< Trục Joystick Y nhìn quanh (GPIO5) */
    uint8_t  joy_button;        /**< Nút Joystick (GPIO21) */

    uint8_t  reserved;          /**< Dự phòng căn chỉnh byte (padding) */
} SimTelemetryPacketV2_t;

#define SIM_PACKET_V2_SIZE (sizeof(SimTelemetryPacketV2_t)) // 28 bytes

/* Bitmask definitions for buttons_mask */
#define SIM_BTN_IGNITION        (1 << 0)
#define SIM_BTN_ENGINE_START    (1 << 1)
#define SIM_BTN_HAZARD          (1 << 2)
#define SIM_BTN_LIGHTS_1        (1 << 3)
#define SIM_BTN_LIGHTS_2        (1 << 4)
#define SIM_BTN_WIPER_1         (1 << 5)
#define SIM_BTN_WIPER_2         (1 << 6)
#define SIM_BTN_HORN            (1 << 7)
#define SIM_BTN_TURN_LEFT       (1 << 8)
#define SIM_BTN_TURN_RIGHT      (1 << 9)

/* ========================================================================== */
/* 3. GÓI TIN TRUYỀN NGƯỢC (GAME PC -> ESP32-S3: FFB & DASHBOARD - 16 BYTES)  */
/* Điều khiển motor RS775 qua BTS7960 và truyền số liệu lên màn hình UART      */
/* ========================================================================== */
#define SIM_PACKET_FEEDBACK_MAGIC 0x4642 // 'F','B' (Feedback)

typedef struct {
    uint16_t magic;             /**< Mã nhận dạng: 0x4642 ('FB') */
    int16_t  ffb_torque;        /**< Mô-men phản hồi lực (-1000..+1000)
                                     Dương: quay phải, Âm: quay trái
                                     ESP32 map sang PWM 0..255 cho BTS7960 R-PWM/L-PWM */
    uint16_t speed_kmh;         /**< Vận tốc xe hiện tại (km/h * 10, ví dụ 1205 = 120.5 km/h) */
    uint16_t engine_rpm;        /**< Vòng tua máy (RPM, ví dụ 6500) */
    uint8_t  current_gear;      /**< Số xe đang gài (0: N, 1..6: Số 1..6, 7: Số lùi) */
    uint8_t  water_temp_c;      /**< Nhiệt độ nước làm mát (°C) */
    uint8_t  fuel_percent;      /**< Phần trăm nhiên liệu còn lại (0..100%) */
    uint8_t  dash_status_flags; /**< Cờ trạng thái:
                                     Bit 0: Động cơ đang nổ (Engine On)
                                     Bit 1: Đèn báo nguy hiểm Hazard
                                     Bit 2: Xi-nhan trái đang nháy
                                     Bit 3: Xi-nhan phải đang nháy
                                     Bit 4: Đèn chiếu gần (Low Beam)
                                     Bit 5: Đèn chiếu xa (High Beam)
                                     Bit 6: Hệ thống chống bó cứng phanh ABS kích hoạt
                                     Bit 7: Hệ thống chống trượt TCS kích hoạt
                                 */
    uint8_t  rumble_frequency;  /**< Tần số rung đường/gờ giảm tốc (Hz) */
    uint8_t  rumble_magnitude;  /**< Cường độ rung (0..255) */
    uint16_t sequence_id;       /**< Số thứ tự gói tin để đo độ trễ/mất gói */
} SimFeedbackPacket_t;

#define SIM_PACKET_FEEDBACK_SIZE (sizeof(SimFeedbackPacket_t)) // 16 bytes

#pragma pack(pop)

#ifdef __cplusplus
}
#endif

#endif /* SIMRACING_PROTOCOL_H */
