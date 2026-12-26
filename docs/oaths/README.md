# Four turns against the Ashen Colossus

VERIFIED in the Flutter desktop test engine with the real GameRoot, store fonts and automated taps at 390 × 780. Normal Kindler, seed 24, onboarding flags set. No Android platform services. Replayed the same route before and after the feature.

| Choose a challenge | Read the pattern | Survive the third beat | Gild the crest |
| --- | --- | --- | --- |
| ![Oaths](oaths.png) | ![Journal](tell.png) | ![Rift](phaseTwo.png) | ![Results](report.png) |

The first clear yielded no shop relics. On the replay I picked Cinder Moth at the boon screen. Twin Bellows rewarded alternating attacks and blocks. Two Ward Irons and a Bulwark Core let me absorb 33 of the third turn’s 36 damage. The boss fell on turn four with the Kindler at 20/30 HP, just like the first run.

Across six fights the tracker counted 325 damage, 221 block and 14 weighted ignitions. The featured bonus made that 28 points and one star. A four-mark goal was easy on this ten-die route. Compare shorter runs and less combo-heavy builds before tuning thresholds. The hunt uses the run’s local start date. A new start can feature a different relic, even on the same seed.

The journal reads scaled intent data. The cracked sky signals half health. Oaths and rifts leave simulation rules, combat RNG, purchases and rewards untouched. The ordinary quest counters now recognize real combat events. Validate with TalkBack, translated labels and physical Android touch targets before release.

## Awakened campaign • Warden, Normal, seed 41

On a fresh full-length campaign, tap **Awaken relic** at the boon screen and select a power. Reopen the sheet to return to classic rules before choosing a boon. Shared challenges, short routes, code replays and old saves stay classic. The real-time daily rotation affects scoring only.

| Awaken | Kingsfall | Break calculation | Victory |
| --- | --- | --- | --- |
| ![Powers](awaken.png) | ![Charge](kingsfall.png) | ![Journal](edict.png) | ![Victory](wardenEnd.png) |

VERIFIED with the Flutter test engine and the built-in greedy player issuing controller commands. The UI harness tapped Mirror Shell, opened the journal during Kingsfall and captured the result. The 101 HP Tyrant reached 44 HP after turn two. It finished its guard as promised, then opened Kingsfall with a 46-point charge. Breaking it required 23 damage past 28 guard. The Warden blocked instead, priming Mirror Shell for the next swing. Victory took five boss turns with 17 HP left, versus six turns and 17 HP in classic.

The transition happens once at the next turn boundary after a boss survives at half health or lower. A burst kill can skip it. The simulation files are unchanged. The campaign controller applies the selected power and replaces the next intent and cycle between hands. Saves preserve the cycle. Raw simulation replays alone cannot reconstruct an awakened campaign.

### Warden checks across seeds 41–48

| Seed | Boss | Second phase | Classic | Fang | Shell | Moth |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| 41 | Ember Tyrant | Kingsfall | 17 | 17 | 17 | 17 |
| 42 | Pyre Matriarch | Broodfire | 22 | 22 | 18 | 12 |
| 43 | Cinder Hierophant | Litany | 24 | 19 | 25 | 0 |
| 44 | The Bellows | Backdraft | 24 | 32 | 31 | 25 |
| 45 | Ashfall Twins | Crossfire | 1 | 2 | 3 | 1 |
| 46 | Slag Regent | Iron Tithe | 21 | 21 | 24 | 15 |
| 47 | Hearthless King | Long Night | 10 | 10 | 21 | 0 |
| 48 | Ashen Colossus | Landslide | 0 | 0 | 0 | 0 |

Cells are remaining HP. Zero means a loss. Moth died before the boss on 43 and 47. All eight phase changes occurred in the Fang and Shell runs. This is a small deterministic regression sample with one strategy. Test other characters, manual reroll choices and short-handed charge breaks before tuning.

## Seed 48 • Why the Colossus won

VERIFIED two manual Normal Warden campaigns through the Flutter test engine. I issued individual controller commands, including route, build, assignment order and rerolls. No automated move policy in these runs. Screens captured from GameRoot at selected states. The second route was replayed from the same opening commands after correcting the harness rest shortcut.

| Before • 11 dice | Before • 1 HP left on the boss | After • six-die cover | After • victory |
| --- | --- | --- | --- |
| ![Opening](opening48.png) | ![Landslide](finish48.png) | ![Cover](journal48.png) | ![Win](smallWin48.png) |

- Before tuning I took Steady Hand, Mirror Shell and Twin Bellows, then fought through nodes 5, 7, 9, 12, 16, 19 and 21. The Kiln Golem paid out Fury. Eleven dice let me block the 31-point hit exactly while attacking. Burn left one HP. I won on turn three with 31/32 HP.
- The greedy Warden chose nodes 3, 7, 11, 15, 18, 20, 22 and 25. One fight, four events, a shop and a rest left six dice including attack-only and block-only faces. The Shell run entered with 33 HP. Enemy guard absorbed the offensive window. Turns two and three cost 4 and 15 HP, then turn five cost 7. Shell never triggered. Phase two arrived at 7 HP and 17 block against 31 damage.
- After tuning I followed those same nodes with Mirror Shell and Twin Bellows, buying Blade. I chose different actions and arrived with 35 HP. Rubble added eight block after the guard turns. I took 14 damage from the 40-point blow and finished on turn seven with 21 HP. The controlled comparison below separates the balance change from my play.

### Paired automated checks

Normal, seeds 41–56, same greedy policy on both versions. Each cell shows wins before and after out of 16. [All 256 pairs](balance.csv) include remaining health, last enemy, last turn and pool. Negative enemy HP denotes overkill. These are regression checks for a single policy.

| Delver | Classic | Glass Fang | Mirror Shell | Cinder Moth |
| --- | --- | --- | --- | --- |
| Warden | 14 → 14 | 14 → 14 | 14 → 15 | 11 → 13 |
| Kindler | 10 → 10 | 10 → 11 | 11 → 12 | 8 → 12 |
| Gambler | 8 → 8 | 7 → 8 | 11 → 10 | 8 → 8 |
| Runesmith | 11 → 11 | 11 → 10 | 12 → 12 | 11 → 12 |

Rubble grants half the raised guard rounded down, capped at four per missing die below eight and twelve total. It applies before Fang. Fang now breaks five guard early and ten at half health. Shell grants four after a perfect block. Moth turns a redundant free reroll into four block. Classic rows matched exactly. Seed 48 went from zero to four wins across twelve awakened combinations. The Warden and Kindler each cleared with Shell and Moth. Gambler and Runesmith still lost with all three. Check those manually before further tuning.
