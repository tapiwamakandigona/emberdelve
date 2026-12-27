# Emberdelve: The Eternal Descent. Handoff

Third critique update, on top of the Eternal Descent source (`0.190.0+223`). Flutter 3.44.9 / Dart 3.12.2. Version, package identity, product IDs, billing, signing and dependencies are unchanged. Nothing was published.

Unzip, then `flutter pub get`, `flutter analyze`, `flutter test`.

## 1. Summary

New in this pass:

- **All 51 foes have attack drawings.** One wind-up and one strike each, in the foe's own colours and pixel size.
- **Rooms have loose things in them.** One hangs, one stands. Heavy blows rock them, and a tap swings or rattles them, with a sound. They change nothing in the fight.
- **Loops rest.** After 25 seconds without a touch, embers, logo, fighters and map pulse hold still until the next touch.
- **The first roll freezes for less time**, but it is not gone (section 5).
- **The eight Deep events have painted scenes.**
- **The 66 newer translated lines were reviewed** and 18 were corrected. Still not by a native speaker.
- **Every delver, Short Delve and Wildfire were measured** on the Rising Curve (section 4). Short Delve came out harder. No number was changed.

From the pass before:

- **A die can be dragged.** Drop it on the foe to strike, on the delver to block. Tapping still works.
- **The map shows the foe** in each fight one step ahead. A foe not met yet is a dark shape marked "New foe".
- **Forging has its moment.** The die sits on an anvil, a hammer falls, the new die is there. Tempering does the same.
- **Weapons are pixel art now**, on the same grid as the delver holding them.
- **The new lines from last time are translated** into French, Spanish, Portuguese and Korean.

From two passes ago:

- **Accidental turns are gone.** Roll and End turn no longer share a spot, and wasting dice takes two separate taps.
- **The ember total shows every digit**, and the Descent offer cannot be thrown away by one tap.
- **The curve is the right way up.** Early fights are softer and bosses are harder (section 4).
- **Hits land.** The hero reaches the foe, the white flash is one short beat, and heavy foes have weight.
- **Music no longer forces a redraw every frame.**
- **A first visit is one button.** Side modes, locks, oaths and the analytics question wait until a first delve has ended.

Not run on a phone, and the audio was not heard. Section 7 lists what is still open.

## 2. The critique, item by item

### Fixed

| Item | What changed |
| --- | --- |
| Double tap on Roll ends the turn | The button block has one fixed layout. End turn is dead until dice are thrown. With dice unspent it asks once more, and a double tap does not count as yes |
| Delve again and Skip boon under the same thumb | Both stay inert for 0.8 s while the screen lands |
| Ember total loses its last digit | `_SettlingCount` rounds its box up and never wraps |
| Delve again discards the Descent | Descend is pinned and bright. Delve again is quiet and needs a second tap |
| Floating ring when a die is picked | Removed |
| Slivers beside lunging foes | Cleaned on 50 of 51 sheets, which is more than the 26 the critique counted |
| "Straight · free reroll" | Now says next turn |
| Tutorial covers what it teaches | The card sits under the foe's HP. Its counter and Skip are on the card |
| Battle plan spills at 320×568 | Labels scale to their buttons |
| "You 32 → 32" beside "Fatal" | Both lines now describe the moment after the foe's turn |
| "the The Bellows" | Fixed for every boss |
| Song toast over the win title | Songs are listed in the summary only |
| "Block fades" with no block | The tip now says a big hit is next and to block it |
| Android Back during a run | Asks before closing. On a finished run it goes to the title |
| Stage jumps every turn | The fight and the hand hold still through a roll, tested at three phone sizes |
| Blade never touches | The lunge is measured to the foe |
| White silhouette, white shadow | About 60 to 80 ms, body only, still shaded. Small hits skip it |
| Boss covers the hero | Bosses and elites strike at arm's length |
| No weight | Slams have a 430 ms lift and a 130 ms drop, with dust, grit and a footfall |
| Hero dies by fading | Falls backwards, then fades |
| Map travel is a cut | The delver walks the path for a third of a second |
| Unlit, dark foes | Every foe sheet has a rim light from its room, and the darkest are lifted |
| Map has no place in it | Four painted, named stretches. Brighter paths and larger labels |
| "d8" reads as enemy strength | Now "win d8" |
| High dice hard to read | Numerals from d8 up. Unrolled dice show "?" |
| Small phones lose the stage | End turn shares the reroll row on short phones or with two rows of dice |
| Shop, rest and event rooms | A shopkeeper, a fire that flares when you rest, and 15 painted event scenes |
| One hit sound, no pitch, mute foes | Five kinds of body, four foe voices, and pitch that climbs with each die |
| Music restarts each time | Map and fight loops resume where they stopped |
| Uneven effects | Loud ones trimmed, the reroll rattle raised |
| Damage colours | Red on you, gold on the foe |
| Combos announced twice | Once, in the strip above the dice. Short phones keep the call-out |
| Bosses barely differ | Framed HP panel with a mark |
| Wildfire +44 | One charged die now tops out at +30 (`wildCap`) |
| Rest as the first stop, Eel as the first foe below | Neither can happen now. The rest rule applies to runs on the new curve |
| All 51 foe sheets load at start | A foe loads when it is met |

### Fixed in this pass

| Item | What changed |
| --- | --- |
| Foes have one pose | Two new drawings per foe. The wind-up is held for 60% of the dash and the strike lands just before the number. Long reaches stop the body sooner, so the weapon meets the delver |
| Nothing in a room reacts | Lantern, tavern sign, bell, pot, crystals and brazier, two per room. Hidden on very short stages. While the foe acts, a tap still means "faster" |
| Everything animates all the time | `QuietWhenIdle` mutes every loop after 25 s. Never with a screen reader on |
| First-roll hitch | A die in the air is now one picture instead of about twenty paints in perspective |
| Deep events keep their old icon | Eight painted rooms |
| Mixed French address | The Deep lines now say "vous" like the rest of the game |

### Fixed in the pass before

| Item | What changed |
| --- | --- |
| Two taps per die | Drag it onto the foe or Attack, the delver or Block, or Keep. The target lights up. Letting go elsewhere spends nothing and leaves the die picked. If the tray is folded, hold a die briefly to lift it |
| No foe preview on the map | Portrait and name for rooms one step ahead, also read to TalkBack. Taken from a throwaway copy of the run, so no roll is spent and shared seeds do not move |
| Forging has no anvil moment | About one second. A tap skips it, Reduce Motion never shows it. The die changes when it ends |
| Smooth sword, pixel body | Every weapon is baked at the sprite's pixel size with a one-pixel outline, then reused each frame |
| English-only lines | Unused-dice warning, leave dialog, map names, shopkeeper, "next turn", and two short reroll labels |

### Partly done

- **First-roll hitch.** Shorter, not gone. See section 5.
- **Fight length.** Early fights are shorter. Boss fights are longer because of the added HP.
- **Too many names.** Fewer appear in a first run. Nothing was renamed.

### Not done

- Matching this source with the live build number. That needs the source of build 224.
- A `news.dart` entry, which needs a version number.

## 3. Where things are

| File | What |
| --- | --- |
| `assets/images/enemies/strike/` | The attack drawings. `strike` in `sprite_meta.json` holds their padding and reach |
| `tool/art/build_strike_sheets.py` | Turns a three-pose strip into an attack sheet. The source strips are not in this ZIP |
| `lib/ui/screens/combat/scenery.dart` | The props and which room has which |
| `lib/ui/quiet.dart` | Loops rest when idle |
| `lib/ui/widgets.dart`, `_thrown` | The die in the air as one picture |
| `bin/modes.dart`, `tool/wildfire_curve_test.dart` | The new balance measurements |
| `tool/strike_shots_test.dart` | Renders any foe's attack on the fight screen |
| `test/strikes_and_scenery_test.dart` | Tests for this pass |
| `lib/ui/screens/combat/drag.dart` | Dragging a die and the drop targets |
| `lib/game/foe_peek.dart` | Which foe waits in the next rooms |
| `lib/ui/anvil_moment.dart` | The hammer and anvil |
| `lib/ui/weapons.dart` | `_drawPixels` and `_bake`: pixel weapons |
| `test/drag_and_preview_test.dart` | Tests for this pass |
| `lib/ui/tap_guard.dart` | `SettleGate` and `ConfirmTap` |
| `lib/ui/screens/combat/action_zone.dart` | Fixed button block, End turn guard |
| `lib/ui/screens/combat/stage.dart` | Reach, flash, fall, sprite sizes |
| `lib/sim/combat.dart` | `curveFor` and the boss numbers |
| `lib/audio/foe_sounds.dart` | Which foe sounds like what |
| `lib/ui/art.dart` | `eventScenes`, event to painting |
| `tool/art/polish_foe_sheets.py` | Sliver cleanup and rim light. Run it once per new sheet, not twice |
| `tool/art/build_foe_sounds.py` | Rebuilds the nine new effects |
| `bin/curve.dart` | The balance table in section 4 |
| `tool/store_shots_test.dart` | Retakes the store screenshots |
| `test/review_fixes_test.dart` | Tests for the critique |

## 4. Balance

**No number was changed in this pass.** No file in `lib/sim` changed. The first table is from an earlier pass; the ones under "Other modes" are new.

**The Rising Curve** applies to ordinary campaign runs, Short Delve included.

| Fight | Easy | Normal and Hard |
| --- | --- | --- |
| First | 60% attack, 80% HP | 58% attack, 76% HP |
| Second | 78% attack, 90% HP | 76% attack, 88% HP |
| Boss | 108% attack, 112% HP | 128% attack, 150% HP |

The first two foes come from the early roster and never open with a pure guard turn. An elite met that early keeps 8 points more.

**Daily, Weekly, provings, crucible and older Delve Codes keep their old numbers.** New runs share a longer code that carries the curve. Older app versions will say it is not a code.

300 seeds, Kindler, full-length campaign:

| Test player | Difficulty | Wins, before → after | Lost in fights 1 and 2 | Boss beaten when met |
| --- | --- | --- | --- | --- |
| Game's bot | Easy | 88% → 95% | 10% → 4% | 98% → 97% |
| Game's bot | Normal | 63% → 74% | 32% → 7% | 93% → 78% |
| Game's bot | Hard | 41% → 47% | 48% → 12% | 85% → 57% |
| Casual | Easy | 63% → 72% | 25% → 8% | 88% → 80% |
| Casual | Normal | 15% → 23% | 68% → 18% | 61% → 31% |
| Random | Easy | 33% → 34% | 33% → 12% | 60% → 44% |
| Random | Normal | 4% → 1% | 81% → 23% | 41% → 2% |

Casual never rerolls and guesses about one die in three. Its rule is mine, so it is close to the critique's bot and not the same one.

Bots are not people. Watch the Normal boss with real players first: `curveBossAttack` and `curveBossHp` are the two numbers to move. The other modes are below.

With the curve off, the game's bot wins the same 129 of 200 Normal runs and 88 of 200 Hard runs as before.

### Other modes, before → after the Rising Curve

Average of all 23 delvers, 200 seeds each:

| Mode | Test player | Difficulty | Wins | Lost in fights 1 and 2 | Boss beaten when met |
| --- | --- | --- | --- | --- | --- |
| Full length | Game's bot | Easy | 89% → 95% | 10% → 4% | 97% → 96% |
| Full length | Game's bot | Normal | 64% → 72% | 30% → 8% | 94% → 77% |
| Full length | Game's bot | Hard | 41% → 49% | 46% → 12% | 88% → 59% |
| Full length | Casual | Normal | 17% → 21% | 67% → 18% | 66% → 30% |
| Short Delve | Game's bot | Easy | 87% → 87% | 13% → 12% | 93% → 88% |
| Short Delve | Game's bot | Normal | 55% → 49% | 42% → 37% | 78% → 50% |
| Short Delve | Game's bot | Hard | 31% → 24% | 64% → 43% | 58% → 26% |
| Short Delve | Casual | Normal | 18% → 15% | 75% → 47% | 41% → 17% |

- **Delvers:** on Normal the bot wins from 58% (Flintwright) to 82% (Sounder).
- **Short Delve is the outlier.** The curve makes its boss too strong, because six floors give less time to build a hand. Some of its bosses are met before a second fight is won, so early losses stay high too.
- **Tried in a copy, not in this source:** a Short Delve boss at 118% attack and 125% HP instead of 128% and 150%. Over 300 seeds the bot's Normal wins went to 71% (Kindler), 74% (Warden) and 70% (Peddler), from 57%, 70% and 52% before the curve.

Wildfire and oaths, game's bot, 100 seeds each, Kindler, Gambler, Runesmith and Warden:

| Rules | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Wildfire | 96-99% → 97-100% | 86-97% → 87-97% | 72-96% → 73-90% |
| Oath, no Wildfire | 91-94% → 92-94% | 59-90% → 64-78% | 36-67% → 36-56% |

Wildfire was far easier than a plain run before the curve and still is. The Warden with Mirror Shell is the one that dropped: 90% → 78% on Normal.

Daily, Weekly, provings, crucible and the Eternal Descent do not use the curve, so they were not measured again.

## 5. Testing

| Run | Passed | Failed |
| --- | --- | --- |
| Before this pass, `flutter test` | 1,848 | 2 |
| After this pass, `flutter test` | 1,851 | 3 |

`flutter analyze`: no issues.

**None of the three comes from this pass.** `character_design_test` and `roster_design_test` open `tool/art/...-redesign-2026-09-18/`, which was not in the ZIP. `shorter_title_test` (360×800) passed on 26 December and failed on 27 December, and it fails the same way with the older interface code. The title shows the day's delve, so the date is the likely cause.

**First roll.** Measured in a Linux desktop profile build with software graphics and no shader cache, which is a bad case and not a phone:

| | Three slowest frames, first roll | Slowest frame, second roll |
| --- | --- | --- |
| Before | about 700, 265 and 205 ms | about 90 ms |
| After | about 470, 200 and 80 ms | 19 to 51 ms |

What is left is the graphics chip building programs for the rest of the screen. Drawing those pieces off screen at launch was tried and did not help, so it was taken out. Check it on a real phone.

**Tests changed in this pass**
- `strikes_and_scenery_test` is new.
- `enemy_dash_test`: a foe's body may stop up to 35 px sooner, because its drawn weapon covers the rest.
- `review_fixes_test`: painted scenes may belong to a Deep event.

**Tests changed in the pass before**
- `drag_and_preview_test` is new, with 11 tests. One plays 25 seeded runs and checks that the map named the right foe at every fight, with the run left unchanged.
- `temper_ui_test` waits for the hammer. `release_clarity_test` has the new how-to-play line about dragging.

**Tests changed two passes ago**
- Tests that end a turn with dice in hand now tap twice (`test/end_turn_util.dart`).
- Title tests use a profile with one finished run, because a first visit hides those entries.
- `delve_code_test`: the reserved bit now means the Rising Curve.
- `held_hand_test`: End turn is visible but dead before the roll.
- `tray_readout_test`, `victory_moment_test`: roomy phones announce combos in the strip.
- `combat_bodies_test`: a slam may take 560 ms.
- `awakening_test` pins the old numbers. `audio_voices_test` lists the new sounds.
- `shorter_scroll_test`: a painted room replaces the glyph. `eternal_descent_ui_test`, `widget_test`: wait for buttons to settle.

**How it was checked:** the test suite, bots, and real game screens rendered at 320×568 with large text, 390×780 and 400×800. No phone, no emulator, no native build.

## 6. Icon and store files

These are in `Emberdelve-PlayStore-Assets.zip`, not in the source.

Copy `icon/android-res/*` into `android/app/src/main/res/`. Screenshots 01, 02 and 05 were retaken in this pass, because the rooms have props now. The rest is the same.

The Google Play "What's new" text for this update is in `release-notes.txt`, next to this file in the source: English, French, Spanish, Portuguese and Korean, each under 500 characters. The language tags must match the languages on your Play listing.

The manifest should point at `@mipmap/ic_launcher`, the name the reminder code already uses. If your project has `mipmap-anydpi-v26/ic_launcher.xml`, replace it.

The attack drawings, props, event scenes, shopkeeper and store art were made with GPT Image and edited here. Check the provider's terms before release. `CREDITS.md` is updated.

## 7. Before release

1. Play one full run on a cheap Android phone. Check frame rate, heat, Back, and how dragging a die feels under a thumb.
2. Listen to the nine new effects and the music resuming between fights.
3. Watch a few new players on Normal, mainly at the boss, and decide on the Short Delve boss (section 4).
4. **Build number.** Your Play notes reportedly list build 224 (0.200.0) and this source says `0.190.0+223`. Compare it with the source of build 224 before you ship, or anything added there is lost. The upload then needs 225 or higher in `pubspec.yaml`.
5. The analytics question now appears after the first finished delve. Nothing is collected before an answer. Check that this still matches your Play data-safety form.
6. Have native speakers read the new French, Spanish, Portuguese and Korean lines. They are at the end of each language in `deep_catalog.dart`, and no native speaker has checked them. The same goes for the translations in `release-notes.txt`.
7. Add a `news.dart` entry when you pick a version.
8. Decide whether fights in the same row should differ. The game rolls the foe after a door is chosen, so all normal fights in one row usually hold the same foe, and the map now shows that. Changing it would change what every shared seed contains, so it was left alone.

## 8. Saves

No migration. Runs on the new curve save one extra key, `curve`. A run already in progress keeps the numbers it started with. Purchases, unlocks and receipts are untouched.

## 9. Still true from the last handoff

- The Deep's story text, dice, relic and foe names are English only.
- The Sounder has no weapon or rig of her own, and descents have no Delve Code.
- `lib/l10n/catalog.dart` is generated by a tool that is not in this package. New strings from last time live in `deep_catalog.dart`.
- Native Android and iOS projects are not included.
