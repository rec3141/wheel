"""First-person weapon sprites for the HUD: assets/hud/<name>.png, 64x64, drawn
square at the bottom centre (ui/hud.gd). Hell: an iron-banded bronze hand cannon
held in both hands. Asuras: a brass-and-lacquer matchlock with a forked rest.
Firing frames burst into a thangka flame tongue with a cloud-scroll of smoke."""
from __future__ import annotations

import math

from common import BLACK, GOLD, GOLD_HI, INDIGO, LAC, M, WHITE, Fig, hx, mix, save, shade
from sprites import E, P, R

H = hx
N = 64


def hands(f: Fig, skin, lx, ly, rx, ry):
    for x, y in ((lx, ly), (rx, ry)):
        f.part(E(x - 7, y - 5, x + 7, y + 6), skin, ink=LAC, dark=shade(skin, 0.8))
        for k in range(3):
            f.line([(x - 5 + k * 4, y - 3), (x - 5 + k * 4, y + 1)], shade(skin, 0.75))
    f.part(P((lx - 7, ly + 3), (lx + 3, ly + 3), (lx - 2, 64), (lx - 14, 64)), M["lac_red"], ink=LAC)   # sleeves
    f.part(P((rx - 3, ry + 3), (rx + 7, ry + 3), (rx + 14, 64), (rx + 2, 64)), M["lac_red"], ink=LAC)


def flash(f: Fig, cx, cy, r):
    for rr, c in ((r, M["cinnabar_deep"]), (r * 0.72, M["minium_orange"]), (r * 0.48, M["orpiment"]), (r * 0.24, M["yellow_pale"])):
        pts = []
        for k in range(18):
            a = k / 18 * 2 * math.pi
            # hooked flame tongues all round: long points that lean clockwise
            q = rr * (1.4 if k % 2 == 0 else 0.62)
            pts.append((cx + math.cos(a + (0.18 if k % 2 == 0 else 0)) * q, cy + math.sin(a + (0.18 if k % 2 == 0 else 0)) * q * 0.85))
        f.part(P(*pts), c, ink=LAC if rr == r else None)


def smoke(f: Fig, cx, cy, r):
    for ox, oy in ((-r, r * 0.3), (0, -r * 0.3), (r, r * 0.3)):
        f.part(E(cx + ox - r, cy + oy - r, cx + ox + r, cy + oy + r), M["chalk_white"], ink=M["azurite_light"])
    f.line([(cx - 2, cy), (cx + 2, cy - 2)], M["azurite_light"])


def hand_cannon(state="raised") -> Fig:
    f = Fig(N, N)
    bronze, bronze_d, iron = GOLD, M["ochre_gold_shadow"], M["smoke_dark"]
    skin = M["skin_light"]
    if state == "lowered":
        # barrel pointing down and to the left, hands relaxed
        f.part(P((14, 40), (22, 34), (46, 58), (38, 64), (30, 64)), bronze, ink=LAC, dark=bronze_d, dark_side=(1, 1))
        for t in (0.25, 0.5, 0.75):
            x0, y0 = 14 + (38 - 14) * t + 4, 40 + (64 - 40) * t - 3
            f.line([(x0 - 5, y0 + 5), (x0 + 3, y0 - 3)], iron, 2)
        f.part(E(11, 36, 20, 45), M["earth_dark"], ink=LAC)
        hands(f, skin, 30, 54, 46, 58)
        return f
    # raised: perspective tube, muzzle at the top centre
    f.part(P((26, 10), (38, 10), (46, 56), (18, 56)), bronze, ink=LAC, dark=bronze_d, dark_side=(1, 0))
    f.line([(29, 12), (24, 54)], GOLD_HI)
    for y, w in ((16, 7), (28, 9), (42, 12)):
        f.part(R(32 - w, y, 31 + w, y + 2), iron, ink=INDIGO)
        f.px(32 - w + 1, y + 1, M["smoke"])
    f.part(E(24, 4, 40, 16), bronze, ink=LAC)                      # flared muzzle
    f.part(E(27, 6, 37, 13), M["earth_dark"], ink=LAC)
    f.part(E(29, 7, 35, 11), BLACK, ink=None)
    # a small flame-scroll ornament on the barrel
    f.line([(30, 34), (32, 31), (34, 34), (32, 37)], M["cinnabar_deep"])
    hands(f, skin, 20, 50, 44, 50)
    if state == "fire":
        flash(f, 32, 6, 13)
        smoke(f, 50, 6, 4)
        smoke(f, 13, 9, 3)
    return f


def matchlock(state="rest") -> Fig:
    f = Fig(N, N)
    lacq, lacq_d, brass = H("#214a5e"), H("#192523"), H("#d9a92e")
    skin = M["malachite_light"]
    # long barrel receding toward the centre from the lower right, stock under the right hand
    f.part(P((30, 14), (35, 13), (56, 64), (42, 64)), lacq, ink=INDIGO, dark=lacq_d, dark_side=(1, 0))
    f.line([(32, 15), (45, 62)], H("#4f839a"))
    for t in (0.15, 0.4, 0.68):
        x = 30 + (42 - 30) * t + 2; y = 14 + 50 * t
        f.part(R(x - 2 - 4 * t, y, x + 4 + 6 * t, y + 1 + 2 * t), brass, ink=LAC)
    f.part(E(29, 10, 36, 16), brass, ink=LAC)
    f.part(E(31, 11, 34, 14), BLACK, ink=None)
    # forked rest (prongs) folded along the barrel, with ivory tips
    f.line([(28, 20), (38, 60)], M["ivory_aged"]); f.line([(26, 22), (34, 60)], M["ivory_aged"])
    f.px(28, 20, WHITE); f.px(26, 22, WHITE)
    # serpentine match holder and a red cord
    f.part(P((48, 50), (54, 44), (56, 46), (50, 52)), brass, ink=LAC)
    f.line([(54, 44), (60, 40), (62, 46)], M["vermilion"])
    f.part(E(36, 46, 48, 58), skin, ink=INDIGO, dark=shade(skin, 0.8))          # left hand under the barrel
    f.part(E(48, 52, 60, 63), skin, ink=INDIGO, dark=shade(skin, 0.8))          # right hand at the stock
    f.part(P((36, 54), (46, 56), (40, 64), (30, 64)), H("#734a34"), ink=LAC)     # sleeves
    if state == "fire":
        flash(f, 33, 12, 12)
        smoke(f, 16, 12, 4)
    return f


def build():
    out = []
    for name, im in (("gun_raised", hand_cannon("raised")), ("gun_lowered", hand_cannon("lowered")),
                     ("gun_fire", hand_cannon("fire")), ("asura_gun", matchlock("rest")),
                     ("asura_gun_fire", matchlock("fire"))):
        out.append(save(im.image(), f"hud/{name}.png"))
    return out


if __name__ == "__main__":
    for p in build():
        print(p)
