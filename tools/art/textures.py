"""64x64 tileable surface textures: assets/textures/<set>/{wall,floor,ceil,door}.png.

Walls are mapped 2 m wide by 2.4 m tall with v running 0..1.2, so the top ~13
rows of every wall and door texture also show at the base of the wall. Walls
are composed for that: rows 0-11 are a cornice band that doubles as a plinth.
"""
from __future__ import annotations

import math

import numpy as np

from common import GOLD, GOLD_HI, INDIGO, LAC, BLACK, WHITE, M, Tile, hx, mix, save, shade, tile_noise, dither_mask
from motifs import (band_lines, brocade_band, cloud, edge_band, flame, flame_row, gold_scroll,
                    lotus_frieze, mountains, rivets, stepped_gate, stipple)

H = hx


def voronoi(rng, n_pts, n=64, jitter_aspect=1.0):
    """Tileable Voronoi: returns (label map, second-distance minus first-distance)."""
    pts = rng.random((n_pts, 2)) * n
    ys, xs = np.mgrid[0:n, 0:n].astype(float)
    best = np.full((n, n), 1e9); second = np.full((n, n), 1e9); lab = np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xs - px); dx = np.minimum(dx, n - dx)
        dy = np.abs(ys - py); dy = np.minimum(dy, n - dy)
        d = np.sqrt(dx * dx + (dy * jitter_aspect) ** 2)
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        lab = np.where(closer, i, lab)
        best = np.where(closer, d, best)
    return lab, second - best, pts


def cell_shading(lab, light_side=(-1, -1)):
    """Masks of the light (upper-left) and dark (lower-right) rims of each cell."""
    lx, ly = light_side
    up = np.roll(lab, (-ly, -lx), axis=(0, 1)) != lab      # neighbour toward light differs
    dn = np.roll(lab, (ly, lx), axis=(0, 1)) != lab
    dn2 = np.roll(lab, (2 * ly, 2 * lx), axis=(0, 1)) != lab
    return up, dn | dn2


# ----------------------------------------------------------------------------- grey

def grey():
    rng = np.random.default_rng(101)
    out = {}
    # wall: smoke ashlar, indigo joints, a cornice band with ivory roundels
    t = Tile(M["smoke"])
    tones = [M["smoke"], mix(M["smoke"], M["ivory_aged"], 0.35), mix(M["smoke"], M["smoke_dark"], 0.3)]
    for row in range(4):
        y0 = 12 + row * 13
        off = 0 if row % 2 == 0 else 8
        for col in range(4):
            x0 = col * 16 + off
            c = tones[rng.integers(0, 3)]
            t.rect(x0, y0, x0 + 15, y0 + 12, fill=c)
            t.line([(x0 + 1, y0 + 12), (x0 + 15, y0 + 12)], fill=M["smoke_dark"])
            t.line([(x0 + 15, y0 + 1), (x0 + 15, y0 + 12)], fill=M["smoke_dark"])
            t.line([(x0, y0), (x0 + 14, y0)], fill=mix(c, M["chalk_white"], 0.35))
            t.rect(x0, y0, x0 + 16, y0 + 13, outline=INDIGO)
    brocade_band(t, 0, 11, M["smoke_dark"], M["ivory_aged"], period=16, edge=M["smoke"])
    out["wall"] = t.get()
    # floor: large flags with indigo seams and a soft dark band
    t = Tile(M["smoke_dark"])
    for (x0, y0, w, h) in ((0, 0, 32, 32), (32, 0, 32, 20), (32, 20, 32, 12), (0, 32, 20, 32), (20, 32, 44, 32)):
        c = mix(M["smoke_dark"], M["smoke"], rng.uniform(0.25, 0.55))
        t.rect(x0, y0, x0 + w - 1, y0 + h - 1, fill=c)
        t.line([(x0 + 1, y0 + h - 2), (x0 + w - 2, y0 + h - 2)], fill=shade(c, 0.8))
        t.rect(x0, y0, x0 + w, y0 + h, outline=INDIGO)
    a = t.arr(); nz = tile_noise(rng, cells=16)
    a[dither_mask(nz * 0.35)] -= 8
    t.set_arr(a)
    out["floor"] = t.get()
    # ceiling: painted beams over planks
    t = Tile(shade(M["smoke_dark"], 0.8))
    for i in range(8):
        x = i * 8
        t.line([(x, 0), (x, 63)], fill=shade(M["smoke_dark"], 0.6))
    for x0 in (0, 32):
        t.rect(x0 + 10, 0, x0 + 21, 63, fill=M["smoke"])
        t.line([(x0 + 10, 0), (x0 + 10, 63)], fill=INDIGO)
        t.line([(x0 + 21, 0), (x0 + 21, 63)], fill=INDIGO)
        t.line([(x0 + 20, 0), (x0 + 20, 63)], fill=M["smoke_dark"])
        for y in (8, 40):
            t.rect(x0 + 11, y, x0 + 20, y + 4, fill=M["ivory_aged"])
            t.px(x0 + 15, y + 2, INDIGO)
    out["ceil"] = t.get()
    out["door"] = plank_door(M["lac_red"], M["smoke_dark"], rng)
    return out


def plank_door(wood, frame, rng, ring=GOLD):
    t = Tile(frame)
    t.rect(0, 0, 63, 11, fill=frame)
    # layered lintel: little beam ends in blue/green/red
    for i in range(16):
        c = (M["azurite"], M["malachite"], M["vermilion"], M["chalk_white"])[i % 4]
        t.rect(i * 4, 4, i * 4 + 2, 7, fill=c, outline=INDIGO)
    t.line([(0, 11), (63, 11)], fill=INDIGO)
    # trapezoid frame (wider at the bottom), planks inside
    t.poly([(6, 12), (57, 12), (61, 63), (2, 63)], fill=shade(frame, 0.6))
    t.rect(10, 15, 53, 63, fill=wood)
    for x in range(10, 54, 6):
        t.line([(x, 15), (x, 63)], fill=shade(wood, 0.7))
    for y in (24, 50):
        t.rect(10, y, 53, y + 2, fill=INDIGO)
        for x in range(13, 53, 8):
            t.px(x, y + 1, GOLD)
    t.ellipse(28, 34, 35, 41, outline=ring)
    t.px(31, 33, ring); t.px(32, 33, ring)
    t.rect(10, 15, 53, 64, outline=LAC)
    return t.get()


# ----------------------------------------------------------------------------- hell

def hell():
    rng = np.random.default_rng(202)
    iron, iron_hi, iron_lo = H("#395064"), H("#5d76a3"), H("#1b2a4a")
    out = {}
    # wall: riveted iron plates, flames licking up from the base, a skull-garland cornice.
    # Bold shapes only: this set is seen at 160x90 through the palette quantiser.
    t = Tile(iron)
    for col in range(2):
        for row in range(2):
            x0, y0 = col * 32, 12 + row * 26
            t.rect(x0, y0, x0 + 31, y0 + 25, fill=iron)
            t.line([(x0 + 1, y0 + 1), (x0 + 30, y0 + 1)], fill=iron_hi)
            t.line([(x0 + 1, y0 + 1), (x0 + 1, y0 + 24)], fill=iron_hi)
            t.line([(x0 + 2, y0 + 24), (x0 + 30, y0 + 24)], fill=iron_lo)
            t.line([(x0 + 30, y0 + 2), (x0 + 30, y0 + 24)], fill=iron_lo)
            t.rect(x0, y0, x0 + 32, y0 + 26, outline=H("#0c0a0e"))
            rivets(t, [(x0 + 5, y0 + 5), (x0 + 26, y0 + 5)], c=H("#8c8a86"), hi=H("#f3ebdc"), ink=H("#0c0a0e"))
    t.rect(-64, 46, 128, 63, fill=H("#5a1e1a"))
    flame_row(t, 66, 26, rng, n=4, w=17, cols=(H("#a7261e"), H("#e2682b"), H("#e8b23a")), ink=H("#2a1416"), jitter=0.15)
    for i in range(4):
        flame(t, i * 16 + 16, 66, 9, 12, 1 if i % 2 else -1, (H("#cf3a2c"), H("#e8b23a"), H("#faeab8")), H("#5a1e1a"))
    t.rect(-64, 0, 128, 11, fill=H("#2a1416"))
    t.line([(-64, 0), (128, 0)], fill=H("#5a1e1a")); t.line([(-64, 11), (128, 11)], fill=H("#5a1e1a"))
    for i in range(4):  # garland of skulls on a red cord
        cx = i * 16 + 8
        t.arc((cx - 8, -2, cx + 8, 8), 0, 180, fill=H("#a7261e"))
        t.ellipse(cx - 4, 1, cx + 4, 8, fill=H("#f3ebdc"), outline=H("#5a1e1a"))
        t.rect(cx - 2, 7, cx + 2, 9, fill=H("#f3ebdc"))
        t.rect(cx - 3, 4, cx - 2, 5, fill=H("#0c0a0e")); t.rect(cx + 2, 4, cx + 3, 5, fill=H("#0c0a0e"))
        t.px(cx, 6, H("#5a1e1a"))
    out["wall"] = t.get()
    # floor: dark iron plates, two chalk lines (bodies are cut along lines), a few embers
    t = Tile(H("#2a1416"))
    for col in range(2):
        for row in range(2):
            x0, y0 = col * 32, row * 32
            t.rect(x0, y0, x0 + 31, y0 + 31, fill=H("#2a1416"), outline=H("#0c0a0e"))
            t.line([(x0 + 1, y0 + 1), (x0 + 30, y0 + 1)], fill=H("#5a1e1a"))
            t.line([(x0 + 1, y0 + 1), (x0 + 1, y0 + 30)], fill=H("#5a1e1a"))
    t.line([(0, 12), (63, 12)], fill=H("#a9c3d8"))
    t.line([(44, 0), (44, 63)], fill=H("#a9c3d8"))
    for (x, y) in ((8, 30), (31, 47), (52, 22), (20, 63)):
        t.rect(x - 2, y - 1, x + 2, y + 1, fill=H("#a7261e"))
        t.rect(x - 1, y - 1, x + 1, y, fill=H("#e2682b"))
        t.px(x, y - 1, H("#e8b23a"))
    out["floor"] = t.get()
    # ceiling: black-red smoke scrolls
    t = Tile(H("#0c0a0e"))
    cloud(t, 16, 18, 8, H("#2a1416"), H("#5a1e1a"), ink=H("#a7261e"))
    cloud(t, 48, 48, 7, H("#2a1416"), H("#5a1e1a"), ink=H("#a7261e"), lobes=4)
    out["ceil"] = t.get()
    # door: an iron gate, the mandala gate inverted: dark iron steps, flames in the arch
    t = Tile(H("#0c0a0e"))
    stepped_gate(t, [H("#5a1e1a"), H("#a7261e"), H("#e2682b"), H("#395064"), H("#1b2a4a")],
                 H("#0c0a0e"), H("#c28560"), ink=H("#0c0a0e"))
    for x in range(18, 48, 6):
        t.line([(x, 34), (x, 63)], fill=H("#4a4744"))
    t.line([(14, 44), (49, 44)], fill=H("#4a4744"))
    flame_row(t, 66, 12, rng, n=6, w=10, cols=(H("#a7261e"), H("#e2682b"), H("#e8b23a")), ink=H("#2a1416"))
    out["door"] = t.get()
    return out


def hell_cold():
    rng = np.random.default_rng(203)
    out = {}
    sky, ice_hi, ice, ice_lo, ink = H("#a9c3d8"), H("#f3ebdc"), H("#5d76a3"), H("#395064"), H("#1b2a4a")
    # wall: jagged ice peaks, white tops and blue-grey flanks, with an icicle cornice
    t = Tile(ice_lo)
    t.rect(-64, 12, 128, 30, fill=sky)
    for layer, (yb, hmin, hmax, n) in enumerate(((52, 26, 36, 4), (66, 18, 30, 5))):
        for i in range(n):
            cx = (i + 0.5) * 64 / n + rng.uniform(-3, 3) + layer * 6
            w = 64 / n * 1.5
            h = rng.uniform(hmin, hmax)
            pk = (cx + rng.uniform(-2, 2), yb - h)
            pts = [(cx - w / 2, yb), (cx - w * 0.28, yb - h * 0.55), (cx - w * 0.18, yb - h * 0.62), pk,
                   (cx + w * 0.2, yb - h * 0.7), (cx + w * 0.3, yb - h * 0.5), (cx + w / 2, yb)]
            t.poly(pts, fill=ice if layer == 0 else ice_lo, outline=ink)
            snow = [pk, (cx + w * 0.2, yb - h * 0.7), (cx + w * 0.08, yb - h * 0.6), (cx, yb - h * 0.72),
                    (cx - w * 0.1, yb - h * 0.58), (cx - w * 0.18, yb - h * 0.62)]
            t.poly(snow, fill=ice_hi, outline=ink)
            t.line([pk, (pk[0] + 1, yb - 2)], fill=sky if layer == 0 else ice)
    t.rect(-64, 0, 128, 11, fill=ice)
    t.line([(-64, 11), (128, 11)], fill=ink)
    t.line([(-64, 1), (128, 1)], fill=ice_hi)
    for i in range(16):
        x = i * 4 + 1
        ln = 3 + (i * 7) % 5
        t.poly([(x, 11), (x + 3, 11), (x + 1.5, 11 + ln)], fill=ice_hi, outline=ink)
    out["wall"] = t.get()
    # floor: cracked ice with glints
    lab, edge, _ = voronoi(rng, 9)
    tones = [ice, mix(ice, sky, 0.4), mix(ice, ice_lo, 0.4)]
    a = np.zeros((64, 64, 3), np.int16)
    for i in range(9):
        a[lab == i] = tones[i % 3]
    lt, dk = cell_shading(lab)
    a[lt] = sky
    a[edge < 1.0] = ink
    t = Tile(ice); t.set_arr(a)
    for _ in range(10):
        x, y = int(rng.integers(0, 64)), int(rng.integers(0, 64))
        t.px(x, y, ice_hi)
    out["floor"] = t.get()
    # ceiling: grey-blue sky with pale cloud scrolls
    t = Tile(ice)
    cloud(t, 16, 18, 6, ice_hi, sky, ink=ink)
    cloud(t, 48, 46, 7, sky, ice_hi, ink=ink, lobes=4)
    out["ceil"] = t.get()
    # door: the iron gate, frosted
    t = Tile(ink)
    stepped_gate(t, [ice_hi, sky, ice, ice_lo, H("#4a4744")], H("#0c0a0e"), ice_hi, ink=H("#0c0a0e"))
    for x in range(18, 48, 6):
        t.line([(x, 34), (x, 63)], fill=ice_lo)
    out["door"] = t.get()
    return out


# ----------------------------------------------------------------------------- hungry ghosts

def ghosts():
    rng = np.random.default_rng(303)
    P = {k: H(v) for k, v in dict(d0="#1a1512", d1="#3a2a20", rock="#543a26", rock2="#835739",
                                  ochre="#ce9e6d", pale="#e9d3a6", bone="#f3ebdf", haze="#c9bfb0",
                                  teal="#29535f", red="#a7261e", orange="#e2682b", yel="#e8b23a",
                                  dust="#d8c27a").items()}
    out = {}
    # wall: cracked dark brown rock, faceted like qinglu rock, crevices with teal shadow
    lab, edge, pts = voronoi(rng, 10, jitter_aspect=1.3)
    a = np.zeros((64, 64, 3), np.int16)
    tones = [P["rock"], P["rock2"], mix(P["rock"], P["rock2"], 0.5), P["d1"]]
    for i in range(10):
        a[lab == i] = tones[i % 4]
    lt, dk = cell_shading(lab)
    a[lt] = P["ochre"]
    a[dk & ~lt] = P["d1"]
    a[edge < 1.2] = P["d0"]
    deep = (edge < 2.2) & (np.roll(lab, 3, axis=0) != lab)
    a[deep & (edge >= 1.2)] = P["teal"]
    t = Tile(P["rock"]); t.set_arr(a)
    out["wall"] = t.get()
    # floor: parched ochre mud cracked into plates
    lab, edge, _ = voronoi(rng, 14)
    a = np.zeros((64, 64, 3), np.int16)
    for i in range(14):
        a[lab == i] = (P["ochre"], mix(P["ochre"], P["pale"], 0.4), mix(P["ochre"], P["rock2"], 0.3))[i % 3]
    lt, dk = cell_shading(lab, (1, -1))
    a[dk] = P["rock2"]
    a[edge < 1.3] = P["d1"]
    t = Tile(P["ochre"]); t.set_arr(a)
    for _ in range(7):
        x, y = int(rng.integers(0, 64)), int(rng.integers(0, 64))
        t.rect(x, y, x + 1, y + 1, fill=P["haze"], outline=None); t.px(x + 1, y + 1, P["rock"])
    out["floor"] = t.get()
    # ceiling: dusty ochre-grey haze, dull cloud scrolls that give no rain
    t = Tile(P["haze"])
    a = t.arr()
    a[dither_mask(tile_noise(rng, cells=4) * 0.55)] = P["dust"]
    t.set_arr(a)
    cloud(t, 18, 20, 6, P["pale"], P["dust"], ink=P["rock2"])
    cloud(t, 50, 48, 5, P["pale"], P["dust"], ink=P["rock2"])
    out["ceil"] = t.get()
    # door: the side passage. It must read almost as wall: the same rock, a faint
    # trefoil crack and a slightly darker hollow where the arch would be
    t = Tile(P["rock"]); t.set(out["wall"])
    a = t.arr()
    ys, xs = np.mgrid[0:64, 0:64]
    hollow = ((np.abs(xs - 31.5) < 12) & (ys > 26)) | (np.hypot(xs - 31.5, ys - 26) < 12)
    a[hollow] = (a[hollow] * 0.86).astype(np.int16)
    t.set_arr(a)
    t.arc((20, 14, 43, 38), 180, 360, fill=P["d1"])
    t.line([(20, 26), (20, 63)], fill=P["d1"]); t.line([(43, 26), (43, 63)], fill=P["d1"])
    out["door"] = t.get()
    return out


# ----------------------------------------------------------------------------- animals

def animals():
    rng = np.random.default_rng(404)
    P = {k: H(v) for k, v in dict(d0="#10202e", d1="#1d3745", lap="#255073", az="#456e90", azl="#6991b3",
                                  white="#f3ebdc", mald="#1f5a3c", mal="#3c8a5c", mall="#7fbf8a",
                                  um="#6d583b", och="#ae7b55", sand="#debd7e", az2="#24519a",
                                  leaf="#7aa86a").items()}
    out = {}
    # wall: blue-green stepped rocks (qinglu): rounded humps in two interlocking rows
    t = Tile(P["az"])
    mountains(t, 40, rng, (P["mald"], P["mal"], P["mall"]), ink=INDIGO, n=3, hmin=26, hmax=32)
    mountains(t, 72, rng, (P["lap"], P["az"], P["azl"]), ink=INDIGO, n=4, hmin=26, hmax=34)
    mountains(t, 52, rng, (P["mald"], P["leaf"], P["mal"]), ink=INDIGO, n=2, hmin=10, hmax=14)
    # gold contour lines on the larger rocks (ser ri)
    for x in (10, 42):
        t.arc((x - 6, 22, x + 6, 34), 200, 340, fill=GOLD)
    out["wall"] = t.get()
    # floor: grass ground with tufts and small flowers
    t = Tile(P["mal"])
    a = t.arr()
    a[dither_mask(tile_noise(rng, cells=4) * 0.6)] = P["leaf"]
    t.set_arr(a)
    for _ in range(26):
        x, y = rng.uniform(0, 64), rng.uniform(0, 64)
        for dx in (-2, 0, 2):
            t.line([(x, y), (x + dx * 1.3, y - 4)], fill=P["mald"])
        t.px(int(x), int(y) - 4, P["mall"])
    for _ in range(6):
        x, y = int(rng.integers(0, 64)), int(rng.integers(0, 64))
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            t.px(x + dx, y + dy, P["sand"])
        t.px(x, y, H("#cf3a2c"))
    out["floor"] = t.get()
    # ceiling: azurite sky with white cloud scrolls (blue scalloped undersides)
    t = Tile(P["az2"])
    cloud(t, 16, 16, 6, P["white"], P["azl"], ink=P["lap"])
    cloud(t, 46, 44, 6, P["white"], P["azl"], ink=P["lap"], lobes=4)
    out["ceil"] = t.get()
    # door: Sthirasimha's shore temple gate
    t = Tile(P["d1"])
    stepped_gate(t, [P["white"], P["sand"], P["mal"], P["az2"], P["d1"]], P["d0"], GOLD_HI, ink=P["d0"])
    out["door"] = t.get()
    # extra: a wave-comb water tile (lapis field, white crescent crests in rows)
    t = Tile(P["lap"])
    for row in range(8):
        y = row * 8 + 6
        off = 0 if row % 2 == 0 else 4
        for i in range(8):
            x = i * 8 + off
            t.arc((x - 4, y - 4, x + 4, y + 4), 180, 360, fill=P["white"])
            t.arc((x - 2, y - 2, x + 2, y + 2), 180, 360, fill=P["azl"])
    out["water"] = t.get()
    return out


# ----------------------------------------------------------------------------- asuras

def asuras():
    rng = np.random.default_rng(505)
    P = {k: H(v) for k, v in dict(d0="#121a19", d1="#192523", iron="#214a5e", ironl="#4f839a",
                                  um="#493627", um2="#734a34", rust="#b25b38", red="#a7261e",
                                  gold="#d9a92e", goldh="#f2d27a", mald="#1f5a3c", mal="#3c8a5c",
                                  org="#e2682b", bone="#dedad0").items()}
    out = {}
    # wall: clean, bright, regimental: lacquered bone-white panels in a strict iron grid,
    # a row of identical round shields, a victory-banner valance above
    t = Tile(P["bone"])
    for col in range(2):
        x0 = col * 32
        t.rect(x0, 12, x0 + 31, 63, fill=P["bone"], outline=P["iron"])
        t.rect(x0 + 2, 14, x0 + 29, 61, outline=P["ironl"])
        for (x, y) in ((x0 + 2, 14), (x0 + 29, 14), (x0 + 2, 61), (x0 + 29, 61)):
            t.rect(x - 1, y - 1, x + 1, y + 1, fill=P["gold"], outline=LAC)
        # shield: red-brown field, iron rim, brass boss
        cx, cy = x0 + 16, 34
        t.ellipse(cx - 10, cy - 10, cx + 10, cy + 10, fill=P["iron"], outline=INDIGO)
        t.ellipse(cx - 8, cy - 8, cx + 8, cy + 8, fill=P["rust"])
        t.arc((cx - 8, cy - 8, cx + 8, cy + 8), 200, 290, fill=P["org"])
        t.ellipse(cx - 3, cy - 3, cx + 3, cy + 3, fill=P["gold"], outline=LAC)
        t.px(cx - 1, cy - 1, P["goldh"])
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            t.px(int(cx + math.cos(a) * 6), int(cy + math.sin(a) * 6), P["goldh"])
        # crossed spears behind the shield, painted on the panel
        t.line([(cx - 12, cy + 18), (cx - 9, cy + 11)], P["um2"])
        t.line([(cx + 12, cy + 18), (cx + 9, cy + 11)], P["um2"])
    t.rect(-64, 52, 128, 55, fill=P["iron"])
    t.line([(-64, 53), (128, 53)], P["ironl"])
    # valance: a gold rod with red, gold and green pennant tongues
    t.rect(-64, 0, 128, 3, fill=P["gold"])
    t.line([(-64, 3), (128, 3)], fill=LAC)
    t.line([(-64, 1), (128, 1)], fill=P["goldh"])
    cols = (P["red"], P["gold"], P["mal"], P["org"])
    for i in range(8):
        x = i * 8
        c = cols[i % 4]
        t.poly([(x, 4), (x + 8, 4), (x + 4, 11)], fill=c, outline=ink_of(c))
    out["wall"] = t.get()
    # floor: a parade ground of square pale flags in a strict grid, one red marching line
    t = Tile(P["iron"])
    for j in range(4):
        for i in range(4):
            c = P["bone"] if (i + j) % 2 == 0 else mix(P["bone"], P["um2"], 0.18)
            t.rect(i * 16 + 1, j * 16 + 1, i * 16 + 15, j * 16 + 15, fill=c)
            t.line([(i * 16 + 1, j * 16 + 15), (i * 16 + 15, j * 16 + 15)], mix(c, P["um2"], 0.35))
    t.rect(-64, 30, 128, 33, fill=P["red"])
    t.line([(-64, 30), (128, 30)], fill=LAC); t.line([(-64, 33), (128, 33)], fill=LAC)
    out["floor"] = t.get()
    # ceiling: dark teal sky, arrows falling in disciplined volleys
    t = Tile(P["d1"])
    for j in range(4):
        for i in range(4):
            x, y = i * 16 + (j % 2) * 8 + 2, j * 16 + 3
            t.line([(x, y), (x + 5, y + 8)], fill=P["ironl"])
            t.px(x + 5, y + 8, P["bone"])
            t.px(x, y, P["red"]); t.px(x + 1, y, P["red"])
    out["ceil"] = t.get()
    # door: fortress gate, timber with iron bands and gold studs under a red lintel
    t = Tile(P["d0"])
    t.rect(-64, 0, 128, 11, fill=P["red"])
    t.line([(-64, 2), (128, 2)], fill=P["gold"]); t.line([(-64, 9), (128, 9)], fill=P["gold"])
    t.line([(-64, 11), (128, 11)], fill=LAC)
    for i in range(8):
        t.rect(i * 8 + 2, 4, i * 8 + 5, 7, fill=P["goldh"], outline=LAC)
    t.rect(4, 12, 59, 63, fill=P["um2"])
    for x in range(4, 60, 7):
        t.line([(x, 12), (x, 63)], fill=P["um"])
    for y in (20, 38, 56):
        t.rect(4, y, 59, y + 3, fill=P["iron"])
        t.line([(4, y), (59, y)], fill=P["ironl"])
        for x in range(8, 58, 6):
            t.px(x, y + 2, P["goldh"])
    t.line([(31, 12), (31, 63)], fill=P["d0"]); t.line([(32, 12), (32, 63)], fill=P["d0"])
    t.rect(3, 12, 60, 64, outline=P["d0"])
    out["door"] = t.get()
    return out


def ink_of(c):
    from common import ink_for
    return ink_for(c)


# ----------------------------------------------------------------------------- gods

def gods():
    rng = np.random.default_rng(606)
    P = {k: H(v) for k, v in dict(white="#f8f4ea", chalk="#f3ebdc", yel="#faeab8", goldh="#f2d27a",
                                  gold="#c8962e", lap="#1f3f9a", lap2="#3a64c0", sky="#8fb0e0",
                                  red="#cf3a2c", pink="#e8a4a0", mal="#3c8a5c", mall="#7fbf8a",
                                  cel="#b9d6c8", grey="#d8d2c8").items()}
    out = {}
    # wall: white palace wall between vermilion pillars, gold roof-tile cornice,
    # a lapis brocade panel with a gold scroll and a lotus-petal dado
    t = Tile(P["white"])
    t.rect(14, 18, 49, 50, fill=P["lap"], outline=INDIGO)
    t.rect(16, 20, 47, 48, outline=P["gold"])
    for k in range(8):
        ang = k * math.pi / 4
        px_, py_ = 32 + math.cos(ang) * 7, 34 + math.sin(ang) * 7
        t.ellipse(px_ - 2.5, py_ - 2.5, px_ + 2.5, py_ + 2.5, fill=P["pink"] if k % 2 else P["white"], outline=P["gold"])
    t.ellipse(28, 30, 36, 38, fill=P["goldh"], outline=P["gold"])
    t.px(32, 34, P["red"])
    for (cx, cy) in ((18, 22), (45, 22), (18, 46), (45, 46)):
        t.px(cx, cy, P["goldh"])
    lotus_frieze(t, 63, 9, P["pink"], P["white"], LAC, n=8, base=P["cel"])
    for x0 in (-4,):
        t.rect(x0, 12, x0 + 7, 63, fill=P["red"])
        t.line([(x0 + 6, 12), (x0 + 6, 63)], fill=H("#a7261e"))
        t.rect(x0 - 1, 12, x0 + 8, 63, outline=LAC)
        t.rect(x0 - 2, 12, x0 + 9, 16, fill=P["gold"], outline=LAC)
    # cornice: gold scalloped roof tiles with a vermilion eave line
    t.rect(-64, 0, 128, 11, fill=P["gold"])
    for i in range(8):
        x = i * 8
        t.arc((x, -3, x + 8, 9), 0, 180, fill=LAC)
        t.px(x + 4, 7, P["goldh"])
    t.line([(-64, 10), (128, 10)], fill=P["red"])
    t.line([(-64, 11), (128, 11)], fill=LAC)
    out["wall"] = t.get()
    # floor: lapis tiles, white grout, gold dots at the corners
    t = Tile(P["white"])
    for j in range(4):
        for i in range(4):
            c = P["lap"] if (i + j) % 2 == 0 else P["lap2"]
            t.rect(i * 16 + 1, j * 16 + 1, i * 16 + 14, j * 16 + 14, fill=c)
            t.line([(i * 16 + 2, j * 16 + 2), (i * 16 + 13, j * 16 + 2)], fill=P["sky"])
    for j in range(4):
        for i in range(4):
            t.rect(i * 16 - 1, j * 16 - 1, i * 16 + 1, j * 16 + 1, fill=P["gold"])
            t.px(i * 16, j * 16, P["goldh"])
    out["floor"] = t.get()
    # ceiling: pink and white cloud scrolls on a pale lapis sky
    t = Tile(P["sky"])
    cloud(t, 16, 16, 6, P["white"], P["pink"], ink=P["lap2"])
    cloud(t, 48, 44, 6, P["white"], P["cel"], ink=P["lap2"], lobes=4)
    cloud(t, 50, 10, 3, P["pink"], P["white"], ink=P["lap2"])
    out["ceil"] = t.get()
    # door: the five-colour mandala gate (white, yellow, red, green, blue steps)
    t = Tile(P["white"])
    stepped_gate(t, [P["white"], P["goldh"], P["red"], P["mal"], P["lap2"]], INDIGO, P["goldh"], ink=INDIGO)
    out["door"] = t.get()
    return out


# ----------------------------------------------------------------------------- humans

def humans():
    rng = np.random.default_rng(707)
    P = {k: H(v) for k, v in dict(k="#14121a", az="#24519a", sky="#a9c3d8", white="#f3ebdc",
                                  ivory="#cfc3ae", mal="#3c8a5c", mall="#7fbf8a", mald="#1f5a3c",
                                  kemar="#8a2f28", lac="#5a1e1a", yel="#e8b23a", gold="#c8962e",
                                  skin="#a8714a", skinl="#d9b48a", um="#6b4630", pale="#b8c8e8").items()}
    out = {}
    # wall: whitewash with a black trapezoid window frame and a red lintel, kemar parapet
    t = Tile(P["white"])
    a = t.arr()
    a[dither_mask(tile_noise(rng, cells=8) * 0.35)] = P["ivory"]
    t.set_arr(a)
    t.poly([(20, 24), (43, 24), (47, 52), (16, 52)], fill=P["k"])   # black frame, wider below
    t.rect(24, 28, 39, 47, fill=P["az"], outline=P["um"])
    t.line([(31, 28), (31, 47)], fill=P["um"]); t.line([(24, 37), (39, 37)], fill=P["um"])
    t.rect(25, 29, 30, 36, fill=P["sky"])
    # layered lintel: red beam and little beam ends (blue, green, red)
    t.rect(17, 20, 46, 23, fill=P["kemar"], outline=P["lac"])
    for i in range(7):
        c = (P["az"], P["mal"], P["kemar"])[i % 3]
        t.rect(18 + i * 4, 17, 20 + i * 4, 19, fill=c, outline=INDIGO)
    # kemar parapet (red-ochre brushwood band) with a white rim
    t.rect(-64, 0, 128, 11, fill=P["kemar"])
    a = t.arr()
    sub = a[0:11]
    m = dither_mask(np.full((11, 64), 0.25))
    sub[m] = P["lac"]
    a[0:11] = sub
    t.set_arr(a)
    t.line([(-64, 0), (128, 0)], fill=P["white"])
    t.line([(-64, 11), (128, 11)], fill=P["lac"])
    for i in range(4):
        t.ellipse(i * 16 + 6, 3, i * 16 + 10, 7, fill=P["gold"], outline=P["lac"])
    out["wall"] = t.get()
    # floor: stone flags in courses of uneven length
    t = Tile(P["um"])
    tones = (P["ivory"], mix(P["ivory"], P["skinl"], 0.5), mix(P["ivory"], P["pale"], 0.5), mix(P["ivory"], P["um"], 0.2))
    y = 0
    for h in (14, 18, 16, 16):
        x = int(rng.integers(0, 12))
        while x < 64 + 12:
            w = int(rng.integers(12, 24))
            c = tones[int(rng.integers(0, 4))]
            t.rect(x, y, x + w - 1, y + h - 1, fill=c)
            t.line([(x + 1, y + h - 2), (x + w - 2, y + h - 2)], fill=mix(c, P["um"], 0.35))
            t.line([(x + 1, y + 1), (x + w - 3, y + 1)], fill=mix(c, P["white"], 0.5))
            t.rect(x, y, x + w, y + h, outline=P["um"])
            x += w + 1
        y += h + 0
    out["floor"] = t.get()
    # ceiling: azurite sky, white clouds
    t = Tile(P["az"])
    cloud(t, 18, 18, 6, P["white"], P["sky"], ink=INDIGO)
    cloud(t, 48, 46, 5, P["white"], P["pale"], ink=INDIGO, lobes=4)
    out["ceil"] = t.get()
    out["door"] = plank_door(P["kemar"], P["k"], rng)
    return out


# ----------------------------------------------------------------------------- bardo

RAINBOW = [H("#ff2a1a"), H("#e2682b"), H("#ffd23a"), H("#18e070"), H("#1f4dff")]


def bardo():
    rng = np.random.default_rng(808)
    v0, v1, v2 = H("#05060c"), H("#0b0f22"), H("#1b2a4a")
    out = {}
    # wall: a rainbow-band arch standing in the void
    t = Tile(v0)
    a = t.arr()
    ys = np.mgrid[0:64, 0:64][0] / 63.0
    a[dither_mask(ys * 0.5)] = v1
    t.set_arr(a)
    # concentric bands, outermost red: a round arch on two straight legs
    a = t.arr()
    ys, xs = np.mgrid[0:64, 0:64].astype(float)
    cy = 14 + 29.5
    d = np.where(ys < cy, np.hypot(xs - 31.5, ys - cy), np.abs(xs - 31.5))
    band = np.floor((29.5 - d) / 2).astype(int)
    for i, c in enumerate(RAINBOW):
        a[band == i] = c
    t.set_arr(a)
    for _ in range(9):
        t.px(int(rng.integers(0, 64)), int(rng.integers(0, 12)), v2)
    out["wall"] = t.get()
    # floor: dark mirror with faint streaks of reflected light
    t = Tile(v0)
    for i in range(5):
        x = i * 13 + 4
        c = mix(RAINBOW[i], v0, 0.75)
        t.line([(x, 0), (x, 63)], fill=c)
    a = t.arr()
    a[dither_mask(tile_noise(rng, cells=4) * 0.35)] = v1
    t.set_arr(a)
    out["floor"] = t.get()
    # ceiling: void with the five lights as distant points
    t = Tile(v0)
    for i, c in enumerate(RAINBOW + [H("#f8f8ff")]):
        x, y = int(rng.integers(0, 64)), int(rng.integers(0, 64))
        t.px(x, y, c)
        t.px(x + 1, y, mix(c, v0, 0.6)); t.px(x, y + 1, mix(c, v0, 0.6))
    out["ceil"] = t.get()
    # door: the dazzling way out, a hard-edged white light ringed by rainbow bands
    t = Tile(H("#1f4dff"))
    for i, c in enumerate(reversed(RAINBOW)):
        t.rect(4 + i * 3, 4 + i * 3, 59 - i * 3, 63, fill=c)
    t.rect(19, 19, 44, 63, fill=H("#f8f8ff"))
    t.rect(-64, 0, 128, 2, fill=H("#f8f8ff"))
    out["door"] = t.get()
    return out


# ----------------------------------------------------------------------------- finale

def finale():
    rng = np.random.default_rng(909)
    sand, sand_l, sand_d = H("#a8714a"), H("#c8a070"), H("#6b4630")
    night = H("#0a0814")
    out = {}
    # wall: Mahabodhi-style stepped stone with an empty lamp niche
    t = Tile(sand)
    for row in range(5):
        y0 = 12 + row * 10
        off = (row % 2) * 8
        for i in range(4):
            x0 = i * 16 + off
            c = sand if (i + row) % 3 else sand_l
            t.rect(x0, y0, x0 + 15, y0 + 9, fill=c, outline=LAC)
            t.line([(x0 + 1, y0 + 8), (x0 + 14, y0 + 8)], sand_d)
    t.rect(22, 24, 41, 52, fill=sand_d, outline=LAC)                 # niche
    t.ellipse(22, 16, 41, 34, fill=sand_d, outline=LAC)
    t.rect(23, 25, 40, 51, fill=H("#3a2a20"))
    t.ellipse(23, 17, 40, 33, fill=H("#3a2a20"))
    t.rect(27, 46, 36, 51, fill=GOLD, outline=LAC)                   # butter lamp
    t.poly([(31, 45), (32, 39), (33, 45)], fill=M["orpiment"], outline=M["minium_orange"])
    t.px(32, 43, M["yellow_pale"])
    # stepped cornice
    for i, (c, inset) in enumerate(((sand_d, 0), (sand_l, 0), (sand, 0))):
        t.rect(-64, i * 4, 128, i * 4 + 3, fill=c)
        t.line([(-64, i * 4 + 3), (128, i * 4 + 3)], LAC)
    for x in range(0, 64, 8):
        t.rect(x + 2, 5, x + 5, 7, fill=sand_d)
    out["wall"] = t.get()
    # floor: the earth, with fallen heart-shaped bodhi leaves
    t = Tile(sand_d)
    a = t.arr()
    a[dither_mask(tile_noise(rng, cells=8) * 0.6)] = H("#5a3c28")
    t.set_arr(a)
    for _ in range(9):
        x, y = rng.uniform(0, 64), rng.uniform(0, 64)
        c = (M["malachite"], M["gold"], M["malachite_light"])[int(rng.integers(0, 3))]
        t.poly([(x - 2, y - 1), (x - 1, y - 2), (x, y - 1), (x + 1, y - 2), (x + 2, y - 1), (x, y + 3)], fill=c, outline=INDIGO)
    for _ in range(14):
        x, y = rng.uniform(0, 64), rng.uniform(0, 64)
        t.line([(x, y), (x - 1, y - 3)], fill=M["malachite_deep"]); t.line([(x, y), (x + 1, y - 3)], fill=M["malachite_deep"])
    out["floor"] = t.get()
    # ceiling: the heart-leaf canopy against the night, gold veins
    t = Tile(night)
    for _ in range(22):
        x, y = rng.uniform(0, 64), rng.uniform(0, 64)
        c = M["malachite_deep"] if rng.random() < 0.6 else M["malachite"]
        s = rng.uniform(4, 6)
        t.poly([(x - s, y - s * 0.4), (x - s * 0.5, y - s), (x, y - s * 0.5), (x + s * 0.5, y - s), (x + s, y - s * 0.4),
                (x, y + s)], fill=c, outline=INDIGO)
        t.line([(x, y - s * 0.5), (x, y + s * 0.7)], fill=GOLD)
    for _ in range(5):
        t.px(int(rng.integers(0, 64)), int(rng.integers(0, 64)), WHITE)
    out["ceil"] = t.get()
    # door: unmarked. The secret door is the wall itself.
    out["door"] = out["wall"].copy()
    return out


# ----------------------------------------------------------------------------- practice

def practice():
    out = {}
    maroon, maroon_d = M["lac_red"], M["brocade_maroon"]
    # wall: a shrine-room wall, maroon cloth with a brocade band and a lotus dado
    t = Tile(maroon)
    for x in range(0, 64, 4):
        t.line([(x, 12), (x, 63)], fill=mix(maroon, maroon_d, 0.3))
    brocade_band(t, 0, 11, M["orpiment"], M["minium_orange"], ink=LAC, period=16, edge=GOLD_HI)
    lotus_frieze(t, 63, 9, M["lotus_pink"], WHITE, LAC, n=8, base=maroon_d)
    out["wall"] = t.get()
    # floor: a Tibetan rug, indigo field, a border and a central roundel
    t = Tile(M["azurite"])
    t.rect(0, 0, 63, 63, outline=M["orpiment"])
    t.rect(2, 2, 61, 61, outline=M["vermilion"])
    t.rect(4, 4, 59, 59, fill=M["lapis_deep"])
    t.ellipse(20, 20, 43, 43, fill=M["vermilion"], outline=M["orpiment"])
    t.ellipse(26, 26, 37, 37, fill=M["orpiment"], outline=LAC)
    for (cx, cy) in ((10, 10), (53, 10), (10, 53), (53, 53)):
        cloud(t, cx, cy, 2.5, M["sky_pale"], M["azurite_light"], ink=INDIGO)
    out["floor"] = t.get()
    # ceiling: a painted ceiling, gold roundels on indigo
    t = Tile(INDIGO)
    for (cx, cy) in ((16, 16), (48, 48)):
        t.ellipse(cx - 10, cy - 10, cx + 10, cy + 10, outline=GOLD)
        t.ellipse(cx - 6, cy - 6, cx + 6, cy + 6, fill=M["lapis_deep"], outline=GOLD_HI)
        for k in range(8):
            a = k * math.pi / 4
            t.px(int(cx + math.cos(a) * 8), int(cy + math.sin(a) * 8), GOLD_HI)
    for (cx, cy) in ((48, 16), (16, 48)):
        t.px(cx, cy, GOLD)
    out["ceil"] = t.get()
    out["door"] = plank_door(M["lac_red"], M["brocade_maroon"], np.random.default_rng(1))
    return out


SETS = {"grey": grey, "hell": hell, "hell_cold": hell_cold, "ghosts": ghosts, "animals": animals,
        "asuras": asuras, "gods": gods, "humans": humans, "bardo": bardo,
        "finale": finale, "practice": practice}


def build(only=None):
    out = []
    for name, fn in SETS.items():
        if only and name not in only:
            continue
        for part, im in fn().items():
            out.append(save(im.convert("RGB"), f"textures/{name}/{part}.png"))
    return out


if __name__ == "__main__":
    import sys
    for p in build(sys.argv[1:] or None):
        print(p)
