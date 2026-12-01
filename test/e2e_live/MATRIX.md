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

## Code Names online (new game, not part of the 24)

| Test | Result | Endpoint | Server | Client |
|---|---|---|---|---|
| `cn_bots_live_test.dart` x3 runs (real host screen + 3 plain socket.io bot seats) | PASS 3/3 (full game to game over, assassin not hit, rev 14-18; key == final key for both spymasters; non-spymasters got 0 key messages; no snapshot carried the key before game over; rematch reset reached all bots) | https://elshla-production.onrender.com | e7f32ef | 7105a56+ |
| `cn_guest_live_test.dart` (REAL guest screen seat 1 + bot host running the engine + 2 bot seats) | PASS 1/1: guest played a full game as guesser (guess + end_turn intents accepted, 0 host rejects, never got a key, over screen shows final key) and, after rematch reset, a full game as spymaster (key received == engine key, clue intent accepted) | https://elshla-production.onrender.com | e7f32ef | ebe2c51 |
| `codenames_engine_test.dart` | PASS 8/8 (rules) | none | n/a | local |
| `cn_live_test.dart` (4 real screens) | NOT PASS: games advance correctly but the 2GB box freezes the 4 processes (ping timeouts); never reached game over on all four | live | e7f32ef | 7105a56 |

Limitations: the 4-real-screen run never completed on this 2GB box; coverage is split: real host screen vs 3 bots, and real guest screen vs bot host. Both sides are real-screen tested, but never two real screens against each other. A guest intent from a socket id not yet in the host roster is retried for 15 s (found by the live runs). No devices.

## Light flat theme conversion (online screens)
Converted so far (host+guest headless pair vs live Render, 0 overflow): xo, first_letter, truth_or_lie, odd_one_out, word_chain, balance, charades, emoji_guess, most_likely, opposite_day, truth_or_dare, five_seconds, memory, taboo, quiz, reverse_quiz, ranking_challenge, bus_complete, tick_tock_boom, who_am_i, gobblet, seega, pictionary, multi_touch (ALL online screens now light). Same evidence label as above: headless clients, not two devices. Remaining dark screens are tracked in the task, not yet converted.

## Online ports (offline-only games)
- spy (الجاسوس أونلاين): host-authoritative like Code Names. Secret role (location / "you are the spy") travels only via targeted `__to`; public play-state never carries location/spy (asserted live by the guest). Host+guest live pair vs Render: 2 rounds, exactly one spy each round, reveal names the true location, caught/escaped text matches, final screen. Same evidence label: headless clients, not two devices.
- undercover (أندر كافر أونلاين): host-authoritative, same rules as the offline game (`UndercoverGame.rolesFor/winner/scoreWin` reused, no fork). The word pair and roles live only on the host; each player's word travels via targeted `__to` and Mr. White gets no word at all. Public state carries phase, alive/ousted seats, who has voted (never for whom) and scores; asserted live by the guest that no deal/play/vote/mrwhite state carries `word`, `roles`, `civWord` or `reveal`. Host+guest live pair vs Render, two games: (1) random deal, both phones voted secretly, tally, winner text and scores matched the real roles (civilians +2 / undercover +10); (2) forced Mr. White on the guest's phone, host tallied by hand, guest typed the civilians' word and the host validated it with `normalizeGuess` -> Mr. White +6. Vote/ready/guess are resolved by socket id and fall back to the player name, because a Render reconnect changes the socket id mid-round (found live: the first run's vote was dropped). Rematch resets to the lobby. Same evidence label: headless clients, not two devices. Not covered live: the 4+ player reveal -> next vote round (needs 3+ real phones; the 2-seat run always ends on the first vote).
- mafia (مافيا أونلاين): host-authoritative, same rules as the offline game (`MafiaGame.rolesFor/winner/breakTie/scoreWin` reused). Roles live only on the host and reach their owner with `__to`; the detective's answer is private too. Night actions, the secret day ballot, the 60s discussion and the 30s vote are the offline ones: the host runs the clock and publishes an absolute deadline so every phone counts down to the same moment, and when the vote runs out the host fills the silent ballots at random exactly like the offline game. Live run: 4 seats (real host screen + real guest screen + 2 plain socket.io bot seats) vs Render. Game 1: the mafia host killed the guest at night, dawn named the victim, the day ballot removed the mafia, village +3 each. Game 2: the mafia guest stayed silent so the night passed, the ballot eliminated the host (villager), the eliminated screen continued the game, and the mafia won on parity on night 2. Asserted live: no public state carries roles/role/mafiaVotes/protected before game over; a dead player never gets the ballot; seat order follows join order (found live: hardcoded seats put the victim on the wrong player). `mafia_screens_test.dart` renders every phase from an injected state with no socket. Same evidence label: headless clients, not two devices. Not covered live: doctor/detective (they only join at 6 players) and the timer auto-advance at 60s/30s (the run advances by hand).
- wavelength (المؤشر أونلاين): host-authoritative, same rules as the offline game (`WavelengthGame.scoreDial` plus the offline turn/catch-up/10-point/sudden-death state machine, no fork). The card (two opposing concepts) and the hidden target are drawn on the host and reach only the round's Psychic through a targeted `__to`; the Psychic types the clue on their own phone and the host validates it with the offline rule (no card word inside the clue - rejected live on both phones). The dial is moved by the HOST on behalf of the active team, because one arc cannot be dragged by several phones at once (the offline game's phone-holder role); the other team calls شمال/يمين with one tap. Live run: 4 seats (real host screen + real guest screen + 2 plain socket.io bot seats) vs Render, five rounds: a 0-point round where the guessing team stole +1 with a correct شمال call, four 4-point rounds, the catch-up round (the trailing team played again with a new Psychic), and the 10-point finish (10-8). Asserted live by the guest: no snapshot carries `target` before the reveal or `pair` before the clue is in, and no `secret` reached a seat that was not the Psychic. Found live: (1) the host's snapshot aliased its own live score list, so the published scores moved under the screen reading them - fixed by copying every list into the snapshot; (2) SocketService maps every `game_move` into the chat list, so a move carrying `text`/`msg` shows up as a chat bubble on every phone - the clue and the clue error therefore travel as `clue`/`error`. `wavelength_screens_test.dart` renders every phase from an injected state with no socket and asserts that the host's drag on the arc moves the dial. Same evidence label: headless clients, not two devices. Not covered live: sudden death at a 10-10 tie, and play without the voice channel the real phones use.
- heads_up (خمّنها أونلاين): host-authoritative, same rules as the offline game (deck from the picked categories, `_nextWord` deck -> passed queue -> reshuffle, صح/تخطي, the passed word coming back, 3-2-1, the turn clock, turn score on the guesser, rotation, rounds, most words wins). The current word is PUBLIC state: the friends must read it to describe and the guesser's phone shows it on their forehead exactly like the offline game, so no secret travels. Only the GUESSER's phone answers (tilt with the offline -6.5/+6.5 thresholds and the 900ms debounce, or the buttons, and the tilt is only subscribed on Android/iOS); the host keeps the deck and the clock and publishes absolute `startsAt`/`endsAt` so every phone counts to the same moment, plus a host-only اقفل الدور tool (same shape as مافيا's close-the-night button). **NOT CERTIFIED YET.** What the runs did show, three times: the host played all four turns to the final screen with the correct state (turn 1 closed by the clock with one correct and one pass recorded, the guest's turn closed by the host tool, round 2 advanced, empty turn closed by the clock at 0, final "جيست كسب!" 2-1) and the guest played its own two turns (its private card, its صح, its summaries). What stopped it being a pass: (1) the harness printed `Error: The Dart compiler exited unexpectedly` at startup in three of the four runs and marked the run failed even though the assertions reached the end, and (2) the two-process run needs about 2.5 minutes on this 2GB box, longer than one bash call lasts, so the guest's last assertions and the room close were cut off each time. Found live: the guest test's zero-duration `pump()` never advances the fake clock, so the 250ms turn ticker never fired and the countdown never gave way to the word - fixed by pumping 100ms; a peer screen needs 2-3s on a transient summary before the host advances it; and sensors_plus throws MissingPluginException in the test harness, so the tilt is platform-gated. Next run: rerun the pair with `hu_rounds_1` (two turns) so both sides finish inside one call, then flip this line to PASS. Same evidence label: headless clients, not two devices.
