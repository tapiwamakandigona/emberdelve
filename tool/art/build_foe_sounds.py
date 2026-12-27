"""Foe hit and voice effects, synthesised like the other Descent sounds.

    python3 tool/art/build_foe_sounds.py
"""
import numpy as np, subprocess
from build_descent_assets import SR, t, bell, noise, mix, save, clack, ROOT

def sweep(f0, f1, s, d, wob=0, rate=0):
    x = t(s); f = f0 * (f1 / f0) ** (x / s) * (1 + wob * np.sin(2 * np.pi * rate * x))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x / d) * np.minimum(1, x / .012)
def rasp(f0, f1, s, d, seed, wob=.05, rate=23):
    a = np.tanh(3 * sweep(f0, f1, s, d, wob, rate)); n = noise(s, 200, 2600, d, seed)
    return a * .7 + n * .45

save('hit_stone', mix((0, noise(.22, 60, 420, .06, 71), 1), (0, noise(.10, 1200, 5200, .018, 72), .6), (.03, clack(260, 73, .05), .5), (.07, clack(420, 74, .03), .3)), .72)
save('hit_shell', mix((0, clack(740, 75, .03), 1), (0, noise(.14, 2200, 7000, .02, 76), .5), (.015, bell(410, .18, .3), .35)), .66)
save('hit_spirit', mix((0, noise(.4, 900, 6000, .09, 77), .8), (0, sweep(620, 240, .4, .13), .6), (.02, bell(930, .4, .2), .25)), .6)
save('hit_wet', mix((0, noise(.24, 90, 900, .055, 78), 1), (.01, sweep(260, 90, .22, .07), .7), (.05, noise(.2, 1500, 4200, .04, 79), .3)), .7)
save('foe_rumble', mix((0, rasp(74, 46, .9, .34, 81, .10, 11), 1), (0, noise(.9, 40, 180, .35, 82), .8)), .6)
save('foe_growl', mix((0, rasp(150, 92, .55, .24, 83, .09, 31), 1)), .5)
save('foe_skitter', mix(*[(i * .042, clack(1500 + 260 * (i % 3), 84 + i, .012), 1 - i * .1) for i in range(7)], (.05, noise(.35, 3000, 8000, .1, 95), .25)), .45)
save('foe_hiss', mix((0, noise(.75, 1800, 9000, .26, 96), .8), (0, sweep(520, 760, .7, .3, .03, 6), .35)), .42)
save('footfall', mix((0, sweep(95, 42, .3, .09), 1), (0, noise(.2, 60, 700, .04, 97), .6)), .7)




# reroll.ogg (one time, from the original recording): it averaged 9 dB under
# the first throw. ffmpeg -i reroll.ogg -af "acompressor=threshold=0.03:ratio=8:
# attack=1:release=40:makeup=5,alimiter=limit=0.8:level=disabled,volume=4.6dB" out.ogg
