# Wildfire · A two that hit for 98

> [Crown update](crown/) adds three more combinations and new boss rules. The Warden example below predates those changes.

Start a fresh full campaign. In the boon menu, open **Relics + Wildfire**, switch on **Wildfire** and pick a relic. Classic play remains the default. Shared seeds keep their original rules.

## The decision on each roll

The lowest available die gets your character's charge. Rerolling can move it. Take the payoff now, or spend a different die and leave the glowing die behind. Doing that banks ×2, ×4 and finally ×8 across turns and even fights. Empty turns earn nothing. Spending the charge clears the bank. Block with a charge of +8 or higher to inflict 3 Burn.

Each of the 22 characters values a different hand. Warden counts matching groups and opening block. Gambler hunts ones and gets double value after a reroll. Ascetic wants singles in a small pool. Peddler needs a pair and cash in reserve. [All signature rules](../../lib/game/wildfire.dart) are also explained in the game for the selected character.

Base power caps at 12. Cinder Moth doubles it on a triple, Glass Fang on a maximum and Mirror Shell on two matching groups. Roll a triple and a straight together for another ×2. These multiply with your bank up to +96. The record tracks the largest bonus actually spent per character.

## Warden · Normal · internal seed 48

I played this campaign in the Flutter test engine using manual decisions, then replayed those decisions and used the Battle Plan controls for the boss. These are 390 × 780 captures from the replay. Seed 48 was set with the internal test hook.

Pick Cinder Moth | Read the first roll | Inspect the calculation
---|---|---
![Selection](wildPick.png) | ![First roll](firstWild.png) | ![Guide](wildGuide.png)

On the first floor I held the charge even when a reroll moved it onto a defensive die. Three threes on turn six earned +80. Late in the run I kept the bank through two kills and bottled the final reward for opening block and a free reroll.

Early +80 | Colossus opening | Forecast
---|---|---
![Bank](jack.png) | ![Boss](wildBoss.png) | ![Plan](wildPlan.png)

Two matching groups and 10 opening block took Shield Engine to 12. Moth ×2, Nova ×2 and bank ×4 would give 192, capped at +96. The rolled 2 dealt 98. Hits of 8 and 2 finished the remaining 10 HP before the boss could act.

Impact | Victory | Personal best
---|---|---
![Hit](wildImpact.png) | ![Win](wildWin.png) | ![Record](wildRecord.png)

## Why try this

[Players discussing roguelites](https://www.reddit.com/r/roguelites/comments/1o0jcq5) describe the appeal of discovering spectacular combinations. [Balatro players discussing frustrations](https://www.reddit.com/r/balatro/comments/1i54p0o/what_are_your_genuine_criticisms_of_balatro/) also describe strategies narrowing at high difficulty. Those comments suggested giving different characters reasons to keep different rolls. These are qualitative leads. We have no retention data for Wildfire.

[Slay the Robot](https://github.com/DesirePathGames/Slay-The-Robot) inspired separating hand, run and persistent statistics. [Shattered Pixel Dungeon](https://github.com/00-Evan/shattered-pixel-dungeon) was a reference for hero variety. Implementation and visuals are original. No external source files, dependencies or assets were imported.

## What still needs testing

The automated matrix covers one campaign per character and relic pairing across seeds 41–48. All 66 reached victory or defeat within 1,000 commands after adding defensive Burn. That checks progress only. A Bearer using two defensive dice had previously spent too long guarding. The focused suite also checks forecast, undo, save and reduced motion.

Next, compare how often characters trigger their signature, how often bosses lose their second phase to a single turn and whether players voluntarily try another character. Test small Android screens and translated labels. One spectacular Warden run is too little evidence to tune the cap.
