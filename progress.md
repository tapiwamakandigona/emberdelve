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

## 2026-12-23 — Oath relics and the Colossus

- VERIFIED Normal Kindler seed 24 before and after via Flutter test-engine taps. Nine floors, six fights, 112 HP Ashen Colossus defeated on turn four, 20/30 HP. See docs/oaths for route notes and screenshots.
- Added Glass Fang, Mirror Shell and Cinder Moth with rotating double score, boss weighting, gilded crests and daily stars. Enemy journals forecast three beats. A sky rift marks half boss HP. First-run coaching stops after the opening encounter.
- Fixed combat bounty event names, same-size die recommendations and the previous CI diorama test failure by drawing the circular sun glow as a circle. Sealed simulation and purchase logic unchanged.
- VERIFIED 179 targeted tests plus all 3 dimensional presentation tests passed locally. Android device review, localization, full CI and wider oath tuning remain pending.
- Synchronized the feature branch with main b3f9353, retaining the release log and matching circular glow.

## Awakened oaths and eight boss phases

- Fresh full campaigns can pair one of three powers with boss-specific second cycles. Existing intents resolve before the switch. Fixed and shared runs remain classic. See docs/oaths for the Warden comparison, limitations and screenshots.
- VERIFIED Flutter test-engine campaign playback with automated controller decisions and UI taps. Warden seed 41 beat Kingsfall in five boss turns with 17 HP remaining. All eight cycles occurred across 24 awakened campaigns. Compare other characters before balancing.
- VERIFIED 18 focused tests plus two play harnesses passed. Rechecked all four awakening tests after strengthening the save/restore and guard assertions. Analysis clean for lib and the new test. Toast placement now clears oath and journal controls on all three tested sizes. Device and localization review pending.

## Seed 48 • Rubble and relic tuning

- VERIFIED manual controller runs using the Flutter test engine. Normal Warden with Mirror Shell won in three boss turns on the combat route before tuning and seven turns on the six-die event route after tuning. See docs/oaths for screenshots, routes and paired results.
- Added guard-dependent cover for small awakened pools against the Colossus. Made Fang useful earlier, trimmed Shell to four and converted redundant Moth rerolls into block. No changes to sealed files, purchases or classic rules.
- VERIFIED 256 before/after pairs, all 64 classic rows identical. The spread between highest and lowest awakened wins narrowed from ten to six. Sixteen focused tests plus manual replay passed. Analysis clean for lib and awakening tests. More manual character testing and device review pending.

## The Glassworks • Draft choices and cosmetic packs

- Added exact candidate match odds and an awakened reward alternative that bottles eight block and a free reroll for the next encounter. Moved reward notifications away from the comparison button.
- Added two permanent cosmetic dice packs and separate grant, persistence, price, restore and preview paths under the approved draft billing scope. Checkout defaults off. Existing Forge ownership remains independent. No price configured, production purchase, store deployment or release.
- VERIFIED locally with 30 checks including the Warden replay, Forge, awakening and notification tests, then 40 checks including overlapping pack tests, delivery failure and layout probes. Candidate odds, reward flow, research sources and store limitations in docs/glassworks. Verify licensed store accounts, receipts, refunds and physical devices before rollout.

## Wildfire · draft campaign variant

Added 22 character signatures, relic and Nova multipliers, banking through encounters, defensive Burn, per-character records, a glowing die, impact effects and Battle Plan math. Classic remains the default. No sealed sim changes. [Rules, research and nine replay captures](docs/wildfire/README.md).

Manual Warden Normal 48 won against the Colossus in one turn with a 98 hit followed by 8 and 2. Replayed the decisions through the Flutter test harness. The 28 focused checks passed including the replay and 66 automated character / oath runs reaching a win or loss. Analyzer clean on lib and wildfire_test. Android, localization, frequency of boss skips and replay interest still need evaluation.

## Wildfire · Two crowns

VERIFIED Gambler 73 with Glass Fang and Runesmith 91 with Cinder Moth. Manual Flutter runs and revised campaign replays both won on turn two. Kingsfall staggered at 1 HP after a 97 hit. Litany fell to a planned 111. Added visible first-turn Crown Guard and second-turn boss acts, Furnace, Chorus, Spire, tiered contact animation and accurate boss journal previews. Fixed the title drift and intent overlap found in testing. Classic and sealed simulation unchanged.

All 84 focused checks passed, including two local replays, layout, motion and the 66-pair roster check. Analyzer clean on lib and both Wildfire test files. [Evidence and paired sample](docs/wildfire/crown/) shows phase two in 70 then 89 of 89 boss encounters over 96 runs per build. Wins 87 then 88. Still need human difficulty, translation and physical device checks.
