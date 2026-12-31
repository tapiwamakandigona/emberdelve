# progress.md — append-only log (segment 2)

Segment 1 (2026-07-23 to 2026-10-03 09:45 UTC, 502,217 bytes) was moved
verbatim to `archive/progress-segment-1.md` because it had grown far past the
64 KiB boot budget (subagent-toolkit `HARNESS.md`: rotate past 64 KB, verbatim,
with a SHA-256 link). Its SHA-256 is
`d1b232abfd6cb06bbae45b9ba6010bee1534e7ef7477380ce8f02352267ac8e0`.
Older references to "progress.md" in code comments, tests and docs mean that
archive. Never edit archived entries; append new ones here.

## 2026-10-03 — 0.186.0 "Clear Choices" published on GitHub

- VERIFIED: the read-only review of #125/#126 passed with no blocking
  findings. The signed CI artifacts of run 37114318037 checked out
  independently (package, versions 219/1219/2219/4219 and AAB 219, signer
  pin, not debuggable). v0.186.0 is published as the latest release, tagged
  at the built commit `2a553ad`, and an unauthenticated asset download
  matched its SHA-256. Details and every hash are in
  `docs/release-0.186.0/progress.md` (iteration 2).
- Play is on hold by my decision of 2026-10-03 14:33 UTC. No Play call was
  made.
- Deferred minor review findings for the next pass:
  `test/victory_moment_test.dart:253` (silent skip when the hero keys are
  missing) and `heroEnvelope` measured on the kindler only.

## 2026-12-19 — The Open Door: the Ember Forge is one tap from the title and Settings

- Why: Play Console (owner-relayed, 2026-12-18): 70 installs in 28 days,
  0 buyers, no sale since 25 Oct. Play production is 0.188.0 (listing
  "Updated on Nov 28, 2026", read 2026-12-19). The store/entitlement code,
  billing deps and Android config are byte-identical since v0.184.0, the
  build line that made the earlier sales; the v0.188.0 APK carries
  `com.android.vending.BILLING`, Billing 8.0.0 classes and the
  `ember_forge_unlock` id. What the code shows instead: the only offer a
  player is *shown* needs a won run; before that the doors were the small
  HARD segment and the Ascension note on the delver page. The title's named
  lock line named the Forge but was dead text, and Settings' Forge row had
  only Restore.
- Change (UI only; StoreService, forge.dart and lib/sim untouched): the
  named-lock line opens the sheet (chevron affordance); Settings' Forge row
  gains "See what the Forge opens" for a profile without the Forge (Settings
  takes an optional controller; title and pause menu pass it); every opening
  logs consent-gated `forge_sheet_opened` {source, store_state} and a buy tap
  `forge_buy_tapped` {source}. ScrollComfort defers a fade update that
  arrives inside layout (the new button made that race reachable on
  Settings at 320x568 / 1.3x).
- Pin changed on purpose: test/named_lock_test.dart asserted the line opened
  nothing; it now asserts the line opens the sheet. New:
  test/open_door_test.dart, test/scroll_comfort_layout_test.dart, plates
  tool/open_door_visual_test.dart.
- No version bump, no release, no Play call.



## 2026-12-19 — next Play candidate: shipping lane and six-route journey

- VERIFIED from CI and v0.188.0 release target: main is the signed automatic
  Android build lane; old AGENTS shipping guidance was stale since e6f0951.
- Ported #129's verified Forge doors to main, without changing billing,
  product ID, entitlement, or price. No new Play products are needed.
- Added three seeded routes in a presentation/content catalog; original
  route IDs and sealed simulation remain unchanged. Controller reward
  lookup now uses the complete catalog. Rewards retain the existing
  every-clear policy, now explained next to honest saved-clear progress.
- Title Tavern door opens the Crucible tab first; cards wrap their headers
  instead of squeezing titles beside badges on narrow phones.
- Verification pending exact-head CI. Physical phone, purchase/restore,
  Play upload and Apple signing remain explicitly unverified/not performed.

## 2026-12-22 — Six Roads to the Hearth, 0.189.0+222

- VERIFIED: a716885 passed CI 51092857109 and unsigned iOS 51092857067 after moving the route count to the progress label. Play's latest bundle was 221.
- Updated version and Hearthside Post. Signed Android verification and Play review are separate release steps.

## 2026-12-23 — The Borrowed Bell

- Free three-room side story. See docs/borrowed-bell for play evidence, risks and replay experiment. Sealed simulation, save schema and billing untouched.
- VERIFIED in the desktop Flutter test engine at 390×780. Cleared the King with Echo Glass and 2 HP. Lost the Nyx run to the Widow. Fixed two title scroll regressions. Targeted analyzer clean, all 24 Bell, shorter title and Forge tests pass.
- Pending device sound, accessibility, translations, full regression and wider seed balance checks. No release.

## 2026-12-23 — The Sunken City, campaign combat

- New Plan sheet tries ordered assignments on isolated Sim snapshots. It forecasts the current exchange and plays the chosen assignments through the existing actions. No reroll peeking, auto end-turn or simulation changes. One and two die risky rerolls show overlapping whole-hand combo odds.
- Cached eclipse skyline and a selection dial. Corrected a stale spotlight after roll, moved the card away from the tray, disabled impossible spends and moved block advice to a nonblocking turn cue.
- VERIFIED at seed 24, Normal short route, desktop Flutter test engine 390×780. Took Ward Iron, blocked 12, rerolled to two pairs and a straight, forecast and observed 30 vs 13 HP. Burn finished the Snail. Picked Twin Bellows and Surge Coal and returned to the map. See docs/sunken-city. 74 targeted checks passed plus one subsequent odds test, targeted analysis clean. Phone, frame pacing, localization and full regression pending.

## 2026-12-23 — The Warden and the Bellows

- Illustrated Ember Warden’s Rest with drifting sparks and added four distinct keystone insignia. Battle Plan now totals keystone bonuses from simulated events and shows Living Bastion carryover.
- VERIFIED in the Flutter desktop test engine. Took Ward Iron and beat the Snail, chose Twin Bellows and Surge Coal, then alternated six moves for +12 against the Ash Rat. Predicted and observed 29 versus 2 HP. Screens and replay notes in docs/sunken-city.
- 155 focused tests passed. Rechecked planner cancellation and tray taps at 320×568 and 390×780 after changing the fallback dismissal test to touch the card directly. Original skip fallback preserved. Device review, localization and full CI still pending.

## 0.190.0+223 · The Borrowed Bell
Use the circle primitive for the Sunken City radial glow. Twenty focused tests passed locally including dimensional presentation, news, battle plans and small-screen input. Full CI and Play review are separate steps.

## 29 December 2026 • Daily event test player

VERIFIED. Four tests failed on the 29 December daily because the test player
repeated the first choice even when it could not pay. The three test helpers
now try the remaining offers and assert that the event ends. All 15 tests in
daily_record, run_history and morrow_trial passed on Flutter 3.44.9. Dart
analysis of those three files found no issues. No change to gameplay or saves.

## 31 December 2026 • Hidden dice and the free reroll badge

- Found by running tool/play_session_test.dart at 320×568 with 1.3× text and at
  seed 20261231. A folded tray hid an open die behind a pill that ignored taps.
  The straight badge promised a free reroll the simulation pays next turn.
- Changed presentation, four translations and the play tool only. Closes
  NEXT-UI-PLAYTHROUGH-20260913. lib/sim, saves and billing untouched.
- Review only critique by GPT-6.3 Astra, requested by the owner. It found a
  crash when the tray unfolds and folds again, a row skipped after a slow drag
  and taps ignored while the tray settled. Fixed with regression tests. One executor made every change.
- VERIFIED in the Flutter 3.44.9 test engine. Results, plate critique and open
  items in docs/hidden-dice-2026-12-31. No phone test, no version bump, no release.
