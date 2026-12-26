"""Rebuilds the Eternal Descent art and sound from their sources.

    uv run --with pillow,numpy,scipy python tool/art/build_descent_assets.py

Sprites: tool/art/descent/e1..e6.webp are 3x3 sheets of source drawings. Each
creature is cut out, resampled to a native pixel grid, reduced to 28 colours
and given a four-frame idle and run cycle. Sound effects are synthesised here
from sine partials and filtered noise, so they carry no third-party rights.
"""
import json, math, os, subprocess, sys, wave
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tool/art/descent')
IMG = os.path.join(ROOT, 'assets/images')
SHEETS = {
 'e1': 'cinder_wisp ash_rat soot_shade ember_beetle scoria_tick char_sprite flue_crawler cinder_pup tinder_mote',
 'e2': 'slag_snail soot_hound ash_wraith cinder_crawler ember_moth slag_brute clinker_ogre smoke_stalker basalt_shell',
 'e3': 'wick_widow vent_serpent pumice_hulk ashglass_sentinel coal_seam_wyrm vent_ram cinder_urchin pyre_howler kiln_golem',
 'e4': 'ash_reaper forge_warden molten_maw bellows_knight quench_hag cinder_marshal magma_lancer ashen_colossus ember_tyrant',
 'e5': 'pyre_matriarch cinder_hierophant the_bellows ashfall_twins slag_regent hearthless_king bell_mites tithe_eel silt_walker',
 'e6': 'glass_cantor drowned_sentinel weighmaster the_unpaid ysmere first_ember sounder _alt _chest',
}
BOSS = 'ashen_colossus ember_tyrant pyre_matriarch cinder_hierophant the_bellows ashfall_twins slag_regent hearthless_king ysmere first_ember'.split()
ELITE = 'pyre_howler kiln_golem ash_reaper forge_warden molten_maw bellows_knight quench_hag cinder_marshal magma_lancer weighmaster the_unpaid'.split()
SMALL = {'tinder_mote': .62, 'cinder_wisp': .8, 'ash_rat': .78, 'scoria_tick': .8, 'char_sprite': .86, 'cinder_pup': .8, 'ember_beetle': .86}

def cut(name):
    im = np.array(Image.open(f'{SRC}/{name}.webp').convert('RGBA'))
    h, w = im.shape[:2]
    lab, n = nd.label(im[..., 3] > 40, np.ones((3, 3)))
    area = nd.sum(np.ones_like(lab), lab, range(1, n + 1))
    mid = nd.center_of_mass(np.ones_like(lab), lab, range(1, n + 1))
    cell = np.zeros(n + 1, int) - 1
    for i, ((y, x), a) in enumerate(zip(mid, area)):
        if a > 6: cell[i + 1] = int(min(2, y * 3 / h)) * 3 + int(min(2, x * 3 / w))
    owner = cell[lab]
    for c in range(9):
        m = owner == c
        ys, xs = np.where(m)
        out = im.copy(); out[~m] = 0
        yield Image.fromarray(out[ys.min():ys.max() + 1, xs.min():xs.max() + 1])

def native(im, w, h, fill=1.0):
    k = min((w - 4) * fill / im.width, (h - 3) * fill / im.height)
    a = np.array(im).astype(float); a[..., :3] *= a[..., 3:] / 255
    s = Image.fromarray(a.astype('uint8')).resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.BOX)
    s = np.array(s).astype(float); al = s[..., 3:]
    rgb = np.where(al > 0, s[..., :3] / np.maximum(al, 1) * 255, 0)
    rgb = np.clip((rgb - 118) * 1.14 + 132, 0, 255)            # lift for dark stages
    solid = al[..., 0] > 105
    q = Image.fromarray(rgb.astype('uint8')).quantize(28, Image.MEDIANCUT, dither=0).convert('RGB')
    f = np.zeros((h, w, 4), 'uint8'); y, x = h - 1 - s.shape[0], (w - s.shape[1]) // 2
    body = np.dstack([np.array(q), np.where(solid, 255, 0)]).astype('uint8'); body[~solid] = 0
    f[y:y + s.shape[0], x:x + s.shape[1]] = body
    # one dark rim so the shape holds against any backdrop
    m = f[..., 3] > 0; rim = nd.binary_dilation(m) & ~m
    f[rim] = (16, 10, 20, 255)
    return f

def shift(f, dx=0, dy=0):
    o = np.zeros_like(f); h, w = f.shape[:2]
    o[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = f[max(0, -dy):h + min(0, -dy), max(0, -dx):w + min(0, -dx)]
    return o

def breathe(f, n):
    if n == 0: return f.copy()
    h = f.shape[0]; ys = np.where(f[..., 3].any(1))[0]; waist = ys[0] + int((ys[-1] - ys[0]) * .62)
    o = f.copy(); o[n:waist + 1] = f[:waist + 1 - n]; o[:n] = 0
    return o

def glow(f, k):
    o = f.copy().astype(float); r, g, b = o[..., 0], o[..., 1], o[..., 2]
    hot = ((r > 170) & (b < 110) & (r > g * 1.15)) | ((g > 140) & (b > 120) & (r < 130))
    o[hot, :3] = np.clip(o[hot, :3] * k, 0, 255)
    return o.astype('uint8')

def lean(f, amt):
    o = np.zeros_like(f); h = f.shape[0]
    for y in range(h): o[y] = np.roll(f[y], round(amt * (1 - y / h)), 0)
    return o

def stride(f, d):
    o = f.copy(); h, w = f.shape[:2]; y0 = int(h * .78)
    o[y0:, :w // 2] = np.roll(f[y0:, :w // 2], d, 1); o[y0:, w // 2:] = np.roll(f[y0:, w // 2:], -d, 1)
    return o

def sheet(frames_rows, path):
    im = Image.fromarray(np.vstack([np.hstack(r) for r in frames_rows]))
    if '/enemies/' in path: im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)  # two sheet pixels per art pixel
    im.save(path, optimize=True)

def sprites():
    meta_p = f'{IMG}/sprite_meta.json'; meta = json.load(open(meta_p))
    by = {e['id']: e for e in meta['enemies']}
    for s, names in SHEETS.items():
        for name, im in zip(names.split(), cut(s)):
            if name.startswith('_'): continue
            if name == 'sounder':
                f = native(im, 32, 40)
                sheet([[f, breathe(f, 1)], [stride(lean(f, 1), 1), stride(lean(f, 2), -1)], [lean(f, -2), np.zeros_like(f)]], f'{IMG}/characters/sounder.png')
                ch = {'id': 'sounder', 'source_base': 'Eternal Descent, GPT Image source, native pixel conversion 2026-12-26', 'frame_w': 32, 'frame_h': 40,
                      'rows': [{'state': 'idle', 'frames': 2, 'row': 0}, {'state': 'run', 'frames': 2, 'row': 1}, {'state': 'hit', 'frames': 1, 'row': 2}],
                      'fps': 6, 'scale': 1, 'hand': [0.62, 0.5]}
                meta['characters'] = [c for c in meta['characters'] if c['id'] != 'sounder']
                meta['below'] = [ch]
                continue
            w, h = (76, 76) if name in BOSS else (62, 62) if name in ELITE else (48, 48)
            f = native(im, w, h, SMALL.get(name, 1))
            idle = [glow(f, 1), glow(breathe(f, 1), 1.1), glow(breathe(f, 1), 1.18), glow(f, .92)]
            run = [stride(lean(f, 1), 1), shift(stride(lean(f, 3), 0), 0, -1), stride(lean(f, 3), -1), lean(f, 1)]
            sheet([idle, run], f'{IMG}/enemies/{name}.png')
            e = by.get(name)
            new = {'id': name, 'source_base': 'Eternal Descent redesign, GPT Image source, native pixel conversion 2026-12-26', 'frame_w': w * 2, 'frame_h': h * 2,
                   'rows': [{'state': 'idle', 'frames': 4, 'row': 0}, {'state': 'run', 'frames': 4, 'row': 1}], 'fps': 6 if name in BOSS else 7, 'scale': 2}
            if e: e.clear(); e.update(new)
            else: meta['enemies'].append(new)
    json.dump(meta, open(meta_p, 'w'), indent=2)

def relics():
    ids = 'sounding_line salt_bell moth_in_amber patient_stone black_pearl brine_censer glass_abacus unlit_crown memory'.split()
    for i, im in zip(ids, cut('relics')):
        k = 120 / max(im.size); im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        o = Image.new('RGBA', (128, 128)); o.paste(im, ((128 - im.width) // 2, (128 - im.height) // 2))
        o.save(f'{IMG}/ui/relics/relic_{i}.png', optimize=True)

# ---- sound ---------------------------------------------------------------
SR = 44100
def t(s): return np.arange(int(SR * s)) / SR
def bell(f, s, bright=1.0):
    x = t(s); o = 0
    for r, a, d in [(.5, .5, 1.0), (1, 1, .8), (1.19, .55, .6), (1.5, .4, .5), (2, .6 * bright, .42), (2.51, .3 * bright, .3), (3.01, .25 * bright, .22), (4.2, .15 * bright, .12)]:
        o = o + a * np.sin(2 * np.pi * f * r * x + r) * np.exp(-x / (s * d * .45))
    return o * np.minimum(1, x / .002)
def noise(s, lo, hi, d, seed=1):
    r = np.random.default_rng(seed).standard_normal(int(SR * s)); F = np.fft.rfft(r); fr = np.fft.rfftfreq(len(r), 1 / SR)
    F[(fr < lo) | (fr > hi)] = 0; n = np.fft.irfft(F, len(r)); return n / np.abs(n).max() * np.exp(-t(s) / d)
def mix(*parts):
    n = max(int(at * SR) + len(p) for at, p, g in parts); o = np.zeros(n)
    for at, p, g in parts: i = int(at * SR); o[i:i + len(p)] += p * g
    return o
def save(name, o, peak=.7):
    o = o / np.abs(o).max() * peak; fade = int(.02 * SR); o[-fade:] *= np.linspace(1, 0, fade)
    w = f'/tmp/{name}.wav'
    with wave.open(w, 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((o * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w, '-c:a', 'libvorbis', '-q:a', '4', f'{ROOT}/assets/audio/sfx/{name}.ogg'], check=True)
def clack(f, seed, d=.035): return mix((0, noise(.12, f * .7, f * 2.4, d, seed), 1), (0, np.sin(2 * np.pi * f * t(.12)) * np.exp(-t(.12) / d), .6))
def roll(f, seed, metal=0):
    r = np.random.default_rng(seed); at = np.cumsum(r.uniform(.035, .09, 9)); ps = []
    for i, a in enumerate(at):
        k = 1 - i * .085; ps.append((a, clack(f * r.uniform(.85, 1.2), seed + i), k))
        if metal: ps.append((a, bell(f * metal * r.uniform(.95, 1.05), .35, .7), k * .35))
    return mix(*ps)
def sounds():
    save('die_keep', mix((0, clack(900, 3), .5), (.02, bell(587, .5, .5), .7), (.09, bell(880, .55, .4), .5)), .5)
    save('echo_ring', mix((0, bell(587, 1.4), 1), (.09, bell(880, 1.3), .7), (.18, bell(1318, 1.2), .5)), .62)
    save('bell_toll', mix((0, bell(110, 3.4, .8), 1), (0, noise(.3, 60, 500, .07, 9), .5)), .75)
    save('chill', mix((0, noise(.5, 3500, 11000, .13, 4), .7), (.03, bell(2093, .5, .3), .4), (.08, bell(2637, .5, .3), .3)), .5)
    save('steam', mix((0, noise(1.0, 1200, 9000, .28, 5), 1), (0, noise(.4, 60, 300, .12, 6), .9)), .6)
    save('spared', mix(*[(i * .13, bell(f, 1.6, .5), .8) for i, f in enumerate([294, 440, 587, 740])]), .6)
    save('seed_grow', mix(*[(i * .07, bell(f, .6, .4), .6 + i * .1) for i, f in enumerate([330, 392, 494, 587, 659])]), .5)
    save('contract', mix((0, noise(.5, 1500, 6000, .11, 7), .8), (.33, noise(.2, 80, 900, .05, 8), 1)), .55)
    save('crit', mix((0, noise(.7, 40, 260, .16, 10), 1), (0, noise(.25, 1800, 8000, .05, 11), .5), (.03, bell(196, 1.0, .8), .6)), .75)
    save('dice_iron', roll(520, 20, 2.0), .62); save('dice_glass', roll(1900, 40, 1.0), .55); save('dice_stone', roll(330, 60), .7)

if __name__ == '__main__':
    what = sys.argv[1:] or ['sprites', 'relics', 'sounds']
    for w in what: globals()[w]()
