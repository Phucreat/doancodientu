/**
 * @file esp32_w5500_firmware_sample.ino
 * @brief Firmware mẫu chuẩn cho ESP32-S3 + W5500 kết nối Game 3D Simracing qua Ethernet UDP
 * @details Đọc ADC bàn đạp, Encoder vô lăng, MCP23017, phát UDP Telemetry và điều khiển BTS7960 FFB
 * @author Senior Embedded Systems Engineer
 */

#include <SPI.h>
#include <Ethernet.h>
#include <EthernetUdp.h>
#include <Wire.h>
#include "simracing_protocol.h"

/* -------------------------------------------------------------------------- */
/* 1. ĐỊNH NGHĨA CHÂN THEO SƠ ĐỒ NGUYÊN LÝ SCHEMATIC1                          */
/* -------------------------------------------------------------------------- */
// W5500 SPI Pins
#define PIN_W5500_MOSI    11
#define PIN_W5500_MISO    13
#define PIN_W5500_SCLK    12
#define PIN_W5500_CS      10
#define PIN_W5500_RST     14
#define PIN_W5500_INT      9

// Analog Pedals (SPRINGBOARD)
#define PIN_PEDAL_CLUTCH   1   // PR1 (Côn)
#define PIN_PEDAL_BRAKE    2   // PR2 (Phanh)
#define PIN_PEDAL_THROTTLE 3   // PR3 (Ga)

// Steering Encoder E38S6G5-600B
#define PIN_ENCODER_A     15
#define PIN_ENCODER_B     16

// BTS7960 Motor Driver (RS775 Force Feedback)
#define PIN_FFB_RPWM       6
#define PIN_FFB_LPWM       7
#define PIN_FFB_REN       41
#define PIN_FFB_LEN       42

// Joystick Camera View (CN1)
#define PIN_JOY_X          4
#define PIN_JOY_Y          5
#define PIN_JOY_BTN       21

// I2C MCP23017
#define PIN_I2C_SDA        8
#define PIN_I2C_SCL       18
#define MCP23017_ADDR   0x20

// UART Màn hình Taplo (Nextion/LCD)
#define PIN_DASH_TX       43
#define PIN_DASH_RX       44

/* -------------------------------------------------------------------------- */
/* 2. CẤU HÌNH MẠNG ETHERNET W5500                                            */
/* -------------------------------------------------------------------------- */
byte mac[] = { 0xDE, 0xAD, 0xBE, 0xEF, 0xFE, 0xED };
IPAddress ip(192, 168, 1, 150);
IPAddress gateway(192, 168, 1, 1);
IPAddress subnet(255, 255, 255, 0);

IPAddress pcHostIP(192, 168, 1, 100); // Địa chỉ IP máy tính chạy Game PC
const unsigned int localPort = 9999;
const unsigned int remotePort = 9999;

EthernetUDP Udp;

/* -------------------------------------------------------------------------- */
/* 3. BIẾN TOÀN CỤC & BỘ ĐỆM                                                 */
/* -------------------------------------------------------------------------- */
volatile int32_t encoderTicks = 0;
SimTelemetryPacketV2_t txPacket;
SimFeedbackPacket_t rxFeedback;

unsigned long lastSendTime = 0;
const unsigned long SEND_INTERVAL_MS = 10; // Tần số gửi 100Hz (10ms)

/* Ngắt đọc Encoder Quang 4x Quadrature */
void IRAM_ATTR isrEncoderA() {
    int b = digitalRead(PIN_ENCODER_B);
    if (b > 0) encoderTicks++;
    else encoderTicks--;
}

void IRAM_ATTR isrEncoderB() {
    int a = digitalRead(PIN_ENCODER_A);
    if (a > 0) encoderTicks--;
    else encoderTicks++;
}

/* Khởi tạo MCP23017 qua I2C */
void initMCP23017() {
    Wire.beginTransmission(MCP23017_ADDR);
    Wire.write(0x00); // IODIRA: Cấu hình Port A làm Input (GPA0..GPA7)
    Wire.write(0xFF);
    Wire.endTransmission();

    Wire.beginTransmission(MCP23017_ADDR);
    Wire.write(0x01); // IODIRB: Cấu hình Port B làm Input (GPB0..GPB7)
    Wire.write(0xFF);
    Wire.endTransmission();

    // Bật điện trở kéo lên Pull-up 100k nội cho tất cả chân
    Wire.beginTransmission(MCP23017_ADDR);
    Wire.write(0x0C); // GPPUA
    Wire.write(0xFF);
    Wire.endTransmission();

    Wire.beginTransmission(MCP23017_ADDR);
    Wire.write(0x0D); // GPPUB
    Wire.write(0xFF);
    Wire.endTransmission();
}

/* Đọc trạng thái Port A & B từ MCP23017 */
uint16_t readMCP23017() {
    uint8_t porta = 0xFF, portb = 0xFF;

    Wire.beginTransmission(MCP23017_ADDR);
    Wire.write(0x12); // GPIOA
    Wire.endTransmission();
    Wire.requestFrom(MCP23017_ADDR, 1);
    if (Wire.available()) porta = Wire.read();

    Wire.beginTransmission(MCP23017_ADDR);
    Wire.write(0x13); // GPIOB
    Wire.endTransmission();
    Wire.requestFrom(MCP23017_ADDR, 1);
    if (Wire.available()) portb = Wire.read();

    // Đảo bit vì nút bấm tích cực mức thấp (Active LOW dập mass)
    return ((~portb & 0xFF) << 8) | (~porta & 0xFF);
}

/* Thiết lập lực cản Motor BTS7960 */
void applyFFBTorque(int16_t torque) {
    // torque từ -1000 đến +1000
    int pwm = map(abs(torque), 0, 1000, 0, 255);
    pwm = constrain(pwm, 0, 255);

    if (torque > 20) {
        // Quay phải
        analogWrite(PIN_FFB_RPWM, pwm);
        analogWrite(PIN_FFB_LPWM, 0);
    } else if (torque < -20) {
        // Quay trái
        analogWrite(PIN_FFB_RPWM, 0);
        analogWrite(PIN_FFB_LPWM, pwm);
    } else {
        // Dừng motor
        analogWrite(PIN_FFB_RPWM, 0);
        analogWrite(PIN_FFB_LPWM, 0);
    }
}

void setup() {
    Serial.begin(115200);
    Serial2.begin(115200, SERIAL_8N1, PIN_DASH_RX, PIN_DASH_TX); // UART Màn hình Taplo

    // Cấu hình chân ADC
    analogReadResolution(12); // 12-bit ADC (0..4095)
    pinMode(PIN_PEDAL_CLUTCH, INPUT);
    pinMode(PIN_PEDAL_BRAKE, INPUT);
    pinMode(PIN_PEDAL_THROTTLE, INPUT);
    pinMode(PIN_JOY_X, INPUT);
    pinMode(PIN_JOY_Y, INPUT);
    pinMode(PIN_JOY_BTN, INPUT_PULLUP);

    // Cấu hình Encoder
    pinMode(PIN_ENCODER_A, INPUT_PULLUP);
    pinMode(PIN_ENCODER_B, INPUT_PULLUP);
    attachInterrupt(digitalPinToInterrupt(PIN_ENCODER_A), isrEncoderA, CHANGE);
    attachInterrupt(digitalPinToInterrupt(PIN_ENCODER_B), isrEncoderB, CHANGE);

    // Cấu hình BTS7960 Driver
    pinMode(PIN_FFB_RPWM, OUTPUT);
    pinMode(PIN_FFB_LPWM, OUTPUT);
    pinMode(PIN_FFB_REN, OUTPUT);
    pinMode(PIN_FFB_LEN, OUTPUT);
    digitalWrite(PIN_FFB_REN, HIGH); // Bật Enable cầu H
    digitalWrite(PIN_FFB_LEN, HIGH);
    applyFFBTorque(0);

    // Khởi tạo I2C MCP23017
    Wire.begin(PIN_I2C_SDA, PIN_I2C_SCL, 400000);
    initMCP23017();

    // Khởi tạo SPI và W5500
    pinMode(PIN_W5500_RST, OUTPUT);
    digitalWrite(PIN_W5500_RST, LOW);
    delay(20);
    digitalWrite(PIN_W5500_RST, HIGH);
    delay(100);

    Ethernet.init(PIN_W5500_CS);
    Ethernet.begin(mac, ip, gateway, gateway, subnet);
    Udp.begin(localPort);

    Serial.println("ESP32-S3 Simracing Node Sẵn Sàng!");
    Serial.print("IP: ");
    Serial.println(Ethernet.localIP());
}

void loop() {
    unsigned long now = millis();

    // 1. Nhận gói tin phản hồi FFB từ Game PC (nếu có)
    int packetSize = Udp.parsePacket();
    if (packetSize >= SIM_PACKET_FEEDBACK_SIZE) {
        Udp.read((char*)&rxFeedback, SIM_PACKET_FEEDBACK_SIZE);
        if (rxFeedback.magic == SIM_PACKET_FEEDBACK_MAGIC) {
            // Áp dụng lực FFB lên motor
            applyFFBTorque(rxFeedback.ffb_torque);

            // Gửi dữ liệu Telemetry qua cổng UART lên màn hình taplo ô tô
            Serial2.printf("$V,%d,%d,%d,%d*\n", 
                rxFeedback.speed_kmh, 
                rxFeedback.engine_rpm, 
                rxFeedback.current_gear, 
                rxFeedback.water_temp_c);
        }
    }

    // 2. Định kỳ quét cảm biến và phát Telemetry lên Game PC (100Hz)
    if (now - lastSendTime >= SEND_INTERVAL_MS) {
        lastSendTime = now;

        uint16_t mcpRaw = readMCP23017();

        // Xác định số gài cần số H-Shifter từ microswitch GPA0..GPA5
        uint8_t gear = 0; // 0 = Neutral
        if (mcpRaw & (1 << 0)) gear = 1;
        else if (mcpRaw & (1 << 1)) gear = 2;
        else if (mcpRaw & (1 << 2)) gear = 3;
        else if (mcpRaw & (1 << 3)) gear = 4;
        else if (mcpRaw & (1 << 4)) gear = 5;
        else if (mcpRaw & (1 << 5)) gear = 6;

        // Đóng gói gói tin chuẩn V2
        txPacket.magic = SIM_PACKET_V2_MAGIC;
        txPacket.version = 2;
        txPacket.timestamp = now;
        txPacket.steering_encoder = encoderTicks;
        txPacket.pedal_throttle = analogRead(PIN_PEDAL_THROTTLE);
        txPacket.pedal_brake = analogRead(PIN_PEDAL_BRAKE);
        txPacket.pedal_clutch = analogRead(PIN_PEDAL_CLUTCH);
        txPacket.gear_shifter = gear;
        txPacket.buttons_mask = (mcpRaw >> 6); // Các bit công tắc còn lại
        txPacket.joy_camera_x = analogRead(PIN_JOY_X);
        txPacket.joy_camera_y = analogRead(PIN_JOY_Y);
        txPacket.joy_button = digitalRead(PIN_JOY_BTN) == LOW ? 1 : 0;
        txPacket.reserved = 0;

        // Gửi UDP đến PC
        Udp.beginPacket(pcHostIP, remotePort);
        Udp.write((uint8_t*)&txPacket, sizeof(txPacket));
        Udp.endPacket();
    }
}
