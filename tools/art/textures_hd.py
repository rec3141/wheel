"""Upper-ladder surfaces: humans at 256x256 (clean modern illustration), gods and finale
at 512x512 (high-resolution thangka: wet shading, fine gold line, brocade, jewels).
Walls keep the cornice-doubles-as-plinth layout: the top 20% of a wall texture also
shows at the foot of the wall (v runs 0..1.2)."""
from __future__ import annotations

import math

import numpy as np

from common import GOLD, GOLD_HI, INDIGO, LAC, M, WHITE, hx, mix, save, shade
from hd import Canvas, catmull, cloud_hd, flame_hd, lighten, spiral

H = hx
SS = 2


# ============================================================================ gods (512)

def lotus_medallion(c: Canvas, cx, cy, r, petal=None, tip=WHITE, centre=None, gold=GOLD):
    petal = petal or M["lotus_pink"]
    centre = centre or M["orpiment"]
    for ring, (rr, n, rot, col) in enumerate(((r, 8, math.pi / 8, mix(petal, M["vermilion"], 0.25)), (r * 0.78, 8, 0, petal))):
        for k in range(n):
            a = rot + k * 2 * math.pi / n
            ca, sa = math.cos(a), math.sin(a)
            base_w = rr * 0.36
            pts = [(cx + ca * rr * 0.25 - sa * base_w, cy + sa * rr * 0.25 + ca * base_w),
                   (cx + ca * rr * 0.75 - sa * base_w * 0.9, cy + sa * rr * 0.75 + ca * base_w * 0.9),
                   (cx + ca * rr, cy + sa * rr),
                   (cx + ca * rr * 0.75 + sa * base_w * 0.9, cy + sa * rr * 0.75 - ca * base_w * 0.9),
                   (cx + ca * rr * 0.25 + sa * base_w, cy + sa * rr * 0.25 - ca * base_w)]
            m = c.poly(pts, smooth=True, n=6)
            # petals shade from a deep base to a white tip (wet blend)
            c.paint(m, tip, shade=col, width=rr * 0.22, power=0.7)
            c.ink(m, LAC, 0.8)
            c.stroke([(cx + ca * rr * 0.35, cy + sa * rr * 0.35), (cx + ca * rr * 0.85, cy + sa * rr * 0.85)], gold, 0.6, clip=m)
    m = c.circle(cx, cy, r * 0.32)
    c.paint(m, M["yellow_pale"], shade=centre, width=r * 0.2)
    c.ink(m, LAC, 0.9)
    for k in range(10):
        a = k * 2 * math.pi / 10
        c.paint(c.circle(cx + math.cos(a) * r * 0.2, cy + math.sin(a) * r * 0.2, r * 0.045), GOLD_HI)
    jm = c.circle(cx, cy, r * 0.1)
    c.paint(jm, M["vermilion"], shade=M["cinnabar_deep"], width=r * 0.06, light=(-1, -1), light_c=WHITE)


def gold_scrollwork(c: Canvas, clip, x0, y0, x1, y1, step=40, w=0.9, col=GOLD, seed=0):
    """Fine gold tendril scrolls (ser ri) over a field."""
    rng = np.random.default_rng(seed)
    y = y0 + step / 2
    row = 0
    while y < y1:
        x = x0 + step / 2 + (step / 2 if row % 2 else 0)
        while x < x1:
            d = 1 if (row + int(x / step)) % 2 else -1
            r = step * 0.32
            c.stroke(spiral(x, y, r, 1.25, rng.uniform(0, 6.28), 36, d), col, w, smooth=False, clip=clip)
            c.stroke([(x + r * 0.7, y + r * 0.3), (x + step * 0.5, y + step * 0.05), (x + step * 0.8, y - r * 0.4)], col, w * 0.8,
                     smooth=True, clip=clip)
            c.paint(c.circle(x + step * 0.5, y + step * 0.05, w * 1.4) & clip, GOLD_HI)
            x += step
        y += step * 0.75
        row += 1


def pearl_string(c: Canvas, pts, r, gap=1.0, col=WHITE, shade_c=None):
    shade_c = shade_c or M["celadon"]
    dense = catmull(pts, False, 30)
    acc = 0.0
    last = dense[0]
    for p in dense[1:]:
        acc += math.hypot(p[0] - last[0], p[1] - last[1])
        last = p
        if acc >= 2 * r + gap:
            acc = 0
            m = c.circle(p[0], p[1], r)
            c.paint(m, col, shade=shade_c, width=r * 0.8, light=(-1, -1), light_c=WHITE)
            c.ink(m, M["smoke_dark"], 0.5)


def brocade_band_hd(c: Canvas, y0, y1, base, motif, edge=GOLD, period=48, ink=LAC):
    band = c.rect(-10, y0, c.w + 10, y1)
    c.paint(band, base, shade=shade(base, 0.7), width=(y1 - y0) * 0.35)
    for yy in (y0 + 1.5, y1 - 1.5):
        c.stroke([(-10, yy), (c.w + 10, yy)], edge, 1.6)
    c.stroke([(-10, y0), (c.w + 10, y0)], ink, 1.0)
    c.stroke([(-10, y1), (c.w + 10, y1)], ink, 1.0)
    cy = (y0 + y1) / 2
    r = (y1 - y0) / 2 - 5
    for i in range(int(c.w / period)):
        cx = i * period + period / 2
        m = c.ring(cx, cy, r - 1.4, r)
        c.put(m, motif)
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            pm = c.ellipse(cx + math.cos(a) * r * 0.45 - r * 0.28, cy + math.sin(a) * r * 0.45 - r * 0.28,
                           cx + math.cos(a) * r * 0.45 + r * 0.28, cy + math.sin(a) * r * 0.45 + r * 0.28)
            c.put(pm, motif)
        c.put(c.circle(cx, cy, r * 0.18), GOLD_HI)
        dx = cx + period / 2
        c.put(c.poly([(dx, cy - r * 0.5), (dx + r * 0.3, cy), (dx, cy + r * 0.5), (dx - r * 0.3, cy)]), motif)


def gods_wall():
    n = 512
    c = Canvas(n, n, SS, wrap=True, bg=H("#f8f4ea"))
    # field: white lime wall with a soft cool wet shade toward the pillars
    field = c.rect(-1, 96, n + 1, n + 1)
    c.paint(field, H("#fbf8f0"), shade=H("#e6ddcc"), width=120, power=0.9)
    # lapis brocade panel with gold scrollwork and a lotus medallion
    px0, py0, px1, py1 = 120, 150, 392, 412
    frame = c.rect(px0 - 14, py0 - 14, px1 + 14, py1 + 14)
    c.paint(frame, M["vermilion"], shade=M["cinnabar_deep"], width=10)
    c.ink(frame, LAC, 1.2)
    for i in range(18):    # roundels on the red brocade frame
        t = i / 18
        per = 2 * (px1 - px0 + py1 - py0)
        d = t * per
        if d < px1 - px0:
            x, y = px0 + d, py0 - 7
        elif d < (px1 - px0) + (py1 - py0):
            x, y = px1 + 7, py0 + d - (px1 - px0)
        elif d < 2 * (px1 - px0) + (py1 - py0):
            x, y = px1 - (d - (px1 - px0) - (py1 - py0)), py1 + 7
        else:
            x, y = px0 - 7, py1 - (d - 2 * (px1 - px0) - (py1 - py0))
        c.put(c.ring(x, y, 2.6, 4.0), GOLD_HI)
    panel = c.rect(px0, py0, px1, py1)
    c.paint(panel, H("#2a4fb0"), shade=H("#0e1f7a"), width=60, power=0.8)
    gold_scrollwork(c, panel, px0, py0, px1, py1, step=44, w=1.1, seed=3)
    c.ink(panel, GOLD, 2.0)
    c.stroke([(px0 + 6, py0 + 6), (px1 - 6, py0 + 6), (px1 - 6, py1 - 6), (px0 + 6, py1 - 6), (px0 + 6, py0 + 6)], GOLD_HI, 0.8)
    halo = c.circle(256, 281, 92)
    c.paint(halo, H("#3c7ad0"), shade=H("#1f3f9a"), width=40)
    c.ink(halo, GOLD, 1.6)
    for k in range(48):     # gold rays
        a = k * 2 * math.pi / 48
        c.stroke([(256 + math.cos(a) * 66, 281 + math.sin(a) * 66), (256 + math.cos(a) * 88, 281 + math.sin(a) * 88)], GOLD, 0.7)
    lotus_medallion(c, 256, 281, 70)
    # lotus-petal dado at the foot
    dado = c.rect(-1, 440, n + 1, n + 1)
    c.paint(dado, M["celadon"], shade=H("#7fa898"), width=30)
    for i in range(16):
        x0 = i * 32
        pts = [(x0 + 1, 511), (x0 + 2, 480), (x0 + 16, 450), (x0 + 30, 480), (x0 + 31, 511)]
        m = c.poly(pts, smooth=True, n=8)
        c.paint(m, WHITE, shade=M["lotus_pink"], width=14, power=0.7)
        c.ink(m, LAC, 1.0)
        c.stroke([(x0 + 16, 505), (x0 + 16, 462)], GOLD, 0.7, clip=m)
    c.stroke([(-5, 440), (n + 5, 440)], GOLD, 2.0)
    # vermilion pillar (straddles the tile seam), gold capital and base
    pill = c.rect(-26, 96, 26, n + 1)
    c.paint(pill, H("#d8402e"), shade=M["cinnabar_deep"], width=18, light=(-1, 0), light_c=M["orange_light"])
    c.ink(pill, LAC, 1.4)
    for y in (150, 300, 450):
        c.stroke([(-26, y), (26, y)], GOLD, 1.2)
    cap = c.rect(-34, 96, 34, 126)
    c.paint(cap, GOLD_HI, shade=M["ochre_gold_shadow"], width=10)
    c.ink(cap, LAC, 1.2)
    lotus_medallion(c, 0, 111, 12, petal=M["vermilion"])
    # cornice: gold roof tiles (rows of scallops), an eave beam with jewel ends, pearl garland
    roof = c.rect(-1, 0, n + 1, 62)
    c.paint(roof, M["gold"])
    for row in range(3):
        y = row * 20
        for i in range(17):
            x = i * 32 + (16 if row % 2 else 0)
            t = c.ellipse(x - 17, y - 8, x + 17, y + 24) & roof
            c.paint(t, GOLD_HI, shade=M["ochre_gold_shadow"], width=9)
            c.ink(t & ~c.rect(-1, -100, n + 1, y + 6), LAC, 1.0)
    beam = c.rect(-1, 62, n + 1, 90)
    c.paint(beam, H("#d8402e"), shade=M["cinnabar_deep"], width=8)
    c.ink(beam, LAC, 1.2)
    for i in range(16):
        x = i * 32 + 16
        jm = c.ellipse(x - 7, 69, x + 7, 83)
        c.paint(jm, M["azurite"] if i % 2 else M["malachite"], shade=INDIGO, width=5, light=(-1, -1), light_c=WHITE)
        c.ink(jm, GOLD, 1.2)
    pearl_string(c, [(-20, 92), (64, 100), (128, 92), (192, 100), (256, 92), (320, 100), (384, 92), (448, 100), (532, 92)], 2.6)
    return c.finish("RGB")


def gods_floor():
    n = 512
    c = Canvas(n, n, SS, wrap=True, bg=H("#f8f4ea"))
    for j in range(4):
        for i in range(4):
            x0, y0 = i * 128 + 5, j * 128 + 5
            m = c.rect(x0, y0, x0 + 118, y0 + 118)
            deep = (i + j) % 2 == 0
            c.paint(m, H("#4a7ad8") if deep else H("#6a95e0"), shade=H("#1f3f9a") if deep else H("#2a4fb0"), width=46, power=0.9)
            c.stroke([(x0 + 8, y0 + 8), (x0 + 110, y0 + 8), (x0 + 110, y0 + 110), (x0 + 8, y0 + 110), (x0 + 8, y0 + 8)], GOLD, 0.9)
            # a small gold quatrefoil at the centre of each tile
            cx, cy = x0 + 59, y0 + 59
            for k in range(4):
                a = k * math.pi / 2
                pm = c.circle(cx + math.cos(a) * 7, cy + math.sin(a) * 7, 6)
                c.paint(pm, GOLD_HI, shade=GOLD, width=3)
                c.ink(pm, M["ochre_gold_shadow"], 0.6)
            c.paint(c.circle(cx, cy, 3.5), M["vermilion"], shade=M["cinnabar_deep"], width=2)
            c.ink(m, INDIGO, 1.0)
    for j in range(4):
        for i in range(4):
            cx, cy = i * 128, j * 128
            for k in range(8):
                a = k * math.pi / 4
                pm = c.ellipse(cx + math.cos(a) * 9 - 5, cy + math.sin(a) * 9 - 5, cx + math.cos(a) * 9 + 5, cy + math.sin(a) * 9 + 5)
                c.paint(pm, GOLD_HI, shade=GOLD, width=3)
            jm = c.circle(cx, cy, 6)
            c.paint(jm, M["malachite"], shade=M["malachite_deep"], width=4, light=(-1, -1), light_c=WHITE)
            c.ink(jm, GOLD, 1.0)
    return c.finish("RGB")


def sky_base(c: Canvas, base, deep, seed, k=0.12):
    from common import tile_noise
    nz = tile_noise(np.random.default_rng(seed), n=c.W, cells=4)
    col = np.array(base, np.float32) / 255 * (1 - nz[..., None] * k) + np.array(deep, np.float32) / 255 * (nz[..., None] * k)
    c.rgb[:] = col
    c.a[:] = 1


def gods_ceil():
    n = 512
    c = Canvas(n, n, SS, wrap=True)
    sky_base(c, H("#a8c4ec"), H("#5a86cc"), 41, k=0.6)
    for (x, y, r, body, under, lobes) in ((120, 110, 34, WHITE, M["lotus_pink"], 4), (380, 330, 38, WHITE, M["celadon"], 5),
                                         (400, 90, 20, M["lotus_pink"], H("#c86a70"), 3), (110, 400, 24, WHITE, M["sky_pale"], 3),
                                         (260, 230, 16, WHITE, M["lotus_pink"], 3)):
        cloud_hd(c, x, y, r, body, under, ink=H("#3a64c0"), lobes=lobes)
    return c.finish("RGB")


def gods_door():
    n = 512
    c = Canvas(n, n, SS, wrap=True, bg=H("#f8f4ea"))
    c.paint(c.rect(-1, -1, n + 1, n + 1), H("#fbf8f0"), shade=H("#e6ddcc"), width=80)
    bands = [WHITE, M["orpiment"], M["vermilion"], M["malachite"], M["azurite"]]
    y = 8
    for i, col in enumerate(bands):
        inset = max(0, 110 - i * 26)
        m = c.rect(inset, y, n - 1 - inset, y + 20)
        c.paint(m, col, shade=shade(col, 0.6), width=8)
        c.ink(m, ink_c(col), 1.0)
        c.stroke([(inset + 4, y + 10), (n - 5 - inset, y + 10)], GOLD, 0.8)
        y += 22
    # dharma wheel on the topmost step
    wm = c.ring(256, 0, 0, 1)
    jtop = y + 4
    # jambs: stacked colour pilasters
    for x0 in (30, 402):
        for k, col in enumerate(bands):
            m = c.rect(x0 + k * 16, jtop, x0 + k * 16 + 15, n + 1)
            c.paint(m, col, shade=shade(col, 0.65), width=6)
            c.ink(m, ink_c(col), 0.8)
    # trefoil arch: deep lapis night with gold stars, pearl garlands across it
    arch = c.rect(112, jtop + 70, 400, n + 1) | c.ellipse(112, jtop, 400, jtop + 150) | c.ellipse(82, jtop + 50, 210, jtop + 150) | c.ellipse(302, jtop + 50, 430, jtop + 150)
    arch &= c.rect(82, jtop, 430, n + 1)
    c.paint(arch, H("#1f3f9a"), shade=H("#0b0f22"), width=70, power=0.7)
    c.ink(arch, GOLD, 2.4)
    rng = np.random.default_rng(5)
    for _ in range(26):
        x, yy = rng.uniform(130, 380), rng.uniform(jtop + 40, 500)
        c.put(c.circle(x, yy, 1.4) & arch, GOLD_HI)
    for k in range(4):
        x0 = 140 + k * 60
        pearl_string(c, [(x0, jtop + 70), (x0 + 30, jtop + 100), (x0 + 60, jtop + 70)], 3.2)
        c.stroke([(x0 + 30, jtop + 104), (x0 + 30, jtop + 124)], GOLD, 1.2)
        dm = c.ellipse(x0 + 25, jtop + 122, x0 + 35, jtop + 136)
        c.paint(dm, M["vermilion"], shade=M["cinnabar_deep"], width=3, light=(-1, -1))
        c.ink(dm, GOLD, 1)
    lotus_medallion(c, 256, 40, 22, petal=M["orpiment"])
    return c.finish("RGB")


def ink_c(col):
    from common import ink_for
    return ink_for(col)


# ============================================================================ finale (512)

def finale_wall():
    n = 512
    sand, sand_l, sand_d = H("#b07a50"), H("#d0a878"), H("#6b4630")
    c = Canvas(n, n, SS, wrap=True, bg=sand)
    rng = np.random.default_rng(9)
    for row in range(5):
        y0 = 100 + row * 82
        off = (row % 2) * 64
        for i in range(5):
            x0 = i * 128 + off - 64
            col = mix(sand, sand_l, rng.uniform(0.1, 0.6))
            m = c.rect(x0 + 2, y0 + 2, x0 + 126, y0 + 80)
            c.paint(m, col, shade=mix(col, sand_d, 0.6), width=14, light=(-1, -1), light_c=H("#f0d8a8"))
            c.stipple(m, mix(col, sand_d, 0.3), 0.04, seed=row * 10 + i)
            c.ink(m, LAC, 1.0)
    # niche with a lit butter lamp; the warm light pools inside
    niche = c.rect(186, 230, 326, 430) | c.ellipse(186, 160, 326, 300)
    c.paint(niche, H("#5a3420"), shade=H("#2a1810"), width=40)
    glow = c.circle(256, 380, 70) & niche
    c.paint(glow, H("#a8683a"), shade=H("#5a3420"), width=60, power=0.6, alpha=0.8)
    c.ink(niche, LAC, 2.0)
    for i, inset in enumerate((10, 20)):
        c.stroke(catmull([(186 - inset, 432), (186 - inset, 230), (256, 160 - inset), (326 + inset, 230), (326 + inset, 432)], False, 10),
                 sand_l if i == 0 else sand_d, 3.0)
    cup = c.poly([(226, 400), (286, 400), (276, 420), (236, 420)])
    c.paint(cup, GOLD_HI, shade=M["ochre_gold_shadow"], width=8)
    c.ink(cup, LAC, 1)
    c.paint(c.rect(250, 420, 262, 432), GOLD, shade=M["ochre_gold_shadow"], width=3)
    flame_hd(c, 256, 400, 18, 46, 1)
    # stepped cornice with dentils
    for i, (col, y0, y1) in enumerate(((sand_d, 0, 30), (sand_l, 30, 60), (sand, 60, 96))):
        m = c.rect(-1, y0, n + 1, y1)
        c.paint(m, col, shade=mix(col, sand_d, 0.5), width=8)
        c.ink(m, LAC, 1.0)
    for x in range(0, n, 32):
        dm = c.rect(x + 6, 36, x + 22, 54)
        c.paint(dm, sand_d, shade=H("#3a2a20"), width=5)
    for x in range(0, n, 64):
        lm = c.circle(x + 32, 78, 8)
        c.paint(lm, sand_l, shade=sand_d, width=5)
        c.ink(lm, LAC, 0.8)
    return c.finish("RGB")


def heart_leaf(c, x, y, s, ang, col, dark, vein=GOLD, clip=None):
    ca, sa = math.cos(ang), math.sin(ang)
    loc = [(-0.55, -0.5), (-0.3, -0.75), (0, -0.55), (0.3, -0.75), (0.55, -0.5), (0.35, 0.1), (0.05, 0.7), (0, 1.25), (-0.05, 0.7), (-0.35, 0.1)]
    pts = [(x + (px * ca - py * sa) * s, y + (px * sa + py * ca) * s) for px, py in loc]
    m = c.poly(pts, smooth=True, n=6)
    if clip is not None:
        m &= clip
    c.paint(m, col, shade=dark, width=s * 0.4)
    c.ink(m, INDIGO, max(0.6, s * 0.05))
    c.stroke([(x + (0 * ca + 0.5 * sa) * s, y + (0 * sa - 0.5 * ca) * s), (x - (1.0 * sa) * s, y + (1.0 * ca) * s)], vein, max(0.5, s * 0.05), clip=m)
    for k in (-1, 1):
        c.stroke([(x - 0.1 * sa * s, y + 0.1 * ca * s), (x + (k * 0.35 * ca - 0.35 * sa) * s, y + (k * 0.35 * sa + (-0.25) * ca) * s)],
                 vein, max(0.4, s * 0.035), clip=m)
    return m


def finale_ceil():
    n = 512
    c = Canvas(n, n, SS, wrap=True)
    sky_base(c, H("#141838"), H("#06071a"), 77, k=0.8)
    rng = np.random.default_rng(12)
    for _ in range(30):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        c.paint(c.circle(x, y, rng.uniform(0.6, 1.4)), WHITE)
    for _ in range(70):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        g = rng.random()
        col = M["malachite"] if g < 0.5 else (M["malachite_light"] if g < 0.75 else H("#2e7a50"))
        heart_leaf(c, x, y, rng.uniform(16, 26), rng.uniform(-0.6, 0.6), col, M["malachite_deep"])
    return c.finish("RGB")


def finale_floor():
    n = 512
    c = Canvas(n, n, SS, wrap=True)
    sky_base(c, H("#5a3c28"), H("#3a2a20"), 5, k=0.7)
    rng = np.random.default_rng(13)
    for _ in range(160):     # grains and pebbles
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        r = rng.uniform(1, 3.5)
        m = c.circle(x, y, r)
        col = mix(H("#8a6448"), H("#c8a070"), rng.random())
        c.paint(m, col, shade=H("#3a2a20"), width=r * 0.7)
    for _ in range(60):      # grass blades
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        for k in (-1, 0, 1):
            c.stroke([(x, y), (x + k * 4, y - 9), (x + k * 6, y - 14)], M["malachite_deep"], 1.2, smooth=True)
    for _ in range(18):      # fallen bodhi leaves
        heart_leaf(c, rng.uniform(0, n), rng.uniform(0, n), rng.uniform(10, 15), rng.uniform(0, 6.28),
                   [M["malachite"], H("#c8962e"), H("#a8714a")][int(rng.integers(0, 3))], M["umber"])
    return c.finish("RGB")


# ============================================================================ humans (256, modern illustration)

def flat(c, m, col, line=None, w=1.4, shade_k=0.88, width=10):
    """Modern flat style: one clean colour, a gentle soft-shade band, crisp outline."""
    c.paint(m, col, shade=shade(col, shade_k), width=width)
    if line is not None:
        c.ink(m, line, w)
    return m


HL = H("#3a2420")   # warm dark outline for the human realm


def humans_wall():
    n = 256
    c = Canvas(n, n, SS, wrap=True, bg=H("#f4efe4"))
    wall = c.rect(-1, 50, n + 1, n + 1)
    c.paint(wall, H("#f6f1e6"), shade=H("#e4dccb"), width=90, power=0.7)
    c.stipple(wall, H("#e8e0d0"), 0.05, seed=3)
    # trapezoid black window frame, wider at the bottom; glass with a reflection
    fr = c.poly([(86, 104), (170, 104), (182, 214), (74, 214)])
    flat(c, fr, H("#1e1a1e"), None)
    win = c.rect(98, 116, 158, 196)
    c.gradient(win, [H("#9cc0e8"), H("#3c6aa8")], axis=1, lo=116, hi=196)
    c.stroke([(108, 190), (148, 122)], H("#cfe2f6"), 3)
    c.stroke([(128, 116), (128, 196)], H("#6b4630"), 2.4)
    c.stroke([(98, 156), (158, 156)], H("#6b4630"), 2.4)
    c.ink(win, H("#6b4630"), 2.4)
    # lintel: red beam with a row of little blue, green and red beam ends
    lin = c.rect(78, 90, 178, 102)
    flat(c, lin, H("#9a3a2e"), HL, 1.2)
    for i in range(9):
        col = (M["azurite"], M["malachite"], M["vermilion"])[i % 3]
        flat(c, c.rect(80 + i * 11, 80, 87 + i * 11, 88), col, HL, 1.0, width=3)
    # short white curtain (shambu) fluttering under the lintel
    cur = c.poly([(84, 102), (172, 102), (170, 110), (150, 108), (128, 112), (106, 108), (86, 110)], smooth=False)
    flat(c, cur, WHITE, H("#b0a898"), 0.8, width=4)
    # kemar parapet: red-ochre band of brushwood with brass medallions, white rim
    par = c.rect(-1, 0, n + 1, 46)
    c.paint(par, H("#8a2f28"), shade=H("#5a1e1a"), width=14)
    c.stipple(par, H("#6e2620"), 0.22, seed=8)
    for i in range(4):
        mm = c.circle(i * 64 + 32, 23, 9)
        c.paint(mm, H("#e8c060"), shade=H("#a8782a"), width=6, light=(-1, -1))
        c.ink(mm, HL, 1.2)
    c.stroke([(-1, 1.5), (n + 1, 1.5)], WHITE, 3)
    c.stroke([(-1, 46), (n + 1, 46)], HL, 1.6)
    return c.finish("RGB")


def humans_floor():
    n = 256
    c = Canvas(n, n, SS, wrap=True, bg=H("#7a6450"))
    rng = np.random.default_rng(21)
    y = 0
    for h in (60, 68, 64, 64):
        x = rng.uniform(0, 40)
        while x < n + 40:
            w = rng.uniform(50, 90)
            col = mix(H("#d8ccb8"), [H("#c8b090"), H("#b8c0c8"), H("#e0d8c8")][int(rng.integers(0, 3))], rng.uniform(0.2, 0.7))
            m = c.rect(x + 2, y + 2, x + w - 2, y + h - 2)
            c.paint(m, col, shade=mix(col, H("#7a6450"), 0.45), width=10, light=(-1, -1), light_c=WHITE)
            c.ink(m, H("#6a5442"), 1.0)
            x += w
        y += h
    return c.finish("RGB")


def humans_ceil():
    n = 256
    c = Canvas(n, n, SS, wrap=True)
    sky_base(c, H("#3a78c8"), H("#2a5aa8"), 31, k=0.7)
    for (x, y, r) in ((60, 60, 18), (190, 170, 22), (200, 40, 10)):
        cm = c.circle(x, y, r) | c.circle(x - r, y + r * 0.3, r * 0.75) | c.circle(x + r, y + r * 0.35, r * 0.7) | c.circle(x + r * 0.4, y - r * 0.4, r * 0.7)
        c.paint(cm, WHITE, shade=H("#c8daf0"), width=r * 0.8, power=0.8)
    return c.finish("RGB")


def humans_door():
    n = 256
    c = Canvas(n, n, SS, wrap=True, bg=H("#f4efe4"))
    c.paint(c.rect(-1, -1, n + 1, n + 1), H("#f6f1e6"), shade=H("#e4dccb"), width=60)
    for i in range(20):
        col = (M["azurite"], M["malachite"], M["vermilion"], WHITE)[i % 4]
        flat(c, c.rect(i * 13 + 1, 14, i * 13 + 10, 26), col, HL, 1.0, width=3)
    flat(c, c.rect(-1, 30, n + 1, 44), H("#9a3a2e"), HL, 1.2)
    fr = c.poly([(36, 48), (220, 48), (240, 256), (16, 256)])
    flat(c, fr, H("#1e1a1e"), None)
    door = c.rect(56, 62, 200, 257)
    c.paint(door, H("#a8382c"), shade=H("#6e2018"), width=30, power=0.8)
    for x in range(56, 200, 18):
        c.stroke([(x, 62), (x, 256)], H("#8a2a20"), 1.4)
    for yb in (100, 210):
        strap = c.rect(56, yb, 200, yb + 8)
        flat(c, strap, H("#2a2a30"), None, width=3)
        for x in range(64, 200, 16):
            c.paint(c.circle(x, yb + 4, 2.4), H("#e8c060"), shade=H("#a8782a"), width=1.5)
    ring = c.ring(128, 154, 9, 13)
    c.paint(ring, H("#e8c060"), shade=H("#a8782a"), width=2)
    c.ink(door, HL, 1.6)
    return c.finish("RGB")


SETS = {
    "gods": {"wall": gods_wall, "floor": gods_floor, "ceil": gods_ceil, "door": gods_door},
    "finale": {"wall": finale_wall, "floor": finale_floor, "ceil": finale_ceil},
    "humans": {"wall": humans_wall, "floor": humans_floor, "ceil": humans_ceil, "door": humans_door},
}


def build(only=None):
    out = []
    for s, parts in SETS.items():
        if only and s not in only:
            continue
        done = {}
        for part, fn in parts.items():
            im = fn()
            done[part] = im
            out.append(save(im, f"textures/{s}/{part}.png"))
        if s == "finale":   # the secret door is unmarked: identical to the wall
            out.append(save(done["wall"], "textures/finale/door.png"))
    return out


if __name__ == "__main__":
    import sys
    import time
    t = time.time()
    for p in build(sys.argv[1:] or None):
        print(p, p.stat().st_size // 1024, "KB")
    print(f"{time.time() - t:.1f}s")
