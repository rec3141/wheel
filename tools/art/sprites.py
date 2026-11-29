"""Billboard sprites: assets/sprites/<name>.png (transparent, base on the bottom row).

Scale: every sprite is 48 px tall, which the renderer maps to 1.6 m, so one
pixel is about 3.3 cm everywhere. Props sit low in a 48-px-tall canvas.
Peaceful figures are slim (head about 1/7 of height) and stand on a lotus under
a halo and mandorla; wardens and Mara's army are squat (head about 1/4).
Never an enemy: Buddhas, bodhisattvas, protectors (docs/research/visual.md 7).
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image

from common import BLACK, GOLD, GOLD_HI, INDIGO, LAC, M, WHITE, Fig, hx, mix, save, shade, dither_mask

H = hx
W, HT = 32, 48


def E(x0, y0, x1, y1):
    return lambda d: d.ellipse((x0, y0, x1, y1), fill=255)


def R(x0, y0, x1, y1):
    return lambda d: d.rectangle((x0, y0, x1, y1), fill=255)


def P(*pts):
    return lambda d: d.polygon(list(pts), fill=255)


def L(pts, w=1):
    return lambda d: d.line(pts, fill=255, width=w)


# ---------------------------------------------------------------------------- shared pieces

def lotus_seat(f: Fig, y0, x0=6, x1=25, petal=None, tip=None, pod=None):
    """A row of scalloped petals with a seed-pod line on top (only under the sacred)."""
    petal = petal or M["lotus_pink"]; tip = tip or WHITE; pod = pod or M["orpiment"]
    f.part(R(x0, y0, x1, y0 + 1), pod, ink=LAC)
    n = 5
    w = (x1 - x0 + 1) / n
    for i in range(n):
        cx = x0 + w * i + w / 2
        f.part(E(cx - w / 2 - 0.5, y0 + 1, cx + w / 2 + 0.5, HT - 1 + 4), petal, ink=LAC)
        f.px(int(cx), y0 + 3, tip)
    # cut the ellipses at the bottom edge so the base is flat
    f.a[HT:, :] = 0


def halo(f: Fig, cx, cy, r, fill, rim):
    f.part(E(cx - r, cy - r, cx + r, cy + r), rim, ink=None)
    f.part(E(cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1), fill, ink=None)


def mandorla(f: Fig, box, fill, rim, rays=GOLD):
    x0, y0, x1, y1 = box
    f.part(E(x0, y0, x1, y1), rim, ink=None)
    f.part(E(x0 + 1, y0 + 1, x1 - 1, y1 - 1), fill, ink=None)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    for k in range(14):
        a = k / 14 * 2 * math.pi
        rx, ry = (x1 - x0) / 2 - 2, (y1 - y0) / 2 - 2
        f.px(int(round(cx + math.cos(a) * rx)), int(round(cy + math.sin(a) * ry)), rays)


def peaceful_head(f: Fig, cx, top, skin, hair=None, crown=None, eyes_open=False, ushnisha=True):
    """Oval face, blue hair cap (Buddha) or crown, downcast eyes, long earlobes."""
    hair = hair or M["azurite"]
    f.part(E(cx - 4, top + 1, cx + 3, top + 10), skin, ink=LAC)
    if crown is None:
        f.part(P((cx - 4, top + 4), (cx - 4, top + 2), (cx - 2, top), (cx + 1, top), (cx + 3, top + 2), (cx + 3, top + 4),
                 (cx + 1, top + 3), (cx - 2, top + 3)), hair, ink=INDIGO)
        if ushnisha:
            f.part(E(cx - 2, top - 2, cx + 1, top + 1), hair, ink=INDIGO)
            f.px(cx - 1, top - 2, M["vermilion"])
    else:
        crown(f, cx, top)
    ey = top + 6
    if eyes_open:
        f.pxs([(cx - 2, ey), (cx + 1, ey)], BLACK)
    else:
        f.pxs([(cx - 3, ey), (cx - 2, ey), (cx + 1, ey), (cx + 2, ey)], LAC)
    f.px(cx - 1, ey + 2, shade(skin, 0.8))
    f.px(cx - 1, ey + 3, M["vermilion"]); f.px(cx, ey + 3, M["vermilion"])
    # earlobes
    f.px(cx - 5, ey + 1, skin); f.px(cx - 5, ey + 2, LAC)
    f.px(cx + 4, ey + 1, skin); f.px(cx + 4, ey + 2, LAC)


def five_crown(f: Fig, cx, top, gold=GOLD, jewel=None):
    jewel = jewel or M["vermilion"]
    f.part(P((cx - 4, top + 4), (cx - 4, top + 2), (cx - 2, top + 1), (cx + 1, top + 1), (cx + 3, top + 2), (cx + 3, top + 4),
             (cx - 1, top + 3)), M["azurite"], ink=INDIGO)   # hair line under the crown
    f.part(E(cx - 2, top - 4, cx + 1, top), M["azurite"], ink=INDIGO)                    # topknot
    f.part(R(cx - 4, top + 1, cx + 3, top + 2), gold, ink=None)
    for k, dx in enumerate((-4, -2, 0, 2)):
        f.part(P((cx + dx, top + 1), (cx + dx + 1, top - 2 - (k % 2)), (cx + dx + 2, top + 1)), gold, ink=LAC)
    f.px(cx - 1, top + 1, jewel)
    f.px(cx - 5, top + 3, M["lotus_pink"]); f.px(cx + 4, top + 3, M["lotus_pink"])


def robe_body(f: Fig, cx, sh_y, hem_y, robe, robe_dark, skin, width_sh=5, width_hem=7, right_bare=True,
              hem_col=None):
    """Monastic robe: a long trapezoid with a hem band and the left shoulder covered."""
    f.part(P((cx - width_sh, sh_y + 1), (cx - width_sh + 2, sh_y), (cx + width_sh - 2, sh_y), (cx + width_sh, sh_y + 1),
             (cx + width_hem, hem_y), (cx - width_hem - 1, hem_y)), robe, ink=LAC, dark=robe_dark, dark_side=(-1, 0))
    if hem_col:
        f.part(R(cx - width_hem, hem_y - 1, cx + width_hem - 1, hem_y), hem_col, ink=None)
    if right_bare:
        f.part(P((cx + 1, sh_y), (cx + width_sh - 1, sh_y), (cx + width_sh, sh_y + 2), (cx + width_sh - 1, sh_y + 6),
                 (cx + 2, sh_y + 3)), skin, ink=LAC)
    # folds: two lac lines falling from the shoulder
    f.line([(cx - 2, sh_y + 5), (cx - 4, hem_y - 2)], robe_dark)
    f.line([(cx + 2, sh_y + 8), (cx + 3, hem_y - 2)], robe_dark)


# ---------------------------------------------------------------------------- sages (messengers)

SAGES = {
    # realm: (body colour, robe, robe shadow, implement, mandorla, halo)
    "gods": (H("#f8f4ea"), M["minium_orange"], M["cinnabar_deep"], "lute", M["azurite"], M["malachite"]),
    "asuras": (M["malachite"], H("#214a5e"), INDIGO, "sword", M["lapis_deep"], M["malachite_light"]),
    "humans": (M["orpiment"], M["minium_orange"], M["cinnabar_deep"], "bowl_staff", M["azurite"], M["malachite"]),
    "animals": (M["azurite"], M["minium_orange"], M["cinnabar_deep"], "book", M["malachite_deep"], M["malachite"]),
    "ghosts": (M["cinnabar_deep"], M["orpiment"], M["ochre_gold_shadow"], "vessel", M["azurite"], M["malachite"]),
    "hell": (M["smoke"], M["minium_orange"], M["cinnabar_deep"], "fire_water", M["azurite"], M["malachite"]),
}


def sage(realm: str) -> Image.Image:
    skin, robe, robe_d, implement, mand, hal = SAGES[realm]
    f = Fig(W, HT)
    cx = 16
    mandorla(f, (2, 8, 29, 45), mand, M["minium_orange"])
    halo(f, cx, 9, 8, hal, M["lotus_pink"])
    if implement == "sword":
        # armoured: iron lamellar over the robe, sword raised beside the halo
        robe_body(f, cx, 15, 41, robe, robe_d, skin, width_sh=5, width_hem=6, right_bare=False, hem_col=M["vermilion"])
        for y in range(18, 34, 3):
            f.line([(cx - 4, y), (cx + 4, y)], H("#4f839a"))
        f.part(R(cx - 5, 26, cx + 5, 27), GOLD, ink=None)
    else:
        robe_body(f, cx, 15, 41, robe, robe_d, skin, width_sh=5, width_hem=6,
                  hem_col=M["cinnabar_deep"] if robe != M["cinnabar_deep"] else GOLD)
    # neck and head
    f.part(R(cx - 1, 13, cx + 1, 15), skin, ink=None)
    peaceful_head(f, cx, 3, skin, crown=five_crown if realm == "gods" else None, ushnisha=realm != "gods")
    hand = skin
    if implement == "lute":
        f.part(E(cx - 7, 24, cx - 1, 31), GOLD, ink=LAC)                     # body of the vina
        f.line([(cx - 2, 26), (cx + 6, 17)], M["umber"], 2)                   # neck
        f.px(cx - 4, 27, M["umber"]); f.px(cx - 4, 28, M["umber"])
        f.part(E(cx - 1, 25, cx + 1, 27), hand, ink=LAC)
        f.part(E(cx + 4, 18, cx + 6, 20), hand, ink=LAC)
    elif implement == "sword":
        f.line([(cx + 7, 4), (cx + 7, 21)], M["sky_pale"], 1)
        f.px(cx + 8, 5, WHITE)
        f.part(R(cx + 5, 21, cx + 9, 22), GOLD, ink=LAC)
        f.part(E(cx + 5, 22, cx + 8, 25), hand, ink="auto")
        f.part(E(cx - 3, 22, cx, 25), hand, ink="auto")
    elif implement == "bowl_staff":
        f.line([(cx + 7, 6), (cx + 7, 43)], M["umber"], 1)                     # khakkhara staff
        f.part(E(cx + 5, 3, cx + 9, 8), GOLD, ink=LAC)
        f.px(cx + 7, 5, M["umber"])
        f.part(E(cx + 5, 22, cx + 8, 25), hand, ink=LAC)
        f.part(P((cx - 5, 27), (cx + 1, 27), (cx, 30), (cx - 4, 30)), M["umber"], ink=LAC)   # alms bowl
        f.line([(cx - 5, 27), (cx + 1, 27)], GOLD)
        f.part(E(cx - 4, 29, cx, 32), hand, ink=LAC)
    elif implement == "book":
        f.part(R(cx - 6, 25, cx + 5, 28), M["chalk_white"], ink=INDIGO)     # pecha, wrapped in cloth
        f.part(R(cx - 2, 25, cx + 1, 28), M["vermilion"], ink=None)
        f.part(E(cx - 7, 26, cx - 4, 29), hand, ink="auto")
        f.part(E(cx + 3, 26, cx + 6, 29), hand, ink="auto")
    elif implement == "vessel":
        f.part(E(cx - 4, 22, cx + 3, 29), GOLD, ink=LAC)                      # nectar vase
        f.part(R(cx - 2, 20, cx + 1, 22), GOLD, ink=LAC)
        f.px(cx - 1, 19, WHITE); f.px(cx, 19, M["lotus_pink"])
        f.part(E(cx - 4, 28, cx + 3, 31), hand, ink=LAC)
    elif implement == "fire_water":
        f.part(E(cx - 7, 24, cx - 3, 28), M["azurite_light"], ink=INDIGO)     # water bowl
        f.part(P((cx + 3, 27), (cx + 5, 20), (cx + 7, 27)), M["minium_orange"], ink=LAC)   # flame
        f.px(cx + 5, 25, M["orpiment"]); f.px(cx + 5, 24, M["orpiment"])
        f.part(E(cx - 7, 27, cx - 4, 30), hand, ink=LAC)
        f.part(E(cx + 3, 27, cx + 6, 30), hand, ink=LAC)
    lotus_seat(f, 41)
    return f.image()


# ---------------------------------------------------------------------------- figures

def warden(head="ox", body=None, skirt=None, weapon="club") -> Image.Image:
    """Hell warden: squat (head about 1/4 of height), animal-headed, goggle eyes, fangs,
    tiger-skin skirt, no aureole (that marks enlightened wrathful deities)."""
    body = body or M["malachite"]
    skirt = skirt or M["orange_light"]
    f = Fig(40, HT)
    cx = 20
    bd = shade(body, 0.7)
    # legs in a wide stance, clawed feet
    f.part(P((cx - 9, 34), (cx - 3, 34), (cx - 5, 44), (cx - 11, 44)), body, ink="auto", dark=bd)
    f.part(P((cx + 3, 34), (cx + 9, 34), (cx + 11, 44), (cx + 5, 44)), body, ink="auto", dark=bd)
    f.part(P((cx - 13, 44), (cx - 4, 44), (cx - 4, 47), (cx - 14, 47)), body, ink="auto")
    f.part(P((cx + 4, 44), (cx + 13, 44), (cx + 14, 47), (cx + 4, 47)), body, ink="auto")
    for x in (cx - 13, cx - 10, cx + 11, cx + 13):
        f.px(x, 47, WHITE)
    # belly and chest
    f.part(E(cx - 10, 17, cx + 9, 36), body, ink="auto", dark=bd, dark_side=(1, 1))
    f.part(E(cx - 5, 24, cx + 4, 34), mix(body, WHITE, 0.3), ink=None)
    # tiger-skin skirt with stripes
    f.part(P((cx - 11, 29), (cx + 10, 29), (cx + 12, 38), (cx - 13, 38)), skirt, ink=LAC)
    for x in range(cx - 10, cx + 11, 4):
        f.line([(x, 30), (x + 1, 37)], M["brocade_maroon"])
    f.part(R(cx - 11, 28, cx + 10, 29), M["cinnabar_deep"], ink=None)  # belt
    # arms: left holds a noose low, right swings the weapon high
    f.part(P((cx - 10, 19), (cx - 14, 25), (cx - 15, 31), (cx - 12, 32), (cx - 10, 26), (cx - 7, 21)), body, ink="auto", dark=bd)
    f.part(E(cx - 16, 30, cx - 11, 35), body, ink="auto")
    f.part(E(cx - 19, 33, cx - 13, 39), None or M["chalk_white"], ink=LAC) if weapon == "noose" else None
    f.part(P((cx + 7, 20), (cx + 13, 16), (cx + 15, 11), (cx + 17, 13), (cx + 15, 19), (cx + 9, 24)), body, ink="auto", dark=bd)
    if weapon == "club":
        f.part(P((cx + 13, 13), (cx + 15, 0), (cx + 19, 0), (cx + 17, 13)), M["umber"], ink=LAC)
        f.part(E(cx + 13, 0, cx + 19, 5), M["smoke"], ink=INDIGO)
        f.pxs([(cx + 13, 2), (cx + 19, 2), (cx + 16, -0 + 0)], M["chalk_white"])
    elif weapon == "saw":
        f.part(P((cx + 12, 14), (cx + 19, 0), (cx + 21, 1), (cx + 14, 15)), M["sky_pale"], ink=INDIGO)
        for k in range(0, 13, 2):
            f.px(cx + 19 - k // 2, k, INDIGO)
    elif weapon == "trident":
        f.line([(cx + 15, 16), (cx + 17, 0)], M["umber"])
        f.pxs([(cx + 15, 1), (cx + 15, 0), (cx + 19, 1), (cx + 19, 0), (cx + 17, 0)], M["sky_pale"])
        f.line([(cx + 15, 2), (cx + 19, 2)], M["sky_pale"])
    f.part(E(cx + 12, 10, cx + 17, 15), body, ink="auto")   # fist
    # head
    hy = 2
    if head == "ox":
        f.part(P((cx - 9, hy + 3), (cx - 13, hy - 1), (cx - 11, hy + 5)), M["ivory_aged"], ink=LAC)   # horns
        f.part(P((cx + 8, hy + 3), (cx + 12, hy - 1), (cx + 10, hy + 5)), M["ivory_aged"], ink=LAC)
        f.part(E(cx - 9, hy + 1, cx + 8, hy + 15), body, ink="auto", dark=bd)
        f.part(E(cx - 6, hy + 10, cx + 5, hy + 18), mix(body, M["skin_light"], 0.55), ink="auto")   # muzzle
        f.pxs([(cx - 3, hy + 13), (cx + 2, hy + 13)], M["brocade_maroon"])                        # nostrils
    elif head == "tiger":
        f.part(E(cx - 10, hy + 1, cx + 9, hy + 17), M["orpiment"], ink=LAC, dark=M["minium_orange"])
        for x in (cx - 7, cx - 3, cx + 2, cx + 6):
            f.line([(x, hy + 2), (x + (1 if x < cx else -1), hy + 5)], M["brocade_maroon"])
        f.part(E(cx - 5, hy + 11, cx + 4, hy + 17), WHITE, ink=LAC)
        f.part(P((cx - 10, hy + 3), (cx - 9, hy - 1), (cx - 6, hy + 2)), M["orpiment"], ink=LAC)
        f.part(P((cx + 9, hy + 3), (cx + 8, hy - 1), (cx + 5, hy + 2)), M["orpiment"], ink=LAC)
    elif head == "bird":
        f.part(E(cx - 8, hy + 1, cx + 7, hy + 15), body, ink="auto", dark=bd)
        f.part(P((cx - 3, hy + 9), (cx + 3, hy + 9), (cx, hy + 18)), M["orpiment"], ink=LAC)       # beak
        for k in range(5):
            f.part(P((cx - 6 + k * 3, hy + 2), (cx - 5 + k * 3, hy - 3 - (k % 2) * 2), (cx - 3 + k * 3, hy + 2)),
                   M["vermilion"], ink=LAC)
    elif head == "boar":
        f.part(E(cx - 9, hy + 1, cx + 8, hy + 15), body, ink="auto", dark=bd)
        f.part(R(cx - 4, hy + 11, cx + 3, hy + 17), mix(body, M["lotus_pink"], 0.5), ink="auto")
        f.part(P((cx - 6, hy + 13), (cx - 8, hy + 7), (cx - 5, hy + 12)), WHITE, ink=LAC)            # tusks
        f.part(P((cx + 5, hy + 13), (cx + 7, hy + 7), (cx + 4, hy + 12)), WHITE, ink=LAC)
        f.part(P((cx - 9, hy + 4), (cx - 11, hy), (cx - 6, hy + 2)), body, ink="auto")              # ears
        f.part(P((cx + 8, hy + 4), (cx + 10, hy), (cx + 5, hy + 2)), body, ink="auto")
    # goggle eyes: white discs, round black pupils, red rims
    for ex in (cx - 6, cx + 2):
        f.part(E(ex, hy + 5, ex + 4, hy + 9), WHITE, ink=M["vermilion"])
        f.px(ex + 2, hy + 7, BLACK); f.px(ex + 2, hy + 6, BLACK)
    # angry brows and flame hair
    f.line([(cx - 7, hy + 4), (cx - 2, hy + 6)], M["brocade_maroon"])
    f.line([(cx + 1, hy + 6), (cx + 6, hy + 4)], M["brocade_maroon"])
    if head in ("ox", "boar"):
        for k, x in enumerate(range(cx - 6, cx + 6, 3)):
            f.part(P((x, hy + 3), (x + 1, hy - 2 - k % 2), (x + 3, hy + 3)), M["minium_orange"], ink=LAC)
    # fangs
    if head != "bird":
        my = hy + (16 if head in ("ox", "tiger") else 17)
        f.line([(cx - 3, my - 1), (cx + 2, my - 1)], M["brocade_maroon"])
        f.px(cx - 3, my, WHITE); f.px(cx + 2, my, WHITE)
    return f.image()


def hungry_ghost() -> Image.Image:
    """Preta: pale belly-dominant body, needle neck, pinhole mouth with a 2-px flame,
    stick limbs, wild black hair. A figure of pity, not a target."""
    f = Fig(W, HT)
    cx = 16
    skin, sk_d, sk_dd = H("#f3ebdf"), H("#c9bfb0"), H("#928169")
    # stick legs with knobbed knees, splayed feet
    for sx in (-1, 1):
        f.line([(cx + sx * 3, 37), (cx + sx * 5, 42), (cx + sx * 4, 46)], LAC)
        f.px(cx + sx * 5, 42, sk_dd)
        f.line([(cx + sx * 4, 47), (cx + sx * 7, 47)], LAC)
    # swollen belly with a dry-stippled shadow band
    m = f.part(E(cx - 10, 17, cx + 9, 39), skin, ink=LAC)
    ys, xs = np.mgrid[0:HT, 0:W]
    t = np.clip(((xs - cx) * 0.6 + (ys - 28)) / 12.0, 0, 1)
    sh = m & dither_mask(t) & ~Fig.border(m)
    f.a[sh, :3] = sk_d
    f.px(cx, 32, sk_dd); f.px(cx - 1, 31, sk_dd)
    # narrow chest, ribs
    f.part(E(cx - 4, 12, cx + 3, 20), skin, ink=LAC)
    for y in (15, 17):
        f.line([(cx - 3, y), (cx - 1, y)], sk_d); f.line([(cx + 1, y), (cx + 2, y)], sk_d)
    # stick arms reaching up, cupped hands empty
    f.line([(cx - 4, 14), (cx - 9, 19), (cx - 11, 12)], LAC)
    f.line([(cx + 3, 14), (cx + 8, 19), (cx + 10, 12)], LAC)
    f.pxs([(cx - 12, 11), (cx - 10, 11), (cx + 9, 11), (cx + 11, 11)], LAC)
    # needle neck and big skull-like head
    f.line([(cx - 1, 9), (cx - 1, 12)], LAC)
    f.part(E(cx - 6, 0, cx + 5, 10), skin, ink=LAC, dark=sk_d)
    # wild hair (black is allowed for hair)
    for (x0, y0, x1, y1) in ((cx - 5, 2, cx - 9, 0), (cx - 3, 1, cx - 5, -1), (cx + 2, 1, cx + 4, -1), (cx + 4, 2, cx + 8, 0),
                             (cx - 6, 4, cx - 9, 6), (cx + 5, 4, cx + 8, 6)):
        f.line([(x0, y0), (x1, y1)], BLACK)
    f.part(P((cx - 6, 4), (cx - 5, 1), (cx, 0), (cx + 4, 1), (cx + 5, 4), (cx + 1, 2), (cx - 2, 2)), BLACK, ink=None)
    # sunken eyes, pinhole mouth and the flame that comes from it
    f.pxs([(cx - 4, 5), (cx - 3, 5), (cx + 1, 5), (cx + 2, 5)], sk_dd)
    f.pxs([(cx - 3, 5), (cx + 1, 5)], BLACK)
    f.px(cx - 1, 8, LAC)
    f.px(cx - 1, 9, M["minium_orange"]); f.px(cx, 9, M["orpiment"]); f.px(cx, 10, M["minium_orange"]); f.px(cx + 1, 9, M["vermilion"])
    return f.image()


def devi(skin=None, scarf=None, skirt=None, glow=None) -> Fig:
    """A deva or devi in god-realm colours: white skin, gold crown, pink and gold scarves."""
    skin = skin or H("#f8f4ea"); scarf = scarf or M["lotus_pink"]; skirt = skirt or M["malachite"]
    f = Fig(W, HT)
    cx = 16
    if glow is not None:
        g = np.zeros((HT, W))
        ys, xs = np.mgrid[0:HT, 0:W]
        g = 1 - np.hypot((xs - cx) / 15, (ys - 20) / 26)
        m = dither_mask(np.clip(g * 1.3, 0, 1) * 0.55)
        f.a[m, :3] = glow; f.a[m, 3] = 255
    # fluttering scarf loops behind
    f.line([(cx - 5, 15), (cx - 10, 22), (cx - 8, 30), (cx - 11, 38)], scarf, 2)
    f.line([(cx + 5, 15), (cx + 10, 20), (cx + 9, 28), (cx + 12, 35)], GOLD, 2)
    # skirt (dhoti) to the ankles
    f.part(P((cx - 5, 24), (cx + 4, 24), (cx + 6, 44), (cx - 7, 44)), skirt, ink="auto", dark=shade(skirt, 0.7), dark_side=(-1, 0))
    f.part(R(cx - 5, 24, cx + 4, 25), GOLD, ink=None)
    f.line([(cx - 1, 26), (cx - 2, 43)], shade(skirt, 0.7))
    f.part(R(cx - 4, 44, cx - 1, 46), skin, ink=LAC); f.part(R(cx + 1, 44, cx + 4, 46), skin, ink=LAC)
    f.part(R(cx - 5, 46, cx + 5, 47), GOLD, ink=None)
    # slim torso, jewellery
    f.part(P((cx - 4, 14), (cx + 3, 14), (cx + 2, 24), (cx - 3, 24)), skin, ink=LAC)
    f.line([(cx - 3, 16), (cx - 1, 19), (cx + 2, 16)], GOLD)
    # arms: one raised holding a flower, one low in the gesture of giving
    f.part(P((cx + 3, 15), (cx + 6, 19), (cx + 8, 13), (cx + 9, 14), (cx + 7, 21), (cx + 3, 18)), skin, ink=LAC)
    f.part(E(cx + 6, 9, cx + 10, 13), M["lotus_pink"], ink=LAC)
    f.px(cx + 8, 11, GOLD_HI)
    f.part(P((cx - 4, 15), (cx - 7, 22), (cx - 6, 26), (cx - 4, 26), (cx - 5, 21), (cx - 3, 18)), skin, ink=LAC)
    # scarf across the shoulders
    f.line([(cx - 5, 15), (cx + 5, 15)], scarf, 2)
    peaceful_head(f, cx, 4, skin, crown=five_crown, eyes_open=True)
    return f


def lure_levels() -> list[Image.Image]:
    """Lure: a devi that sharpens with dwell and ends as plain wall (preta rock).
    0: coarse 4x blocks, soft; 1: 2x blocks; 2: full detail, stiff, rock showing through;
    3: a slab of the hungry-ghost wall texture."""
    from textures import ghosts
    full = devi(glow=H("#c9b56a")).image()
    out = []
    small = full.resize((W // 4, HT // 4), Image.BOX).resize((W, HT), Image.NEAREST)
    out.append(_alpha_hard(small, 0.35))
    mid = full.resize((W // 2, HT // 2), Image.BOX).resize((W, HT), Image.NEAREST)
    out.append(_alpha_hard(mid, 0.4))
    wall = ghosts()["wall"].convert("RGBA")
    wall_patch = wall.crop((16, 12, 16 + W, 12 + HT)) if wall.height >= 12 + HT else wall.resize((W, HT))
    # level 2: the figure is a stain on the rock; crisp, colours sliding to brown
    a = np.array(full).astype(float)
    wp = np.array(wall_patch).astype(float)
    m = a[..., 3] > 0
    a[..., :3] = np.where(m[..., None], a[..., :3] * 0.55 + wp[..., :3] * 0.45, 0)
    out.append(Image.fromarray(a.astype(np.uint8), "RGBA"))
    # level 3: the wall itself, a slab with the figure's outline only just visible
    slab = np.array(wall_patch)
    slab[..., 3] = 255
    edge = Fig.border(m)
    slab[edge, :3] = (slab[edge, :3].astype(int) * 0.85).astype(np.uint8)
    out.append(Image.fromarray(slab, "RGBA"))
    return out


def _alpha_hard(im: Image.Image, thr: float) -> Image.Image:
    a = np.array(im)
    a[..., 3] = np.where(a[..., 3] > thr * 255, 255, 0)
    return Image.fromarray(a, "RGBA")


def layperson(robe=None, sash=None, skin=None, hair=BLACK, pose="still") -> Fig:
    """Tibetan layperson in a chuba: wrap robe, sash, boots, braided black hair."""
    robe = robe or M["umber"]; sash = sash or M["vermilion"]; skin = skin or M["skin_brown"]
    f = Fig(W, HT)
    cx = 16
    # boots
    f.part(R(cx - 5, 43, cx - 1, 47), M["lac_red"], ink=LAC)
    f.part(R(cx + 1, 43, cx + 5, 47), M["lac_red"], ink=LAC)
    # chuba
    f.part(P((cx - 6, 14), (cx + 5, 14), (cx + 7, 44), (cx - 8, 44)), robe, ink="auto", dark=shade(robe, 0.72), dark_side=(-1, 0))
    f.line([(cx - 5, 15), (cx + 3, 27)], shade(robe, 0.65))                     # wrap overlap
    f.part(R(cx - 7, 27, cx + 6, 29), sash, ink="auto")
    f.part(R(cx - 7, 42, cx + 6, 44), M["chalk_white"] if robe != M["chalk_white"] else M["azurite"], ink="auto")  # fur hem
    if pose == "still":
        # hands together at the chest
        f.part(P((cx - 6, 15), (cx - 8, 24), (cx - 2, 24), (cx - 3, 20)), robe, ink="auto")
        f.part(P((cx + 5, 15), (cx + 7, 24), (cx + 1, 24), (cx + 2, 20)), robe, ink="auto")
        f.part(E(cx - 2, 20, cx + 1, 24), skin, ink=LAC)
    elif pose == "reach":
        f.part(P((cx - 6, 15), (cx - 12, 20), (cx - 13, 18), (cx - 7, 13)), robe, ink="auto")
        f.part(E(cx - 15, 16, cx - 12, 19), skin, ink=LAC)
        f.part(P((cx + 5, 15), (cx + 7, 26), (cx + 4, 26), (cx + 3, 18)), robe, ink="auto")
        f.part(E(cx + 4, 25, cx + 7, 28), skin, ink=LAC)
    # head
    f.part(R(cx - 1, 12, cx + 1, 14), skin, ink=None)
    f.part(E(cx - 4, 3, cx + 3, 13), skin, ink=LAC)
    f.part(P((cx - 4, 8), (cx - 4, 4), (cx - 1, 2), (cx + 2, 2), (cx + 3, 4), (cx + 3, 8), (cx + 2, 5), (cx - 3, 5)), hair, ink=None)
    f.line([(cx + 3, 7), (cx + 5, 14), (cx + 4, 20)], hair)                      # braid
    f.px(cx + 4, 21, M["vermilion"]); f.px(cx + 4, 22, M["vermilion"])
    f.pxs([(cx - 2, 8), (cx + 1, 8)], BLACK)
    f.px(cx - 1, 10, shade(skin, 0.8)); f.px(cx - 1, 11, LAC)
    f.px(cx - 4, 9, M["lotus_pink"]); f.px(cx + 3, 9, M["lotus_pink"])
    return f


def echo(fire=False) -> Image.Image:
    """The player's past life replaying: a pale figure (the renderer tints it blue-grey)."""
    f = layperson(robe=M["ivory_aged"], sash=M["sky_pale"], skin=M["chalk_white"], hair=M["smoke_dark"],
                  pose="still")
    if fire:
        f = layperson(robe=M["ivory_aged"], sash=M["sky_pale"], skin=M["chalk_white"], hair=M["smoke_dark"],
                      pose="reach")
        # a burst at the outstretched hand
        for k, (dx, dy) in enumerate(((-17, 16), (-18, 18), (-17, 19), (-19, 17), (-16, 15))):
            pass
        f.part(P((16 - 16, 17), (16 - 13, 14), (16 - 14, 17), (16 - 12, 21)), M["orpiment"], ink=LAC)
        f.px(16 - 14, 17, M["yellow_pale"])
    return f.image()


def renunciant() -> Image.Image:
    """Monk or nun: maroon robe, saffron upper cloth, shaven head, bowl and mala."""
    f = Fig(W, HT)
    cx = 16
    robe, saffron, skin = M["lac_red"], M["orpiment"], M["skin_brown"]
    f.part(P((cx - 6, 15), (cx + 5, 15), (cx + 7, 46), (cx - 8, 46)), robe, ink=LAC, dark=M["lac_ink"], dark_side=(-1, 0))
    f.part(P((cx - 6, 15), (cx + 1, 15), (cx + 5, 25), (cx - 6, 25)), saffron, ink=LAC)       # upper cloth
    f.part(P((cx + 2, 15), (cx + 5, 15), (cx + 6, 19), (cx + 3, 21)), skin, ink=LAC)        # bare right arm
    f.part(R(cx - 5, 46, cx - 1, 47), M["lac_ink"], ink=None); f.part(R(cx + 1, 46, cx + 5, 47), M["lac_ink"], ink=None)
    f.line([(cx + 5, 19), (cx + 6, 26)], skin)
    f.pxs([(cx + 5, 27), (cx + 6, 28), (cx + 5, 29), (cx + 6, 30), (cx + 5, 31)], M["umber"])  # mala
    f.part(P((cx - 6, 25), (cx, 25), (cx - 1, 28), (cx - 5, 28)), M["umber"], ink=LAC)      # bowl
    f.part(R(cx - 1, 12, cx + 1, 15), skin, ink=None)
    f.part(E(cx - 4, 3, cx + 3, 13), skin, ink=LAC)
    f.line([(cx - 3, 4), (cx + 2, 4)], shade(skin, 0.85))                                   # shaven
    f.pxs([(cx - 3, 8), (cx - 2, 8), (cx + 1, 8), (cx + 2, 8)], LAC)
    f.px(cx - 1, 11, M["cinnabar_deep"])
    return f.image()


def asura_soldier() -> Image.Image:
    """Asura: green skin, iron-blue lamellar armour, helmet, spear and round shield."""
    f = Fig(36, HT)
    cx = 17
    skin, iron, iron_l = M["malachite"], H("#214a5e"), H("#4f839a")
    f.line([(cx + 10, 0), (cx + 10, 47)], M["umber"])
    f.part(P((cx + 9, 3), (cx + 10, -1), (cx + 11, 3), (cx + 10, 6)), M["sky_pale"], ink=INDIGO)
    f.part(R(cx + 9, 6, cx + 11, 7), M["vermilion"], ink=None)
    f.part(R(cx - 5, 40, cx - 1, 47), H("#493627"), ink=LAC)
    f.part(R(cx + 1, 40, cx + 5, 47), H("#493627"), ink=LAC)
    f.part(P((cx - 7, 14), (cx + 6, 14), (cx + 7, 41), (cx - 8, 41)), iron, ink=INDIGO, dark=INDIGO, dark_side=(-1, 0))
    for y in range(17, 40, 3):
        for x in range(cx - 6, cx + 6, 2):
            f.px(x + (y // 3) % 2, y, iron_l)
    f.part(R(cx - 7, 27, cx + 6, 28), H("#d9a92e"), ink=None)
    f.part(E(cx + 6, 17, cx + 11, 22), skin, ink="auto")  # spear hand
    # shield
    f.part(E(cx - 14, 18, cx - 3, 31), H("#734a34"), ink=LAC)
    f.part(E(cx - 12, 20, cx - 5, 29), H("#b25b38"), ink=None)
    f.part(E(cx - 10, 23, cx - 7, 26), H("#d9a92e"), ink=LAC)
    # head and helmet
    f.part(R(cx - 1, 12, cx + 1, 14), skin, ink=None)
    f.part(E(cx - 4, 4, cx + 3, 13), skin, ink=INDIGO)
    f.part(P((cx - 5, 7), (cx - 5, 3), (cx - 1, 0), (cx + 1, 0), (cx + 4, 3), (cx + 4, 7)), iron, ink=INDIGO)
    f.part(P((cx - 1, 0), (cx, -4), (cx + 1, 0)), M["vermilion"], ink=None)
    f.line([(cx - 5, 7), (cx + 4, 7)], H("#d9a92e"))
    f.line([(cx - 3, 8), (cx - 1, 9)], M["brocade_maroon"]); f.line([(cx + 2, 8), (cx, 9)], M["brocade_maroon"])
    f.pxs([(cx - 2, 10), (cx + 1, 10)], BLACK)
    f.line([(cx - 2, 12), (cx + 1, 12)], M["brocade_maroon"])
    return f.image()


def light(core, corona, size=32, hard=True) -> Image.Image:
    """Bardo lights. Wisdom light: hard-edged disc with rainbow-band corona.
    Dull light: soft dithered glow in the realm's dull colour."""
    f = Fig(W, HT)
    cx, cy = 16, 22
    ys, xs = np.mgrid[0:HT, 0:W]
    d = np.hypot(xs - cx + 0.5, ys - cy + 0.5)
    if hard:
        bands = [H("#1f4dff"), H("#18e070"), H("#ffd23a"), H("#e2682b"), H("#ff2a1a")]
        for i, c in enumerate(bands):
            m = d < 15 - i * 1.5
            f.a[m, :3] = c; f.a[m, 3] = 255
        m = d < 7.5
        f.a[m, :3] = core; f.a[m, 3] = 255
        for k in range(8):   # hard rays
            a = k * math.pi / 4
            for r in range(16, 17 if k % 2 else 22):
                f.px(int(cx + math.cos(a) * r), int(cy + math.sin(a) * r), core)
    else:
        t = np.clip(1 - d / 15, 0, 1)
        m = dither_mask(t * 1.4)
        f.a[m, :3] = corona; f.a[m, 3] = 255
        m2 = dither_mask(np.clip(1 - d / 7, 0, 1) * 1.5)
        f.a[m2, :3] = core; f.a[m2, 3] = 255
    return f.image()


def default_jar() -> Image.Image:
    """Fallback entity: a clay water jar with a lac outline."""
    f = Fig(W, HT)
    f.part(E(8, 30, 23, 46), M["skin_brown"], ink=LAC, dark=M["umber"], dark_side=(1, 1))
    f.part(R(12, 26, 19, 31), M["skin_brown"], ink=LAC)
    f.part(R(11, 25, 20, 26), M["umber"], ink=LAC)
    f.line([(9, 37), (22, 37)], M["chalk_white"])
    f.line([(10, 39), (21, 39)], M["vermilion"])
    f.part(R(10, 46, 21, 47), M["umber"], ink=None)
    return f.image()


def cauldron() -> Image.Image:
    """Hell prop: an iron cauldron over flames."""
    f = Fig(40, HT)
    f.part(P((4, 33), (8, 26), (14, 30), (20, 24), (26, 30), (32, 26), (36, 33), (34, 47), (6, 47)), M["vermilion"], ink=LAC)
    f.part(P((8, 40), (11, 33), (15, 38), (20, 31), (25, 38), (29, 33), (32, 40), (31, 47), (9, 47)), M["orpiment"], ink=None)
    f.part(E(2, 22, 37, 42), H("#395064"), ink=INDIGO, dark=INDIGO)
    f.part(R(2, 22, 37, 26), H("#5d76a3"), ink=INDIGO)
    f.line([(4, 24), (35, 24)], H("#a9c3d8"))
    for x in (6, 33):
        f.part(E(x - 2, 28, x + 2, 32), M["smoke"], ink=INDIGO)
    return f.image()


def sword_tree() -> Image.Image:
    """Hell prop: the forest of sword-leaf trees (Waddell's vertical blade tree)."""
    f = Fig(32, HT)
    f.part(R(14, 16, 17, 47), M["smoke_dark"], ink=INDIGO)
    for k in range(7):
        y = 4 + k * 5
        side = -1 if k % 2 else 1
        x0 = 16
        f.part(P((x0, y + 4), (x0 + side * 13, y), (x0 + side * 11, y + 3)), M["sky_pale"], ink=INDIGO)
        f.px(x0 + side * 12, y + 1, WHITE)
    f.part(P((14, 6), (16, -2), (18, 6)), M["sky_pale"], ink=INDIGO)
    return f.image()


def phone() -> Image.Image:
    """Human realm lure: a buzzing phone on a little stand, screen lit."""
    f = Fig(W, HT)
    f.part(R(11, 26, 20, 43), M["smoke_dark"], ink=INDIGO)
    f.part(R(12, 28, 19, 40), H("#8fb0e0"), ink=None)
    f.part(R(13, 30, 18, 32), WHITE, ink=None)
    f.part(R(13, 34, 16, 35), WHITE, ink=None)
    f.px(15, 42, M["smoke"])
    for x, y in ((8, 28), (7, 31), (23, 28), (24, 31)):
        f.px(x, y, M["orpiment"])
    f.part(R(9, 44, 22, 47), M["umber"], ink=LAC)
    return f.image()


def flower() -> Image.Image:
    """Mara's weapons turned to flowers: a falling lotus blossom."""
    f = Fig(W, HT)
    for k in range(5):
        a = k / 5 * 2 * math.pi - math.pi / 2
        x, y = 16 + math.cos(a) * 4, 38 + math.sin(a) * 4
        f.part(E(x - 3, y - 3, x + 3, y + 3), M["lotus_pink"], ink=LAC)
    f.part(E(13, 35, 19, 41), M["orpiment"], ink=LAC)
    f.px(16, 38, GOLD_HI)
    return f.image()


def mara_warrior(head="boar") -> Image.Image:
    return warden(head=head, body=M["azurite_light"] if head == "boar" else M["chalk_white"],
                  skirt=M["vermilion"], weapon="trident")


def build():
    from palettes import WISDOM, DULL
    sprites: dict[str, Image.Image] = {}
    sprites["demon"] = warden("ox")
    sprites["warden_ox"] = sprites["demon"]
    sprites["warden_tiger"] = warden("tiger", body=M["minium_orange"], skirt=M["orange_light"], weapon="saw")
    sprites["warden_bird"] = warden("bird", body=M["orpiment"], skirt=M["minium_orange"], weapon="trident")
    sprites["mara_boar"] = mara_warrior("boar")
    sprites["mara_tiger"] = warden("tiger", body=M["malachite_light"], skirt=M["vermilion"], weapon="club")
    lv = lure_levels()
    sprites["lure"] = lv[0]
    for i in range(1, 4):
        sprites[f"lure_{i}"] = lv[i]
    sprites["bystander"] = layperson().image()
    sprites["bystander_1"] = layperson(pose="reach").image()
    sprites["default"] = default_jar()
    sprites["echo"] = echo(False)
    sprites["echo_fire"] = echo(True)
    sprites["hungry_ghost"] = hungry_ghost()
    sprites["deva"] = devi().image()
    sprites["renunciant"] = renunciant()
    for realm in SAGES:
        sprites[f"sage_{realm}"] = sage(realm)
    for k, c in WISDOM.items():
        sprites[f"light_{k}"] = light(c, c, hard=True)
    for k, c in DULL.items():
        sprites[f"dull_{k}"] = light(mix(c, WHITE, 0.3), c, hard=False)
    sprites["light_warm"] = light(H("#faeab8"), H("#c9b56a"), hard=False)
    sprites["cauldron"] = cauldron()
    sprites["sword_tree"] = sword_tree()
    sprites["phone"] = phone()
    sprites["flower"] = flower()
    out = []
    for name, im in sprites.items():
        out.append(save(im, f"sprites/{name}.png"))
    return out


if __name__ == "__main__":
    for p in build():
        print(p)
