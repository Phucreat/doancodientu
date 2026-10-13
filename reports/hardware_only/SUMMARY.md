# Hardware-only controls — 2026-10-13

- Removed driving keyboard input and F10 fallback. Startup/disconnect holds neutral, brake, clutch and ignition off until safe hardware input and F9 acknowledgement.
- Removed keyboard auto-start, auto-clutch and keyboard headlight toggle. Recovery/refuel no longer starts the engine automatically.
- Updated HUD, F11 help and hardware operating guide. Kept camera, menu, telemetry, vehicle selection, screenshot and guarded recovery shortcuts.
- Regression: 10/10 passed; details in test_results.json. Includes live-key injection while connected, disconnected fallback rejection, engine, protocol and UI guidance.
- Build target: build/SimRacingRig-0.3.5-hardware-only, selected by Chay_Game_Voi_Phan_Cung.bat. Close the old game before opening the new launcher to release UDP 9999.
- Initial build to the old directory exported the PCK but could not copy its EXE because the game was running. Final package uses a separate directory; the old running process was not stopped.
- No firmware flashed and no physical motor acceptance. Earlier Ethernet capture received zero packets; software tests used isolated loopback port 19999.
- Final package build succeeded. Headless packaged main-menu smoke exited 0; exit reported ObjectDB instances leaked. This is startup verification, not visual or physical acceptance.
