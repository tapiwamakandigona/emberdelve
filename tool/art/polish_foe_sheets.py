"""Cleans and lights the foe sheets in place. Run once per new sheet:

    python3 tool/art/polish_foe_sheets.py [id ...]

1. Drops stray slivers: loose pixels at a frame's side edge that belong to the
   neighbouring frame's wrapped stride, never to the body.
2. Lights each body from its room: a one-art-pixel rim along the top and the
   back, ember above the kiln floor and tide-green below it, and a lift for the
   darkest bodies so they stay readable on a dark stage.
"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / 'assets/images'
DEEP = {'bell_mites', 'drowned_sentinel', 'tithe_eel', 'glass_cantor', 'the_unpaid',
        'silt_walker', 'the_weighmaster', 'weighmaster', 'ysmere', 'first_ember'}

def parts(mask):
    """4-connected components of a small boolean grid, largest first."""
    left, out = mask.copy(), []
    while left.any():
        seed = tuple(np.argwhere(left)[0]); stack = [seed]; left[seed] = False; cells = []
        while stack:
            y, x = stack.pop(); cells.append((y, x))
            for ny, nx in ((y+1, x), (y-1, x), (y, x+1), (y, x-1)):
                if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and left[ny, nx]:
                    left[ny, nx] = False; stack.append((ny, nx))
        out.append(cells)
    return sorted(out, key=len, reverse=True)

def heal(cell, s):
    """Close the slit the stride cut left down the middle of some frames."""
    g = cell[::s, ::s]; mid = g.shape[1] // 2
    for y in range(g.shape[0] // 3, g.shape[0]):
        solid = g[y, :, 3] > 40
        for x in range(mid - 4, mid + 4):
            if solid[x] or not solid[x - 1]: continue
            for w in range(1, 4):
                if solid[x + w]:
                    for i in range(w):
                        src = g[y, x - 1 if i < w / 2 else x + w].copy()
                        cell[y*s:y*s+s, (x+i)*s:(x+i)*s+s] = src
                    break
                
def polish(entry):
    path = ROOT / 'enemies' / f"{entry['id']}.png"
    a = np.array(Image.open(path).convert('RGBA'))
    w, h, s = entry['frame_w'], entry['frame_h'], max(1, int(entry.get('scale', 1)))
    rim = np.array([110, 226, 205] if entry['id'] in DEEP else [255, 158, 78], float)
    solid = a[..., 3] > 40
    lum = (a[..., :3] @ [.299, .587, .114])[solid].mean()
    lift = min(1.0, max(.72, .72 + (lum - 24) / 100)) if lum < 52 else 1.0
    slivers = 0
    for row in entry['rows']:
        for f in range(row['frames']):
            y0, x0 = row['row'] * h, f * w
            cell = a[y0:y0+h, x0:x0+w]
            small = cell[::s, ::s, 3] > 40
            comps = parts(small)
            body = len(comps[0]) if comps else 0
            for c in comps[1:]:
                xs = [x for _, x in c]
                if len(c) < body * .06 and (min(xs) <= 1 or max(xs) >= small.shape[1] - 2):
                    slivers += 1
                    for y, x in c: cell[y*s:y*s+s, x*s:x*s+s] = 0
            if row['state'] == 'run': heal(cell, s)
            small = np.pad(cell[::s, ::s, 3] > 40, 1)
            core = small[1:-1, 1:-1]
            top = core & ~small[:-2, 1:-1]
            # Only real silhouette: a thin gap inside the body gets no light.
            near = np.zeros_like(core)
            for d in range(2, 6): near[:, d:] |= core[:, :-d]
            back = core & ~small[1:-1, :-2] & ~top & ~near
            k = np.where(top, .52, np.where(back, .30, 0.0))
            k = np.kron(k, np.ones((s, s)))[:h, :w, None]
            rgb = 255 * (cell[..., :3] / 255.0) ** lift
            cell[..., :3] = np.clip(rgb * (1 - k) + rim * k, 0, 255).astype('uint8')
    Image.fromarray(a).save(path, optimize=True)
    return slivers, lum

if __name__ == '__main__':
    meta = json.loads((ROOT / 'sprite_meta.json').read_text())
    want = set(sys.argv[1:]); hit = 0
    for e in meta['enemies']:
        if want and e['id'] not in want: continue
        n, lum = polish(e); hit += n > 0
        print(f"{e['id']:20} slivers {n}  brightness {lum:.0f}")
    print(hit, 'sheets had slivers')
