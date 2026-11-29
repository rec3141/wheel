"""Thangka motifs for 64x64 tileable surfaces: flame tongues, ruyi clouds,
brocade bands, lotus friezes, stepped mandala gates, blue-green mountains."""
from __future__ import annotations

import math

import numpy as np

from common import GOLD, GOLD_HI, INDIGO, LAC, M, Tile, mix, shade


def tongue_pts(x0, yb, w, h, curl, steps=12):
    """A flame tongue rising from (x0, yb): wide round base, leaning body, tip hooked back."""
    left, right = [], []
    for i in range(steps + 1):
        s = i / steps
        # the centre line leans one way then hooks back near the tip
        cx = x0 + curl * w * (0.55 * math.sin(s * math.pi * 0.9) - 0.35 * s ** 3)
        half = w * 0.5 * math.sqrt(max(0.0, 1 - s)) * (1 - 0.35 * s)
        y = yb - h * s
        left.append((cx - half, y))
        right.append((cx + half, y))
    tip = (x0 - curl * w * 0.25, yb - h * 1.02)
    return left + [tip] + right[::-1]


def flame(t: Tile, x0, yb, w, h, curl=1, cols=None, ink=LAC):
    """Three nested tongues (red, orange, yellow) scaled about the base point."""
    cols = cols or (M["cinnabar_deep"], M["minium_orange"], M["orpiment"])
    pts = tongue_pts(x0, yb, w, h, curl)

    def scaled(k, kh):
        return [(x0 + (x - x0) * k, yb + (y - yb) * kh) for x, y in pts]
    t.poly(pts, fill=cols[0], outline=ink)
    t.poly(scaled(0.6, 0.7), fill=cols[1])
    if len(cols) > 2 and w > 5:
        t.poly(scaled(0.3, 0.42), fill=cols[2])


def flame_row(t: Tile, yb, h, rng, n=6, w=None, cols=None, ink=LAC, jitter=0.25):
    w = w or 64 / n * 1.35
    for i in range(n):
        x = (i + 0.5) * 64 / n + rng.uniform(-2, 2)
        hh = h * (1 + rng.uniform(-jitter, jitter))
        curl = 1 if i % 2 == 0 else -1
        flame(t, x, yb, w, hh, curl, cols, ink)


def cloud(t: Tile, cx, cy, r, body, under, ink=None, lobes=3):
    """Ruyi cloud: overlapping lobes on a scalloped under-contour, one spiral curl."""
    ink = ink or under
    offs = [(-r * 0.95, r * 0.25), (0, -r * 0.3), (r * 0.95, r * 0.25)]
    if lobes == 4:
        offs = [(-r * 1.4, r * 0.3), (-r * 0.5, -r * 0.3), (r * 0.5, -r * 0.3), (r * 1.4, r * 0.3)]
    for ox, oy in offs:
        t.ellipse(cx + ox - r - 1, cy + oy - r - 1, cx + ox + r + 1, cy + oy + r + 1, fill=ink)
    for ox, oy in offs:
        t.ellipse(cx + ox - r, cy + oy - r, cx + ox + r, cy + oy + r, fill=under)
    for ox, oy in offs:
        t.ellipse(cx + ox - r + 1, cy + oy - r, cx + ox + r - 1, cy + oy + r - 2, fill=body)
    # spiral curl in the upper lobe(s): the ruyi head
    for ox, oy in offs[1:-1]:
        rr = r * 0.5
        t.arc((cx + ox - rr, cy + oy - rr, cx + ox + rr, cy + oy + rr), 90, 400, fill=under)
        t.px(int(cx + ox), int(cy + oy), under)


def band_lines(t: Tile, y0, y1, base, edge=GOLD, ink=INDIGO):
    t.rect(-64, y0, 128, y1, fill=base)
    t.line([(-64, y0), (128, y0)], fill=ink)
    t.line([(-64, y1), (128, y1)], fill=ink)
    if y1 - y0 > 5:
        t.line([(-64, y0 + 1), (128, y0 + 1)], fill=edge)
        t.line([(-64, y1 - 1), (128, y1 - 1)], fill=edge)


def brocade_band(t: Tile, y0, y1, base, motif, ink=INDIGO, period=16, edge=GOLD):
    """Silk band with a repeated roundel (four-petal flower in a ring)."""
    band_lines(t, y0, y1, base, edge, ink)
    cy = (y0 + y1) / 2
    r = max(2, (y1 - y0) / 2 - 2.5)
    for i in range(64 // period):
        cx = i * period + period / 2
        t.ellipse(cx - r, cy - r, cx + r, cy + r, outline=motif)
        t.px(int(cx), int(cy), motif)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            t.px(int(cx + dx * (r - 1.5)), int(cy + dy * (r - 1.5)), motif)
        # small diamond between roundels
        x2 = cx + period / 2
        t.px(int(x2), int(cy), motif)


def lotus_frieze(t: Tile, yb, h, petal, tip, ink, n=8, base=None):
    """A row of upright lotus petals (pointed arches) sitting on y=yb."""
    w = 64 / n
    if base is not None:
        t.rect(-64, yb - h, 128, yb, fill=base)
    for i in range(n):
        x0 = i * w
        cx = x0 + w / 2
        pts = [(x0, yb)]
        for k in range(9):
            a = math.pi * k / 8
            pts.append((cx - math.cos(a) * w / 2, yb - math.sin(a) * h * 0.75 - (h * 0.25 if k == 4 else 0)))
        pts.append((x0 + w, yb))
        t.poly(pts, fill=petal, outline=ink)
        t.poly([(cx - w * 0.2, yb - h * 0.45), (cx, yb - h * 0.95), (cx + w * 0.2, yb - h * 0.45)], fill=tip)


def mountains(t: Tile, yb, rng, cols, ink=INDIGO, n=3, hmin=14, hmax=26):
    """Blue-green (qinglu) hills: rounded humps, dark tops, light bases, outlined."""
    dark, mid, light = cols
    for i in range(n):
        cx = (i + 0.5) * 64 / n + rng.uniform(-4, 4)
        w = 64 / n * rng.uniform(1.1, 1.5)
        h = rng.uniform(hmin, hmax)
        pts = []
        for k in range(17):
            s = k / 16
            x = cx - w / 2 + w * s
            y = yb - h * (math.sin(math.pi * s) ** 0.7)
            pts.append((x, y))
        pts += [(cx + w / 2, yb + 1), (cx - w / 2, yb + 1)]
        t.poly(pts, fill=light, outline=ink)
        # darker cap band following the top contour (malachite over azurite)
        cap = [(x, y) for x, y in pts[:17]] + [(x, y + 3 + h * 0.15) for x, y in pts[:17][::-1]]
        t.poly(cap, fill=dark)
        t.line(pts[:17], fill=ink)
        mid_pts = [(x, y + 3 + h * 0.15) for x, y in pts[2:15]]
        t.line(mid_pts, fill=mid)


def stepped_gate(t: Tile, bands, arch_col, garland, ink=INDIGO, frame=None):
    """Mandala T-gate for a door: stacked coloured steps over a dark lobed arch."""
    if frame is not None:
        t.rect(0, 0, 63, 63, fill=frame)
    # stepped lintel bands: each step is a little wider than the one above
    y = 2
    for i, c in enumerate(bands):
        inset = max(0, 14 - i * 3)
        t.rect(inset, y, 63 - inset, y + 2, fill=c)
        y += 3
    t.line([(0, y), (63, y)], fill=ink)
    # jambs
    jtop = y + 1
    t.rect(4, jtop, 13, 63, fill=bands[-1])
    t.rect(50, jtop, 59, 63, fill=bands[-1])
    for xx in (4, 13, 50, 59):
        t.line([(xx, jtop), (xx, 63)], fill=ink)
    for k, c in enumerate(bands[:4]):
        t.line([(6 + k * 2, jtop + 1), (6 + k * 2, 63)], fill=c)
        t.line([(57 - k * 2, jtop + 1), (57 - k * 2, 63)], fill=c)
    # dark lobed (trefoil) arch opening
    t.rect(14, jtop + 8, 49, 63, fill=arch_col)
    t.ellipse(14, jtop, 49, jtop + 18, fill=arch_col)
    t.ellipse(10, jtop + 6, 26, jtop + 18, fill=arch_col)
    t.ellipse(37, jtop + 6, 53, jtop + 18, fill=arch_col)
    t.rect(14, jtop + 12, 49, 63, fill=arch_col)
    t.line([(14, jtop + 12), (14, 63)], fill=ink)
    t.line([(49, jtop + 12), (49, 63)], fill=ink)
    t.arc((14, jtop, 49, jtop + 18), 180, 360, fill=garland)
    # hanging jewelled garlands: a scalloped gold line with short drops
    cy = jtop + 10
    for k in range(4):
        x0 = 17 + k * 8
        t.arc((x0, cy - 3, x0 + 8, cy + 3), 0, 180, fill=garland)
        t.px(x0 + 4, cy + 4, garland)
        t.px(x0 + 4, cy + 5, GOLD_HI)


def rivets(t: Tile, pts, c=GOLD, hi=GOLD_HI, ink=INDIGO):
    for x, y in pts:
        t.rect(x - 1, y - 1, x + 1, y + 1, fill=c, outline=ink)
        t.px(x - 1, y - 1, hi)


def gold_scroll(t: Tile, cx, cy, r, c=GOLD, flip=False):
    """Small gold tendril scroll (ser ri) for brocade grounds."""
    a0, a1 = (180, 450) if not flip else (0, 270)
    t.arc((cx - r, cy - r, cx + r, cy + r), a0, a1, fill=c)
    t.arc((cx - r / 2, cy - r / 2, cx + r / 2, cy + r / 2), a0 + 180, a1 + 180, fill=c)


def stipple(t: Tile, field: np.ndarray, col, ox=0, oy=0):
    """Paint `col` where an ordered-dither of `field` (0..1) is on."""
    from common import dither_mask
    a = t.arr()
    m = dither_mask(field, ox, oy)
    a[m] = col
    t.set_arr(a)


def edge_band(t: Tile, mask: np.ndarray, col, k=2, side=(0, 1)):
    """Darken a k-px band on one side of each region in mask (dang shading)."""
    a = t.arr()
    sh = np.zeros_like(mask)
    for i in range(1, k + 1):
        moved = np.roll(mask, (-side[1] * i, -side[0] * i), axis=(0, 1))
        sh |= mask & ~moved
    a[sh] = col
    t.set_arr(a)
