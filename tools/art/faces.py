"""HUD status faces: assets/hud/face_<mood>.png, 28x28 (drawn at exactly 2x by the HUD).

DOOM's status face redrawn as a thangka portrait (visual.md 6, option A): the
player's own plain human face on a malachite halo, dark-blue tsakali corners, a
gold-and-maroon brocade frame. Lac outlines; black only for hair and pupils.
The halo darkens as things go badly.
"""
from __future__ import annotations

import numpy as np

from common import BLACK, GOLD, GOLD_HI, INDIGO, LAC, M, WHITE, Fig, hx, mix, save, shade
from sprites import E, P, R

H = hx
N = 28

MOODS = {
    # mood: dict of options
    "calm": dict(eyes="lowered", brows="soft", mouth="smile"),
    "hurt": dict(eyes="squeeze", brows="pained", mouth="grimace", bruise=True, halo=M["malachite_deep"]),
    "dead": dict(eyes="closed", brows="flat", mouth="flat", skin=M["ivory_aged"], halo=M["smoke_dark"],
                 rim=M["smoke"], corners=H("#0c0a0e")),
    "angry": dict(eyes="open", brows="angry", mouth="teeth", halo=M["cinnabar_deep"], rim=M["minium_orange"]),
    "afraid": dict(eyes="wide", brows="raised", mouth="o", halo=M["teal_shadow"]),
    "craving": dict(eyes="up", brows="raised", mouth="pinhole", halo=H("#c9b56a"), rim=H("#d8c27a")),
    "bliss": dict(eyes="arcs", brows="soft", mouth="smile", halo=M["sky_pale"], rim=GOLD_HI),
    "sad": dict(eyes="lowered", brows="pained", mouth="down", halo=M["azurite"]),
    "left": dict(eyes="open", look=-1, brows="soft", mouth="flat"),
    "right": dict(eyes="open", look=1, brows="soft", mouth="flat"),
    "focus": dict(eyes="open", brows="flat", mouth="flat", halo=M["azurite"], rim=WHITE),
    # realm moods named in data/realms/*.json "hud.face"
    "hungry": dict(eyes="wide", brows="raised", mouth="pinhole", gaunt=True, skin=H("#d8c8a8"),
                   halo=H("#6b7a66"), rim=H("#d8c27a")),
    "rival": dict(eyes="open", look=1, brows="proud", mouth="smirk", halo=M["cinnabar_deep"], rim=GOLD_HI),
    "serene": dict(eyes="arcs", brows="soft", mouth="smile", halo=M["sky_pale"], rim=GOLD_HI, skin=H("#f3e2c8")),
}


def face(eyes="lowered", brows="soft", mouth="smile", skin=None, halo=None, rim=None, corners=None,
         look=0, bruise=False, gaunt=False):
    skin = skin or M["skin_light"]
    halo = halo or M["malachite"]
    rim = rim or M["lotus_pink"]
    corners = corners or INDIGO
    f = Fig(N, N)
    # tsakali ground: dark corners, halo disc with a rim
    f.part(R(0, 0, N - 1, N - 1), corners, ink=None)
    f.part(E(2, 2, N - 3, N - 1 + 6), rim, ink=None)
    f.part(E(3, 3, N - 4, N - 2 + 6), halo, ink=None)
    cx = 14
    sk_d = shade(skin, 0.82)
    # neck and shoulders (robe)
    f.part(R(cx - 2, 21, cx + 1, 25), skin, ink=LAC)
    f.part(P((4, 28), (6, 24), (cx - 2, 23), (cx + 1, 23), (21, 24), (23, 28)), M["lac_red"], ink=LAC)
    f.line([(cx - 2, 24), (cx + 4, 27)], M["orpiment"])
    # face oval, ears
    f.part(E(7, 12, 9, 16), skin, ink=LAC)
    f.part(E(18, 12, 20, 16), skin, ink=LAC)
    f.px(8, 17, GOLD); f.px(19, 17, GOLD)
    f.part(E(8, 4, 19, 23), skin, ink=LAC, dark=sk_d, dark_side=(-1, 1))
    # hair: black cap with a topknot
    f.part(P((8, 11), (8, 7), (10, 4), (13, 3), (16, 3), (18, 5), (19, 8), (19, 11), (17, 8), (14, 7), (10, 8)), BLACK, ink=None)
    f.part(E(12, 0, 16, 4), BLACK, ink=None)
    f.px(14, 4, M["vermilion"])
    if gaunt:   # hollow cheeks and dark under-eyes
        f.pxs([(10, 16), (10, 17), (17, 16), (17, 17)], sk_d)
        f.pxs([(10, 14), (11, 14), (15, 14), (16, 14)], shade(skin, 0.7))
    if bruise:
        f.pxs([(17, 9), (18, 10), (17, 10)], M["lotus_pink"])
        f.pxs([(10, 17), (11, 18)], M["vermilion"])
    # brows
    by = 10
    if brows == "soft":
        f.line([(10, by), (12, by - 1)], LAC); f.line([(15, by - 1), (17, by)], LAC)
    elif brows == "pained":
        f.line([(10, by), (12, by - 1)], LAC); f.line([(15, by - 1), (17, by)], LAC)
        f.px(12, by - 2, LAC); f.px(15, by - 2, LAC)
    elif brows == "angry":
        f.line([(10, by - 1), (12, by + 1)], LAC); f.line([(15, by + 1), (17, by - 1)], LAC)
    elif brows == "raised":
        f.line([(10, by - 1), (12, by - 2)], LAC); f.line([(15, by - 2), (17, by - 1)], LAC)
    elif brows == "proud":
        f.line([(10, by), (12, by)], LAC); f.line([(15, by - 1), (17, by - 2)], LAC)
    elif brows == "flat":
        f.line([(10, by), (12, by)], LAC); f.line([(15, by), (17, by)], LAC)
    # eyes (almond, elongated; black pupils)
    ey = 12
    for ex, side in ((10, -1), (15, 1)):
        if eyes == "lowered":
            f.line([(ex, ey), (ex + 2, ey)], LAC)
            f.px(ex + 1, ey + 1, BLACK)
        elif eyes in ("open", "up"):
            f.line([(ex, ey), (ex + 2, ey)], LAC)
            f.pxs([(ex, ey + 1), (ex + 1, ey + 1), (ex + 2, ey + 1)], WHITE)
            px = ex + 1 + look
            f.px(px, ey + 1 if eyes == "open" else ey, BLACK)
            if eyes == "up":
                f.px(px, ey + 1, BLACK)
        elif eyes == "wide":
            f.line([(ex, ey - 1), (ex + 2, ey - 1)], LAC)
            f.pxs([(ex, ey), (ex + 2, ey), (ex, ey + 1), (ex + 2, ey + 1), (ex + 1, ey + 2)], WHITE)
            f.pxs([(ex + 1, ey), (ex + 1, ey + 1)], BLACK)
        elif eyes == "squeeze":
            f.line([(ex, ey + (1 if side < 0 else 0)), (ex + 2, ey + (0 if side < 0 else 1))], LAC)
            f.px(ex + 1, ey + 1, LAC)
        elif eyes == "closed":
            f.line([(ex, ey + 1), (ex + 2, ey + 1)], LAC)
        elif eyes == "arcs":
            f.pxs([(ex, ey + 1), (ex + 1, ey), (ex + 2, ey + 1)], LAC)
    # nose
    f.pxs([(13, 14), (13, 15), (14, 16)], sk_d)
    f.px(13, 16, LAC)
    # mouth
    my = 19
    if mouth == "smile":
        f.pxs([(12, my), (13, my + 1), (14, my + 1), (15, my)], M["cinnabar_deep"])
    elif mouth == "flat":
        f.line([(12, my), (15, my)], M["cinnabar_deep"])
    elif mouth == "down":
        f.pxs([(12, my + 1), (13, my), (14, my), (15, my + 1)], M["cinnabar_deep"])
    elif mouth == "grimace":
        f.line([(11, my), (16, my)], LAC)
        f.pxs([(12, my), (14, my)], WHITE)
        f.line([(11, my + 1), (16, my + 1)], LAC)
    elif mouth == "teeth":
        f.part(R(11, my - 1, 16, my + 1), WHITE, ink=None)
        f.line([(11, my - 1), (16, my - 1)], LAC); f.line([(11, my + 1), (16, my + 1)], LAC)
        f.px(11, my, LAC); f.px(16, my, LAC)
    elif mouth == "o":
        f.pxs([(13, my - 1), (14, my - 1), (12, my), (15, my), (13, my + 1), (14, my + 1)], LAC)
        f.pxs([(13, my), (14, my)], M["brocade_maroon"])
    elif mouth == "smirk":
        f.pxs([(12, my), (13, my), (14, my), (15, my - 1)], M["cinnabar_deep"])
    elif mouth == "pinhole":
        f.px(13, my, LAC); f.px(14, my, M["minium_orange"]); f.px(14, my + 1, M["orpiment"])
    # brocade frame: maroon outer, gold inner with a few light flecks
    a = f.a
    a[0, :, :3] = a[-1, :, :3] = M["brocade_maroon"]; a[:, 0, :3] = a[:, -1, :3] = M["brocade_maroon"]
    for i in range(1, N - 1):
        c = GOLD_HI if i % 6 == 3 else GOLD
        a[1, i, :3] = c; a[N - 2, i, :3] = c; a[i, 1, :3] = c; a[i, N - 2, :3] = c
    a[..., 3] = 255
    return f.image()


def build():
    out = []
    for mood, opts in MOODS.items():
        out.append(save(face(**opts), f"hud/face_{mood}.png"))
    return out


if __name__ == "__main__":
    for p in build():
        print(p)
