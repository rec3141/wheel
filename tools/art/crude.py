"""The bottom rung of the resolution ladder: Hell is cruder than the rest.

Hell's surfaces drop to 32x32 and its sprites to about 32 px tall. They are reduced
from the 64/48 px art (box filter), hard-alpha'd and snapped to the `hell` palette,
which gives the chunky, clotted look of the 160x90 renderer. Run after the
textures and sprites stages (build_all does)."""
from __future__ import annotations

import numpy as np
from PIL import Image

from common import ASSETS, save
from palettes import PALETTES

HELL_SETS = ("hell", "hell_cold")
HELL_SPRITES = ("demon", "demon_kneel", "demon_face", "warden_ox", "warden_tiger", "warden_bird",
                "messenger_infant", "messenger_elder", "messenger_sick", "messenger_punished", "messenger_corpse",
                "cauldron", "sword_tree", "sage_hell")


def snap(rgb: np.ndarray, pal) -> np.ndarray:
    p = np.array(pal, np.float32)
    flat = rgb.reshape(-1, 3).astype(np.float32)
    w = np.array([0.3, 0.59, 0.11], np.float32)
    d = (((flat[:, None, :] - p[None, :, :]) ** 2) * w).sum(-1)
    return p[d.argmin(1)].reshape(rgb.shape).astype(np.uint8)


def build():
    pal = PALETTES["hell"]
    out = []
    for s in HELL_SETS:
        for part in ("wall", "floor", "ceil", "door"):
            p = ASSETS / "textures" / s / f"{part}.png"
            im = Image.open(p).convert("RGB")
            if im.width <= 32:
                continue
            small = np.array(im.resize((32, 32), Image.BOX))
            out.append(save(Image.fromarray(snap(small, pal), "RGB"), f"textures/{s}/{part}.png"))
    for name in HELL_SPRITES:
        p = ASSETS / "sprites" / f"{name}.png"
        im = Image.open(p).convert("RGBA")
        if im.height <= 32:
            continue
        k = 32 / im.height
        w = max(1, round(im.width * k))
        a = np.array(im).astype(np.float32)
        # premultiply so the box filter never drags transparent colour in
        a[..., :3] *= a[..., 3:4] / 255
        sm = np.array(Image.fromarray(a.astype(np.uint8), "RGBA").resize((w, 32), Image.BOX)).astype(np.float32)
        alpha = sm[..., 3]
        rgb = np.where(alpha[..., None] > 0, sm[..., :3] * 255 / np.maximum(alpha[..., None], 1), 0)
        keep = alpha > 110
        rgb = snap(np.clip(rgb, 0, 255), pal)
        outa = np.zeros((32, w, 4), np.uint8)
        outa[..., :3] = rgb
        outa[..., 3] = np.where(keep, 255, 0)
        out.append(save(Image.fromarray(outa, "RGBA"), f"sprites/{name}.png"))
    return out


if __name__ == "__main__":
    for p in build():
        print(p)
