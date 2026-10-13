# S3 watchdog confirmed via COM3 — 13/10/2026

Update: a guarded/diagnostic firmware has since been built, flashed and observed without watchdog in two capture windows. W5500 is not detected and MCP does not ACK; see `docs/SUA_LOI_DAU_NOI_S3.md`. The following describes the original capture, not the final firmware state.

COM3 is USB-Enhanced-SERIAL CH343, VID_1A86 PID_55D3. Captured at 115200, 8N1 with DTR/RTS disabled; no commands sent and no deliberate reset/upload performed. Full output: s3_serial_115200.log.

Observed repeated `Task watchdog got triggered`, `loopTask (CPU 1)`, `Aborting`, `Rebooting`, and subsequent `rst:0xc (RTC_SW_CPU_RST)`. Capture contains nine Rebooting messages. Each reported watchdog occurs approximately 3.6 seconds into boot. No Brownout message was observed in this capture; this does not independently prove power integrity.

The source pulses W5500 reset in setup(), so repeated S3 boot provides an explanation for repeated W5500 reset/link loss. Earlier inference based solely on disconnected Ethernet was incomplete: watchdog reset is now directly confirmed on the board. Do not conclude that the Ethernet cable is faulty from the Windows link state alone.

`TWDT already initialized` appears before the panic. Source handles ESP_ERR_INVALID_STATE by reconfiguring the watchdog, so this line alone does not establish the root cause. The confirmed failure is loopTask failing to feed the watchdog.

The board reports ELF SHA256 prefix f98769636. Neither current compiled ELF nor any ELF found in the Arduino sketch cache matches this prefix. Address decoding with the current builds produces inconsistent call chains and is not valid evidence for the exact blocking function. Build hash differences do not by themselves prove different source code, since build options/toolchain/path can differ.

Next firmware investigation needs the matching ELF or an instrumented build with a known ELF to locate the blocking call. Keep ENABLE_FFB=false; do not merely disable or lengthen the watchdog as a purported fix. No firmware was changed or uploaded during this log capture.
