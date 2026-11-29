"""Shared colours, drawing helpers and output paths for the Wheel art generators.

Everything here is deterministic: helpers that need randomness take an explicit
numpy Generator seeded by the caller.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"


def hx(s: str) -> tuple[int, int, int]:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


# Master thangka palette (docs/research/visual.md section 3.5 / 9).
M = {k: hx(v) for k, v in {
    "ink_black": "#14121a", "indigo_ink": "#1b2a4a", "lac_ink": "#5a1e1a", "lac_red": "#8a2f28",
    "lapis_deep": "#0e1f7a", "azurite": "#24519a", "azurite_light": "#5b86b8", "sky_pale": "#a9c3d8",
    "malachite_deep": "#1f5a3c", "malachite": "#3c8a5c", "malachite_light": "#7fbf8a",
    "teal_shadow": "#2b4a4c", "cinnabar_deep": "#a7261e", "vermilion": "#cf3a2c",
    "minium_orange": "#e2682b", "orange_light": "#f0a25a", "orpiment": "#e8b23a",
    "yellow_pale": "#faeab8", "gold": "#c8962e", "gold_hi": "#f2d27a", "ochre_gold_shadow": "#8a6420",
    "lotus_pink": "#e8a4a0", "skin_light": "#d9b48a", "skin_brown": "#a8714a", "umber": "#6b4630",
    "earth_dark": "#3a2a20", "chalk_white": "#f3ebdc", "ivory_aged": "#cfc3ae", "smoke": "#8c8a86",
    "smoke_dark": "#4a4744", "celadon": "#b9d6c8", "brocade_maroon": "#2a1416",
}.items()}

INDIGO = M["indigo_ink"]
LAC = M["lac_ink"]
BLACK = M["ink_black"]
GOLD = M["gold"]
GOLD_HI = M["gold_hi"]
WHITE = M["chalk_white"]

BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def save(img: Image.Image, rel: str) -> Path:
    p = ASSETS / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    img.save(p, optimize=True)
    return p


def warm(c) -> bool:
    """True for reds, oranges, yellows, browns and skin: those take a lac outline."""
    r, g, b = c[:3]
    return r > b + 10


def ink_for(c):
    return LAC if warm(c) else INDIGO


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def shade(c, k=0.72):
    return tuple(int(v * k) for v in c[:3])


# ---------------------------------------------------------------------------
# Tileable 64x64 canvas: every primitive is drawn at all 9 wrap offsets.

class Tile:
    def __init__(self, base, size: int = 64):
        self.n = size
        self.img = Image.new("RGB", (size * 3, size * 3), tuple(base))
        self.d = ImageDraw.Draw(self.img)

    def _offs(self):
        n = self.n
        for dy in (-n, 0, n):
            for dx in (-n, 0, n):
                yield dx + n, dy + n

    def rect(self, x0, y0, x1, y1, fill=None, outline=None):
        for ox, oy in self._offs():
            self.d.rectangle((x0 + ox, y0 + oy, x1 + ox, y1 + oy), fill=fill, outline=outline)

    def ellipse(self, x0, y0, x1, y1, fill=None, outline=None):
        for ox, oy in self._offs():
            self.d.ellipse((x0 + ox, y0 + oy, x1 + ox, y1 + oy), fill=fill, outline=outline)

    def poly(self, pts, fill=None, outline=None):
        for ox, oy in self._offs():
            self.d.polygon([(x + ox, y + oy) for x, y in pts], fill=fill, outline=outline)

    def line(self, pts, fill, width=1):
        for ox, oy in self._offs():
            self.d.line([(x + ox, y + oy) for x, y in pts], fill=fill, width=width)

    def arc(self, box, start, end, fill, width=1):
        x0, y0, x1, y1 = box
        for ox, oy in self._offs():
            self.d.arc((x0 + ox, y0 + oy, x1 + ox, y1 + oy), start, end, fill=fill, width=width)

    def px(self, x, y, c):
        n = self.n
        self.img.putpixel((x % n + n, y % n + n), tuple(c))

    def get(self) -> Image.Image:
        n = self.n
        return self.img.crop((n, n, 2 * n, 2 * n))

    def set(self, im: Image.Image):
        """Replace contents with a 64x64 image (tiled into the work canvas)."""
        n = self.n
        for ox, oy in self._offs():
            self.img.paste(im, (ox, oy))

    def arr(self) -> np.ndarray:
        return np.array(self.get()).astype(np.int16)

    def set_arr(self, a: np.ndarray):
        self.set(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB"))


def tile_noise(rng: np.random.Generator, n=64, cells=8) -> np.ndarray:
    """Smooth tileable value noise in 0..1 (bilinear over a wrapped lattice)."""
    g = rng.random((cells, cells))
    ys, xs = np.mgrid[0:n, 0:n] * (cells / n)
    x0 = np.floor(xs).astype(int); y0 = np.floor(ys).astype(int)
    fx = xs - x0; fy = ys - y0
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    x1 = (x0 + 1) % cells; y1 = (y0 + 1) % cells
    a = g[y0 % cells, x0 % cells]; b = g[y0 % cells, x1]
    c = g[y1, x0 % cells]; d = g[y1, x1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def dither_mask(t: np.ndarray, ox=0, oy=0) -> np.ndarray:
    """Ordered-dither a 0..1 field into a boolean mask (thangka dry stippling)."""
    h, w = t.shape
    b = np.tile(BAYER4, (h // 4 + 1, w // 4 + 1))[oy:oy + h, ox:ox + w]
    return t > b


def apply_mask(arr, mask, col):
    arr[mask] = col
    return arr


# ---------------------------------------------------------------------------
# Sprite canvas: parts are filled masks with a 1-px ink line on their border.

class Fig:
    def __init__(self, w: int, h: int):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)

    def mask(self, fn) -> np.ndarray:
        m = Image.new("L", (self.w, self.h), 0)
        fn(ImageDraw.Draw(m))
        return np.array(m) > 0

    @staticmethod
    def border(m: np.ndarray) -> np.ndarray:
        p = np.pad(m, 1)
        inner = p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
        return m & ~inner

    def part(self, fn, fill, ink="auto", dark=None, dark_side=(1, 1), m=None):
        """Fill a mask; `dark` paints a 1-px shadow band on the dark side; ink outlines."""
        if m is None:
            m = self.mask(fn) if callable(fn) else fn
        self.a[m, :3] = fill[:3]
        self.a[m, 3] = 255
        if dark is not None:
            dx, dy = dark_side
            sh = np.zeros_like(m)
            src = np.pad(m, 2)
            moved = src[2 + dy:2 + dy + self.h, 2 + dx:2 + dx + self.w]
            sh = m & ~moved
            self.a[sh, :3] = dark[:3]
        if ink is not None:
            ic = ink_for(fill) if ink == "auto" else ink
            self.a[self.border(m), :3] = ic[:3]
        return m

    def px(self, x, y, c, a=255):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x, :3] = c[:3]
            self.a[y, x, 3] = a

    def pxs(self, pts, c):
        for x, y in pts:
            self.px(x, y, c)

    def line(self, pts, c, width=1):
        m = self.mask(lambda d: d.line(pts, fill=255, width=width))
        self.a[m, :3] = c[:3]
        self.a[m, 3] = 255

    def under(self, fn, fill, ink="auto"):
        """Paint only where the canvas is still transparent (behind existing parts)."""
        m = self.mask(fn) if callable(fn) else fn
        free = self.a[..., 3] == 0
        mm = m & free
        self.a[mm, :3] = fill[:3]
        self.a[mm, 3] = 255
        if ink is not None:
            ic = ink_for(fill) if ink == "auto" else ink
            b = self.border(m) & free
            self.a[b, :3] = ic[:3]
        return m

    def outline_exterior(self, col=None):
        """1-px outside outline, coloured lac or indigo by the neighbouring fill."""
        op = self.a[..., 3] > 0
        p = np.pad(op, 1)
        nb = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
        ring = nb & ~op
        ys, xs = np.nonzero(ring)
        for y, x in zip(ys, xs):
            if col is not None:
                c = col
            else:
                c = INDIGO
                for dy, dx in ((0, -1), (0, 1), (-1, 0), (1, 0)):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < self.h and 0 <= xx < self.w and op[yy, xx]:
                        c = ink_for(self.a[yy, xx])
                        break
            self.a[y, x, :3] = c
            self.a[y, x, 3] = 255

    def image(self) -> Image.Image:
        return Image.fromarray(self.a, "RGBA")
