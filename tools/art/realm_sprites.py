"""Realm-specific sprites named by the realm code (docs/ASSETS.md).

Same scale and conventions as sprites.py: 48 px tall canvases, base on the
bottom row, lac outlines on warm areas and indigo on cool ones, black only for
hair and pupils. Sprites that realms draw with a `scale` (trees, small animals,
the morning star) fill their canvas instead.
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image

from common import BLACK, GOLD, GOLD_HI, INDIGO, LAC, M, WHITE, Fig, dither_mask, hx, mix, shade
from sprites import (HT, W, E, L, P, R, _alpha_hard, devi, five_crown, halo, layperson, light, lotus_seat,
                     mandorla, peaceful_head, renunciant, warden)

H = hx


def glow(f: Fig, cx, cy, rx, ry, col, k=1.3, behind=True):
    ys, xs = np.mgrid[0:f.h, 0:f.w]
    t = np.clip(1 - np.hypot((xs - cx) / rx, (ys - cy) / ry), 0, 1)
    m = dither_mask(np.clip(t * k, 0, 1))
    if behind:
        m &= f.a[..., 3] == 0
    f.a[m, :3] = col
    f.a[m, 3] = 255


def levels_to_wall(full: Image.Image, wall: Image.Image, glow_col=None):
    """Four sharpening steps: 0 coarse (4x blocks), 1 medium (2x), 2 full detail with
    rock bleeding through, 3 the plain wall texture cut to the sprite's frame."""
    w, h = full.size
    out = []
    for k, thr in ((4, 0.35), (2, 0.4)):
        im = full.resize((w // k, h // k), Image.BOX).resize((w, h), Image.NEAREST)
        out.append(_alpha_hard(im, thr))
    a = np.array(full).astype(float)
    tiled = Image.new("RGBA", (w, h))
    for y in range(0, h, 64):
        for x in range(0, w, 64):
            tiled.paste(wall, (x, y))
    wp = np.array(tiled).astype(float)
    m = a[..., 3] > 0
    a[..., :3] = np.where(m[..., None], a[..., :3] * 0.7 + wp[..., :3] * 0.3, 0)
    out.append(Image.fromarray(a.astype(np.uint8), "RGBA"))
    slab = np.array(tiled)
    slab[..., 3] = 255
    out.append(Image.fromarray(slab, "RGBA"))
    return out


# ============================================================================ hell

def warden_kneel() -> Image.Image:
    """The warden at rest after Hold: kneeling, club dropped, eyes lowered."""
    body, bd = M["malachite"], shade(M["malachite"], 0.7)
    f = Fig(40, HT)
    cx = 20
    f.part(P((cx - 14, 44), (cx + 13, 44), (cx + 14, 47), (cx - 15, 47)), body, ink="auto")         # folded legs
    f.part(P((cx - 13, 38), (cx + 12, 38), (cx + 13, 45), (cx - 14, 45)), M["orange_light"], ink=LAC)   # skirt
    for x in range(cx - 12, cx + 12, 4):
        f.line([(x, 39), (x + 1, 44)], M["brocade_maroon"])
    f.part(E(cx - 10, 22, cx + 9, 41), body, ink="auto", dark=bd)
    f.part(E(cx - 5, 28, cx + 4, 38), mix(body, WHITE, 0.3), ink=None)
    f.part(P((cx - 9, 25), (cx - 12, 33), (cx - 7, 38), (cx - 5, 35), (cx - 7, 31)), body, ink="auto", dark=bd)  # arms down
    f.part(P((cx + 8, 25), (cx + 11, 33), (cx + 6, 38), (cx + 4, 35), (cx + 6, 31)), body, ink="auto", dark=bd)
    f.part(P((cx + 8, 46), (cx + 19, 43), (cx + 19, 45), (cx + 9, 47)), M["umber"], ink=LAC)   # club on the ground
    f.part(E(cx + 16, 41, cx + 20, 46), M["smoke"], ink=INDIGO)
    hy = 9
    f.part(P((cx - 9, hy + 3), (cx - 13, hy - 1), (cx - 11, hy + 5)), M["ivory_aged"], ink=LAC)
    f.part(P((cx + 8, hy + 3), (cx + 12, hy - 1), (cx + 10, hy + 5)), M["ivory_aged"], ink=LAC)
    f.part(E(cx - 9, hy + 1, cx + 8, hy + 15), body, ink="auto", dark=bd)
    f.part(E(cx - 6, hy + 10, cx + 5, hy + 17), mix(body, M["skin_light"], 0.55), ink="auto")
    for ex in (cx - 6, cx + 2):                           # eyes lowered: lids closed
        f.line([(ex, hy + 7), (ex + 4, hy + 7)], M["brocade_maroon"])
    f.pxs([(cx - 3, hy + 13), (cx + 2, hy + 13)], M["brocade_maroon"])
    return f.image()


def warden_face() -> Image.Image:
    """Hint 1: the warden wears the player's own HUD face."""
    im = warden("ox")
    f = Fig(40, HT)
    f.a = np.array(im).copy()
    cx, hy = 20, 2
    f.a[0:hy + 17, cx - 14:cx + 13] = 0
    # re-draw the fist and club that shared the cleared area
    f.part(P((cx + 13, 13), (cx + 15, 0), (cx + 19, 0), (cx + 17, 13)), M["umber"], ink=LAC)
    f.part(E(cx + 13, 0, cx + 19, 5), M["smoke"], ink=INDIGO)
    f.part(E(cx + 12, 10, cx + 17, 15), M["malachite"], ink="auto")
    skin = M["skin_light"]
    f.part(R(cx - 2, hy + 14, cx + 1, hy + 17), skin, ink=LAC)
    f.part(E(cx - 6, hy + 1, cx + 5, hy + 16), skin, ink=LAC, dark=shade(skin, 0.82), dark_side=(-1, 1))
    f.part(P((cx - 6, hy + 7), (cx - 6, hy + 4), (cx - 3, hy + 1), (cx + 2, hy + 1), (cx + 5, hy + 4), (cx + 5, hy + 7),
             (cx + 2, hy + 4), (cx - 3, hy + 4)), BLACK, ink=None)
    f.part(E(cx - 2, hy - 2, cx + 1, hy + 1), BLACK, ink=None)
    f.line([(cx - 4, hy + 8), (cx - 2, hy + 8)], LAC); f.line([(cx + 1, hy + 8), (cx + 3, hy + 8)], LAC)
    f.pxs([(cx - 3, hy + 9), (cx + 2, hy + 9)], BLACK)
    f.px(cx - 1, hy + 11, LAC)
    f.line([(cx - 2, hy + 13), (cx + 1, hy + 13)], M["cinnabar_deep"])
    return f.image()


def old_person(stick=True) -> Image.Image:
    """Old age: bent, white hair, walking stick."""
    f = Fig(W, HT)
    cx = 15
    robe, skin = M["smoke"], M["skin_brown"]
    if stick:
        f.line([(cx + 9, 24), (cx + 10, 47)], M["umber"])
    f.part(R(cx - 4, 44, cx, 47), M["lac_red"], ink=LAC); f.part(R(cx + 2, 44, cx + 6, 47), M["lac_red"], ink=LAC)
    f.part(P((cx - 5, 20), (cx + 4, 17), (cx + 7, 44), (cx - 7, 44)), robe, ink="auto", dark=shade(robe, 0.72), dark_side=(-1, 0))
    f.part(R(cx - 6, 31, cx + 6, 32), M["lac_red"], ink=None)
    f.part(P((cx + 3, 19), (cx + 9, 23), (cx + 8, 26), (cx + 3, 23)), robe, ink="auto")
    f.part(E(cx + 7, 22, cx + 10, 25), skin, ink=LAC)
    # head pushed forward on a bent back
    f.part(E(cx - 1, 10, cx + 6, 19), skin, ink=LAC)
    f.part(P((cx - 1, 15), (cx - 1, 12), (cx + 2, 10), (cx + 5, 10), (cx + 6, 12), (cx + 3, 12)), M["chalk_white"], ink=INDIGO)
    f.pxs([(cx + 3, 15), (cx + 5, 15)], BLACK)
    f.line([(cx + 2, 14), (cx + 3, 14)], M["smoke_dark"])
    f.px(cx + 4, 18, M["smoke"])
    return f.image()


def lying(kind: str) -> Image.Image:
    """Figures on the ground: sickness (pale, under a blanket on a mat), death (shrouded on a
    bier with marigolds), infant (swaddled). Wide canvases, low on the base."""
    if kind == "infant":
        f = Fig(W, HT)
        f.part(E(6, 39, 26, 47), M["ivory_aged"], ink=LAC)                     # cloth on the ground
        f.part(E(9, 37, 23, 45), M["lotus_pink"], ink=LAC)                     # swaddle
        f.line([(11, 41), (21, 41)], M["vermilion"]); f.line([(12, 43), (20, 43)], GOLD)
        f.part(E(18, 36, 24, 42), M["skin_light"], ink=LAC)
        f.px(19, 38, BLACK); f.px(22, 38, BLACK)
        f.px(20, 40, M["vermilion"])
        f.part(P((18, 37), (20, 35), (24, 36), (24, 38)), BLACK, ink=None)
        return f.image()
    f = Fig(48, HT)
    if kind == "sick":
        f.part(R(2, 42, 45, 47), M["umber"], ink=LAC)                              # mat
        f.line([(3, 44), (44, 44)], M["orpiment"])
        f.part(E(4, 34, 14, 43), M["ivory_aged"], ink=LAC)                         # pillow
        f.part(E(7, 33, 15, 41), mix(M["skin_light"], M["celadon"], 0.45), ink=LAC)    # pale face
        f.part(P((7, 36), (8, 33), (12, 32), (15, 34), (12, 34)), BLACK, ink=None)
        f.line([(9, 37), (10, 37)], LAC); f.line([(12, 37), (13, 37)], LAC)
        f.px(11, 39, LAC)
        f.part(P((14, 36), (40, 35), (44, 39), (43, 43), (14, 43)), M["azurite"], ink=INDIGO)    # blanket
        for x in range(18, 42, 6):
            f.line([(x, 36), (x - 1, 42)], M["azurite_light"])
        f.part(E(16, 38, 20, 41), M["skin_light"], ink=LAC)                        # hand
        f.part(R(38, 38, 43, 41), M["umber"], ink=LAC)                             # a bowl of medicine
        f.line([(38, 38), (43, 38)], M["celadon"])
    elif kind == "corpse":
        f.part(R(2, 40, 45, 42), M["umber"], ink=LAC)                              # bier
        f.part(R(4, 43, 6, 47), M["umber"], ink=LAC); f.part(R(41, 43, 43, 47), M["umber"], ink=LAC)
        f.part(P((4, 39), (6, 33), (12, 31), (38, 32), (44, 36), (44, 40)), M["chalk_white"], ink=INDIGO)   # shroud
        for x in (14, 22, 30):
            f.line([(x, 32), (x + 1, 39)], M["celadon"])
        f.part(R(4, 36, 44, 37), M["orpiment"], ink=None)                          # yellow scarf (khata) band
        for x in range(6, 44, 5):                                                  # marigolds
            f.part(E(x - 1, 37, x + 2, 40), M["minium_orange"], ink=LAC)
    elif kind == "punished":
        return punished()
    return f.image()


def punished() -> Image.Image:
    """A punished man (Yama's messenger): kneeling, in a wooden cangue, wrists bound."""
    f = Fig(W, HT)
    cx = 16
    skin = M["skin_brown"]
    f.part(P((cx - 8, 40), (cx + 7, 40), (cx + 9, 47), (cx - 10, 47)), M["smoke_dark"], ink=INDIGO)   # kneeling legs
    f.part(P((cx - 6, 24), (cx + 5, 24), (cx + 7, 41), (cx - 8, 41)), M["ivory_aged"], ink=LAC, dark=M["smoke"], dark_side=(-1, 0))
    f.part(R(cx - 2, 18, cx + 1, 24), skin, ink=LAC)
    f.part(R(cx - 13, 19, cx + 12, 23), M["umber"], ink=LAC)                     # cangue board
    f.line([(cx - 12, 21), (cx + 11, 21)], M["earth_dark"])
    f.pxs([(cx - 11, 20), (cx + 10, 20)], M["smoke"])
    f.part(E(cx - 4, 9, cx + 3, 19), skin, ink=LAC)
    f.part(P((cx - 4, 14), (cx - 4, 11), (cx - 1, 9), (cx + 2, 9), (cx + 3, 11), (cx + 3, 14), (cx, 11)), BLACK, ink=None)
    f.line([(cx - 3, 15), (cx - 2, 15)], LAC); f.line([(cx + 1, 15), (cx + 2, 15)], LAC)
    f.px(cx - 1, 17, LAC)
    f.part(E(cx - 3, 30, cx + 2, 34), skin, ink=LAC)                             # bound hands
    f.line([(cx - 3, 32), (cx + 2, 32)], M["orange_light"])
    return f.image()


def echo_still() -> Image.Image:
    f = layperson(robe=M["ivory_aged"], sash=M["sky_pale"], skin=M["chalk_white"], hair=M["smoke_dark"], pose="still")
    # a faint halo of stillness
    glow(f, 16, 9, 9, 9, M["sky_pale"], k=0.6)
    return f.image()


# ============================================================================ ghosts

def ghost_figure_full() -> Image.Image:
    """A pale figure half-emerged from the rock, one arm beckoning."""
    f = Fig(W, HT)
    cx = 16
    skin, robe = H("#e9d3a6"), H("#c9bfb0")
    glow(f, cx, 20, 15, 26, H("#d8c27a"), k=0.9)
    # lower body dissolves into the rock: a ragged hem of rock-brown
    f.part(P((cx - 6, 16), (cx + 5, 16), (cx + 8, 40), (cx - 9, 40)), robe, ink=LAC, dark=H("#928169"), dark_side=(-1, 0))
    for x in range(cx - 9, cx + 9, 3):
        f.part(P((x, 38), (x + 3, 38), (x + 1, 47)), H("#835739"), ink=LAC)
    f.part(R(cx - 6, 25, cx + 5, 26), H("#e8b23a"), ink=None)
    # beckoning arm raised toward the viewer, the other at the breast
    f.part(P((cx + 4, 17), (cx + 10, 13), (cx + 12, 8), (cx + 13, 9), (cx + 12, 15), (cx + 6, 21)), skin, ink=LAC)
    f.pxs([(cx + 13, 7), (cx + 11, 6), (cx + 12, 6)], LAC)
    f.part(P((cx - 5, 17), (cx - 7, 23), (cx - 2, 24), (cx - 3, 20)), skin, ink=LAC)
    f.part(R(cx - 1, 13, cx + 1, 16), skin, ink=None)
    f.part(E(cx - 4, 4, cx + 3, 14), skin, ink=LAC)
    # long loose hair falling to the shoulders (black allowed)
    f.part(P((cx - 5, 10), (cx - 4, 4), (cx, 2), (cx + 3, 4), (cx + 4, 10), (cx + 5, 17), (cx + 2, 9), (cx - 3, 9), (cx - 6, 17)),
           BLACK, ink=None)
    f.pxs([(cx - 2, 9), (cx + 1, 9)], BLACK)
    f.px(cx - 1, 12, M["vermilion"]); f.px(cx, 12, M["vermilion"])
    return f.image()


def ghost_glint_full() -> Image.Image:
    """Non-figurative stand-in: a warm mosaic glint set in the rock."""
    f = Fig(W, HT)
    cx, cy = 16, 22
    glow(f, cx, cy, 15, 18, H("#d8c27a"), k=0.9)
    rng = np.random.default_rng(31)
    cols = [H("#e8b23a"), H("#e2682b"), H("#e9d3a6"), H("#ce9e6d"), H("#a7261e")]
    for y in range(cy - 10, cy + 11, 3):
        for x in range(cx - 10, cx + 11, 3):
            if math.hypot(x - cx, (y - cy) * 0.9) < 10.5:
                c = cols[int(rng.integers(0, len(cols)))]
                f.part(R(x - 1, y - 1, x, y), c, ink=None)
                f.px(x + 1, y + 1, H("#3a2a20")); f.px(x, y + 1, H("#3a2a20")); f.px(x + 1, y, H("#3a2a20"))
    for k in range(4):          # four-point sparkle
        a = k * math.pi / 2
        for r in range(2, 7):
            f.px(int(cx + math.cos(a) * r), int(cy + math.sin(a) * r), H("#f3ebdf"))
    f.part(E(cx - 2, cy - 2, cx + 2, cy + 2), WHITE, ink=None)
    return f.image()


def ghost_archway_full() -> Image.Image:
    """An inviting lit archway: a stepped stone frame round a warm, bright opening."""
    f = Fig(W, HT)
    stone, stone_d = H("#835739"), H("#543a26")
    f.part(R(1, 6, 30, 47), stone, ink=LAC, dark=stone_d, dark_side=(1, 0))
    for i, c in enumerate((H("#d8c27a"), H("#ce9e6d"), H("#e8b23a"))):
        f.part(R(1 + i, 2 + i * 2, 30 - i, 4 + i * 2), c, ink=LAC)
    # warm opening, brighter at its heart
    # saturated on purpose: the Ghosts post (saturation 0.6, green grade) still leaves it warm
    f.part(R(7, 16, 24, 47), H("#e2682b"), ink=None)
    f.part(E(7, 8, 24, 24), H("#e2682b"), ink=None)
    f.part(R(10, 20, 21, 47), H("#ffb030"), ink=None)
    f.part(E(10, 12, 21, 28), H("#ffb030"), ink=None)
    f.part(R(13, 22, 18, 47), H("#ffe080"), ink=None)
    f.line([(7, 16), (7, 47)], LAC); f.line([(24, 16), (24, 47)], LAC)
    f.a[8:17, 6:26] = np.where(f.a[8:17, 6:26, 3:4] == 0, f.a[8:17, 6:26], f.a[8:17, 6:26])
    for x in (9, 15, 21):     # garland drops
        f.px(x, 25 - abs(x - 15) // 2, GOLD)
    f.part(R(4, 44, 27, 47), H("#ce9e6d"), ink=LAC)                     # threshold step
    return f.image()


def ghost_pickup() -> Image.Image:
    """A bowl heaped with food, glowing: small, low on the frame."""
    f = Fig(W, HT)
    glow(f, 16, 38, 12, 8, H("#e8b23a"), k=0.8)
    f.part(E(8, 31, 23, 41), H("#f3ebdf"), ink=LAC)                     # heaped rice
    f.pxs([(12, 34), (17, 33), (19, 36), (14, 37)], H("#c9bfb0"))
    f.part(E(15, 30, 18, 33), M["vermilion"], ink=LAC)                  # a red berry crown
    f.part(P((6, 37), (25, 37), (22, 44), (9, 44)), M["umber"], ink=LAC)
    f.line([(7, 38), (24, 38)], GOLD)
    f.part(R(12, 44, 19, 46), M["umber"], ink=LAC)
    return f.image()


# ============================================================================ animals

def fawn_trapped() -> Image.Image:
    """A fawn caught in a snare, lying down, one leg pulled by the rope (scale ~0.5)."""
    f = Fig(48, HT)
    body, belly = M["skin_brown"], M["skin_light"]
    f.line([(40, 46), (32, 38)], M["ivory_aged"])                         # snare rope to a peg
    f.part(R(40, 43, 42, 47), M["umber"], ink=LAC)
    f.part(E(8, 28, 36, 44), body, ink=LAC, dark=M["umber"])              # body lying
    f.part(E(12, 36, 32, 44), belly, ink=None)
    for x, y in ((14, 31), (20, 33), (26, 30), (30, 34)):                 # spots
        f.px(x, y, M["chalk_white"])
    f.part(P((30, 38), (38, 33), (39, 35), (32, 41)), body, ink=LAC)     # caught leg, stretched
    f.line([(33, 37), (36, 34)], M["ivory_aged"])
    f.part(P((8, 40), (2, 44), (3, 46), (10, 43)), body, ink=LAC)         # front leg folded
    f.part(E(2, 16, 14, 28), body, ink=LAC, dark=M["umber"])              # head raised
    f.part(E(0, 22, 6, 28), belly, ink=LAC)
    f.part(P((4, 17), (1, 10), (6, 15)), body, ink=LAC)                   # ears
    f.part(P((11, 17), (14, 10), (13, 17)), body, ink=LAC)
    f.part(E(5, 19, 8, 22), WHITE, ink=LAC); f.px(6, 20, BLACK); f.px(7, 20, BLACK)
    f.px(1, 24, BLACK)
    f.part(P((10, 27), (14, 26), (13, 33), (9, 31)), body, ink=LAC)       # neck
    return f.image()


def goat() -> Image.Image:
    """A wandering animal: a white goat side-on (scale ~0.45)."""
    f = Fig(48, HT)
    wool, wd = M["chalk_white"], M["ivory_aged"]
    for x in (12, 17, 31, 36):
        f.part(R(x, 34, x + 2, 46), wd, ink=LAC)
        f.part(R(x, 45, x + 2, 47), M["smoke_dark"], ink=None)
    f.part(E(8, 18, 40, 38), wool, ink=LAC, dark=wd)
    for x in range(12, 38, 5):
        f.px(x, 24 + (x % 3), wd)
    f.part(P((36, 22), (40, 12), (45, 14), (44, 22), (40, 26)), wool, ink=LAC)   # head and neck
    f.part(P((41, 13), (38, 5), (42, 7), (43, 13)), M["smoke"], ink=INDIGO)       # horn
    f.part(P((43, 21), (44, 27), (42, 24)), wd, ink=LAC)                          # beard
    f.px(42, 16, BLACK)
    f.part(P((8, 22), (4, 18), (6, 24)), wool, ink=LAC)                           # tail
    return f.image()


def tiger() -> Image.Image:
    """A predator for the finale army: a stylised thangka tiger, side-on, snarling."""
    f = Fig(48, HT)
    fur, fd = M["orpiment"], M["minium_orange"]
    for x in (9, 15, 31, 37):
        f.part(R(x, 32, x + 3, 45), fur, ink=LAC, dark=fd)
        f.part(R(x - 1, 44, x + 4, 47), fur, ink=LAC)
    f.part(E(5, 16, 41, 36), fur, ink=LAC, dark=fd)
    f.part(E(10, 27, 36, 36), M["yellow_pale"], ink=None)
    for x in range(10, 38, 4):
        f.line([(x, 18), (x + 2, 27)], M["brocade_maroon"])
    f.part(P((6, 20), (1, 10), (3, 8), (8, 18)), fur, ink=LAC)               # tail curling up
    f.line([(2, 10), (4, 14)], M["brocade_maroon"])
    f.part(E(34, 8, 47, 24), fur, ink=LAC, dark=fd)                        # head
    f.part(E(39, 16, 47, 24), M["yellow_pale"], ink=LAC)
    f.part(P((35, 10), (36, 5), (39, 9)), fur, ink=LAC)
    f.part(E(41, 11, 44, 14), WHITE, ink=M["vermilion"]); f.px(42, 12, BLACK)
    f.line([(37, 10), (40, 13)], M["brocade_maroon"])
    f.line([(42, 21), (47, 21)], M["cinnabar_deep"]); f.px(43, 22, WHITE); f.px(46, 22, WHITE)
    return f.image()


# ============================================================================ asuras

ASURA_SKIN = M["malachite"]
IRON, IRON_L = H("#214a5e"), H("#4f839a")
BRASS = H("#d9a92e")


def asura(pose="aim", armour=None, trim=None, helmet_plume=None, skin=None) -> Image.Image:
    """Asura fighter: green skin, lamellar armour, helmet, a long matchlock gun with a
    forked rest. Poses: aim (upright, gun across), surrender (gun down, backing),
    fire (aiming at the viewer, flame-tongue flash)."""
    armour = armour or IRON
    trim = trim or BRASS
    helmet_plume = helmet_plume or M["vermilion"]
    f = Fig(36, HT)
    cx = 17
    skin = skin or ASURA_SKIN
    hy = 0 if pose != "surrender" else 3                    # shoulders down when surrendering
    lean = 0 if pose != "surrender" else -2
    f.part(R(cx - 5 + lean, 40, cx - 1 + lean, 47), H("#493627"), ink=LAC)
    f.part(R(cx + 1 + lean, 40, cx + 5 + lean, 47), H("#493627"), ink=LAC)
    f.part(P((cx - 7, 14 + hy), (cx + 6, 14 + hy), (cx + 7, 41), (cx - 8, 41)), armour, ink=INDIGO, dark=INDIGO, dark_side=(-1, 0))
    for y in range(17 + hy, 40, 3):
        for x in range(cx - 6, cx + 6, 2):
            f.px(x + (y // 3) % 2, y, IRON_L if armour == IRON else mix(armour, WHITE, 0.4))
    f.part(R(cx - 7, 27, cx + 6, 28), trim, ink=None)
    f.part(R(cx - 8, 14 + hy, cx + 7, 16 + hy), trim, ink=LAC)                   # shoulder guard
    gun_wood, gun_iron = M["umber"], M["smoke_dark"]
    if pose == "aim":
        f.part(P((cx - 12, 31), (cx - 10, 27), (cx - 2, 25), (cx - 3, 29)), gun_wood, ink=LAC)      # stock
        f.part(P((cx - 3, 25), (cx + 17, 15), (cx + 18, 17), (cx - 2, 28)), gun_iron, ink=INDIGO)  # barrel
        for t in (0.3, 0.6):
            x, y = cx - 3 + 20 * t, 26 - 10 * t
            f.px(int(x), int(y), BRASS); f.px(int(x), int(y) + 1, BRASS)
        f.line([(cx + 12, 18), (cx + 13, 27)], M["ivory_aged"]); f.line([(cx + 10, 19), (cx + 10, 27)], M["ivory_aged"])
        f.part(E(cx - 3, 23, cx + 1, 27), skin, ink=INDIGO)
        f.part(E(cx + 5, 19, cx + 9, 23), skin, ink=INDIGO)
    elif pose == "surrender":
        f.line([(cx - 9, 46), (cx + 2, 33)], gun_wood, 2)                            # gun pointing at the ground
        f.line([(cx - 13, 47), (cx - 8, 44)], gun_iron)
        f.part(E(cx - 1, 32, cx + 3, 36), skin, ink=INDIGO)
        f.part(P((cx + 6, 17 + hy), (cx + 10, 10), (cx + 12, 11), (cx + 9, 19 + hy)), armour, ink=INDIGO)  # an open hand raised
        f.part(E(cx + 9, 6, cx + 13, 11), skin, ink=INDIGO)
    elif pose == "fire":
        f.part(R(cx - 2, 22, cx + 2, 30), gun_wood, ink=LAC)                         # gun pointed at the viewer
        f.part(E(cx - 3, 20, cx + 3, 25), gun_iron, ink=INDIGO)
        f.px(cx, 22, BLACK)
        f.part(E(cx - 6, 25, cx - 2, 29), skin, ink=INDIGO); f.part(E(cx + 2, 25, cx + 6, 29), skin, ink=INDIGO)
    # head and helmet
    f.part(R(cx - 1, 12 + hy, cx + 1, 14 + hy), skin, ink=None)
    f.part(E(cx - 4, 4 + hy, cx + 3, 13 + hy), skin, ink=INDIGO)
    f.part(P((cx - 5, 7 + hy), (cx - 5, 3 + hy), (cx - 1, hy), (cx + 1, hy), (cx + 4, 3 + hy), (cx + 4, 7 + hy)), armour, ink=INDIGO)
    f.part(P((cx - 1, hy), (cx, hy - 4), (cx + 1, hy)), helmet_plume, ink=None)
    f.line([(cx - 5, 7 + hy), (cx + 4, 7 + hy)], trim)
    if pose == "surrender":
        f.pxs([(cx - 2, 10 + hy), (cx + 1, 10 + hy)], BLACK)
        f.line([(cx - 3, 9 + hy), (cx - 1, 8 + hy)], M["brocade_maroon"]); f.line([(cx, 8 + hy), (cx + 2, 9 + hy)], M["brocade_maroon"])
        f.line([(cx - 1, 12 + hy), (cx, 12 + hy)], M["brocade_maroon"])
    else:
        f.line([(cx - 3, 8 + hy), (cx - 1, 9 + hy)], M["brocade_maroon"]); f.line([(cx + 2, 8 + hy), (cx, 9 + hy)], M["brocade_maroon"])
        f.pxs([(cx - 2, 10 + hy), (cx + 1, 10 + hy)], BLACK)
        f.line([(cx - 2, 12 + hy), (cx + 1, 12 + hy)], M["brocade_maroon"])
    if pose == "fire":
        # flash: a thangka flame tongue bursting toward the viewer, over the gun mouth
        for r, c in ((7, M["cinnabar_deep"]), (5, M["minium_orange"]), (3, M["orpiment"]), (1, M["yellow_pale"])):
            pts = []
            for k in range(16):
                a = k / 16 * 2 * math.pi
                rr = r * (1.35 if k % 2 == 0 else 0.7)
                pts.append((cx + math.cos(a) * rr, 21 + math.sin(a) * rr))
            f.part(P(*pts), c, ink=LAC if r == 7 else None)
    return f.image()


def asura_protected() -> Image.Image:
    """The unarmed person the player guards: a civilian with hands raised to shield the face."""
    f = layperson(robe=M["azurite_light"], sash=M["orpiment"], skin=M["malachite_light"], pose="still")
    return f.image()


# ============================================================================ gods

APSARA = {
    "a": dict(skin=H("#f8f4ea"), scarf=M["lotus_pink"], skirt=M["malachite"]),
    "b": dict(skin=H("#faeab8"), scarf=M["sky_pale"], skirt=M["vermilion"]),
    "c": dict(skin=M["lotus_pink"], scarf=GOLD_HI, skirt=M["azurite"]),
}


def apsara(k: str) -> Image.Image:
    f = devi(**APSARA[k])
    if k == "b":   # mirrored pose for variety
        f.a = f.a[:, ::-1].copy()
    if k == "c":   # a small cloud under the feet
        f.part(E(4, 43, 28, 48), WHITE, ink=M["azurite_light"])
        f.a[HT:, :] = 0
    return f.image()


def garland(wilt=0) -> Image.Image:
    """A flower garland in a loop, wilting by steps: colours fade, petals fall, it sags."""
    f = Fig(W, HT)
    fresh = [M["lotus_pink"], WHITE, M["orpiment"], M["vermilion"]]
    dead = H("#8a6a4a")
    sag = wilt * 2
    pts = []
    for k in range(15):
        a = math.pi * k / 14
        x = 16 - math.cos(a) * 11
        y = 12 + math.sin(a) * (16 + sag)
        pts.append((x, y))
    rng = np.random.default_rng(7 + wilt)
    f.line([(16, 4), (5, 12)], M["umber"]); f.line([(16, 4), (27, 12)], M["umber"])
    f.part(E(14, 2, 18, 6), GOLD, ink=LAC)
    for i, (x, y) in enumerate(pts):
        if wilt >= 2 and rng.random() < 0.15 * wilt:
            continue
        c = fresh[i % 4]
        c = mix(c, dead, min(1.0, wilt / 3.0))
        r = 2.2 - 0.3 * wilt
        f.part(E(x - r, y - r, x + r, y + r), c, ink=LAC)
        f.px(int(x), int(y), mix(M["malachite"], dead, wilt / 3) if wilt < 3 else M["umber"])
    for k in range(wilt * 2):      # fallen petals below
        x = 6 + int(rng.integers(0, 20)); y = 40 + int(rng.integers(0, 7))
        f.px(x, y, mix(M["lotus_pink"], dead, 0.6))
    # tassel at the bottom
    by = int(12 + 16 + sag)
    f.line([(16, by + 2), (16, by + 6)], mix(GOLD, dead, wilt / 3))
    return f.image()


def descent_stair() -> Image.Image:
    """The descend point: an opening in the clouds, steps going down toward a green
    world below (the human realm)."""
    f = Fig(48, HT)
    # the view down: blue-green hills far below
    f.part(E(6, 18, 41, 46), M["azurite"], ink=INDIGO)
    f.part(P((8, 38), (14, 30), (20, 35), (27, 27), (34, 33), (40, 30), (41, 40), (8, 40)), M["malachite"], ink=None)
    f.part(P((8, 40), (16, 36), (24, 39), (32, 35), (41, 38), (41, 44), (8, 44)), M["malachite_deep"], ink=None)
    f.line([(8, 38), (14, 30), (20, 35), (27, 27), (34, 33), (40, 30)], INDIGO)
    # steps descending into the opening
    for i in range(5):
        y = 30 + i * 3
        w = 12 - i * 2
        f.part(R(24 - w, y, 24 + w, y + 2), M["chalk_white"], ink=M["azurite_light"])
    # cloud rim
    for (cx, cy, r) in ((8, 22, 6), (17, 17, 6), (28, 16, 7), (39, 21, 6), (44, 31, 5), (4, 32, 5), (10, 43, 5), (38, 43, 5),
                        (24, 45, 5)):
        f.part(E(cx - r, cy - r, cx + r, cy + r), WHITE, ink=M["azurite_light"])
    for (cx, cy) in ((17, 17), (28, 16), (39, 21)):
        f.line([(cx - 2, cy + 1), (cx + 2, cy + 1)], M["lotus_pink"])
    f.a[HT:, :] = 0
    return f.image()


# ============================================================================ humans

def human(kind: str) -> Image.Image:
    if kind == "parent":
        return layperson(robe=M["lac_red"], sash=M["orpiment"], skin=M["skin_brown"]).image()
    if kind == "neighbour":
        return layperson(robe=M["azurite"], sash=M["vermilion"], skin=M["skin_light"], pose="reach").image()
    if kind == "worker":
        f = layperson(robe=M["umber"], sash=M["malachite"], skin=M["skin_brown"], pose="still")
        f.line([(26, 6), (22, 44)], M["ivory_aged"])                       # hoe over the shoulder
        f.part(P((24, 5), (30, 3), (30, 6)), M["smoke"], ink=INDIGO)
        f.part(E(20, 18, 23, 21), M["skin_brown"], ink=LAC)
        return f.image()
    if kind == "child":
        big = layperson(robe=M["malachite"], sash=M["orpiment"], skin=M["skin_light"]).image()
        small = big.resize((22, 33), Image.NEAREST)
        out = Image.new("RGBA", (W, HT))
        out.paste(small, (5, HT - 33), small)
        return out
    raise KeyError(kind)


def bodhi_tree() -> Image.Image:
    """The pipal: a broad canopy of heart-shaped leaves with gold veins over a pale,
    twisting trunk. Square canvas, drawn to be scaled up (scale ~2.6)."""
    f = Fig(64, 64)
    trunk, trunk_d = H("#c8a070"), M["umber"]
    f.part(P((26, 63), (28, 40), (24, 30), (30, 34), (32, 26), (34, 34), (40, 30), (36, 40), (38, 63)), trunk, ink=LAC,
           dark=trunk_d, dark_side=(1, 0))
    f.line([(30, 62), (31, 42)], trunk_d); f.line([(34, 60), (35, 44)], trunk_d)
    f.part(P((20, 63), (26, 58), (28, 63)), trunk, ink=LAC); f.part(P((36, 63), (40, 58), (46, 63)), trunk, ink=LAC)
    rng = np.random.default_rng(64)
    # canopy masses: malachite domes
    for (cx, cy, r) in ((32, 16, 16), (16, 24, 12), (48, 24, 12), (24, 10, 10), (42, 10, 10), (10, 32, 8), (54, 32, 8)):
        f.part(E(cx - r, cy - r, cx + r, cy + r), M["malachite_deep"], ink=INDIGO)
    # heart-shaped leaves in two greens, gold midribs
    for _ in range(70):
        x = int(rng.integers(4, 60)); y = int(rng.integers(2, 38))
        if f.a[y, x, 3] == 0:
            continue
        c = M["malachite"] if rng.random() < 0.6 else M["malachite_light"]
        f.part(P((x - 2, y - 1), (x - 1, y - 2), (x, y - 1), (x + 1, y - 2), (x + 2, y - 1), (x, y + 3)), c, ink=None)
        f.px(x, y, GOLD)
    return f.image()


# ============================================================================ bardo, finale, practice

def mandala() -> Image.Image:
    """A small mandala: fire ring, vajra ring, lotus ring, a square palace with four
    T-gates and quadrant colours (white, yellow, red, green clockwise), a lapis centre.
    Drawn light so the realm's tint can colour it."""
    n = 48
    f = Fig(n, HT)
    cx, cy = 23.5, 23.5
    ys, xs = np.mgrid[0:HT, 0:n].astype(float)
    d = np.hypot(xs - cx, ys - cy)
    ang = np.arctan2(ys - cy, xs - cx)
    def put(m, c):
        f.a[m, :3] = c; f.a[m, 3] = 255
    fire = [M["vermilion"], M["minium_orange"], M["malachite"], M["azurite"], M["lotus_pink"]]
    seg = ((ang + math.pi) / (2 * math.pi) * 10).astype(int) % 5
    for i, c in enumerate(fire):
        put((d <= 23.5) & (d > 20) & (seg == i), c)
    put((d <= 20) & (d > 18.5), INDIGO)
    for k in range(8):
        a = k * math.pi / 4
        f.px(int(cx + math.cos(a) * 19.3 + 0.5), int(cy + math.sin(a) * 19.3 + 0.5), GOLD_HI)
    petals = ((np.mod(ang * 16 / (2 * math.pi), 1.0) - 0.5) ** 2) * 4
    put((d <= 18.5) & (d > 15.5) & (d - 15.5 < 3 * (1 - petals)), M["lotus_pink"])
    put((d <= 18.5) & (d > 15.5) & ~(d - 15.5 < 3 * (1 - petals)), M["celadon"])
    put((d <= 15.5), M["malachite"])
    # square palace with five-stripe walls and T gates
    q = 10.5
    sq = (np.abs(xs - cx) <= q) & (np.abs(ys - cy) <= q)
    gate = ((np.abs(xs - cx) <= 2.5) & (np.abs(ys - cy) <= q + 3)) | ((np.abs(ys - cy) <= 2.5) & (np.abs(xs - cx) <= q + 3))
    put(sq | gate, M["chalk_white"])
    inner = (np.abs(xs - cx) <= q - 2) & (np.abs(ys - cy) <= q - 2)
    # quadrants: east (bottom) white, south (left) yellow, west (top) red, north (right) green
    dx, dy = xs - cx, ys - cy
    put(inner & (dy > np.abs(dx)), M["chalk_white"])
    put(inner & (-dx > np.abs(dy)), M["orpiment"])
    put(inner & (-dy > np.abs(dx)), M["vermilion"])
    put(inner & (dx > np.abs(dy)), M["malachite_light"])
    edge = Fig.border(sq | gate)
    put(edge, INDIGO)
    put(Fig.border(inner), GOLD)
    put(d <= 4.5, M["lotus_pink"])
    put(d <= 3, M["lapis_deep"])
    return f.image()


def morning_star() -> Image.Image:
    """Venus at dawn: a small eight-rayed star, drawn to be scaled down."""
    f = Fig(W, W)
    c = 15.5
    for k in range(8):
        a = k * math.pi / 4
        ln = 15 if k % 2 == 0 else 9
        for r in range(ln):
            col = WHITE if r < ln * 0.6 else GOLD_HI
            f.px(int(round(c + math.cos(a) * r)), int(round(c + math.sin(a) * r)), col)
    f.part(E(c - 4, c - 4, c + 4, c + 4), H("#fffbe8"), ink=GOLD_HI)
    return f.image()


def earth_witness() -> Image.Image:
    """The earth goddess rising from the ground, wringing a stream of water from her
    long hair (the image in docs/research/media/literature). Peaceful: slim, haloed."""
    f = Fig(40, HT)
    cx = 20
    skin = H("#e8c690")
    halo(f, cx, 10, 8, M["malachite"], GOLD)
    # the ground she rises from: stepped earth in ochres
    f.part(P((0, 38), (8, 34), (16, 36), (24, 33), (32, 35), (39, 33), (39, 47), (0, 47)), M["skin_brown"], ink=LAC, dark=M["umber"])
    f.line([(0, 41), (39, 40)], M["ochre_gold_shadow"])
    # torso rising from the ground
    f.part(P((cx - 6, 17), (cx + 5, 17), (cx + 6, 36), (cx - 7, 36)), M["malachite"], ink=INDIGO)    # bodice/shawl
    f.part(P((cx - 4, 16), (cx + 3, 16), (cx + 2, 22), (cx - 3, 22)), skin, ink=LAC)
    f.line([(cx - 4, 18), (cx, 21), (cx + 3, 18)], GOLD)
    # long black hair gathered to one side and wrung: a white stream of water falls from it
    f.part(P((cx - 4, 8), (cx - 8, 14), (cx - 11, 22), (cx - 10, 28), (cx - 7, 22), (cx - 5, 14)), BLACK, ink=None)
    f.part(E(cx - 13, 24, cx - 7, 30), skin, ink=LAC)                     # hands wringing
    for y in range(30, 38):
        f.px(cx - 10 + (y % 2), y, M["sky_pale"]); f.px(cx - 9, y, WHITE)
    f.part(E(cx - 13, 36, cx - 5, 39), M["sky_pale"], ink=INDIGO)         # the water spreading
    peaceful_head(f, cx, 3, skin, crown=five_crown, eyes_open=False)
    f.part(P((cx - 5, 17), (cx - 10, 23), (cx - 9, 25), (cx - 4, 20)), skin, ink=LAC)   # arm to the hair
    return f.image()


def lotus_petals() -> Image.Image:
    """Weapons turned to flowers: a scatter of falling petals, pale so the tint colours them."""
    f = Fig(W, HT)
    rng = np.random.default_rng(11)
    for (x, y) in ((8, 20), (20, 14), (14, 30), (24, 26), (10, 40), (22, 38), (17, 22)):
        a = rng.uniform(0, math.pi)
        dx, dy = math.cos(a) * 3, math.sin(a) * 3
        f.part(P((x - dx, y - dy), (x + dy * 0.5, y - dx * 0.5), (x + dx, y + dy), (x - dy * 0.5, y + dx * 0.5)),
               H("#fbe6e2"), ink=LAC)
        f.px(x, y, WHITE)
    return f.image()


def mara_weapon() -> Image.Image:
    """Mara's weapons in flight: a volley of arrows round a spinning disc (chakra)."""
    f = Fig(W, HT)
    cx, cy = 16, 22
    for k in range(5):
        a = -math.pi / 2 + (k - 2) * 0.35
        x0, y0 = cx - math.cos(a) * 14, cy - math.sin(a) * 2
        x1, y1 = x0 + math.cos(a + math.pi / 2) * 0 + 0, y0
    for i, dx in enumerate((-9, -4, 4, 9)):   # arrows pointing at the viewer's seat (down-forward)
        x = cx + dx
        f.line([(x, 6), (x + dx // 4, 36)], M["ivory_aged"])
        f.part(P((x + dx // 4 - 2, 35), (x + dx // 4 + 2, 35), (x + dx // 4, 40)), M["smoke"], ink=INDIGO)
        f.part(P((x - 2, 4), (x, 9), (x + 2, 4)), M["vermilion"], ink=LAC)
    f.part(E(cx - 7, cy - 7, cx + 7, cy + 7), M["smoke"], ink=INDIGO)
    f.part(E(cx - 4, cy - 4, cx + 4, cy + 4), M["smoke_dark"], ink=INDIGO)
    for k in range(8):
        a = k * math.pi / 4
        f.px(int(cx + math.cos(a) * 6), int(cy + math.sin(a) * 6), M["sky_pale"])
    f.part(E(cx - 1, cy - 1, cx + 1, cy + 1), GOLD, ink=None)
    return f.image()


def breath_ring() -> Image.Image:
    """The player's breath: a pale ring (tinted blue apart, warm together)."""
    f = Fig(48, HT)
    cx, cy = 23.5, 23.5
    ys, xs = np.mgrid[0:HT, 0:48].astype(float)
    d = np.hypot(xs - cx, ys - cy)
    m = (d <= 22.5) & (d > 19.5)
    f.a[m, :3] = WHITE; f.a[m, 3] = 255
    m2 = (d <= 19.5) & (d > 18.5)
    f.a[m2, :3] = M["sky_pale"]; f.a[m2, 3] = 255
    m3 = (d <= 23.5) & (d > 22.5)
    f.a[m3, :3] = M["sky_pale"]; f.a[m3, 3] = 255
    return f.image()


def smoky_light() -> Image.Image:
    """The dull, comfortable light: soft, low, warm-grey glow (tinted by the realm)."""
    return light(H("#e8e2d6"), H("#b8b0a4"), hard=False)


def hare() -> Image.Image:
    """A wandering animal: a hare sitting up, side-on (scale ~0.45)."""
    f = Fig(48, HT)
    fur, fd, belly = M["skin_brown"], M["umber"], M["ivory_aged"]
    f.part(E(10, 26, 36, 46), fur, ink=LAC, dark=fd)                 # haunch and body
    f.part(E(14, 36, 30, 46), belly, ink=None)
    f.part(E(30, 40, 42, 47), fur, ink=LAC)                          # hind foot
    f.part(E(6, 30, 12, 36), WHITE, ink=LAC)                         # tail
    f.part(E(28, 14, 44, 30), fur, ink=LAC, dark=fd)                 # head
    f.part(P((31, 16), (29, 0), (34, 2), (35, 15)), fur, ink=LAC)    # ears
    f.part(P((36, 16), (38, 1), (42, 4), (40, 17)), fur, ink=LAC)
    f.line([(31, 4), (33, 13)], M["lotus_pink"]); f.line([(39, 5), (39, 14)], M["lotus_pink"])
    f.part(E(37, 19, 40, 22), WHITE, ink=LAC); f.px(38, 20, BLACK); f.px(39, 20, BLACK)
    f.px(43, 25, M["lotus_pink"])
    f.part(R(31, 34, 34, 46), fur, ink=LAC)                          # fore leg
    return f.image()


def lamp() -> Image.Image:
    """A butter lamp on a stand: a gold cup with a hot core and a solid halo (24x32)."""
    f = Fig(24, 32)
    f.part(E(2, 0, 21, 19), M["orange_light"], ink=None)            # opaque halo (bloom does the glow)
    f.part(E(5, 3, 18, 16), M["yellow_pale"], ink=None)
    f.part(P((10, 14), (12, 3), (14, 14)), M["orpiment"], ink=M["minium_orange"])
    f.part(E(11, 9, 13, 13), WHITE, ink=None)
    f.part(P((5, 16), (18, 16), (15, 21), (8, 21)), GOLD, ink=LAC)
    f.part(R(10, 21, 13, 28), GOLD, ink=LAC)
    f.part(R(6, 28, 17, 31), GOLD, ink=LAC)
    f.line([(6, 17), (17, 17)], GOLD_HI)
    return f.image()


def flame_sprite() -> Image.Image:
    """The moth's flame: hotter and whiter than the lamps, a tall hooked tongue (24x32)."""
    f = Fig(24, 32)
    f.part(E(1, 2, 22, 31), M["minium_orange"], ink=None)
    for rr, c in ((1.0, M["cinnabar_deep"]), (0.7, M["orpiment"]), (0.42, M["yellow_pale"]), (0.2, WHITE)):
        pts = []
        for k in range(13):
            t = k / 12
            half = 8 * rr * math.sqrt(max(0.0, 1 - t))
            pts.append((12 + 3 * math.sin(t * 2.5) - half, 30 - 27 * rr * t))
        for k in range(12, -1, -1):
            t = k / 12
            half = 8 * rr * math.sqrt(max(0.0, 1 - t))
            pts.append((12 + 3 * math.sin(t * 2.5) + half, 30 - 27 * rr * t))
        f.part(P(*pts), c, ink=LAC if rr == 1.0 else None)
    f.part(R(9, 29, 15, 31), M["smoke_dark"], ink=INDIGO)            # wick cup
    return f.image()


def card(body: str) -> Image.Image:
    """Body cards: a plain dark silhouette, roughly square (ui/body_card.gd puts it on a pale card)."""
    f = Fig(48, 48)
    ink = BLACK
    if body == "bat":
        pts = [(24, 18), (20, 14), (12, 12), (2, 16), (6, 20), (8, 26), (14, 24), (18, 30), (22, 28), (24, 34),
               (26, 28), (30, 30), (34, 24), (40, 26), (42, 20), (46, 16), (36, 12), (28, 14)]
        f.part(P(*pts), ink, ink=None)
        f.part(P((21, 15), (21, 10), (23, 14), (25, 14), (27, 10), (27, 15)), ink, ink=None)
    elif body == "dog":
        f.part(E(8, 18, 36, 32), ink, ink=None)                     # body
        f.part(P((30, 22), (33, 14), (37, 18), (34, 24)), ink, ink=None)   # neck
        f.part(E(32, 10, 41, 19), ink, ink=None)                    # head
        f.part(P((39, 13), (47, 15), (47, 18), (39, 19)), ink, ink=None)   # muzzle
        f.part(P((33, 12), (33, 6), (36, 11)), ink, ink=None)       # ear
        for x in (10, 15, 28, 33):
            f.part(R(x, 30, x + 3, 44), ink, ink=None)
        f.part(P((9, 22), (2, 12), (4, 11), (11, 20)), ink, ink=None)   # tail
    elif body == "moth":
        f.part(E(21, 12, 27, 40), ink, ink=None)                    # body
        for sx in (-1, 1):
            f.part(P((24, 18), (24 + sx * 22, 6), (24 + sx * 20, 24), (24, 26)), ink, ink=None)
            f.part(P((24, 26), (24 + sx * 16, 28), (24 + sx * 12, 40), (24, 32)), ink, ink=None)
            f.line([(24, 13), (24 + sx * 6, 4), (24 + sx * 9, 5)], ink)
    return f.image()


SPRITES = {
    # hell
    "demon_kneel": warden_kneel, "demon_face": warden_face,
    "messenger_infant": lambda: lying("infant"), "messenger_elder": old_person,
    "messenger_sick": lambda: lying("sick"), "messenger_punished": punished,
    "messenger_corpse": lambda: lying("corpse"), "echo_still": echo_still,
    # ghosts
    "ghost_pickup": ghost_pickup,
    # animals
    "animal_trapped": fawn_trapped, "animal_creature": hare, "animal_goat": goat,
    "lamp": lamp, "flame": flame_sprite,
    "card_bat": lambda: card("bat"), "card_dog": lambda: card("dog"), "card_moth": lambda: card("moth"), "animal_predator": tiger,
    # asuras
    "asura_soldier": lambda: asura("aim"), "asura_soldier_surrender": lambda: asura("surrender"),
    "asura_protected": asura_protected,
    "asura_rival": lambda: asura("aim", armour=H("#b25b38"), trim=GOLD_HI, helmet_plume=GOLD, skin=M["malachite_light"]),
    "asura_rival_fire": lambda: asura("fire", armour=H("#b25b38"), trim=GOLD_HI, helmet_plume=GOLD, skin=M["malachite_light"]),
    # gods
    "apsara_a": lambda: apsara("a"), "apsara_b": lambda: apsara("b"), "apsara_c": lambda: apsara("c"),
    "god_dancer": lambda: apsara("a"), "descent_stair": descent_stair,
    # humans
    "human_parent": lambda: human("parent"), "human_child": lambda: human("child"),
    "human_worker": lambda: human("worker"), "human_neighbour": lambda: human("neighbour"),
    "sight_old_age": old_person, "sight_sickness": lambda: lying("sick"), "sight_death": lambda: lying("corpse"),
    "sight_renunciant": renunciant, "bodhi_tree": bodhi_tree,
    # bardo, finale, practice
    "bardo_white_light": None, "bardo_smoky_light": smoky_light, "mandala": mandala,
    "morning_star": morning_star, "earth_witness": earth_witness, "lotus_petals": lotus_petals,
    "mara_weapon": mara_weapon, "breath_ring": breath_ring,
}


def build():
    from common import save
    from textures import ghosts
    out = []
    for name, fn in SPRITES.items():
        if fn is None:
            continue
        out.append(save(fn(), f"sprites/{name}.png"))
    out.append(save(light(H("#f8f8ff"), H("#f8f8ff"), hard=True), "sprites/bardo_white_light.png"))
    # garland wilts in steps; god_garland is the finale's copy
    for i in range(4):
        out.append(save(garland(i), "sprites/garland.png" if i == 0 else f"sprites/garland_{i}.png"))
    out.append(save(garland(0), "sprites/god_garland.png"))
    # hungry-ghost lures sharpen through four steps to plain wall
    wall = ghosts()["wall"].convert("RGBA")
    for name, fn in (("ghost_figure", ghost_figure_full), ("ghost_glint", ghost_glint_full),
                     ("ghost_archway", ghost_archway_full)):
        steps = levels_to_wall(fn(), wall)
        for i, im in enumerate(steps):
            out.append(save(im, f"sprites/{name}.png" if i == 0 else f"sprites/{name}_{i}.png"))
    return out


if __name__ == "__main__":
    for p in build():
        print(p)
