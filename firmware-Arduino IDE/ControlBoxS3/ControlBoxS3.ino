#include <Arduino.h>
#include <SPI.h>
#include <Wire.h>
#include <Ethernet.h>
#include <EthernetUdp.h>
#include <esp_task_wdt.h>
#include <esp_system.h>
#include <soc/gpio_reg.h>
#include "Config.h"
#include "RigProtocol.h"
#if !defined(CONFIG_IDF_TARGET_ESP32S3)
#error Select ESP32S3 Dev Module
#endif
// CH343 bridge diagnostics always use UART0 GPIO43/44, independent of USB CDC.
// Dashboard UART uses GPIO39/40; GPIO43/44 remain available to USB-UART.

HardwareSerial dash(1);
EthernetUDP udp;
IPAddress localIP(192,168,1,150), pcIP(192,168,1,100), subnet(255,255,255,0);
byte mac[]={0x02,0x53,0x49,0x4d,0x00,0x01};
Rig::Input input;
Rig::Feedback feedback;
Rig::Parser parser;
Rig::Debouncer switches[16], joy;
volatile int32_t ticks=0;
volatile uint8_t encoderPrevious=0;
portMUX_TYPE encoderMux=portMUX_INITIALIZER_UNLOCKED;
bool mcpOK=false, ethernetOK=false, pwmOK=false, armed=false, centered=false;
bool ethernetReady=false, udpReady=false;
// Survives software/watchdog reset; useful even without a touchscreen.
RTC_DATA_ATTR uint32_t lastStage=0;
enum : uint32_t { ST_BOOT=1, ST_ETH_INIT, ST_UDP_INIT, ST_LINK, ST_UART_RX, ST_UDP_RX, ST_INPUT, ST_MOTOR, ST_UDP_TX, ST_UART_TX, ST_IDLE };
uint32_t txOK=0,txFailed=0;
uint8_t w5500Version=0, i2cAckMask=0, mcpAddr=0x20;
int activeSDA=I2C_SDA, activeSCL=I2C_SCL;
bool hazard=false, ignitionLatched=true, haveFeedback=false, haveHeartbeat=false, haveCommand=false;
uint32_t lastFeedback=0,lastHeartbeat=0,lastCommandTime=0,starterUntil=0;
uint16_t lastCommand=0, dashSequence=0, stableSwitches=0;
uint8_t commandResult=0;
int applied=0;
uint16_t rawThrottle=0,rawBrake=0,rawClutch=0;
uint8_t fallbackGear=0;
uint8_t latchedGear=0;       // Gear persists across switch release and MCP read faults.
uint8_t mcpReadFailures=0;   // Ignore brief I2C read glitches before declaring MCP offline.
uint32_t mcpRetryAt=0;       // Retry MCP initialization periodically if it goes offline.
int8_t prevJoyShift=0;

// Encoder: timer-sampled, debounced quadrature (replaces the per-edge GPIO interrupt).
// Each channel's level must stay equal for ENCODER_STABLE_SAMPLES samples before it is accepted.
hw_timer_t* encoderTimer=nullptr;
volatile uint8_t encRawA=0, encRawB=0, encCountA=0, encCountB=0, encStableA=0, encStableB=0;
static inline uint8_t IRAM_ATTR encoderPin(int pin) { return (REG_READ(GPIO_IN_REG)>>pin)&1; } // GPIO15/16 < 32
void IRAM_ATTR encoderISR() {
  uint8_t a=encoderPin(ENCODER_A), b=encoderPin(ENCODER_B);
  if(a!=encRawA) { encRawA=a; encCountA=0; } else if(encCountA<ENCODER_STABLE_SAMPLES) encCountA++;
  if(b!=encRawB) { encRawB=b; encCountB=0; } else if(encCountB<ENCODER_STABLE_SAMPLES) encCountB++;
  if(encCountA>=ENCODER_STABLE_SAMPLES) encStableA=encRawA;
  if(encCountB>=ENCODER_STABLE_SAMPLES) encStableB=encRawB;
  uint8_t state=(encStableA<<1)|encStableB;
  if(state==encoderPrevious) return;
  portENTER_CRITICAL_ISR(&encoderMux);
  ticks+=Rig::quadrature(encoderPrevious,state)*ENCODER_SIGN;
  encoderPrevious=state;
  portEXIT_CRITICAL_ISR(&encoderMux);
}
int32_t readEncoder() {
  portENTER_CRITICAL(&encoderMux); int32_t value=ticks; portEXIT_CRITICAL(&encoderMux); return value;
}
void motorOff() {
  digitalWrite(REN,LOW); digitalWrite(LEN,LOW);
  if(pwmOK) { ledcWrite(RPWM,0); ledcWrite(LPWM,0); }
  applied=0;
}
void disarm() { armed=false; motorOff(); }
bool writeMCP(uint8_t reg,uint8_t value) {
  Wire.beginTransmission(mcpAddr); Wire.write(reg); Wire.write(value); return Wire.endTransmission()==0;
}
bool initMCP() {
  // BANK=0 after power/reset. IOCON sequential mode + all inputs/pullups.
  return writeMCP(0x0a,0) && writeMCP(0,255) && writeMCP(1,255) && writeMCP(0x0c,255) && writeMCP(0x0d,255);
}
bool readMCP(uint16_t &value) {
  Wire.beginTransmission(mcpAddr); Wire.write(0x12);
  if(Wire.endTransmission(false)!=0 || Wire.requestFrom(mcpAddr,uint8_t(2))!=2) return false;
  uint16_t raw=Wire.read(); raw|=uint16_t(Wire.read())<<8; value=uint16_t(~raw); return true;
}
bool probeI2C(int sda, int scl) {
  Wire.end();
  pinMode(sda, INPUT_PULLUP); pinMode(scl, INPUT_PULLUP); delayMicroseconds(200);
  Wire.begin(sda, scl, 20000); Wire.setTimeOut(5);
  pinMode(sda, INPUT_PULLUP); pinMode(scl, INPUT_PULLUP);
  uint8_t mask=0, firstFound=0;
  for(uint8_t addr=0x20; addr<=0x27; addr++) {
    Wire.beginTransmission(addr);
    if(Wire.endTransmission()==0) { mask|=1<<(addr-0x20); if(!firstFound) firstFound=addr; }
  }
  if(mask) {
    activeSDA=sda; activeSCL=scl; i2cAckMask=mask; mcpAddr=firstFound;
    mcpOK=initMCP();
    return mcpOK;
  }
  return false;
}
int readAvg(int pin) {
  // Discard the first conversion after changing ADC channels, then average 16 samples.
  (void)analogRead(pin);
  uint32_t sum = 0;
  constexpr int samples = 16;
  for (int i = 0; i < samples; i++) sum += analogRead(pin);
  return int((sum + samples / 2) / samples);
}
uint16_t pedal(int raw,int released,int pressed,uint16_t old) {
  const int span = abs(pressed - released);
  if (span == 0) return old; // Config.h also checks this at compile time.

  // Work in the direction from RELEASED to PRESSED, regardless of ADC polarity.
  const int direction = (pressed > released) ? 1 : -1;
  const int travelled = (raw - released) * direction;
  // Endpoint deadband: about 10% of the calibrated travel, clamped to 3..8 ADC counts.
  const int deadband = constrain(span / 10, 3, 8);
  int normalized = 0;
  if (travelled <= deadband) {
    normalized = 0;
  } else if (travelled >= span - deadband) {
    normalized = 4095;
  } else {
    const int usableSpan = span - 2 * deadband;
    normalized = ((travelled - deadband) * 4095) / usableSpan;
  }

  // Stronger low-pass filter than the old 3/4 + 1/4 filter (12.5% new sample).
  return uint16_t((uint32_t(old) * 7 + uint32_t(normalized) + 4) / 8);
}
bool gameAlive(uint32_t now) { return ethernetOK && haveFeedback && uint32_t(now-lastFeedback)<FEEDBACK_TIMEOUT; }
bool screenAlive(uint32_t now) { return haveHeartbeat && uint32_t(now-lastHeartbeat)<SCREEN_TIMEOUT; }
bool isIgnitionActive() {
  // GPB0 chot trang thai (Latch / Toggle):
  // Mac dinh khoi dong la ON (true). Nhan GPB0 se dao trang thai giua ON va OFF.
  return ignitionLatched;
}

void command(uint8_t cmd,uint32_t now) {
  commandResult=0;
  switch(cmd) {
    case Rig::STOP: disarm(); break;
    case Rig::START:
      if(!mcpOK || isIgnitionActive()) starterUntil=now+250;
      else commandResult=1;
      break;
    case Rig::HAZARD: hazard=!hazard; break;
    case Rig::CENTER:
      if(armed || (gameAlive(now) && feedback.speed10>10)) { commandResult=1; break; }
      portENTER_CRITICAL(&encoderMux); ticks=0; portEXIT_CRITICAL(&encoderMux);
      centered=true; break;
    case Rig::ARM:
      if(ENABLE_FFB && pwmOK && centered && gameAlive(now) && screenAlive(now) && mcpOK && isIgnitionActive() && !(input.reserved[0]&1) && abs(readEncoder())<STEERING_HARD_LIMIT) armed=true;
      else commandResult=1;
      break;
    default: commandResult=2; break;
  }
}
// Same conditions as the ARM command; the boot position (wheel straight at power-on) is the centre.
void autoArm(uint32_t now) {
  static uint32_t okSince=0; static bool wasOk=false;
  bool ok=FFB_AUTO_ARM && ENABLE_FFB && !armed && pwmOK && gameAlive(now) && screenAlive(now) && mcpOK && isIgnitionActive()
    && !(input.reserved[0]&1) && abs(readEncoder())<FFB_AUTO_ARM_TICKS;
  if(!ok) { wasOk=false; return; }
  if(!wasOk) { wasOk=true; okSince=now; return; }
  if(uint32_t(now-okSince)<FFB_AUTO_ARM_MS) return;
  centered=true; armed=true; wasOk=false;
  Serial0.printf("[RIG] FFB auto-armed enc=%ld\n",(long)readEncoder());
}
void readDashboard(uint32_t now) {
  // Bound work so a noisy UART cannot starve watchdog/motor control.
  for(int i=0;i<192 && dash.available();i++) {
    if(!parser.push(dash.read(),now)) continue;
    if(parser.type==Rig::HEARTBEAT && parser.length==0) { haveHeartbeat=true; lastHeartbeat=now; }
    if(parser.type==Rig::COMMAND && parser.length==1) {
      if(!screenAlive(now)) continue;
      // Same sequence is ACKed again without repeating side effects.
      if(haveCommand && parser.sequence==lastCommand) continue;
      if(haveCommand && !Rig::newer(parser.sequence,lastCommand)) continue;
      lastCommand=parser.sequence; haveCommand=true; lastCommandTime=now;
      command(parser.data()[0],now);
    }
  }
}
void readFeedback(uint32_t now) {
  // Ethernet 2.0.2 does not guard socketRecvAvailable() against an invalid
  // socket index. Never parse on a failed begin() or an offline controller.
  if(!ethernetReady || !udpReady || !ethernetOK) return;
  for(int i=0;i<4;i++) {
    int size=udp.parsePacket(); if(size<=0) break;
    if(size!=sizeof(Rig::Feedback) || udp.remoteIP()!=pcIP || udp.remotePort()!=9999) { udp.flush(); continue; }
    Rig::Feedback candidate;
    if(udp.read(reinterpret_cast<uint8_t*>(&candidate),sizeof(candidate))!=sizeof(candidate)) continue;
    if(candidate.magic!=0x4642 || candidate.torque < -1000 || candidate.torque>1000 || candidate.gear>6 || candidate.fuel>100 || candidate.rpm>20000) continue;
    if(gameAlive(now) && !Rig::newer(candidate.sequence,feedback.sequence)) continue;
    feedback=candidate; haveFeedback=true; lastFeedback=now;
  }
}
void scanInputs(uint32_t now) {
  // If MCP was marked offline, retry its configuration once per second.
  // The latched gear is deliberately not cleared during this recovery.
  if(!mcpOK && int32_t(now-mcpRetryAt)>=0) {
    mcpRetryAt=now+1000;
    if(initMCP()) {
      mcpOK=true;
      mcpReadFailures=0;
      stableSwitches=0;
      for(auto &button:switches) button=Rig::Debouncer();
    }
  }

  uint16_t raw=0;
  bool valid=mcpOK && readMCP(raw);

  if(valid) {
    mcpReadFailures=0;
    for(int i=0;i<16;i++) {
      bool changed=switches[i].update(raw&(1<<i),now);
      if(switches[i].stable) stableSwitches|=1<<i; else stableSwitches&=~(1<<i);
      // GPB0 (i==8) la nut Ignition chot (moi lan nhan se dao ON <-> OFF)
      if(i==8 && changed && switches[i].stable) ignitionLatched=!ignitionLatched;
      // GPB7 (i==15) la nut Hazard (nhan nha latch trang thai)
      if(i==15 && changed && switches[i].stable) hazard=!hazard;
    }
  } else if(mcpOK) {
    // Do not discard all switch states because of one short I2C read glitch.
    // Keep the last stable values for up to 5 consecutive failed scans (25 ms).
    if(++mcpReadFailures >= 5) {
      mcpOK=false;
      stableSwitches=0;
      disarm();
      for(auto &button:switches) button=Rig::Debouncer();
    }
  } else {
    stableSwitches=0;
    disarm();
    for(auto &button:switches) button=Rig::Debouncer();
  }

  input.timestamp=now; input.encoder=readEncoder();
  // Use filtered ADC samples instead of one noisy conversion per pedal.
  rawThrottle=readAvg(PEDAL_THROTTLE);
  rawBrake=readAvg(PEDAL_BRAKE);
  rawClutch=readAvg(PEDAL_CLUTCH);
  input.throttle=pedal(rawThrottle,THROTTLE_RELEASED,THROTTLE_PRESSED,input.throttle);
  input.brake=pedal(rawBrake,BRAKE_RELEASED,BRAKE_PRESSED,input.brake);
  input.clutch=pedal(rawClutch,CLUTCH_RELEASED,CLUTCH_PRESSED,input.clutch);
  input.joyX=analogRead(JOY_X); input.joyY=analogRead(JOY_Y);
  bool joyChanged=joy.update(digitalRead(JOY_BUTTON)==LOW,now);
  input.joyButton=joy.stable;

  if(mcpOK) {
    uint16_t gearBits=0;
    for(int g=0; g<6; g++) if(stableSwitches & (1<<GEAR_PIN[g])) gearBits |= 1<<g;
    uint8_t decoded=Rig::decodeGear(gearBits);
    if(decoded) {
      latchedGear=decoded;       // Update only when exactly one gear switch is active.
      fallbackGear=latchedGear;  // Keep fallback state synchronized with the real shifter.
    }
    input.gear=latchedGear;      // No switch pressed (or multiple pressed): keep the previous gear.
    input.reserved[0]=(gearBits && (gearBits&(gearBits-1)))?1:0;
    bool ign = isIgnitionActive(); // GPB0 khong nhan = 1 (ON), nhan = 0 (OFF)
    bool start = (stableSwitches & (1 << 14)) != 0; // GPB6 la Start
    bool touchStart = (starterUntil && int32_t(starterUntil-now)>0);

    uint16_t btn = 0;
    if (ign) {
      btn |= (1 << 0); // Bit 0: Ignition ON (= 1)
      if (start || touchStart) btn |= (1 << 1); // Bit 1: Starter (GPB6)
    } else {
      starterUntil = 0; // Ignition OFF (= 0) -> ngat de ngay lap tuc
    }

    if (hazard)                     btn |= (1 << 2); // Bit 2: Hazard (GPB7)
    if (stableSwitches & (1 << 9))  btn |= (1 << 3); // Bit 3: GPB1 (Den Cos)
    if (stableSwitches & (1 << 10)) btn |= (1 << 4); // Bit 4: GPB2 (Den Pha)
    if (stableSwitches & (1 << 6))  btn |= (1 << 5); // Bit 5: GPA6 (Gat mua 1)
    if (stableSwitches & (1 << 7))  btn |= (1 << 6); // Bit 6: GPA7 (Gat mua 2)
    if (stableSwitches & (1 << 13)) btn |= (1 << 7); // Bit 7: GPB5 (Horn - Coi)
    if (stableSwitches & (1 << 11)) btn |= (1 << 8); // Bit 8: GPB3 (Xi-nhan Trai)
    if (stableSwitches & (1 << 12)) btn |= (1 << 9); // Bit 9: GPB4 (Xi-nhan Phai)

    input.buttons = btn;
  } else {
    // MCP offline: keep the last gear; joystick changes it only on a new shift gesture.
    input.reserved[0]=0;
    int8_t shiftDir = (input.joyY > 3300) ? 1 : (input.joyY < 800) ? -1 : 0;
    if(shiftDir != 0 && prevJoyShift == 0) {
      if(shiftDir > 0) {
        if(fallbackGear == 6) fallbackGear = 0;
        else if(fallbackGear < 5) fallbackGear++;
      } else {
        if(fallbackGear == 0) fallbackGear = 6;
        else if(fallbackGear == 6) fallbackGear = 0;
        else fallbackGear--;
      }
      latchedGear=fallbackGear;
    }
    prevJoyShift = shiftDir;
    if(joyChanged && joy.stable) starterUntil = now + 250;
    input.gear=latchedGear;
    input.buttons = ignitionLatched ? 1 : 0;
    if(hazard) input.buttons |= (1<<2);
    if(starterUntil && int32_t(starterUntil-now)>0) input.buttons |= (1<<1);
    else starterUntil=0;
  }
}
void updateMotor(uint32_t now) {
  if(!ENABLE_FFB || !pwmOK || !armed || !centered || !mcpOK || !gameAlive(now) || !screenAlive(now) || !(input.buttons&1) || input.reserved[0] || abs(readEncoder())>=STEERING_HARD_LIMIT) {
    disarm(); return;
  }
  // Friction compensation: |torque| 20..1000 maps to FFB_FRICTION_DUTY..PWM_LIMIT, so small
  // game forces still overcome the rig's static friction. Below 20 the motor stays off.
  int torque=constrain(int(feedback.torque),-1000,1000);
  int target=0;
  if(abs(torque)>=20) {
    int magnitude=FFB_FRICTION_DUTY+abs(torque)*(PWM_LIMIT-FFB_FRICTION_DUTY)/1000;
    target=(torque>0?1:-1)*MOTOR_SIGN*magnitude;
  }
  // Slew 2 duty steps/ms; turn both legs OFF for >=1 control tick on reversal.
  if((applied>0 && target<0)||(applied<0 && target>0)) { motorOff(); return; }
  if(target>applied) applied=min(target,applied+2);
  else applied=max(target,applied-2);
  ledcWrite(RPWM,0); ledcWrite(LPWM,0);
  if(applied==0) { digitalWrite(REN,LOW); digitalWrite(LEN,LOW); return; }
  ledcWrite(applied>0?RPWM:LPWM,abs(applied));
  digitalWrite(REN,HIGH); digitalWrite(LEN,HIGH);
}
void sendDashboard(uint32_t now) {
  Rig::Dashboard state;
  if(gameAlive(now)) state.game=feedback;
  state.encoder=input.encoder; state.throttle=input.throttle; state.brake=input.brake; state.clutch=input.clutch;
  state.rawThrottle=rawThrottle; state.rawBrake=rawBrake; state.rawClutch=rawClutch;
  state.buttons=input.buttons; state.gear=input.gear;
  state.status=(ethernetOK?Rig::LINK:0)|(gameAlive(now)?Rig::GAME:0)|(mcpOK?Rig::MCP:0)|(armed?Rig::ARMED:0)|(centered?Rig::CENTERED:0)|(ENABLE_FFB?Rig::FFB_ALLOWED:0)|(input.reserved[0]?Rig::GEAR_FAULT:0);
  state.ack=haveCommand?lastCommand:0; state.result=commandResult;
  uint8_t bytes[57]; size_t n=Rig::frame(bytes,Rig::DASHBOARD,++dashSequence,&state,sizeof(state));
  if(dash.availableForWrite()>=int(n)) dash.write(bytes,n);
}
void setup() {
  pinMode(REN,OUTPUT); pinMode(LEN,OUTPUT); digitalWrite(REN,LOW); digitalWrite(LEN,LOW);
  pinMode(RPWM,OUTPUT); pinMode(LPWM,OUTPUT); digitalWrite(RPWM,LOW); digitalWrite(LPWM,LOW);
  bool r=ledcAttach(RPWM,20000,8), l=ledcAttach(LPWM,20000,8); pwmOK=r&&l; motorOff();
  uint32_t previousStage=lastStage; lastStage=ST_BOOT;
  Serial0.setTxBufferSize(512);
  Serial0.begin(115200,SERIAL_8N1,44,43);
  Serial0.printf("\n[RIG fix1] reset=%d previousStage=%lu FFB=%d\n",int(esp_reset_reason()),(unsigned long)previousStage,int(ENABLE_FFB));
  dash.setRxBufferSize(512); dash.begin(115200,SERIAL_8N1,DASH_RX,DASH_TX);
  analogReadResolution(12); analogSetAttenuation(ADC_11db); // 12-bit ADC, filtered in scanInputs().
  pinMode(JOY_BUTTON,INPUT_PULLUP);
  pinMode(ENCODER_A,INPUT_PULLUP); pinMode(ENCODER_B,INPUT_PULLUP);
  encRawA=encStableA=digitalRead(ENCODER_A); encRawB=encStableB=digitalRead(ENCODER_B);
  encoderPrevious=(encStableA<<1)|encStableB;
  encoderTimer=timerBegin(1000000); // 1 MHz tick
  timerAttachInterrupt(encoderTimer,&encoderISR);
  timerAlarm(encoderTimer,ENCODER_SAMPLE_US,true,0);
  Wire.begin(I2C_SDA,I2C_SCL,100000); Wire.setTimeOut(5); mcpOK=initMCP();
  for(uint8_t address=0x20;address<=0x27;address++) {
    Wire.beginTransmission(address);
    if(Wire.endTransmission()==0) i2cAckMask|=1<<(address-0x20);
  }
  pinMode(ETH_CS,OUTPUT); digitalWrite(ETH_CS,HIGH);
  pinMode(ETH_RST,OUTPUT); digitalWrite(ETH_RST,LOW); delay(25); digitalWrite(ETH_RST,HIGH); delay(150);
  SPI.begin(ETH_SCK,ETH_MISO,ETH_MOSI,ETH_CS);
  // Read W5500 VERSIONR directly at 1 MHz before the library's 14 MHz probe.
  // 0x04 is W5500; 0x00/0xff suggests missing SPI response, not an IP error.
  SPI.beginTransaction(SPISettings(1000000,MSBFIRST,SPI_MODE0));
  digitalWrite(ETH_CS,LOW);
  SPI.transfer(0x00); SPI.transfer(0x39); SPI.transfer(0x00);
  w5500Version=SPI.transfer(0x00);
  digitalWrite(ETH_CS,HIGH); SPI.endTransaction();
  Serial0.printf("[RIG] W5500 VERSION@1MHz=%02x (expected 04), I2C ACK20..27=%02x\n",w5500Version,i2cAckMask);
  Ethernet.init(ETH_CS);
  lastStage=ST_ETH_INIT;
  Ethernet.begin(mac,localIP,IPAddress(0,0,0,0),IPAddress(0,0,0,0),subnet);
  ethernetReady=Ethernet.hardwareStatus()==EthernetW5500;
  lastStage=ST_UDP_INIT;
  if(ethernetReady) {
    Ethernet.setRetransmissionTimeout(10); Ethernet.setRetransmissionCount(1);
    udpReady=udp.begin(9999)==1;
  }
  Serial0.printf("[RIG] W5500=%d UDP=%d MCP=%d SPI SCK=%d MISO=%d MOSI=%d CS=%d RST=%d\n",int(ethernetReady),int(udpReady),int(mcpOK),ETH_SCK,ETH_MISO,ETH_MOSI,ETH_CS,ETH_RST);
  esp_task_wdt_config_t wdt={}; wdt.timeout_ms=1000; wdt.idle_core_mask=0; wdt.trigger_panic=true;
  if(esp_task_wdt_status(nullptr)==ESP_ERR_INVALID_STATE) esp_task_wdt_init(&wdt);
  else esp_task_wdt_reconfigure(&wdt);
  esp_task_wdt_add(nullptr);
  Serial0.println("[RIG] Ready. Motor locked. Pedals & encoder unlocked even if MCP=0.");
}
void loop() {
  uint32_t now=millis();
  static uint32_t scanAt=0,sendAt=0,dashAt=0,motorAt=0,linkAt=0;
  lastStage=ST_LINK;
  if(uint32_t(now-linkAt)>=100) { linkAt=now; ethernetOK=ethernetReady && udpReady && Ethernet.linkStatus()==LinkON; }
  // Expire the old lease BEFORE accepting traffic after a scheduling/network gap.
  if(armed && (!gameAlive(now) || !screenAlive(now))) disarm();
  lastStage=ST_UART_RX; readDashboard(now);
  lastStage=ST_UDP_RX; readFeedback(now);
  autoArm(now);
  if(uint32_t(now-scanAt)>=5) { lastStage=ST_INPUT; scanAt=now; scanInputs(now); }
  if(uint32_t(now-motorAt)>=1) { lastStage=ST_MOTOR; motorAt=now; updateMotor(now); }
  if(!screenAlive(now)) { disarm(); haveCommand=false; starterUntil=0; }
  if(uint32_t(now-sendAt)>=10 && ethernetReady && udpReady && ethernetOK) {
    lastStage=ST_UDP_TX; sendAt=now;
    if(udp.beginPacket(pcIP,9999) && udp.write(reinterpret_cast<uint8_t*>(&input),sizeof(input))==sizeof(input) && udp.endPacket()) ++txOK;
    else ++txFailed;
  }
  if(uint32_t(now-dashAt)>=50) { lastStage=ST_UART_TX; dashAt=now; sendDashboard(now); }
  static uint32_t debugAt=0;
  if(uint32_t(now-debugAt)>=1000 && Serial0.availableForWrite()>=180) {
    debugAt=now;
    Serial0.printf("[RIG] ms=%lu chip=%d ver=%02x i2c=%02x link=%d udp=%d mcp=%d tx=%lu fail=%lu enc=%ld adc=%u/%u/%u out=%u/%u/%u gear=%u btn=%03x\n",(unsigned long)now,int(ethernetReady),w5500Version,i2cAckMask,int(ethernetOK),int(udpReady),int(mcpOK),(unsigned long)txOK,(unsigned long)txFailed,(long)input.encoder,rawThrottle,rawBrake,rawClutch,input.throttle,input.brake,input.clutch,input.gear,input.buttons);
  }
  lastStage=ST_IDLE;
  esp_task_wdt_reset(); delay(1);
}
