## The Borrowed Bell

Melt a die to forge the next hand. Every melt strengthens the final bell.

Open **Bell** on the title screen (on narrow devices look below Daily). Try the opening scale, or melt the two, ward with the four and strike with the three. The incoming seven costs one life. Two fives arrive together. Adopt a moth relic, outplay alternating armor, and recut your centre die. Face the Hollow King, then try Nyx against the Widow or take the UTC Daily Eclipse.

![Echo Glass](docs/borrowed-bell/combo.png) ![Widow](docs/borrowed-bell/widow.png)

- Free standalone story with original painted-in-code portraits, animated dice and existing SFX cues. Planning is reversible until Resolve. The campaign simulation and saves stay separate. Leaving ends the attempt.
- Existing Forge sheet only on explicit selection. No purchase logic, pricing, entitlement or campaign reward changes.
- Flutter desktop test engine at 390×780. Played the original Wisp fight through the reward draft, then completed the new King route, lost to the Widow and tried Eclipse. Targeted analysis clean and 24 local tests passed across Bell, title sizing and Forge. No phone, playback, checkout or restore verification. English only. More balancing and accessibility testing needed, especially small screens and repeated runs.

### Three clips
1. Freeze on 7 incoming. Trade the scale for 1 lost HP and a guaranteed pair.
2. Show Echo Glass turning two twos into a 14-point strike while the five wards.
3. Cut from 2 HP against the King to a lethal blow, then show Nyx facing the Widow.

### Interest experiment
In opt-in playtests alternate the current next-hand text with a ghost die showing the forged face. Compare the proportion who deliberately build a pair by turn three and start another run. Ask whether anyone mistook the ghost for an extra die. No cohort assignment shipped. The existing consent gate controls bell_enter, bell_first_combo (once per attempt), bell_end and bell_second_start (once per visit after a result). Forge discovery uses forge_sheet_opened with source bell_summary. Count visits with each event, avoiding duplicate retries. No new identifiers or revenue events. A future stained-glass dice finish could support the game without changing odds. No SKU or checkout added.
