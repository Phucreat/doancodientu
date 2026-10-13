# Landscape visual pass 0.3.5 — 2026-10-05

This is an incremental renderer/art pass, not a finding that the user's requested commercial-game realism has been achieved.

## Changes and evidence

Shared leaf geometry replaces sphere/cone crowns in the mountain track's legacy trees and batched broadleaf crowns on both tracks. Ground/shoulder materials gain world-space grass/soil variation. Facade materials supply frames and glazing; duplicate legacy village windows were removed after visual inspection. A collidable distant ridge mesh surrounds the mountain route. Warm daylight, sky, fog, modest color adjustment and Forward+ glow were retuned together. Coastal palm geometry and cockpit art are unchanged.

- `before/` and `after/`: same external camera fixture and clear/rain/night states on both maps. These are real engine captures, not generated promotional images. The frozen spawn fixture leaves the model above the road; this does not measure driving suspension/ground contact.
- `after.log`: 35 rendering/material checks passed, including shared foliage geometry, terrain collider presence, wetness transitions and restored clear-weather lighting.
- `regression/test_results.json`: all 10 gameplay, physics, rig and driver-experience suites passed. The final removal of duplicate window meshes/local facade UV change occurred after this run; final rendering tests and packaged smoke runs were repeated afterwards.
- `package_smoke.json`: packaged menu and both tracks passed (180 frames each), no SCRIPT ERROR / ERROR.
- `manifest_check.json`: all recorded source hashes and PCK hash match the final build.

The first candidate overbrightened the ground. It was revised after inspecting captures. Final clear and rain mountain views plus coastal night were inspected; facade overlap was corrected and the clear capture inspected again.

## Limits

Terrain, buildings, palms and cockpit still look procedural/simple. Distant ridges are a low-detail background terrain mesh. Night lighting remains dark. This pass is not photorealistic, is not equivalent to Asphalt, and does not establish a commercial art standard. No minimum-spec FPS benchmark or long-duration hardware driving acceptance was performed. The final visual validation used Forward+ on the available RTX A2000 Laptop GPU; no new Compatibility visual sign-off is claimed.

Launch `D:/project/simracing/Chay_Ban_Moi.bat` for `build/SimRacingRig-0.3.5/SimRacingRig.exe`. Older builds remain available.
