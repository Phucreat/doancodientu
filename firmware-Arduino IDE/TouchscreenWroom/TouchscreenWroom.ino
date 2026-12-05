#include <Arduino.h>
#include <SPI.h>
#include <TFT_eSPI.h>
#include "Config.h"
#include "RigProtocol.h"
#if !defined(CONFIG_IDF_TARGET_ESP32)
#error Select ESP32 Dev Module (WROOM32)
#endif

// Display-only SimRacing Telemetry Cluster (320x240 landscape, no touch input).
TFT_eSPI tft;
TFT_eSprite panel(&tft);
HardwareSerial box(2);
Rig::Parser parser;
Rig::Dashboard state;

uint32_t lastState=0;
uint16_t commandSequence=0;
bool received=false, synced=false, spriteOK=false;

// RGB565 motorsport palette
constexpr uint16_t C_BG     = 0x0841; // #080A0C deep carbon
constexpr uint16_t C_CARD   = 0x10C3; // #10181C dark slate
constexpr uint16_t C_BORDER = 0x2987; // #283038 subtle border
constexpr uint16_t C_TRACK  = 0x18E4; // #181C20 bar track
constexpr uint16_t C_MUTED  = 0x8430; // #808480 muted label
constexpr uint16_t C_CYAN   = 0x07FF;
constexpr uint16_t C_GREEN  = 0x2669; // #20CC48
constexpr uint16_t C_AMBER  = 0xFD20; // #FFA400
constexpr uint16_t C_RED    = 0xF986; // #F83030
constexpr uint16_t C_BLUE   = 0x3C9F; // #3890FF

bool boxAlive(uint32_t now) { return received && uint32_t(now-lastState)<500; }

void sendFrame(uint8_t type,uint16_t seq,const void* data,uint8_t len) {
  uint8_t bytes[57]; size_t n=Rig::frame(bytes,type,seq,data,len);
  box.write(bytes,n);
}

void readBox(uint32_t now) {
  for(int i=0;i<256 && box.available();i++) {
    if(!parser.push(box.read(),now) || parser.type!=Rig::DASHBOARD || parser.length!=sizeof(state)) continue;
    memcpy(&state,parser.data(),sizeof(state));
    lastState=now; received=true;
    if(!synced) {
      commandSequence=state.ack; synced=true;
      // Restart/reconnect always explicitly disarms the motor for safety.
      uint8_t stopCmd=Rig::STOP;
      do { ++commandSequence; } while(commandSequence==0);
      sendFrame(Rig::COMMAND,commandSequence,&stopCmd,1);
    }
  }
}

void drawBadge(int x,int y,int w,int h,const char* label,uint16_t fg,uint16_t bg,uint16_t border) {
  panel.fillRoundRect(x,y,w,h,3,bg);
  panel.drawRoundRect(x,y,w,h,3,border);
  panel.setTextDatum(MC_DATUM);
  panel.setTextColor(fg,bg);
  panel.drawString(label,x+w/2,y+h/2,1);
}

void drawPedalBar(int x,int y,int w,const char* name,uint16_t val,uint16_t color) {
  uint16_t pct=uint16_t(constrain(int(val),0,4095)*100/4095);
  panel.setTextDatum(TL_DATUM);
  panel.setTextColor(C_MUTED,C_CARD);
  panel.drawString(name,x,y,1);
  char buf[8]; snprintf(buf,sizeof(buf),"%u%%",pct);
  panel.setTextDatum(TR_DATUM);
  panel.setTextColor(TFT_WHITE,C_CARD);
  panel.drawString(buf,x+w,y,1);
  panel.fillRoundRect(x,y+10,w,7,2,C_TRACK);
  int fillW=int(pct)*(w-2)/100;
  if(fillW>0) panel.fillRoundRect(x+1,y+11,fillW,5,2,color);
}

void drawCluster(uint32_t now) {
  bool online=boxAlive(now);
  bool game=online && (state.status & Rig::GAME);
  bool armed=online && (state.status & Rig::ARMED);
  bool blink=(now/300)%2==0;

  panel.fillSprite(C_BG);

  // 1. Top Shift-Light LED Bar (12 segments: 4 green, 4 amber, 4 red)
  uint16_t rpm=game?state.game.rpm:0;
  int litLeds=game?constrain(int(rpm-1500)*12/6500,0,12):0;
  bool overRev=game && rpm>=7200;
  for(int i=0;i<12;i++) {
    int lx=6+i*26;
    uint16_t onColor=(i<4)?C_GREEN:(i<8)?C_AMBER:C_RED;
    bool on=(i<litLeds) && (!overRev || blink);
    panel.fillRoundRect(lx,3,23,8,2,on?onColor:C_TRACK);
  }

  // 2. Status Header Row (y=15..31)
  if(!online) drawBadge(6,15,82,16,"UART OFFLINE",C_RED,0x2000,C_RED);
  else if(game) drawBadge(6,15,82,16,"GAME LIVE",C_GREEN,0x09E2,C_GREEN);
  else drawBadge(6,15,82,16,"GAME WAIT",C_AMBER,0x2100,C_AMBER);

  // Indicators: Left / Lights / Hazard / Right
  uint8_t gFlags=game?state.game.flags:0;
  uint16_t btns=online?state.buttons:0;
  bool hazOn=(gFlags&2)||(btns&(1<<2));
  bool leftOn=(gFlags&4)||(btns&(1<<8))||hazOn;
  bool rightOn=(gFlags&8)||(btns&(1<<9))||hazOn;
  bool highOn=(gFlags&32)||(btns&(1<<4));
  bool lowOn=(gFlags&16)||(btns&(1<<3));
  drawBadge(94,15,24,16,"<",(leftOn&&blink)?C_GREEN:C_MUTED,C_CARD,C_BORDER);
  drawBadge(121,15,38,16,highOn?"HIGH":lowOn?"LOW":"OFF",highOn?C_BLUE:lowOn?C_GREEN:C_MUTED,C_CARD,highOn?C_BLUE:C_BORDER);
  drawBadge(162,15,34,16,"HAZ",hazOn&&blink?C_AMBER:C_MUTED,C_CARD,hazOn?C_AMBER:C_BORDER);
  drawBadge(199,15,24,16,">",(rightOn&&blink)?C_GREEN:C_MUTED,C_CARD,C_BORDER);

  if(armed) drawBadge(229,15,85,16,"FFB ARMED",C_GREEN,0x09E2,C_GREEN);
  else drawBadge(229,15,85,16,"FFB LOCKED",C_AMBER,C_CARD,C_BORDER);

  // 3. Left Hero Card: Speed + RPM + Fuel/Temp (x=6..196, y=36..148)
  panel.fillRoundRect(6,36,190,112,6,C_CARD);
  panel.drawRoundRect(6,36,190,112,6,C_BORDER);

  char buf[32];
  if(game) snprintf(buf,sizeof(buf),"%3u",uint16_t((state.game.speed10+5)/10));
  else snprintf(buf,sizeof(buf),"---");
  panel.setTextDatum(TL_DATUM);
  panel.setTextColor(TFT_WHITE,C_CARD);
  panel.setTextSize(4);
  panel.drawString(buf,16,44,1);
  panel.setTextSize(1);
  panel.setTextColor(C_MUTED,C_CARD);
  panel.drawString("km/h",95,62,2);

  snprintf(buf,sizeof(buf),"%u RPM",rpm);
  panel.setTextDatum(TR_DATUM);
  panel.setTextColor(rpm>6500?C_RED:C_CYAN,C_CARD);
  panel.drawString(buf,188,62,2);

  // RPM Bar
  panel.fillRoundRect(14,86,174,10,3,C_TRACK);
  if(game && rpm>0) {
    int rpmW=constrain(int(rpm)*172/8000,0,172);
    uint16_t rpmCol=(rpm>6500)?C_RED:(rpm>4500)?C_AMBER:C_CYAN;
    panel.fillRoundRect(15,87,rpmW,8,2,rpmCol);
  }

  // Water Temp & Fuel
  panel.drawFastHLine(14,104,174,C_BORDER);
  panel.setTextDatum(TL_DATUM);
  panel.setTextColor(C_MUTED,C_CARD);
  panel.drawString("WATER",14,110,1);
  panel.drawString("FUEL",110,110,1);
  if(game) snprintf(buf,sizeof(buf),"%u C",state.game.temperature);
  else snprintf(buf,sizeof(buf),"-- C");
  panel.setTextColor(game && state.game.temperature>=105?C_RED:TFT_WHITE,C_CARD);
  panel.drawString(buf,14,122,2);

  if(game) snprintf(buf,sizeof(buf),"%u%%",state.game.fuel);
  else snprintf(buf,sizeof(buf),"--%%");
  panel.setTextColor(game && state.game.fuel<=15?C_AMBER:C_GREEN,C_CARD);
  panel.drawString(buf,110,122,2);

  // 4. Right Hero Card: Giant Gear + Steering Bar (x=202..314, y=36..148)
  bool gearFault=online && (state.status & Rig::GEAR_FAULT);
  uint16_t gearBorder=gearFault?C_RED:(armed?C_CYAN:C_BORDER);
  panel.fillRoundRect(202,36,112,112,6,C_CARD);
  panel.drawRoundRect(202,36,112,112,6,gearBorder);

  const char* gears[]={"N","1","2","3","4","5","R"};
  uint8_t gIdx=game?state.game.gear:(online?state.gear:0);
  const char* gText=gearFault?"E":(gIdx<=6?gears[gIdx]:"-");
  panel.setTextDatum(TL_DATUM);
  panel.setTextColor(C_MUTED,C_CARD);
  panel.drawString(game?"GEAR SIM":"GEAR HW",210,42,1);

  panel.setTextDatum(MC_DATUM);
  panel.setTextColor(gearFault?C_RED:(gIdx==6?C_AMBER:C_CYAN),C_CARD);
  panel.setTextSize(6);
  panel.drawString(gText,258,84,1);
  panel.setTextSize(1);

  // Steering position mini bar
  panel.fillRoundRect(212,126,92,6,2,C_TRACK);
  panel.drawFastVLine(258,124,10,C_MUTED);
  if(online) {
    int steerX=258+constrain(int(state.encoder)*42/3300,-42,42);
    panel.fillRect(steerX-2,125,5,8,C_CYAN);
  }
  snprintf(buf,sizeof(buf),"ENC %ld",online?long(state.encoder):0L);
  panel.setTextDatum(MC_DATUM);
  panel.setTextColor(C_MUTED,C_CARD);
  panel.drawString(buf,258,140,1);

  // 5. Pedals & Torque Strip (y=153..210)
  panel.fillRoundRect(6,153,204,57,6,C_CARD);
  panel.drawRoundRect(6,153,204,57,6,C_BORDER);
  drawPedalBar(14,158,88,"THROTTLE",online?state.throttle:0,C_GREEN);
  drawPedalBar(114,158,88,"BRAKE",online?state.brake:0,C_RED);
  drawPedalBar(14,185,188,"CLUTCH",online?state.clutch:0,C_BLUE);

  panel.fillRoundRect(216,153,98,57,6,C_CARD);
  panel.drawRoundRect(216,153,98,57,6,C_BORDER);
  panel.setTextDatum(MC_DATUM);
  panel.setTextColor(C_MUTED,C_CARD);
  panel.drawString("FFB TORQUE",265,163,1);
  int16_t tq=game?state.game.torque:0;
  snprintf(buf,sizeof(buf),"%d",tq);
  panel.setTextColor(TFT_WHITE,C_CARD);
  panel.drawString(buf,265,179,2);
  panel.fillRoundRect(224,196,82,7,2,C_TRACK);
  panel.drawFastVLine(265,195,9,C_MUTED);
  int tqW=constrain(int(tq)*38/1000,-38,38);
  if(tqW>0) panel.fillRect(265,197,tqW,5,C_CYAN);
  else if(tqW<0) panel.fillRect(265+tqW,197,-tqW,5,C_AMBER);

  // 6. Bottom Hardware Interlock Footer (y=215..236)
  bool eth=online && (state.status & Rig::LINK);
  bool mcp=online && (state.status & Rig::MCP);
  bool ctr=online && (state.status & Rig::CENTERED);
  bool ffb=online && (state.status & Rig::FFB_ALLOWED);
  bool ign=online && (btns & 1);
  drawBadge(6,216,44,18,eth?"ETH:OK":"ETH:--",eth?C_GREEN:C_MUTED,C_CARD,eth?C_GREEN:C_BORDER);
  drawBadge(54,216,46,18,mcp?"MCP:OK":"MCP:--",mcp?C_GREEN:C_MUTED,C_CARD,mcp?C_GREEN:C_BORDER);
  drawBadge(104,216,46,18,ctr?"CTR:OK":"CTR:--",ctr?C_GREEN:C_MUTED,C_CARD,ctr?C_GREEN:C_BORDER);
  drawBadge(154,216,46,18,ffb?"FFB:ON":"FFB:0",ffb?C_CYAN:C_MUTED,C_CARD,ffb?C_CYAN:C_BORDER);
  drawBadge(204,216,46,18,ign?"IGN:ON":"IGN:0",ign?C_AMBER:C_MUTED,C_CARD,ign?C_AMBER:C_BORDER);
  snprintf(buf,sizeof(buf),"BTN:%03X",btns);
  drawBadge(254,216,60,18,buf,C_MUTED,C_CARD,C_BORDER);

  panel.pushSprite(0,0);
}

void setup() {
  Serial.begin(115200);
  box.setRxBufferSize(512);
  box.begin(115200,SERIAL_8N1,UART_RX,UART_TX);
  pinMode(BACKLIGHT,OUTPUT);
  digitalWrite(BACKLIGHT,HIGH);
  tft.init();
  tft.setRotation(1);
  tft.fillScreen(C_BG);

  panel.setColorDepth(16);
  spriteOK=panel.createSprite(320,240)!=nullptr;
  if(!spriteOK) {
    panel.setColorDepth(8);
    spriteOK=panel.createSprite(320,240)!=nullptr;
  }
  if(!spriteOK) {
    tft.setTextColor(TFT_RED,C_BG);
    tft.drawString("Display sprite allocation failed",16,110,2);
  }
}

void loop() {
  uint32_t now=millis();
  static uint32_t heartbeatAt=0, drawAt=0;
  if(boxAlive(now) && uint32_t(now-heartbeatAt)>=100) {
    heartbeatAt=now;
    sendFrame(Rig::HEARTBEAT,0,nullptr,0);
  }
  readBox(now);
  if(!boxAlive(now)) synced=false;
  if(spriteOK && uint32_t(now-drawAt)>=50) {
    drawAt=now;
    drawCluster(now);
  }
  delay(1);
}
