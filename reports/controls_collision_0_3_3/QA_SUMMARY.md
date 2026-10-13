# 0.3.3 — Controls and scenery collision QA

Completed 2026-10-05 (Asia/Saigon).

## Verified changes

- Space no longer invokes the keyboard starter through Godot's default ui_accept binding. Enter and keypad Enter start the engine. Space operates the clutch normally and rescues a stopped wreck or fuel-empty car. Backspace retains ordinary stationary recovery; R remains reverse gear.
- S3 input layout compared against ControlBoxS3/RigProtocol.h and ControlBoxS3.ino: 28-byte little-endian input, 16-byte feedback. Input byte 26 bit 0 (conflicting gear switches) now latches control hold. Clean neutral/brake input does not automatically resume drive; acknowledgement remains required.
- Fixed colliders added to trees, rocks, lamp posts, parked vehicles, lighthouse, bridge supports and pit walls. MultiMesh tree trunks/rocks receive physics shapes separately from their batched rendering. Existing house collisions retained.
- Light sign props unfreeze on actual impact, receive an impulse and cause mass-scaled damage. Grass and foliage remain nonblocking.

## Results

| Check | Result | Evidence |
| --- | --- | --- |
| Keyboard, recovery, protocol, route, engine, accessories, physics, traffic and scenery suites | 9/9 suites passed | regression/test_results.json |
| House contact at 12 km/h | Health 99.568%; car blocked | scenery_final.log |
| House contact at 100 km/h | Health 0%; wrecked, car blocked | scenery_final.log |
| Light 18 kg prop at 50 km/h | Displaced ~3.62 m; car health ~97% | scenery_final.log |
| Batched tree trunk collision | Blocks car and damages it | scenery_final.log |
| Final scenery coverage | Race: 451 solid / 11 movable bodies; coastal: 260 / 5 | scenery_final.log |
| Packaged EXE: menu, coastal, race | 3/3 passed, no SCRIPT ERROR / ERROR | package_smoke.json |
| Packaged PCK and source hashes | Match; zero source mismatches | manifest_check.json |
| Live receive-only UDP attempt, 10 seconds | Port available; 0 packets received, 0 packets sent | live_packets.json |

The nine-suite run preceded the final addition of pit-wall and bridge-support colliders; the dedicated scenery suite was rerun after those additions and passed (`scenery_final.log`). All final source hashes match the packaged build. An earlier OpenGL scenery test logged two texture leaks on teardown; final scenery validation uses Forward+, the game's configured renderer. This does not establish leak-free long-duration Compatibility operation.

## Hardware status and limits

No live S3 packets arrived during the capture window. Firmware offsets and simulated UDP behavior are verified, but the attached physical controlbox, pedal calibration and motor behavior are NOT accepted by this report. No firmware was flashed and no hardware motor command was issued by the tests; they use isolated loopback ports. `tools/capture_rig_input.py` is receive-only and must run while the game is closed to own port 9999.

The crash values are gameplay tuning, not a real-world injury or crashworthiness model. Tests cover representative obstacles and both generated scenes; they are not proof against every possible high-speed angle, geometry seam or long-session defect.

## Launch

`D:/project/simracing/Chay_Ban_Moi.bat` now delegates to the launcher for `build/SimRacingRig-0.3.3/SimRacingRig.exe`. The old build is preserved. Detailed key and packet tables are in `CONTROLS_COLLISION_RELEASE.md` and its copy beside the new executable.
