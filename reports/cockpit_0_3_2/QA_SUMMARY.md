# Visibility hotfix 0.3.2 — QA, 2026-10-04

## Reproduction and cause

The user screenshot shows opaque imported geometry covering the cockpit and mirror. A deterministic traffic audit reproduced GRAND_TOURER world AABBs of `(1204.128, 291.0893, 1166.847)` and `(757.8221, 291.0893, 1225.847)` metres (see `after.log`, recorded before normalization). The Bugatti import was being instantiated at nearly raw CAD scale, independent of its normal-sized physics collider. Prior randomized visual tests did not guarantee this rare traffic type appeared.

Normalization now yields local bounds `(2.192063, 1.186822, 4.65)` metres for both player and traffic Bugatti. Every traffic type is explicitly instantiated in the regression fixture.

## Results

| Verification | Result | Evidence |
| --- | --- | --- |
| All 3 player imports and all 5 traffic types fit vehicle dimensions | PASS | accepted.log, traffic_lineup.png |
| Cockpit attached to seat after teleport at 8.33–250 ms frame steps | PASS | accepted.log |
| Own CAD hidden in cockpit | PASS | accepted.log |
| Eight route captures | Generated; 000, 080, 160 and 280 inspected during development | after_000.png through after_280.png |
| Scenery height uses triangle surface / ground outside embankment | PASS | accepted.log |
| Wipers park below windshield sight line, operate at two speeds, park after disconnect | PASS | regression/rig_accessories.log |
| Eight foundation/physics/traffic/rig regression suites | 8/8 PASS | regression/test_results.json |
| Packaged EXE opens menu and both tracks, 180 frames each | 3/3 PASS, no SCRIPT ERROR / ERROR | package_smoke.json, package_*.log and *.err |
| Packaged source and PCK hashes | PASS, no source mismatch | manifest_check.json |

The final cockpit capture removes traffic after the model-size audit and separate lineup capture so teleported samples do not land inside stationary AI cars. Route captures therefore validate static visibility, not collision avoidance or long-duration driving. The separate traffic regression suites validate traffic behavior. The lineup is an isolated dimension/orientation fixture with actors deliberately suspended at y=1; it is not a roadway driving screenshot.

## Remaining limits

- Scenery and generic cockpit remain visibly simple; this is not commercial visual sign-off.
- Foundations of wide buildings on slopes and terrain transitions still need an authored terrain/art pass; grounding samples the object's anchor.
- No long-duration manual hardware drive or motor-output acceptance test was performed. Rig protocol tests use loopback.
- Vehicle import appearance is not uniformly polished; material/UV/LOD preparation remains separate work.
- No claim that all game defects are resolved. These tests specifically close oversized CAD, obstructive cockpit elements, overlapping shoulder boxes, and scenery height placement.

Run the packaged build using `D:/project/simracing/Chay_Ban_Moi.bat`. Its manifest version is `0.3.2-visibility`.
