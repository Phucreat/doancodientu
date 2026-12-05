#pragma once
constexpr int UART_RX=22, UART_TX=27; // S3 TX39 -> RX22; S3 RX40 <- TX27; common GND (verified by sniffer 2026-12-02).
constexpr int TOUCH_IRQ=36, TOUCH_MOSI=32, TOUCH_MISO=39, TOUCH_SCK=25, TOUCH_CS=33;
constexpr int BACKLIGHT=21;
constexpr int TOUCH_X_MIN=200, TOUCH_X_MAX=3700, TOUCH_Y_MIN=240, TOUCH_Y_MAX=3800;
constexpr bool TOUCH_SWAP_XY=false, TOUCH_INVERT_X=false, TOUCH_INVERT_Y=false;
