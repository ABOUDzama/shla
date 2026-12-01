# Live regression matrix (token build)

Date: 2026-12-01. Endpoint for every row: https://elshla-production.onrender.com (live Render, free tier).
Deployed server: e7f32ef (resume-token backend). Client commit: 7fc7b5a.
Evidence: two headless Flutter test clients (real game-screen code, real socket.io). NOT two physical devices; no sensor, audio, or device-font coverage.
`heals` = number of forced hard reconnects (seat reclaimed via resume token) during the run. Durations include Flutter compile; some games wait on fixed timeouts.

| game | result | heals | secs |
|---|---|---|---|
| odd | PASS | 2 | 110 |
| xo | PASS | 0 | 127 |
| mt | PASS | 0 | 22 |
| sg | PASS | 0 | 23 |
| rq | PASS | 1 | 52 |
| ttb | PASS | 0 | 28 |
| pic | PASS | 0 | 28 |
| gb | PASS | 0 | 22 |
| qz | PASS | 2 | 52 |
| od | PASS | 2 | 83 |
| bc | PASS | 0 | 181 |
| bl | PASS | 0 | 22 |
| ch | PASS | 0 | 21 |
| eg | PASS | 0 | 181 |
| fl | PASS | 0 | 181 |
| fs | PASS | 0 | 106 |
| mem | PASS | 0 | 27 |
| ml | PASS | 0 | 181 |
| rc | PASS | 0 | 181 |
| tab | PASS | 0 | 120 |
| tod | PASS | 0 | 120 |
| tol | PASS | 0 | 181 |
| wai | PASS | 0 | 181 |
| wc | PASS | 0 | 180 |

Limitations: balance sensor loss is injected (`player_lost` relay), not sensor-driven. xo/odd-style stalls are healed by the harness, which hides how long a real phone would stay disconnected. App-restart rejoin through the lobby is covered only by the storage/clear-state test and the server protocol test, not by a device.
