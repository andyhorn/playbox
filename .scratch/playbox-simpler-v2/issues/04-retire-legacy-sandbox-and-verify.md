# 04: Retire legacy v1 pairing sandbox and update asset/integration verification

**What to build:** Clean up the retired v1 generic multi-**Toy** pairing engine once both simplified **Worlds** are live, align asset verification and the iPad landscape walkthrough integration test with the reworked **Fire Station** and **Dig Site** loops, and confirm the full repository builds, analyzes, and passes every test cleanly.

**Blocked by:** 02: Simplified Fire Station — pop-up fires, tap/drag water spray, wave celebration, and Wind-Down; 03: Simplified Dig Site — single-vehicle stage, top-center switcher, drive controls, and vehicle actions

**Status:** resolved

- [x] Retired v1 multi-**Toy** pairing definitions, generic sandbox controller, generic sandbox Flame game, and obsolete legacy components/tests that are no longer referenced by any **World** are cleanly removed.
- [x] The asset registry and bundled PNG sprite test verify every active **Home Hub**, **Fire Station**, and **Dig Site** image resolves as a valid PNG and preloads cleanly into both reworked Flame **World** scenes.
- [x] The landscape iPad walkthrough integration test exercises the simplified **Fire Station** pop-up fire tap/spray flow, 0.8-second Home return, simplified **Dig Site** vehicle switching/driving/action flow, 3-second **Parent Gate**, and **Parent Corner** **Wind-Down** / "Wake Up" flow.
- [x] Full static analysis (`fvm flutter analyze`) and the full unit + widget test suite (`fvm flutter test`) pass with zero warnings or failures.

## Comments

- Resolved on `feat/playbox-simpler-v2` via `f9e0eb6` (and code-review cleanup in `87e4cd1`).
