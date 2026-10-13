# 0.3.4 driver experience — 2026-10-05

Implemented contextual neutral/clutch/brake/starter/fuel guidance, rig warning priority, short aggregated damage notices, decimal health display, and an actionable recovery overlay. Recovery by button and keyboard uses the same real-velocity check. Hardware recovery latches control hold and clears readiness so held accelerator input cannot immediately restart drive.

## Verification

- `driver.log`: new driver-experience suite passed (0 failures). Covers neutral, clutch, brake, keyboard starter, hardware ignition, warning priority, minor damage, moving recovery rejection, enabled/disabled rescue button, its signal handler, vehicle restoration and hardware hold after recovery.
- `regression/test_results.json`: existing 9 suites passed, covering foundation, routes, rig protocol, engine, accessories, physics, traffic lanes/following and scenery collisions.
- `neutral.png`, `recovery.png`: final rendered screenshots visually inspected. The guidance panel leaves space for the mission panel. Additional captures: `rig_hold.png`, `minor_impact.png`.
- `package_smoke.json`: final packaged executable opened menu and both tracks for 180 frames each, all passed with no SCRIPT ERROR / ERROR in logs.
- `manifest_check.json`: no source mismatches; PCK hash matches manifest.

The existing regression run and the new driver suite were run separately; the reusable runner now includes the new suite for future runs. Final styling/countdown guidance was validated by the new suite and packaged smoke runs after the earlier regression run.

Tests used isolated loopback ports and did not operate physical hardware. The recovery button handler was exercised through its pressed signal, not an OS mouse click. No long-duration hardware drive or new art-quality sign-off is claimed. This release changes driver feedback and recovery UX, not the scenery assets or damage formula.

Launch: `D:/project/simracing/Chay_Ban_Moi.bat` → `build/SimRacingRig-0.3.4/SimRacingRig.exe`. Previous builds are preserved.
