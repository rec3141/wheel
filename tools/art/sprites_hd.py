"""Upper-ladder sprites.

Humans (about 128 px tall): clean modern illustration, flat colour with one soft
shade band and a crisp warm outline. Gods and finale (256 to 384 px tall): true
high-resolution thangka figures with wet-shaded skin, fine gold line, jewellery,
brocade and flowing scarves. The finale borrows other realms' sprites; their
high-resolution versions are written as `<name>_hd.png` (the 32-64 px originals
stay for their own realms).

All painted on hd.Canvas (supersampled, Lanczos-reduced, colour-bled alpha).
Figures are laid out in a 100-unit frame (hd.Rig): 0 = crown, 100 = soles.
"""
from __future__ import annotations

import math

import numpy as np

from common import BLACK, GOLD, GOLD_HI, INDIGO, LAC, M, WHITE, hx, ink_for, mix, save, shade
from hd import Canvas, Rig, catmull, cloud_hd, flame_hd, spiral

H = hx
HAIR = H("#1c1a24")      # hair: the one place black is right
HL = H("#3a2420")        # warm outline for the modern (human realm) style


# ============================================================================ thangka figure parts

def wet(r: Rig, m, col, k=0.6, width=4.0, ink=None, w=0.32, **kw):
    """Fill with wet shading toward the edges and an ink line (lac on warm, indigo on cool)."""
    r.c.paint(m, col, shade=mix(col, ink_for(col) if ink is None else ink, 1 - k) if k < 1 else shade(col, 0.7),
              width=r.px(width), **kw)
    r.c.ink(m, ink if ink is not None else ink_for(col), max(0.7, r.px(w)))
    return m


def gold_line(r: Rig, pts, w=0.28, clip=None, col=GOLD):
    r.stroke(pts, col, w, clip=clip)


def jewel(r: Rig, x, y, rad, col):
    m = r.ell(x, y, rad, rad)
    r.c.paint(m, col, shade=shade(col, 0.55), width=r.px(rad * 0.7), light=(-1, -1), light_c=WHITE)
    r.c.ink(m, GOLD, max(0.6, r.px(rad * 0.3)))


def filigree(r: Rig, clip, x0, y0, x1, y1, step=4.0, col=GOLD, w=0.18, seed=1):
    rng = np.random.default_rng(seed)
    y = y0
    row = 0
    while y < y1:
        x = x0 + (step / 2 if row % 2 else 0)
        while x < x1:
            r.stroke(spiral(x, y, step * 0.3, 1.1, rng.uniform(0, 6.3), 24, 1 if row % 2 else -1), col, w, smooth=False, clip=clip)
            x += step
        y += step * 0.8
        row += 1


def face(r: Rig, skin, cx=0.0, cy=12.0, eyes="lowered", crown=True, hair_long=True, brows=True, urna=True,
         mouth_col=None, wrathful=False):
    """A thangka face: oval with wet shading, almond eyes, fine brows, small red mouth."""
    sk_d = mix(skin, M["lotus_pink"] if skin[0] > skin[2] else INDIGO, 0.35)
    if hair_long:
        hm = r.poly([(cx - 6.5, 8), (cx - 7.5, 16), (cx - 8.5, 26), (cx - 5, 27), (cx + 5, 27), (cx + 8.5, 26), (cx + 7.5, 16), (cx + 6.5, 8)])
        r.c.paint(hm, HAIR, shade=INDIGO, width=r.px(1.5))
    neck = r.poly([(cx - 2.2, 17), (cx + 2.2, 17), (cx + 2.5, 24), (cx - 2.5, 24)], smooth=False)
    r.c.paint(neck, skin, shade=sk_d, width=r.px(1.6))
    fm = r.poly([(cx - 5.8, 9), (cx - 5.6, 14), (cx - 3.5, 18.2), (cx, 19.6), (cx + 3.5, 18.2), (cx + 5.6, 14), (cx + 5.8, 9),
                 (cx + 4, 4.5), (cx, 3.6), (cx - 4, 4.5)])
    r.c.paint(fm, skin, shade=sk_d, width=r.px(2.2), power=0.8)
    r.c.ink(fm, LAC, max(0.7, r.px(0.28)))
    # hair line: a smooth cap with a centre parting
    cap = r.poly([(cx - 6.1, 10.5), (cx - 5.8, 6), (cx - 3, 3.2), (cx, 2.6), (cx + 3, 3.2), (cx + 5.8, 6), (cx + 6.1, 10.5),
                  (cx + 4.8, 7.6), (cx + 1, 6.3), (cx, 7), (cx - 1, 6.3), (cx - 4.8, 7.6)])
    r.c.paint(cap, HAIR, shade=INDIGO, width=r.px(0.8))
    # ears with long lobes
    for sx in (-1, 1):
        em = r.ell(cx + sx * 6.0, 12.6, 1.1, 2.6)
        r.c.paint(em, skin, shade=sk_d, width=r.px(0.7))
        r.c.ink(em, LAC, max(0.6, r.px(0.22)))
    ey = 11.6
    for sx in (-1, 1):
        x0, x1 = cx + sx * 1.2, cx + sx * 4.4
        if wrathful:
            m = r.ell(cx + sx * 2.9, ey, 1.9, 1.7)
            r.c.paint(m, WHITE)
            r.c.ink(m, M["vermilion"], max(0.6, r.px(0.3)))
            r.c.paint(r.ell(cx + sx * 2.9, ey, 0.8, 0.8), BLACK)
            r.stroke([(cx + sx * 1.0, ey - 2.2), (cx + sx * 4.8, ey - 3.4)], HAIR, 0.55)
            continue
        if eyes == "lowered":
            r.stroke([(x0, ey), ((x0 + x1) / 2, ey - 0.55), (x1, ey - 0.1)], LAC, 0.3)
            r.stroke([(x0 + sx * 0.6, ey + 0.35), ((x0 + x1) / 2, ey + 0.55), (x1 - sx * 0.6, ey + 0.3)], HAIR, 0.32)
        else:
            em = r.poly([(x0, ey), ((x0 + x1) / 2, ey - 0.9), (x1, ey - 0.1), ((x0 + x1) / 2, ey + 0.7)])
            r.c.paint(em, WHITE)
            r.c.paint(r.ell((x0 + x1) / 2 - sx * 0.1, ey - 0.05, 0.7, 0.7), BLACK)
            r.stroke([(x0, ey), ((x0 + x1) / 2, ey - 0.95), (x1, ey - 0.1)], HAIR, 0.3)
        if brows:
            r.stroke([(cx + sx * 1.0, ey - 2.4), (cx + sx * 3.0, ey - 3.0), (cx + sx * 4.9, ey - 2.3)], LAC, 0.25)
    r.stroke([(cx + 0.2, ey + 0.5), (cx + 0.5, ey + 3.4), (cx - 0.5, ey + 3.6)], mix(LAC, skin, 0.4), 0.22)
    mc = mouth_col or M["vermilion"]
    if wrathful:
        mm = r.poly([(cx - 3, 16), (cx + 3, 16), (cx + 2, 17.8), (cx - 2, 17.8)])
        r.c.paint(mm, M["cinnabar_deep"])
        for sx in (-1, 1):
            r.c.paint(r.poly([(cx + sx * 2.6, 16), (cx + sx * 1.8, 16), (cx + sx * 2.2, 18.2)], smooth=False), WHITE)
    else:
        lm = r.ell(cx, 16.2, 1.5, 0.65)
        r.c.paint(lm, mc, shade=shade(mc, 0.7), width=r.px(0.4))
        r.stroke([(cx - 1.5, 16.2), (cx, 16.35), (cx + 1.5, 16.2)], M["lac_ink"], 0.15)
    if urna:
        r.c.paint(r.ell(cx, ey - 3.0, 0.45, 0.45), M["cinnabar_deep"])


def five_leaf_crown(r: Rig, cx=0.0, top=2.0, jewels=None):
    jewels = jewels or [M["vermilion"], M["azurite"], M["vermilion"], M["malachite"], M["vermilion"]]
    bun = r.ell(cx, top - 2.2, 2.6, 2.8)
    r.c.paint(bun, HAIR, shade=INDIGO, width=r.px(1))
    band = r.poly([(cx - 6, top + 3.6), (cx + 6, top + 3.6), (cx + 6, top + 5), (cx - 6, top + 5)], smooth=False)
    wet(r, band, GOLD_HI, k=0.5, width=0.7, ink=LAC, w=0.2)
    for k, dx in enumerate((-4.8, -2.4, 0, 2.4, 4.8)):
        h = 4.6 if k == 2 else (3.8 if k in (1, 3) else 3.0)
        leaf = r.poly([(cx + dx - 1.4, top + 3.8), (cx + dx - 1.2, top + 1.4), (cx + dx, top + 3.8 - h), (cx + dx + 1.2, top + 1.4),
                       (cx + dx + 1.4, top + 3.8)])
        wet(r, leaf, GOLD_HI, k=0.45, width=0.8, ink=LAC, w=0.2)
        jewel(r, cx + dx, top + 2.2, 0.65, jewels[k])
    for sx in (-1, 1):   # crown ribbons fluttering at the temples
        r.stroke([(cx + sx * 6, top + 4.4), (cx + sx * 8.5, top + 6), (cx + sx * 9.5, top + 9.5), (cx + sx * 8.2, top + 12)],
                 M["chalk_white"], 0.9)
        r.stroke([(cx + sx * 6, top + 4.4), (cx + sx * 8.5, top + 6), (cx + sx * 9.5, top + 9.5), (cx + sx * 8.2, top + 12)],
                 M["lotus_pink"], 0.35)


def limb(r: Rig, pts, w, skin, sk_d, w1=None):
    m = r.ribbon(pts, w, w1 if w1 is not None else w * 0.8) | r.ell(pts[0][0], pts[0][1], w / 2, w / 2)
    r.c.paint(m, skin, shade=sk_d, width=r.px(w * 0.45))
    r.c.ink(m, LAC, max(0.6, r.px(0.25)))
    return m


def halo_hd(r: Rig, cx, cy, rad, fill=None, rim=None, rays=True):
    fill = fill or M["malachite"]
    rim = rim or M["lotus_pink"]
    outer = r.ell(cx, cy, rad + 1.0, rad + 1.0)
    r.c.paint(outer, rim, shade=shade(rim, 0.8), width=r.px(0.6))
    m = r.ell(cx, cy, rad, rad)
    r.c.paint(m, mix(fill, WHITE, 0.25), shade=shade(fill, 0.6), width=r.px(rad * 0.7), power=0.7)
    r.c.ink(m, GOLD, max(0.8, r.px(0.3)))
    if rays:
        for k in range(36):
            a = k * 2 * math.pi / 36
            r.stroke([(cx + math.cos(a) * rad * 0.55, cy + math.sin(a) * rad * 0.55),
                      (cx + math.cos(a) * rad * 0.95, cy + math.sin(a) * rad * 0.95)], GOLD, 0.12, smooth=False, clip=m)


def devi_hd(c: Canvas, r: Rig, skin, scarf, skirt, pose="dance", halo=True, flower=True, garland=False):
    """A deva/devi in god-realm colours: slim (about 7 heads), crowned, jewelled,
    scarves flowing in loops, skirt with gold brocade."""
    sk_d = mix(skin, M["lotus_pink"], 0.55) if skin[0] > 200 else shade(skin, 0.75)
    if halo:
        halo_hd(r, 0, 11, 11.5)
    # scarves behind the body: long loops with a gold edge
    # silk scarves: a loop over each arm, falling in folds to fluttering, flared ends
    for sx in (-1, 1):
        for pts, w0, w1 in (([(sx * 7, 24), (sx * 13, 30), (sx * 14.5, 42), (sx * 12, 52), (sx * 9, 58)], 1.6, 2.2),
                            ([(sx * 12, 52), (sx * 15.5, 62), (sx * 14, 74), (sx * 17.5, 84), (sx * 22, 88)], 2.2, 4.2)):
            m = r.ribbon(pts, w0, w1, wave=0.25)
            r.c.paint(m, scarf, shade=shade(scarf, 0.62), width=r.px(1.1))
            r.c.ink(m, ink_for(scarf), max(0.6, r.px(0.2)))
            r.stroke(pts, GOLD_HI, 0.14, clip=m)
        tip = r.poly([(sx * 20, 86), (sx * 25, 85), (sx * 23.5, 91), (sx * 21, 89.5)])
        r.c.paint(tip, scarf, shade=shade(scarf, 0.62), width=r.px(0.8))
        r.c.ink(tip, ink_for(scarf), max(0.6, r.px(0.2)))
    # skirt (dhoti) with brocade
    sk = r.poly([(-6, 43), (6, 43), (8.5, 66), (10.5, 92), (5, 96), (0, 93), (-5, 96), (-10.5, 92), (-8.5, 66)])
    r.c.paint(sk, skirt, shade=shade(skirt, 0.55), width=r.px(4.5), power=0.8)
    filigree(r, sk, -10, 46, 11, 92, step=4.4, col=GOLD, w=0.2)
    for x0, x1 in ((-1.5, -2.5), (2.5, 4.5), (-5, -7.5)):
        r.stroke([(x0, 47), (x0 + (x1 - x0) * 0.5, 70), (x1, 92)], shade(skirt, 0.5), 0.35, clip=sk)
    r.c.ink(sk, ink_for(skirt), max(0.7, r.px(0.3)))
    hem = r.line([(-10.5, 92), (-5, 95.5), (0, 93), (5, 95.5), (10.5, 92)], 1.3)
    r.c.paint(hem & sk, GOLD_HI, shade=M["ochre_gold_shadow"], width=r.px(0.6))
    # feet with anklets
    for sx in (-1, 1):
        fm = r.ell(sx * 3.6, 97.4, 3.0, 1.9)
        r.c.paint(fm, skin, shade=sk_d, width=r.px(1))
        r.c.ink(fm, LAC, max(0.6, r.px(0.22)))
        r.stroke([(sx * 3.6 - 1.8, 95.6), (sx * 3.6 + 1.8, 95.6)], GOLD_HI, 0.45)
    # torso
    tm = r.poly([(-8.2, 23.5), (8.2, 23.5), (7.2, 31), (5.4, 43.5), (-5.4, 43.5), (-7.2, 31)])
    r.c.paint(tm, skin, shade=sk_d, width=r.px(3.2), power=0.8)
    r.c.ink(tm, LAC, max(0.7, r.px(0.28)))
    for sx in (-1, 1):
        r.stroke([(sx * 1.2, 30.5), (sx * 3.4, 31.6), (sx * 5.6, 30.2)], mix(LAC, skin, 0.5), 0.22)
    r.c.paint(r.ell(0, 38.5, 0.45, 0.6), mix(LAC, skin, 0.5))
    # belt with pearl pendants
    belt = r.poly([(-6, 42.5), (6, 42.5), (6.4, 45), (-6.4, 45)], smooth=False)
    wet(r, belt, GOLD_HI, k=0.5, width=0.8, ink=LAC, w=0.2)
    for k in range(-2, 3):
        jewel(r, k * 2.4, 43.8, 0.55, M["vermilion"] if k % 2 else M["azurite"])
        for j in range(3):
            r.c.paint(r.ell(k * 2.4 + 0.3, 46.4 + j * 1.4, 0.45, 0.45), WHITE, shade=M["celadon"], width=r.px(0.3))
    # arms
    if pose == "dance":
        arm_r = [(7.4, 25), (12.6, 20), (12.8, 11)]
        arm_l = [(-7.4, 25), (-13.5, 32), (-9.5, 39.5)]
        hand_r, hand_l = (12.6, 9.2), (-8.6, 40)
    elif pose == "offer":
        arm_r = [(7.4, 25), (11, 33), (6, 37)]
        arm_l = [(-7.4, 25), (-11, 33), (-6, 37)]
        hand_r, hand_l = (4.4, 37.4), (-4.4, 37.4)
    else:  # beckon
        arm_r = [(7.4, 25), (14, 23), (19, 17)]
        arm_l = [(-7.4, 25), (-10, 33), (-5, 33)]
        hand_r, hand_l = (20, 15.5), (-4, 33)
    for arm, hand in ((arm_l, hand_l), (arm_r, hand_r)):
        limb(r, arm, 3.8, skin, sk_d, 2.5)
        hm = r.ell(hand[0], hand[1], 1.7, 2.1)
        r.c.paint(hm, skin, shade=sk_d, width=r.px(0.8))
        r.c.ink(hm, LAC, max(0.6, r.px(0.22)))
        ax, ay = (arm[0][0] * 0.4 + arm[1][0] * 0.6), (arm[0][1] * 0.4 + arm[1][1] * 0.6)
        jewel(r, ax, ay, 0.8, M["vermilion"])
        r.stroke([(arm[2][0] - 1.4, arm[2][1] - 0.4), (arm[2][0] + 1.4, arm[2][1] + 0.4)], GOLD_HI, 0.7)
    if flower and pose == "dance":
        # a pink lotus held up on a long stem
        r.stroke([(12.6, 9.5), (13.2, 3.5)], M["malachite_deep"], 0.4)
        for k in range(5):
            a = -math.pi / 2 + (k - 2) * 0.45
            pm = r.poly([(13.2, 3.4), (13.2 + math.cos(a - 0.25) * 2.5, 3.4 + math.sin(a - 0.25) * 2.5),
                         (13.2 + math.cos(a) * 3.6, 3.4 + math.sin(a) * 3.6), (13.2 + math.cos(a + 0.25) * 2.5, 3.4 + math.sin(a + 0.25) * 2.5)])
            r.c.paint(pm, WHITE, shade=M["lotus_pink"], width=r.px(1.0))
            r.c.ink(pm, LAC, max(0.5, r.px(0.15)))
    # scarf across the shoulders, over the arms
    sm = r.line([(-9, 25), (-3, 23.6), (3, 23.6), (9, 25)], 1.8)
    r.c.paint(sm, scarf, shade=shade(scarf, 0.75), width=r.px(0.6))
    r.c.ink(sm, ink_for(scarf), max(0.5, r.px(0.2)))
    # necklaces
    r.stroke([(-5.2, 24.4), (0, 29), (5.2, 24.4)], GOLD_HI, 0.5)
    r.stroke([(-6.4, 24.4), (-3, 33), (0, 35.5), (3, 33), (6.4, 24.4)], GOLD, 0.35)
    jewel(r, 0, 35.8, 0.9, M["vermilion"])
    for k in (-2, -1, 1, 2):
        jewel(r, k * 1.4, 28.2 - abs(k) * 0.5, 0.42, M["malachite"] if k % 2 else M["azurite"])
    face(r, skin, eyes="open" if pose == "beckon" else "lowered")
    five_leaf_crown(r)
    for sx in (-1, 1):   # earrings
        er = r.ell(sx * 6.1, 15.6, 1.1, 1.3)
        r.c.paint(er & ~r.ell(sx * 6.1, 15.6, 0.55, 0.7), GOLD_HI)
        r.c.ink(er, LAC, max(0.4, r.px(0.12)))


def make(w, h, s, oy=None, ss=2):
    c = Canvas(w, h, ss)
    oy = h - 100 * s - 1 if oy is None else oy
    return c, Rig(c, s, w / 2, oy)


APSARA = {
    "a": dict(skin=H("#f8f1e4"), scarf=M["lotus_pink"], skirt=M["malachite"]),
    "b": dict(skin=H("#f6dcae"), scarf=M["sky_pale"], skirt=M["vermilion"]),
    "c": dict(skin=H("#f2c4b6"), scarf=GOLD_HI, skirt=M["azurite"]),
}


def apsara_hd(k: str):
    c, r = make(256, 384, 3.55)
    devi_hd(c, r, pose="dance" if k != "c" else "offer", **APSARA[k])
    im = c.finish()
    if k == "b":
        from PIL import Image
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return im


# ============================================================================ modern human figures (~128 px)

def flat(r: Rig, m, col, k=0.86, width=2.5, line=HL, w=0.5):
    r.c.paint(m, col, shade=shade(col, k), width=r.px(width))
    if line is not None:
        r.c.ink(m, line, max(0.8, r.px(w)))
    return m


def modern_person(robe, sash, skin, hair=HAIR, pose="still", hair_style="braid", old=False, monk=False, tool=None,
                  w=88, h=128, scale=None):
    s = scale or (h * 0.97 / 100)
    c, r = make(w, h, s, ss=3)
    bend = 3.0 if old else 0.0
    if tool == "hoe":
        r.stroke([(15, 8), (11, 96)], H("#c8a070"), 1.4)
        flat(r, r.poly([(13, 5), (22, 3), (22, 8)], smooth=False), H("#8a9096"))
    if old:
        r.stroke([(17, 40), (19, 99)], H("#6b4630"), 1.3)
    # boots / feet
    for sx in (-1, 1):
        flat(r, r.poly([(sx * 2 - 3.2, 90), (sx * 2 + 3.2, 90), (sx * 2.4 + 3.6, 99.4), (sx * 2.4 - 3.8, 99.4)], smooth=False),
             H("#7a2a22") if not monk else H("#4a2018"))
    # robe
    robe_pts = [(-7.5 + bend, 24), (7.5 + bend, 24), (10, 60), (11.5, 92), (-11.5, 92), (-10, 60)]
    rm = flat(r, r.poly(robe_pts, smooth=False), robe, width=6)
    r.stroke([(-6 + bend, 25), (2 + bend * 0.5, 44), (4, 92)], shade(robe, 0.75), 0.6, clip=rm)
    if monk:
        um = flat(r, r.poly([(-7.5 + bend, 24), (4 + bend, 24), (9, 46), (-8.5, 46)], smooth=False), M["orpiment"], width=4)
    else:
        flat(r, r.poly([(-10.3, 52), (10.3, 52), (10.5, 56), (-10.5, 56)], smooth=False), sash, width=1)
        flat(r, r.poly([(-11.5, 88), (11.5, 88), (11.5, 92), (-11.5, 92)], smooth=False), H("#f0ebe0") if robe[0] < 200 else M["azurite"], width=1)
    # arms
    sk_d = shade(skin, 0.85)
    if pose == "still":
        for sx in (-1, 1):
            flat(r, r.line([(sx * 7.5 + bend, 26), (sx * 9.5 + bend, 38), (sx * 3 + bend, 44)], 4.4), robe, width=1.5)
        flat(r, r.ell(bend, 44, 2.6, 2.4), skin, width=1)
    elif pose == "reach":
        flat(r, r.line([(-7.5, 26), (-15, 33), (-21, 30)], 4.2), robe, width=1.5)
        flat(r, r.ell(-23, 29.5, 2.4, 2.2), skin, width=1)
        flat(r, r.line([(7.5, 26), (9.5, 40), (8, 52)], 4.2), robe, width=1.5)
        flat(r, r.ell(8, 53, 2.2, 2.4), skin, width=1)
    elif pose == "tool":
        flat(r, r.line([(7.5, 26), (12, 24), (13, 16)], 4.2), robe, width=1.5)
        flat(r, r.ell(13.2, 15.4, 2.4, 2.4), skin, width=1)
        flat(r, r.line([(-7.5, 26), (-9.5, 40), (-7, 52)], 4.2), robe, width=1.5)
        flat(r, r.ell(-7, 53, 2.2, 2.4), skin, width=1)
    elif pose == "bowl":
        flat(r, r.line([(-7.5, 26), (-10, 38), (-3, 42)], 4.2), robe, width=1.5)
        flat(r, r.line([(7.5, 26), (10, 38), (3, 42)], 4.2), skin if monk else robe, width=1.5)
        flat(r, r.poly([(-5.5, 40), (5.5, 40), (4, 45), (-4, 45)]), H("#5a3a28"))
    if old:
        flat(r, r.line([(7.5 + bend, 26), (14, 34), (17, 40)], 4.0), robe, width=1.5)
        flat(r, r.ell(17.4, 40.5, 2.3, 2.3), skin, width=1)
    # head
    hx_ = bend * 1.6
    flat(r, r.poly([(hx_ - 2.3, 17), (hx_ + 2.3, 17), (hx_ + 2.5, 25), (hx_ - 2.5, 25)], smooth=False), skin, width=1, line=None)
    fm = r.poly([(hx_ - 6, 9), (hx_ - 5.6, 15), (hx_ - 3, 19.5), (hx_, 20.4), (hx_ + 3, 19.5), (hx_ + 5.6, 15), (hx_ + 6, 9),
                 (hx_ + 4, 4), (hx_, 3), (hx_ - 4, 4)])
    flat(r, fm, skin, width=2.2)
    hair_c = H("#e8e4dc") if old else hair
    if not monk:
        cap = r.poly([(hx_ - 6.3, 12), (hx_ - 6, 6), (hx_ - 3, 2.6), (hx_, 2), (hx_ + 3, 2.6), (hx_ + 6, 6), (hx_ + 6.3, 12),
                      (hx_ + 5, 8), (hx_ + 1, 6.6), (hx_ - 4.5, 8)])
        flat(r, cap, hair_c, width=1.2, line=None if not old else H("#a8a49c"))
        if hair_style == "braid" and not old:
            r.stroke([(hx_ + 5.6, 11), (hx_ + 7.2, 20), (hx_ + 6.4, 32), (hx_ + 6.8, 40)], hair, 1.6)
            r.stroke([(hx_ + 6.8, 40), (hx_ + 6.8, 44)], M["vermilion"], 1.4)
    else:
        r.stroke([(hx_ - 5, 6.5), (hx_, 4.2), (hx_ + 5, 6.5)], shade(skin, 0.85), 0.8)
    ey = 12.2
    for sx in (-1, 1):
        if old or monk:
            r.stroke([(hx_ + sx * 1.4, ey), (hx_ + sx * 4, ey)], HL, 0.5)
        else:
            r.c.paint(r.ell(hx_ + sx * 2.6, ey, 0.9, 0.95), H("#201818"))
        r.stroke([(hx_ + sx * 1.2, ey - 2.4), (hx_ + sx * 4.4, ey - 2.6)], HL if not old else H("#b0aaa0"), 0.45)
    r.stroke([(hx_ - 1.4, 16.6), (hx_, 17.1), (hx_ + 1.4, 16.6)], H("#a8443a"), 0.55)
    for sx in (-1, 1):
        r.c.paint(r.ell(hx_ + sx * 3.9, 14.6, 1.4, 0.9), mix(skin, M["lotus_pink"], 0.5))
    if old:
        r.stroke([(hx_ - 4, 15.8), (hx_ - 3, 17.6)], shade(skin, 0.8), 0.3)
        r.stroke([(hx_ + 4, 15.8), (hx_ + 3, 17.6)], shade(skin, 0.8), 0.3)
    return c.finish()


def lying_modern(kind, w=160, h=128):
    s = h / 100 * 0.97
    c, r = make(w, h, s, ss=3)
    if kind == "sick":
        flat(r, r.poly([(-58, 92), (58, 92), (58, 99.5), (-58, 99.5)], smooth=False), H("#8a5a38"), width=2)
        for x in range(-54, 56, 8):
            r.stroke([(x, 93), (x, 99)], H("#c89a58"), 0.5)
        flat(r, r.ell(-44, 84, 11, 7.5), H("#f0ebe0"), width=3)
        flat(r, r.ell(-40, 80, 7, 6.5), mix(M["skin_light"], M["celadon"], 0.4), width=2)
        flat(r, r.poly([(-47, 76), (-44, 73.5), (-38, 73.6), (-34, 77), (-40, 76)]), HAIR, line=None)
        r.stroke([(-43, 80), (-40.5, 80)], HL, 0.5)
        r.stroke([(-38, 80), (-36, 80)], HL, 0.5)
        flat(r, r.poly([(-34, 78), (40, 76), (54, 82), (52, 92), (-34, 92)]), H("#3a68b0"), width=5)
        for x in range(-28, 50, 10):
            r.stroke([(x, 79), (x - 1, 91)], H("#5a88c8"), 0.6)
        flat(r, r.ell(-30, 84, 2.6, 2.2), M["skin_light"], width=1)
        flat(r, r.poly([(40, 86), (50, 86), (49, 91), (41, 91)]), H("#c8b8a0"), width=1)
    else:   # the dead, shrouded on a bier with marigolds
        flat(r, r.poly([(-58, 84), (58, 84), (58, 89), (-58, 89)], smooth=False), H("#7a5034"))
        for sx in (-1, 1):
            flat(r, r.poly([(sx * 52 - 2, 89), (sx * 52 + 2, 89), (sx * 52 + 2, 99.5), (sx * 52 - 2, 99.5)], smooth=False), H("#7a5034"))
        sh = flat(r, r.poly([(-54, 84), (-50, 72), (-38, 67), (30, 68), (50, 74), (55, 84)]), H("#f4f1ea"), width=6)
        for x in (-30, -10, 10, 30):
            r.stroke([(x, 68.5), (x + 2, 83)], H("#d4d0c8"), 0.6, clip=sh)
        flat(r, r.poly([(-55, 77), (55, 77), (55, 79.5), (-55, 79.5)], smooth=False), H("#f0c040"), width=0.6, line=None)
        for x in range(-50, 54, 9):
            fm = r.ell(x, 78.5, 2.6, 2.6)
            r.c.paint(fm, H("#ffa030"), shade=H("#e06010"), width=r.px(1.6))
    return c.finish()


def phone_modern(w=64, h=128):
    s = h / 100 * 0.97
    c, r = make(w, h, s, ss=3)
    flat(r, r.poly([(-14, 88), (14, 88), (14, 99.5), (-14, 99.5)], smooth=False), H("#6b4630"), width=2)
    body = flat(r, r.poly([(-10, 50), (10, 50), (10, 88), (-10, 88)], smooth=False), H("#24242c"), line=H("#101014"))
    scr = r.poly([(-8.4, 52.5), (8.4, 52.5), (8.4, 84), (-8.4, 84)], smooth=False)
    r.c.gradient(scr, [H("#d8ecff"), H("#7ab0f0")], axis=1, lo=r.oy + 52 * s, hi=r.oy + 84 * s)
    for y, wd in ((57, 12), (62, 9), (69, 12), (74, 7)):
        flat(r, r.poly([(-6.5, y), (-6.5 + wd, y), (-6.5 + wd, y + 2.6), (-6.5, y + 2.6)], smooth=False), WHITE, line=None, width=0.5)
    flat(r, r.ell(5, 58.5, 1.6, 1.6), H("#ff4a3a"), line=None, width=0.5)
    for sx in (-1, 1):    # buzz marks
        for k in range(3):
            r.stroke([(sx * (13 + k * 2.4), 60 + k * 3), (sx * (14.4 + k * 2.4), 64 + k * 3)], H("#e8b23a"), 0.7)
    return c.finish()


# ============================================================================ gods props

def garland_hd(wilt=0, w=192, h=256):
    c = Canvas(w, h, 2)
    fresh = [M["lotus_pink"], WHITE, M["orpiment"], M["vermilion"], H("#f8a8c8")]
    dead = H("#8a6a4a")
    sag = wilt * 10
    k = min(1.0, wilt / 3)
    rng = np.random.default_rng(7 + wilt)
    c.stroke([(96, 22), (24, 70)], H("#8a6420"), 2)
    c.stroke([(96, 22), (168, 70)], H("#8a6420"), 2)
    jm = c.circle(96, 20, 9)
    c.paint(jm, GOLD_HI, shade=M["ochre_gold_shadow"], width=6, light=(-1, -1))
    c.ink(jm, LAC, 1.2)
    pts = [(96 - math.cos(math.pi * t) * 72, 70 + math.sin(math.pi * t) * (96 + sag)) for t in np.linspace(0, 1, 26)]
    for i, (x, y) in enumerate(pts):
        if wilt >= 2 and rng.random() < 0.13 * wilt:
            continue
        col = mix(fresh[i % 5], dead, k)
        rr = 11 - 1.6 * wilt
        for p in range(5):
            a = p * 2 * math.pi / 5 + i
            pm = c.circle(x + math.cos(a) * rr * 0.5, y + math.sin(a) * rr * 0.5 + wilt * 0.8, rr * 0.55)
            c.paint(pm, mix(WHITE, dead, k * 0.8) if p % 2 else col, shade=shade(col, 0.6), width=rr * 0.35)
            c.ink(pm, LAC, 0.8)
        cm = c.circle(x, y, rr * 0.28)
        c.paint(cm, mix(M["orpiment"], dead, k), shade=mix(M["ochre_gold_shadow"], dead, k), width=2)
        if wilt == 0 and i % 3 == 0:
            for sx in (-1, 1):
                lm = c.ellipse(x + sx * 8, y - 3, x + sx * 16, y + 3)
                c.paint(lm, M["malachite"], shade=M["malachite_deep"], width=2)
    by = 70 + 96 + sag
    c.stroke([(96, by + 8), (96, by + 40)], mix(GOLD, dead, k), 2)
    for t in range(5):
        c.stroke([(96, by + 30), (90 + t * 3, by + 52)], mix(GOLD_HI, dead, k), 1)
    for _ in range(wilt * 5):
        x, y = rng.uniform(30, 160), rng.uniform(h - 18, h - 4)
        c.paint(c.ellipse(x - 3, y - 2, x + 3, y + 2), mix(M["lotus_pink"], dead, 0.6))
    return c.finish()


def descent_hd(w=384, h=384):
    c = Canvas(w, h, 2)
    hole = c.ellipse(40, 120, 344, 380)
    c.gradient(hole, [H("#6a9ad8"), H("#2a5aa8")], axis=1, lo=120, hi=380)
    # far below: blue-green (qinglu) hills of the human realm
    for (cx, base, wd, ht, col) in ((110, 330, 150, 80, M["malachite"]), (250, 340, 170, 95, H("#2e7a50")),
                                    (190, 360, 220, 60, M["malachite_light"])):
        pts = [(cx - wd / 2 + wd * t, base - ht * math.sin(math.pi * t) ** 0.7) for t in np.linspace(0, 1, 20)] + [(cx + wd / 2, 380), (cx - wd / 2, 380)]
        m = c.poly(pts) & hole
        c.paint(m, col, shade=H("#1f5a3c"), width=26, light=(0, 1), light_c=H("#c8e0b0"))
        c.ink(m, INDIGO, 1.2)
    # steps of cloud-white stone descending into the opening
    for i in range(6):
        y = 220 + i * 22
        wd = 110 - i * 14
        sm = c.rect(192 - wd, y, 192 + wd, y + 16)
        c.paint(sm, WHITE, shade=H("#b8c8e0"), width=6, light=(0, -1))
        c.ink(sm, H("#6a86b8"), 1.2)
        c.stroke([(192 - wd + 6, y + 3), (192 + wd - 6, y + 3)], GOLD, 0.8)
    for (x, y, r, lobes) in ((70, 150, 34, 3), (170, 118, 38, 4), (290, 130, 36, 3), (340, 220, 30, 3), (40, 260, 30, 3),
                             (70, 352, 30, 4), (316, 350, 30, 4), (190, 372, 22, 3)):
        cloud_hd(c, x, y, r, WHITE, M["lotus_pink"] if (x + y) % 3 else M["sky_pale"], ink=H("#3a64c0"), lobes=lobes)
    out = c.finish()
    a = np.array(out)
    a[-1:, :, 3] = a[-1:, :, 3]
    return out


# ============================================================================ finale

def bodhi_hd(n=512):
    c = Canvas(n, n, 2)
    trunk, trunk_d = H("#c8a070"), H("#6b4630")
    tm = c.poly([(200, 511), (222, 420), (214, 340), (180, 300), (210, 290), (240, 320), (256, 260), (276, 320), (300, 290),
                 (330, 300), (296, 342), (290, 420), (312, 511)], smooth=True, n=6)
    c.paint(tm, trunk, shade=trunk_d, width=34, light=(-1, 0), light_c=H("#f0d8a8"))
    for pts in ([(236, 505), (240, 420), (232, 350)], [(276, 505), (272, 420), (282, 350)], [(256, 500), (258, 400)]):
        c.stroke(pts, trunk_d, 2.2, smooth=True, clip=tm)
    c.ink(tm, LAC, 1.8)
    for side in (-1, 1):
        rm = c.poly([(256 + side * 40, 511), (256 + side * 70, 490), (256 + side * 110, 511)], smooth=False)
        c.paint(rm, trunk, shade=trunk_d, width=10)
        c.ink(rm, LAC, 1.4)
    # pennants (prayer scarves) tied to the trunk
    for i, col in enumerate((M["azurite"], WHITE, M["vermilion"], M["malachite"], M["orpiment"])):
        y = 380 + i * 7
        c.stroke([(220, y), (196 - i * 6, y + 30 + i * 4)], col, 4, smooth=False)
    from textures_hd import heart_leaf
    rng = np.random.default_rng(64)
    masses = [(256, 150, 150), (130, 200, 105), (382, 200, 105), (180, 90, 95), (330, 90, 95), (70, 260, 70), (442, 260, 70),
              (256, 250, 120)]
    canopy = np.zeros((c.H, c.W), bool)
    for (x, y, r) in masses:
        canopy |= c.circle(x, y, r)
    c.paint(canopy, H("#2e7a50"), shade=M["malachite_deep"], width=60, power=0.7)
    c.ink(canopy, INDIGO, 2.0)
    for _ in range(420):
        x, y = rng.uniform(10, 500), rng.uniform(10, 380)
        xi, yi = int(x * 2), int(y * 2)
        if not canopy[min(yi, c.H - 1), min(xi, c.W - 1)]:
            continue
        g = rng.random()
        col = M["malachite"] if g < 0.45 else (M["malachite_light"] if g < 0.7 else H("#3a9a64"))
        heart_leaf(c, x, y, rng.uniform(9, 14), rng.uniform(-0.5, 0.5) + math.pi * (0 if y > 150 else 0), col, M["malachite_deep"], clip=canopy)
    for _ in range(22):   # small figs, gold-red
        x, y = rng.uniform(60, 450), rng.uniform(60, 330)
        if canopy[int(y * 2), int(x * 2)]:
            fm = c.circle(x, y, 3.2)
            c.paint(fm, M["vermilion"], shade=M["cinnabar_deep"], width=2, light=(-1, -1), light_c=GOLD_HI)
    return c.finish()


def morning_star_hd(n=128):
    c = Canvas(n, n, 2)
    cx = cy = n / 2
    for k in range(16):
        a = k * math.pi / 8
        ln = n * (0.48 if k % 4 == 0 else (0.32 if k % 2 == 0 else 0.2))
        wd = n * 0.035
        pts = [(cx + math.cos(a) * ln, cy + math.sin(a) * ln), (cx + math.cos(a + 1.5708) * wd, cy + math.sin(a + 1.5708) * wd),
               (cx - math.cos(a + 1.5708) * wd, cy - math.sin(a + 1.5708) * wd)]
        m = c.poly(pts)
        c.paint(m, WHITE, shade=GOLD_HI, width=wd * 0.8)
    core = c.circle(cx, cy, n * 0.12)
    c.paint(core, WHITE, shade=H("#fff0c0"), width=n * 0.08)
    c.ink(core, GOLD_HI, 1.2)
    return c.finish()


def petals_hd(w=192, h=256):
    c = Canvas(w, h, 2)
    rng = np.random.default_rng(11)
    for _ in range(14):
        x, y = rng.uniform(20, w - 20), rng.uniform(30, h - 20)
        a = rng.uniform(0, math.pi)
        s = rng.uniform(9, 15)
        ca, sa = math.cos(a), math.sin(a)
        loc = [(0, -1.2), (0.55, -0.4), (0.45, 0.5), (0, 1.0), (-0.45, 0.5), (-0.55, -0.4)]
        pm = c.poly([(x + (px * ca - py * sa) * s, y + (px * sa + py * ca) * s) for px, py in loc], smooth=True, n=6)
        c.paint(pm, WHITE, shade=H("#f6d4d0"), width=s * 0.4)
        c.ink(pm, H("#b86058"), 0.9)
        c.stroke([(x - sa * s * 0.9, y + ca * s * 0.9 * -1), (x + sa * s * 0.7, y - ca * s * 0.7 * -1)], H("#e8b0a8"), 0.6, clip=pm)
    return c.finish()


def mara_weapon_hd(w=192, h=256):
    c = Canvas(w, h, 2)
    cx, cy = 96, 120
    for dx in (-60, -28, 28, 60):
        x = cx + dx
        shaft = c.line_mask([(x, 30), (x + dx * 0.18, 220)], 3.2)
        c.paint(shaft, H("#d8c8a0"), shade=H("#8a7450"), width=1.5)
        c.ink(shaft, LAC, 0.8)
        head = c.poly([(x + dx * 0.18 - 8, 214), (x + dx * 0.18 + 8, 214), (x + dx * 0.18, 244)], smooth=False)
        c.paint(head, H("#b8c8d8"), shade=H("#5a6a7a"), width=4, light=(-1, 0))
        c.ink(head, INDIGO, 1.0)
        for sx in (-1, 1):
            fm = c.poly([(x, 30), (x + sx * 9, 18), (x + sx * 9, 44), (x, 56)], smooth=False)
            c.paint(fm, M["vermilion"], shade=M["cinnabar_deep"], width=4)
            c.ink(fm, LAC, 0.8)
    disc = c.circle(cx, cy, 48)
    c.paint(disc, H("#a8b4c0"), shade=H("#4a5864"), width=20, light=(-1, -1))
    c.ink(disc, INDIGO, 1.6)
    for k in range(12):
        a = k * math.pi / 6
        tm = c.poly([(cx + math.cos(a - 0.12) * 46, cy + math.sin(a - 0.12) * 46), (cx + math.cos(a) * 62, cy + math.sin(a) * 62),
                     (cx + math.cos(a + 0.12) * 46, cy + math.sin(a + 0.12) * 46)], smooth=False)
        c.paint(tm, H("#c8d4e0"), shade=H("#5a6a7a"), width=3)
        c.ink(tm, INDIGO, 0.9)
    hub = c.circle(cx, cy, 16)
    c.paint(hub, GOLD_HI, shade=M["ochre_gold_shadow"], width=8)
    c.ink(hub, LAC, 1.2)
    for k in range(8):
        a = k * math.pi / 4
        c.stroke([(cx + math.cos(a) * 18, cy + math.sin(a) * 18), (cx + math.cos(a) * 44, cy + math.sin(a) * 44)], H("#4a5864"), 2)
    return c.finish()


def earth_witness_hd(w=288, h=384):
    c, r = make(w, h, 3.5)
    skin = H("#f0d0a0")
    sk_d = mix(skin, M["skin_brown"], 0.6)
    halo_hd(r, 0, 11, 11.5, fill=M["malachite"], rim=GOLD_HI)
    # the earth she rises from: stepped blue-green rocks over ochre ground
    ground = r.poly([(-40, 78), (-30, 70), (-18, 74), (-6, 68), (8, 72), (20, 66), (32, 71), (40, 68), (40, 101), (-40, 101)], smooth=False)
    c.paint(ground, H("#b88048"), shade=H("#6b4630"), width=r.px(8), light=(0, -1), light_c=H("#e8c888"))
    c.ink(ground, LAC, 1.4)
    for (x, y, wd) in ((-28, 82, 14), (10, 86, 18), (28, 80, 12)):
        rm = r.poly([(x - wd, y + 6), (x - wd * 0.6, y - 4), (x, y - 7), (x + wd * 0.6, y - 4), (x + wd, y + 6)])
        c.paint(rm, M["malachite"], shade=M["malachite_deep"], width=r.px(3), light=(0, 1), light_c=M["malachite_light"])
        c.ink(rm, INDIGO, 1.2)
    # body rising (to the hips), green shawl and gold brocade skirt top
    body = r.poly([(-8.2, 23.5), (8.2, 23.5), (9.5, 50), (11, 70), (-11, 70), (-9.5, 50)])
    c.paint(body, M["malachite"], shade=M["malachite_deep"], width=r.px(4))
    filigree(r, body, -12, 44, 12, 70, step=4.2, w=0.2)
    c.ink(body, INDIGO, 1.2)
    chest = r.poly([(-7.2, 23.5), (7.2, 23.5), (6, 32), (-6, 32)])
    c.paint(chest, skin, shade=sk_d, width=r.px(2.5))
    c.ink(chest, LAC, 1.0)
    # long black hair gathered to her right and wrung: a stream of water falls
    hair = r.poly([(-4, 8), (-9, 14), (-13, 24), (-15, 34), (-13.5, 44), (-11, 34), (-8, 22), (-5, 14)])
    c.paint(hair, HAIR, shade=INDIGO, width=r.px(1.4))
    for t in np.linspace(0, 1, 7):
        r.stroke([(-12.5 + t * 1.4, 44 + t * 1), (-12.4 + math.sin(t * 9) * 1.2, 46 + t * 26)], M["sky_pale"], 0.9)
    r.stroke([(-12.5, 46), (-12.8, 74)], WHITE, 0.5)
    pool = r.ell(-12, 75, 9, 2.6)
    c.paint(pool, M["sky_pale"], shade=M["azurite_light"], width=r.px(1.5))
    c.ink(pool, INDIGO, 0.9)
    for sx, pts in ((-1, [(-7.4, 25), (-12, 33), (-12.8, 41)]), (1, [(7.4, 25), (2, 34), (-10.5, 42)])):
        limb(r, pts, 3.6, skin, sk_d, 2.5)
    hm = r.ell(-12.3, 42.4, 2.6, 2.2)
    c.paint(hm, skin, shade=sk_d, width=r.px(0.8))
    c.ink(hm, LAC, 0.9)
    r.stroke([(-5, 24.4), (0, 29), (5, 24.4)], GOLD_HI, 0.5)
    jewel(r, 0, 29.3, 0.8, M["vermilion"])
    face(r, skin, hair_long=False)
    five_leaf_crown(r)
    return c.finish()


# ============================================================================ the finale's high-resolution borrowings

def warden_hd(w=320, h=384):
    """Mara's army member drawn from the hell warden: squat (about 4 heads), ox-headed,
    green, goggle-eyed, tiger-skin skirt, club. No flame aureole."""
    c, r = make(w, h, 3.7)
    body, bd = M["malachite"], M["malachite_deep"]
    for sx in (-1, 1):   # legs in a wide stance, clawed feet
        leg = r.poly([(sx * 4, 66), (sx * 14, 66), (sx * 17, 92), (sx * 7, 92)])
        wet(r, leg, body, width=3)
        foot = r.ell(sx * 13, 96.5, 8, 3.2)
        wet(r, foot, body, width=1.5)
        for k in range(3):
            c.paint(r.ell(sx * (8 + k * 4.5), 99, 1.0, 0.9), WHITE)
    belly = r.ell(0, 52, 21, 22)
    wet(r, belly, body, width=6)
    c.paint(r.ell(0, 56, 11, 12), mix(body, WHITE, 0.3), shade=body, width=r.px(5))
    skirt = r.poly([(-22, 58), (22, 58), (25, 76), (12, 79), (0, 76), (-12, 79), (-25, 76)])
    c.paint(skirt, M["orpiment"], shade=M["minium_orange"], width=r.px(4))
    for x in range(-22, 24, 5):
        r.stroke([(x, 59), (x + 1.4, 66), (x - 0.4, 74)], M["brocade_maroon"], 0.9, clip=skirt)
    c.ink(skirt, LAC, 1.2)
    belt = r.poly([(-22, 55.5), (22, 55.5), (22, 59), (-22, 59)], smooth=False)
    wet(r, belt, M["cinnabar_deep"], width=1)
    for x in (-14, 0, 14):    # bone ornaments on the belt
        c.paint(r.ell(x, 57.2, 1.6, 1.3), M["ivory_aged"])
    # arms: one low with a noose, one swinging the club
    limb(r, [(-18, 36), (-27, 48), (-26, 60)], 7, body, bd)
    c.paint(r.ell(-26, 61, 4, 3.8), body, shade=bd, width=r.px(1.5))
    r.stroke([(-26, 64), (-31, 76), (-24, 86), (-18, 80), (-24, 70)], M["ivory_aged"], 0.8)
    limb(r, [(18, 36), (28, 30), (31, 18)], 7, body, bd)
    club = r.poly([(29, 18), (31, -2), (37, -2), (34, 18)], smooth=False)
    wet(r, club, M["umber"], width=1.2)
    cm = r.ell(34, -1, 6, 4.5)
    wet(r, cm, M["smoke"], width=2)
    for k in range(4):
        c.paint(r.ell(29 + k * 3.3, -4.5 + (k % 2), 0.9, 0.9), WHITE)
    c.paint(r.ell(31.5, 19, 4.4, 4), body, shade=bd, width=r.px(1.5))
    # ox head with horns, flame-orange hair, goggle eyes, fangs
    for sx in (-1, 1):
        horn = r.poly([(sx * 10, 12), (sx * 20, 6), (sx * 23, -3), (sx * 19, 3), (sx * 11, 7)])
        c.paint(horn, M["ivory_aged"], shade=M["smoke"], width=r.px(1.5))
        c.ink(horn, LAC, 1)
    for k, x in enumerate(range(-9, 10, 3)):
        fl = r.poly([(x - 2, 8), (x + (1 if k % 2 else -1) * 1.5, -1 - (k % 2) * 2), (x + 2, 8)])
        c.paint(fl, M["orpiment"], shade=M["minium_orange"], width=r.px(1.2))
        c.ink(fl, LAC, 0.9)
    head = r.poly([(-13, 10), (13, 10), (14, 22), (10, 34), (-10, 34), (-14, 22)])
    wet(r, head, body, width=4)
    muzzle = r.ell(0, 29, 9, 6.5)
    c.paint(muzzle, mix(body, M["skin_light"], 0.55), shade=body, width=r.px(3))
    c.ink(muzzle, INDIGO, 1)
    for sx in (-1, 1):
        c.paint(r.ell(sx * 3.2, 28, 1.3, 1.0), M["brocade_maroon"])
        em = r.ell(sx * 6, 18, 4, 3.8)
        c.paint(em, WHITE, shade=M["celadon"], width=r.px(1))
        c.ink(em, M["vermilion"], 1.3)
        c.paint(r.ell(sx * 6, 18, 1.7, 1.7), BLACK)
        r.stroke([(sx * 2, 13), (sx * 10, 11)], HAIR, 1.2)
        fang = r.poly([(sx * 4.5, 32), (sx * 3, 32), (sx * 3.6, 37)], smooth=False)
        c.paint(fang, WHITE)
    r.stroke([(-6, 33), (6, 33)], M["cinnabar_deep"], 1)
    return c.finish()


def asura_hd(rival=False, w=256, h=384):
    c, r = make(w, h, 3.55)
    skin = M["malachite_light"] if rival else M["malachite"]
    armour = H("#b25b38") if rival else H("#214a5e")
    trim = GOLD_HI if rival else H("#d9a92e")
    for sx in (-1, 1):
        boot = r.poly([(sx * 2, 78), (sx * 8, 78), (sx * 8.5, 99.5), (sx * 1.5, 99.5)], smooth=False)
        wet(r, boot, H("#493627"), width=1.5)
    coat = r.poly([(-11, 25), (11, 25), (13, 60), (14, 82), (-14, 82), (-13, 60)])
    c.paint(coat, armour, shade=shade(armour, 0.5), width=r.px(5))
    for row in range(16):     # lamellar: rows of small laced plates
        y = 28 + row * 3.3
        for k in range(-6, 7):
            x = k * 2.1 + (1.05 if row % 2 else 0)
            pm = r.poly([(x - 0.9, y), (x + 0.9, y), (x + 0.9, y + 2.8), (x, y + 3.3), (x - 0.9, y + 2.8)], smooth=False) & coat
            c.paint(pm, mix(armour, WHITE, 0.25), shade=shade(armour, 0.6), width=r.px(0.6))
        r.stroke([(-13, y + 3), (13, y + 3)], trim, 0.12, clip=coat)
    c.ink(coat, INDIGO, 1.3)
    belt = r.poly([(-12.5, 50), (12.5, 50), (12.8, 53), (-12.8, 53)], smooth=False)
    wet(r, belt, trim, width=0.8, ink=LAC)
    jewel(r, 0, 51.5, 1.3, M["vermilion"])
    for sx in (-1, 1):
        pad = r.ell(sx * 11, 27, 5.5, 3.8)
        wet(r, pad, trim, width=1.2, ink=LAC)
    # matchlock held across the body with a forked rest
    stock = r.poly([(-17, 60), (-15, 55), (-4, 52), (-5, 57)])
    wet(r, stock, H("#734a34"), width=1.2)
    barrel = r.line([(-5, 54.5), (25, 32)], 2.0, smooth=False)
    c.paint(barrel, H("#4a4744"), shade=H("#1b2a4a"), width=r.px(0.8))
    c.ink(barrel, INDIGO, 0.9)
    for t in (0.3, 0.6, 0.85):
        x, y = -5 + 30 * t, 54.5 - 22.5 * t
        r.stroke([(x - 0.8, y - 1.2), (x + 0.8, y + 1.2)], trim, 0.6, smooth=False)
    for dx in (-1.4, 1.4):
        r.stroke([(18, 37), (18 + dx, 46)], M["ivory_aged"], 0.5, smooth=False)
    for pts in ([(-11, 28), (-14, 42), (-5, 53)], [(11, 28), (16, 36), (14, 40)]):
        sl = r.ribbon(pts, 5.2, 3.6) | r.ell(pts[0][0], pts[0][1], 2.6, 2.6)
        c.paint(sl, armour, shade=shade(armour, 0.5), width=r.px(1.6))
        c.ink(sl, INDIGO, 1.1)
        r.stroke([pts[-1], pts[-1]], trim, 1.6)
    for (x, y) in ((-4, 54), (14, 41)):
        hm = r.ell(x, y, 2.6, 2.4)
        wet(r, hm, skin, width=0.9, ink=INDIGO)
    face(r, skin, eyes="open", hair_long=False, urna=False, mouth_col=M["cinnabar_deep"])
    for sx in (-1, 1):     # angry brows over the face
        r.stroke([(sx * 1.0, 9.6), (sx * 4.8, 7.8)], HAIR, 0.7)
    helm = r.poly([(-6.6, 11), (-6.5, 5), (-3.5, 1.5), (0, 0.6), (3.5, 1.5), (6.5, 5), (6.6, 11), (5.5, 7.6), (0, 6.4), (-5.5, 7.6)])
    wet(r, helm, armour, width=1.5, ink=INDIGO)
    r.stroke([(-6.4, 7.8), (0, 6.6), (6.4, 7.8)], trim, 0.6)
    plume = r.poly([(-1, 1), (0, -6), (1, 1)])
    c.paint(plume, GOLD if rival else M["vermilion"], shade=M["cinnabar_deep"], width=r.px(0.6))
    return c.finish()


def tiger_hd(w=384, h=384):
    c = Canvas(w, h, 2)
    s = w / 48
    fur, fd = M["orpiment"], M["minium_orange"]
    for x in (9, 15, 31, 37):
        leg = c.poly([(x * s, 30 * s), ((x + 3.5) * s, 30 * s), ((x + 3.6) * s, 45 * s), ((x - 0.2) * s, 45 * s)], smooth=False)
        c.paint(leg, fur, shade=fd, width=8)
        c.ink(leg, LAC, 1.4)
        paw = c.ellipse((x - 1.2) * s, 43.6 * s, (x + 4.6) * s, 47.8 * s)
        c.paint(paw, fur, shade=fd, width=5)
        c.ink(paw, LAC, 1.4)
    tail = c.line_mask([(7 * s, 22 * s), (2 * s, 14 * s), (3 * s, 6 * s), (7 * s, 4 * s)], 2.2 * s, smooth=True)
    c.paint(tail, fur, shade=fd, width=6)
    c.ink(tail, LAC, 1.2)
    bodym = c.ellipse(5 * s, 15 * s, 41 * s, 36 * s)
    c.paint(bodym, fur, shade=fd, width=34, light=(0, 1), light_c=M["yellow_pale"])
    for x in np.arange(9, 39, 3.2):   # stripes: tapering lac-black strokes
        c.stroke(catmull([(x * s, 16.5 * s), ((x + 1.4) * s, 21 * s), ((x + 0.6) * s, 26 * s)], False, 6), M["brocade_maroon"], 4,
                 clip=bodym)
    c.ink(bodym, LAC, 1.6)
    head = c.ellipse(32 * s, 6 * s, 47.5 * s, 25 * s)
    c.paint(head, fur, shade=fd, width=20, light=(1, 1), light_c=M["yellow_pale"])
    for (x0, y0, x1, y1) in ((35, 9, 38, 12), (40, 7.5, 41, 10.5), (44, 9, 42.5, 12)):
        c.stroke([(x0 * s, y0 * s), (x1 * s, y1 * s)], M["brocade_maroon"], 3)
    c.ink(head, LAC, 1.6)
    for ex in (35, 41.5):
        ear = c.poly([(ex * s, 9 * s), ((ex + 0.5) * s, 4.5 * s), ((ex + 3) * s, 8 * s)], smooth=False)
        c.paint(ear, fur, shade=fd, width=4)
        c.ink(ear, LAC, 1.2)
    muz = c.ellipse(38 * s, 16 * s, 47.5 * s, 24 * s)
    c.paint(muz, WHITE, shade=M["yellow_pale"], width=10)
    c.ink(muz, LAC, 1.2)
    eye = c.ellipse(40.5 * s, 11.5 * s, 44 * s, 14.5 * s)
    c.paint(eye, WHITE)
    c.ink(eye, M["vermilion"], 1.6)
    c.paint(c.circle(42.4 * s, 13 * s, 0.8 * s), BLACK)
    c.stroke([(41 * s, 21.5 * s), (47.5 * s, 21.5 * s)], M["cinnabar_deep"], 3)
    for fx in (42.4, 46.2):
        c.paint(c.poly([(fx * s, 21.5 * s), ((fx + 0.8) * s, 21.5 * s), ((fx + 0.4) * s, 23.4 * s)], smooth=False), WHITE)
    c.paint(c.ellipse(46 * s, 16.5 * s, 47.6 * s, 18 * s), M["cinnabar_deep"])
    return c.finish()


def ghost_figure_hd(w=256, h=384):
    c, r = make(w, h, 3.55)
    skin = H("#ece0c4")
    glow = r.ell(0, 40, 26, 48)
    c.paint(glow, H("#d8c27a"), shade=H("#e9d3a6"), width=r.px(20), alpha=0.85)
    devi_hd(c, r, skin, H("#c9bfb0"), H("#a8b09a"), pose="beckon", halo=False, flower=False)
    # the lower body is still rock: ragged brown tongues climbing over the skirt
    rng = np.random.default_rng(4)
    for x in np.arange(-14, 15, 4):
        tip = 66 + rng.uniform(-6, 6)
        rm = r.poly([(x - 2.8, 101), (x - 1, tip + 6), (x + 0.4, tip), (x + 2.8, 101)])
        c.paint(rm, H("#835739"), shade=H("#3a2a20"), width=r.px(1.8))
        c.ink(rm, LAC, 0.8)
    return c.finish()


def ghost_archway_hd(w=256, h=384):
    c = Canvas(w, h, 2)
    stone, stone_d = H("#835739"), H("#3a2a20")
    frame = c.rect(8, 40, 248, 383)
    c.paint(frame, stone, shade=stone_d, width=40, light=(-1, -1), light_c=H("#ce9e6d"))
    c.stipple(frame, H("#543a26"), 0.08, seed=2)
    c.ink(frame, LAC, 1.6)
    for i, col in enumerate((H("#d8c27a"), H("#ce9e6d"), H("#e8b23a"))):
        m = c.rect(8 + i * 10, 6 + i * 14, 248 - i * 10, 20 + i * 14)
        c.paint(m, col, shade=shade(col, 0.65), width=5)
        c.ink(m, LAC, 1.2)
    open_ = c.rect(58, 140, 198, 383) | c.ellipse(58, 70, 198, 210)
    c.paint(open_, H("#fff2c0"), shade=H("#e2682b"), width=60, power=0.6)
    c.ink(open_, H("#5a1e1a"), 2.0)
    for k in range(4):
        x0 = 70 + k * 30
        c.stroke(catmull([(x0, 150), (x0 + 15, 168), (x0 + 30, 150)], False, 8), GOLD_HI, 1.6)
        c.paint(c.circle(x0 + 15, 178, 3.4), GOLD_HI, shade=GOLD, width=2)
    step = c.rect(30, 360, 226, 383)
    c.paint(step, H("#ce9e6d"), shade=H("#835739"), width=8)
    c.ink(step, LAC, 1.2)
    return c.finish()


def ghost_pickup_hd(w=192, h=256):
    c = Canvas(w, h, 2)
    glow = c.ellipse(16, 150, 176, 250)
    c.paint(glow, H("#f0c860"), shade=H("#faeab8"), width=40, alpha=0.9)
    rice = c.ellipse(46, 160, 146, 222)
    c.paint(rice, WHITE, shade=H("#d8ccb0"), width=18, light=(-1, -1))
    c.stipple(rice, H("#e0d6c0"), 0.25, seed=5)
    c.ink(rice, LAC, 1.2)
    berry = c.circle(96, 162, 10)
    c.paint(berry, M["vermilion"], shade=M["cinnabar_deep"], width=6, light=(-1, -1))
    c.ink(berry, LAC, 1)
    bowl = c.poly([(30, 200), (162, 200), (146, 238), (46, 238)], smooth=False) | c.ellipse(30, 190, 162, 214)
    bowl &= ~c.ellipse(36, 180, 156, 206)
    c.paint(bowl, M["umber"], shade=H("#3a2a20"), width=14, light=(-1, 0), light_c=M["skin_brown"])
    c.ink(bowl, LAC, 1.4)
    c.stroke(catmull([(32, 204), (96, 214), (160, 204)], False, 8), GOLD, 2)
    foot = c.rect(72, 238, 120, 254)
    c.paint(foot, M["umber"], shade=H("#3a2a20"), width=6)
    c.ink(foot, LAC, 1.2)
    return c.finish()


# ============================================================================ build

def build():
    out = []
    S = lambda im, name: out.append(save(im, f"sprites/{name}.png"))
    # gods (and the finale's copies)
    for k in "abc":
        S(apsara_hd(k), f"apsara_{k}")
    S(apsara_hd("a"), "god_dancer")
    for i in range(4):
        S(garland_hd(i), "garland" if i == 0 else f"garland_{i}")
    S(garland_hd(0), "god_garland")
    S(descent_hd(), "descent_stair")
    # finale
    S(bodhi_hd(), "bodhi_tree")
    S(morning_star_hd(), "morning_star")
    S(petals_hd(), "lotus_petals")
    S(mara_weapon_hd(), "mara_weapon")
    S(earth_witness_hd(), "earth_witness")
    S(warden_hd(), "demon_hd")
    S(asura_hd(False), "asura_soldier_hd")
    S(asura_hd(True), "asura_rival_hd")
    S(tiger_hd(), "animal_predator_hd")
    S(ghost_figure_hd(), "ghost_figure_hd")
    S(ghost_archway_hd(), "ghost_archway_hd")
    S(ghost_pickup_hd(), "ghost_pickup_hd")
    S(phone_modern(96, 192), "phone_hd")
    # humans (~128 px, modern)
    S(modern_person(H("#8a2f28"), M["orpiment"], H("#c89070")), "human_parent")
    S(modern_person(H("#3a68b0"), M["vermilion"], H("#e0b890"), pose="reach"), "human_neighbour")
    S(modern_person(H("#6b4630"), M["malachite"], H("#b07850"), pose="tool", tool="hoe"), "human_worker")
    S(modern_person(H("#3c8a5c"), M["orpiment"], H("#e8c098"), w=64, h=128, scale=0.72), "human_child")
    S(modern_person(H("#8c8a86"), H("#8a2f28"), H("#c09070"), old=True), "sight_old_age")
    S(modern_person(H("#8a2f28"), M["orpiment"], H("#b88058"), pose="bowl", monk=True), "sight_renunciant")
    S(lying_modern("sick"), "sight_sickness")
    S(lying_modern("corpse"), "sight_death")
    S(phone_modern(), "phone")
    out.append(save(face_serene_hd(), "hud/face_serene.png"))
    return out


if __name__ == "__main__":
    import sys
    import time
    t = time.time()
    for p in build():
        print(p.name, p.stat().st_size // 1024, "KB")
    print(f"{time.time() - t:.1f}s")


def face_serene_hd(n=56):
    """The gods' HUD face, painted rather than pixelled: a crowned, serene face on a
    malachite halo in a gold-and-maroon brocade frame (drawn 1:1 by the HUD at 56 px)."""
    c = Canvas(n, n, 4, bg=M["brocade_maroon"])
    inner = c.rect(2.5, 2.5, n - 3.5, n - 3.5)
    c.paint(inner, GOLD_HI, shade=M["ochre_gold_shadow"], width=2)
    field = c.rect(5, 5, n - 6, n - 6)
    c.paint(field, H("#2a4fb0"), shade=INDIGO, width=10)
    r = Rig(c, n / 34, n / 2, 6.5)
    halo_hd(r, 0, 13, 13.5, rim=GOLD_HI)
    body = r.poly([(-13, 30), (-8, 24), (8, 24), (13, 30), (14, 40), (-14, 40)])
    c.paint(body & field, H("#f8f1e4"), shade=mix(H("#f8f1e4"), M["lotus_pink"], 0.6), width=r.px(3))
    r.stroke([(-6, 25), (0, 30), (6, 25)], GOLD_HI, 0.6)
    face(r, H("#f8f1e4"))
    five_leaf_crown(r)
    for sx in (-1, 1):
        er = r.ell(sx * 6.1, 15.6, 1.1, 1.3)
        c.paint(er, GOLD_HI)
    c.ink(field, GOLD, 0.8)
    return c.finish("RGB")
