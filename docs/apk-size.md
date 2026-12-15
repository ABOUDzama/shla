# APK size: where it went, and what is left

Status: stopped at **83,369,997 bytes (83.4 MB)** by decision (2026-12-15). Below 60 MB was
not reachable without a quality trade the user rejected.

## Measured steps (file bytes of the built APK)

| step | change | size | saved |
| --- | --- | --- | --- |
| 0 | universal build (before) | 141,077,017 | — |
| 1 | `abiFilters` = arm64-v8a only | 107,874,989 | 33.2 MB |
| 2 | asset re-encode: mascot_rig, covers, worn, worn_layers, tiles at q72 | 84,386,457 | 23.5 MB |
| 3 | mascot skin frames re-encoded from originals at q60 (34.0 → 21.8 MB) | 83,369,997 | 1.0 MB |

Step 3 bought only 1 MB because step 2 had already re-encoded those frames at q70.
Keeping q70 instead costs +1 MB and slightly better skin quality.

## What is inside the 83.4 MB

- `lib/` 36.0 MB (libapp 14.3, libflutter 11.3, WebRTC 12.0) — arm64 only
- `classes.dex` 20.8 MB (uncompressed)
- `assets/` ~52 MB uncompressed, ~21.8 MB of it mascot_skins
- `res/` 3.9 MB, fonts 5.0 MB (NotoColorEmoji 2.4)

## Future improvement: R8 on CI (not now)

`isMinifyEnabled` / `isShrinkResources` cannot run on the small build box:
`Execution failed for task ':app:minifyReleaseWithR8' ... Compilation failed to complete`
(java/frontend_server get OOM-killed around 840-966 MB on a 2 GB, 1-core machine).
A CI runner has enough memory. Expected gain: ~9 MB off the 20.8 MB dex, plus unused
resource stripping in `res/`. Requires the workflow edit that the PAT cannot push
(`workflow` scope) — the snippet lives in `docs/ci-release-step.yml`.

## Art levers deliberately not taken (each costs quality)

- `intro_shots` PNG → WebP: -3 MB (needs asset path changes in code)
- `aireal` + bluff backgrounds downscale: -3 MB (softer game backdrops)
- `worn` + `worn_layers` at q60: -2.5 MB
- mascot frames 384 → 320 px: -6 MB (softer mascot on 3x screens)
- drop NotoColorEmoji: -2.4 MB (emoji shape risk)

All together with R8 would land around 56-58 MB, at visibly lower mascot/backdrop quality.

## Delivery

Release `shla-1212` holds `shla-1212.apk` (83,369,997) — the arm64 build — and
`shla-1212-OLD-0219.apk` (120,286,300) for reference. Built from `df54155c`.
Signed with the debug key; an older install may need uninstalling first.
