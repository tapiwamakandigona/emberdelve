# Emberdelve — Credits & Licenses

Emberdelve is made by Tsoro Studios. It ships third-party art and audio under
the licenses below. CC-BY attributions are legally required and ship with the
game — this file is bundled in-app (Settings → Credits & Licenses).

## Art

Emberdelve uses the following third-party art. Thank you to these artists.

### Sprites & pixel animations
- **DungeonTilesetII v1.7** by **0x72** — https://0x72.itch.io/dungeontileset-ii
  License: CC0 1.0 Universal (https://creativecommons.org/publicdomain/zero/1.0/).
  Enemy, coin and ember-flow sprites are recolored/rearranged derivatives.
- **Delver models (September 2026)** — original GPT Image 2-generated source
  designs, mechanically converted to native pixel sprites for Tsoro Studios.
  Distinct models replace the historical character recolours. Source and
  conversion details are recorded in `PROVENANCE.md`.
- **Kindler/Warden refinement (September 18, 2026)** — GPT Image 2.5-generated
  source designs, mechanically converted at native sprite resolution with
  shared-wrist combat articulation.
- **Whole-roster refinement (September 18, 2026)** — the remaining twenty
  playable delvers redesigned with GPT Image 2.5-generated sources and native
  pixel conversion, extending shared-wrist articulation to every playable
  model. Source prompts, hashes and authored anatomy are in `PROVENANCE.md`.

- **The Eternal Descent (December 26, 2026)** — all foe sprites, the Sounder,
  painted backdrops, room and ending scenes and the drowned city's relic icons:
  original GPT Image 2.5-generated sources made for Emberdelve, converted to
  native pixel sprites. The DungeonTilesetII foe derivatives above are replaced
  by these; its coin and ember-flow sprites remain. Sources are in
  `tool/art/descent`.

### Icons
Icons made by **Lorc** (http://lorcblog.blogspot.com), **Delapouite** (http://delapouite.com)
and **Skoll**, available at **https://game-icons.net**.
License: CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/).
Icons were tinted and rasterized for this game. The app launcher icon incorporates
"dice-six-faces-six" by Delapouite.

### Backgrounds & launcher icon composition
Procedurally generated for Emberdelve by Tsoro Studios — CC0 1.0 Universal.

Fonts are credited separately in the repository (see assets/fonts).

## Audio

### Music

- **"Ossuary 1 - A Beginning", "Ossuary 2 - Turn", "Ossuary 6 - Air", "Curse of the Scarab", "Volatile Reaction", "Five Armies"**
  Kevin MacLeod (incompetech.com)
  Licensed under Creative Commons: By Attribution 4.0
  https://creativecommons.org/licenses/by/4.0/
- **Victory fanfare** — from "10 Fanfares" by Spring Spring (opengameart.org), CC0
- **Defeat theme** — "Defeat" by tcarisland (opengameart.org), CC BY 4.0

- **"The Ember Theme", "Streets Under Water", "Bronze and Tide",
  "She Who Keeps Count", "What the Ember Said"** — generated for Emberdelve with
  Google Lyria 4, edited and looped for Tsoro Studios, December 2026

### Sound Effects

- UI, dice, impact and inventory sounds by **Kenney** (kenney.nl), CC0
- Creature and foley SFX by **rubberduck** (opengameart.org), CC0
- RPG foley (swing, potion, metal ring) by **artisticdude** (opengameart.org), CC0
- Fire crackle by **AntumDeluge** (opengameart.org), CC0
- **"Fire Loop"** by Iwan "qubodup" Gabovitch (opengameart.org), CC BY 3.0
- **Keep, echo, bell, chill, steam, spared, seed, contract, heavy hit and dice
  material sounds** — synthesized for Emberdelve, December 2026
- **Low-HP heartbeat danger loop** — synthesized for Emberdelve by Tsoro
  Studios, CC0 1.0 Universal
  https://creativecommons.org/licenses/by/3.0/

Thank you to all of these artists for releasing their work freely.
Full per-file provenance: see `PROVENANCE.md`.

## Critique update (December 2026)

- 15 event scenes (`assets/images/rooms/ev_*.webp`) and the shop with its keeper: generated with GPT Image from this project's own rooms, resized here.
- Nine foe sounds (`hit_*`, `foe_*`, `footfall`): synthesised by `tool/art/build_foe_sounds.py`.
- Foe sheets: cleaned and lit by `tool/art/polish_foe_sheets.py`.
- Foe attack drawings (`assets/images/enemies/strike/`), room props (`assets/images/props/`) and eight Deep event scenes (`ev_deep_*.webp`): generated with GPT Image from this project's own sprites and rooms, converted here.
