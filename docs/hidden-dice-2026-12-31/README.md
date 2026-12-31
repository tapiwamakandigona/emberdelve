# Dice hidden below the fold, and when the free reroll comes

Before (main `abe44fd`) and after, 320x568 with 1.3x text, six dice, five spent:

![Before and after](before-after-320.png)

## What was wrong

- On short phones or with large text the dice tray folds. The "+1" pill under it
  looked like a button and ignored taps. With every visible die spent, the turn
  looked finished while a die was still unused.
- A straight earns a free reroll for the **next** turn (`lib/sim/combos.dart`).
  The tray badge said "FREE REROLL" above a reroll button that still charged a pip.

## What changed

- The pill pages the tray, down and then back to the top. When the last open die
  on screen is spent, the tray turns to the next open one. A new throw starts at
  die 1. The tray rests only on whole rows.
- The badge reads "FREE REROLL NEXT TURN" in English, French, Spanish,
  Portuguese and Korean.
- `tool/play_session_test.dart` takes a phone size and text scale, declines one
  keystone per session, and fails when a die (outside the first-fight tour) or a keystone
  cannot be reached.

`lib/sim`, saves, purchases, assets and version are untouched.

## Play tool results (Flutter 3.44.9 test engine)

Four full runs per row, zero violations, zero warnings:

| Base seed | Phone | Text | Keystones taken / declined | Steps |
|---|---|---|---|---|
| 1842571558 | 360x800 | 1.0x | 3 / 1 | 587 |
| 1842571558 | 320x568 | 1.3x | 3 / 1 | 587 |
| 7 | 412x915 | 1.3x | 2 / 1 | 760 |
| 20261231 | 360x800 | 1.0x | 2 / 1 | 519 |

Before the change, main got stuck at 320x568 with 1.3x text (seed 1842571559,
five of six dice spent) and at seed 20261231 on the tour step. The second was
the tool not following the tour, not a game fault.

## Plate critique (looked at, 31 December)

- 320x568 plate: the open die sits alone in its row, clearly live. The pill reads
  "+5" with an up arrow. Attack and Block stay dim until the die is picked.
- Badge drawn at 11 sp in English, 0.97 Spanish, 0.94 French, 0.92 Portuguese.
- The Korean plate shows no Hangul: the test engine has no Korean font. The
  Korean badge is checked as text only, not by eye.

## Open

- VERIFIED on main too: 16 dice at 320x700 overflow the combat column by 38 px.
- VERIFIED on the 360x800 plate: Portuguese "BLOQUEAR" breaks inside the word.
- The pill's tap strip is 26 dp tall, below Android's 48 dp guidance. Swiping
  the tray still works. The pill's screen reader label is English only.
- No phone test. Translations have had no native review.
