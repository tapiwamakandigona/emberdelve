# Build choices and the Glassworks

**Pitch** • Forge a hand that wins by a single pip, or sacrifice a die now to survive the next fight.

| Reward | Opening roll | Cosmetic previews |
| --- | --- | --- |
| ![Reward](draft48.png) | ![Odds](odds48.png) | ![Gallery](glass.png) |

## Player research

Qualitative signals from public discussions, not a survey of Emberdelve players. These are design hypotheses. There are no retention or revenue measurements here.

- [Mobile players comparing Slice & Dice and Balatro](https://www.reddit.com/r/SliceAndDice/comments/1nh60dz/) also mention Slay the Spire, Dicey Dungeons and One Deck Dungeon. Some describe getting stuck in familiar build patterns. Put the tradeoff on the reward screen so a small die with better matching odds can compete with a big hitter.
- [Dicey Dungeons players](https://www.reddit.com/r/DiceyDungeons/comments/1vpz5bq/) describe returning to interesting character challenges and replaying favorite runs. [Slice & Dice](https://store.steampowered.com/app/1775490/Slice__Dice/) presents each turn as a tactical puzzle. Keep decisions inspectable before commitment. [Slay the Spire](https://store.steampowered.com/app/646570/) emphasizes synergies and route risk. Let a dangerous next node change the value of an immediate reward.
- [Android players discussing ads](https://www.reddit.com/r/AndroidGaming/comments/1vr1pf6/) include people who prefer straightforward one-time purchases. Keep store prices explicit, show the actual items and keep selling out of the defeat loop. This does not establish willingness to pay for recolors.

## What to test with players

1. Give someone a choice of differently sized dice and ask which one they would use with Cinder Moth. Can they explain the difference between a die joining a triple and any triple occurring?
2. Ask when they would trade a permanent die for a one-fight boost. Compare voluntary second starts, draft time, next-fight survival and early exits. If the full-width bottle action causes accidental skips, make the choice more deliberate.
3. Ask players to identify what each pack contains, whether it affects rolls and how to go back to their ordinary skins. Review the gallery separately from gameplay. No purchase prompt on loss, paid rolls, streak penalty or artificial timer.

## Playtest

VERIFIED with a 390×780 Flutter test harness. Replayed the Warden opening on seed 48 with Cinder Moth and Twin Bellows, opened Compare combos, inspected Stout Ember against Ember Die, closed it and tapped Bottle instead. Both dice showed 52% pair and 13% triple. Only Stout Ember had bonus block. The next encounter opened with ten block including two from Iron Scale. Automated checks cover the free reroll, single-use consumption, saved flag and RNG isolation. Gallery captured separately with the same controller.

## Store setup and verification

The draft uses two independent non-consumables. Moonwell (emberdelve_moonwell) includes Tidal Glass and Iris Ice. Dragonheart (emberdelve_dragonheart) includes Sunscale and Rosefire. Both apply globally until removed. Ordinary skins and per-delver selections survive beneath the override. No Forge, currency or combat rewards.

- Checkout is off by default. With the flag off the Ledger says preview only. The app does not query these products for sale. Existing purchases can still be delivered and restored.
- Register the IDs, artwork and localized prices in the target store before testing. Only for an approved test build, set the Dart define EMBER_FINISH_SALES=true. Missing listings have no buy button. Prices come from the store.
- On a licensed test account verify both products, cancellation, pending approval, interrupted delivery, restart, reinstall, restore with and without Forge, unavailable catalog and the separate Forge flow. No live transaction was made.
- The draft trusts purchase and restore events from the existing client gateway and caches grants in application support outside exported save data. A device-local grant is not a verified receipt. Before production, validate receipts and revocations against the store, including refunds and account switching. Review [Flutter purchase delivery](https://pub.dev/packages/in_app_purchase) and [Play Billing integration](https://developer.android.com/google/play/billing/integrate). Leave checkout disabled until approved and verified.
