# Two crowns · Wildfire

In a fresh full campaign open **Relics + Wildfire**, enable Wildfire and pick a relic. Normal and shared games without Wildfire retain their rules. These playthroughs use internal seeds, so entering the number as a shared challenge won't reproduce the powers.

## What changed

Wildfire bosses start with one turn of **Crown Guard** equal to a quarter of max HP, rounded down. Glass Fang breaks five immediately. Leftover Crown Guard expires when the opening move resolves. Each surviving boss opens its own second phase on turn two. The journal previews its actual next moves. There is no health gate, invulnerable turn or extra cap on a hit.

- **Furnace** adds six base power for four or more matching dice, even without a signature trigger. The base still caps at 12.
- **Chorus** turns each exact pair's +1 per die into +3 when a triple is present.
- **Spire** adds four to the first die at the high end of a straight of five or more. It stacks with Chorus.
- The extra face bonuses follow the roll. They can survive spending the main charge, but a reroll recalculates them. It cannot create a second main charge after spending one.
- Contact effects now start on impact. Attacks spread outward, blocks form a shield and +48 and +96 add progressively more shards. Reduced motion skips those effects.

## Gambler · Glass Fang · 73

I played both campaigns manually through Flutter controller commands, then replayed those decisions with the revised rules and used Battle Plan taps for the big hits. Captures are from the final Flutter replay at 390 × 780. The first time I rolled four 4s against the Quench Hag they gave no Wildfire charge. With Furnace they made +24 on a defensive die. The elite was still dangerous.

Furnace | Scouting Kingsfall | Turn two
---|---|---
![Four fours](furnace73.png) | ![Journal](crownGuide.png) | ![Kingsfall](kingsfall73.png)

I banked through the opening attack, kept a 1 and rerolled four dice. The 97 hit broke a lethal charge. Another 1 killed the Tyrant exactly. I finished at 16/27 HP with 132 gold.

Forecast | Interrupted | Victory
---|---|---
![Plan](planGambit.png) | ![Hit](hit3Gambit.png) | ![Win](exact73.png)

## Runesmith · Cinder Moth · 91

This time I broke up four ones to chase a long straight. On turn two I had a triple, three pairs and a straight. Runic Ladder 6 × Moth 2 × Nova 2 × bank 4 gave +96. Chorus gave +3 to my rolled 2. Spending it first kept all nine other dice unspent for Ashen Edge. The plan showed 111, enough to finish the Hierophant at 99 HP. I finished at 24/26 HP with 147 gold.

Two triggers | Five in a row | Litany
---|---|---
![Crown guard](crown91.png) | ![Spire](spire91.png) | ![Turn two](litany91.png)

Forecast | Impact | Victory
---|---|---
![Plan](planRune.png) | ![Hit](hit6Rune.png) | ![Win](won91.png)

## Automated comparison

[Per-run results](sample.csv) for Normal seeds 65–96 with the same controller bot on both builds. Gambler used Glass Fang, Runesmith and Warden used Cinder Moth. Each run had a 1,000-command ceiling. The comparison includes all gameplay changes together.

Measure | Before | After
---|---:|---:
Campaigns | 96 | 96
Reached boss | 89 | 89
Saw phase two | 70 | 89
Boss fights ending by turn two | 32 | 23
Won campaign | 87 | 88
Spent +96 at least once | 2 | 4

The change makes the second phase visible more often. One prior phase skip was a loss. No bot killed a boss on turn one in either sample. Wins stayed high, particularly for Warden (32/32). The same bot and fixed loadouts tell us little about player difficulty. Next test other oaths, Hard, first-time players and device performance before tuning again.
