"""Turns a drawn pose strip into a foe's attack sheet.

    python3 tool/art/build_strike_sheets.py <folder of strips> [id ...]

A strip is one PNG per foe with three poses in a row, facing right, on
transparency: the idle pose as a reference, the wind-up, the strike. The idle
pose in the strip is compared with the foe's real idle frame, which gives the
scale and the colour match. Output: assets/images/enemies/strike/<id>.png with
two frames, and a "strike" entry in sprite_meta.json. The frame is the idle
frame plus `pad_x` art pixels each side and `pad_top` above, so a raised club
or a long lunge never gets cut.
"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / 'assets/images'
SOLID = 110

def box(alpha):
    ys, xs = np.where(alpha > SOLID)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1

def split(strip):
    """Three poses, found as islands of ink and shared out by the two emptiest gaps."""
    col = (np.array(strip)[..., 3] > SOLID).sum(0); W = len(col); cuts = []
    for c in (W / 3, 2 * W / 3):
        near = np.arange(int(c - W * .13), int(c + W * .13))
        soft = np.convolve(col, np.ones(9) / 9, 'same')[near]
        cuts.append(int(near[np.argmin(soft * 10 + abs(near - c) * .02)]))
    edge = [0, *cuts, W]
    return [strip.crop((edge[i], 0, edge[i + 1], strip.height)) for i in range(3)], [int(col[c]) for c in cuts]

def shrink(pose, scale):
    """To art pixels: average with premultiplied alpha, then hard edges."""
    a = np.array(pose, float); a[..., :3] *= a[..., 3:] / 255
    size = (max(1, round(pose.width * scale)), max(1, round(pose.height * scale)))
    chans = [np.array(Image.fromarray(a[..., i].astype('float32'), 'F').resize(size, Image.BOX)) for i in range(4)]
    alpha = chans[3]
    rgb = np.stack(chans[:3], -1) / np.maximum(alpha, 1)[..., None] * 255
    # The average is a little soft; the sheets are crisp.
    soft = np.array(Image.fromarray(np.clip(rgb, 0, 255).astype('uint8')).resize(size, Image.BOX), float)
    pad = np.pad(soft, ((1, 1), (1, 1), (0, 0)), 'edge')
    blur = (pad[:-2, 1:-1] + pad[2:, 1:-1] + pad[1:-1, :-2] + pad[1:-1, 2:]) / 4
    rgb = np.clip(rgb + (rgb - blur) * .35, 0, 255)
    return np.dstack([rgb, np.where(alpha > SOLID, 255, 0)]).astype('uint8')

def curve(src, dst):
    """Per channel, the tone curve that turns the strip's idle into the real one."""
    q = np.linspace(0, 100, 33)
    return [(np.percentile(src[..., c][src[..., 3] > 0], q) + np.arange(33) * 1e-3,
             np.percentile(dst[..., c][dst[..., 3] > 40], q)) for c in range(3)]

def feet(a):
    """Middle of whatever stands on the floor: the lowest sixth of the body."""
    x0, y0, x1, y1 = box(a[..., 3]); band = a[int(y1 - (y1 - y0) / 6):y1, :, 3] > SOLID
    xs = np.where(band)[1]; return (xs.min() + xs.max() + 1) / 2

def build(entry, strips):
    s, w, h = max(1, int(entry.get('scale', 1))), entry['frame_w'], entry['frame_h']
    idle = np.array(Image.open(ROOT / 'enemies' / f"{entry['id']}.png").convert('RGBA'))[:h:s, :w:s]
    poses, touch = split(Image.open(strips / f"{entry['id']}.png").convert('RGBA'))
    raw = [box(np.array(p)[..., 3]) for p in poses]; ix0, iy0, ix1, iy1 = box(idle[..., 3])
    r0 = raw[0]
    scale = ((iy1 - iy0) / (r0[3] - r0[1]) + (ix1 - ix0) / (r0[2] - r0[0])) / 2
    small = [shrink(p.crop(r), scale) for p, r in zip(poses, raw)]
    tone = curve(small[0], idle)
    H, W = idle.shape[:2]; placed = []
    for i in (1, 2):
        a = small[i]
        for c in range(3): a[..., c] = np.interp(a[..., c], *tone[c])
        up = max(0, round((r0[3] - raw[i][3]) * scale))   # a leap keeps its air
        up = min(up, H // 6)
        x = round(feet(idle) - feet(a)); y = iy1 - up - a.shape[0]
        placed.append((a, x, y))
    # The strike may not slide behind the idle body: it reaches forward.
    pad_x = max(0, *(-x for _, x, _ in placed), *(x + a.shape[1] - W for a, x, _ in placed)) + 1
    pad_top = max(0, *(-y for _, _, y in placed)) + 1
    fw, fh = W + 2 * pad_x, H + pad_top
    sheet = np.zeros((fh, fw * 2, 4), 'uint8')
    for f, (a, x, y) in enumerate(placed):
        sheet[y + pad_top:y + pad_top + a.shape[0], f * fw + x + pad_x:f * fw + x + pad_x + a.shape[1]] = a
    out = ROOT / 'enemies/strike'; out.mkdir(exist_ok=True)
    # One sheet pixel per art pixel: the painter scales it up with hard edges.
    Image.fromarray(sheet).save(out / f"{entry['id']}.png", optimize=True)
    # How far the strike reaches past the middle of the idle frame.
    a, x, _ = placed[1]
    entry['strike'] = {'pad_x': int(pad_x), 'pad_top': int(pad_top), 'front': int(x + a.shape[1] - W // 2)}
    return touch, scale, (small[0].shape[1], small[0].shape[0]), (ix1 - ix0, iy1 - iy0)

if __name__ == '__main__':
    path = ROOT / 'sprite_meta.json'; meta = json.loads(path.read_text())
    strips, want = Path(sys.argv[1]), set(sys.argv[2:])
    for e in meta['enemies']:
        if (want and e['id'] not in want) or not (strips / f"{e['id']}.png").exists(): continue
        touch, scale, got, real = build(e, strips)
        flag = '  <- poses touch' if max(touch) else ''
        print(f"{e['id']:20} scale {scale:.3f} ref {got} idle {real} pad {e['strike']['pad_x']},{e['strike']['pad_top']}{flag}")
    path.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + '\n', newline='\r\n')
