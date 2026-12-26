# Eternal Descent art sources

`e1` to `e6.webp` are 3x3 sheets of foe drawings (the last also holds the Sounder), `relics.webp` the relic icons. Made with GPT Image 2.5 on 2026-12-26 for this project. `build_descent_assets.py` cuts, resamples and animates them, and synthesises the twelve new sound effects.

    uv run --with pillow,numpy,scipy python tool/art/build_descent_assets.py

It needs `ffmpeg` for the sounds. Backdrops, rooms and music are shipped as finished files: the images from GPT Image 2.5, the five new tracks from Google Lyria 4, trimmed, levelled and loop-crossfaded with ffmpeg.
