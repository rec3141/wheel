"""High-resolution painting toolkit for the upper rungs of the resolution ladder
(humans, gods, finale).

Everything is painted on a supersampled float canvas (premultiplied RGBA) and
reduced with a Lanczos filter, which anti-aliases the edges. Thangka technique
maps onto the toolkit like this:
  - flat mineral fields: `paint(mask, colour)`
  - wet shading (dang): `paint(..., shade=dark, width=w)` darkens each field
    smoothly toward its own edges (distance-field blend, no light source)
  - ink outlines (ri mo): `ink(mask, colour, w)`, indigo or lac, never black
  - fine gold lines (ser ri): `stroke(points, GOLD, w)` clipped to a field
Coordinates are in output pixels (floats); the canvas multiplies by `ss`.
`finish()` downsamples, un-premultiplies and bleeds colour into transparent
pixels so mipmaps never pull in dark or light fringes.
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from common import GOLD, GOLD_HI, INDIGO, LAC, M, WHITE, hx, ink_for, mix, shade


def f3(c):
    return np.array(c[:3], np.float32) / 255.0


def catmull(pts, closed=True, n=10):
    """Smooth closed (or open) curve through `pts`, as a dense polyline."""
    p = list(pts)
    if len(p) < 3:
        return p
    out = []
    m = len(p)
    rng = range(m) if closed else range(m - 1)
    for i in rng:
        p0 = p[(i - 1) % m] if closed or i > 0 else p[0]
        p1 = p[i]
        p2 = p[(i + 1) % m]
        p3 = p[(i + 2) % m] if closed or i + 2 < m else p[-1]
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2
                       + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
                       + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    if not closed:
        out.append(p[-1])
    return out


def spiral(cx, cy, r, turns=1.5, start=0.0, n=40, cw=1):
    return [(cx + math.cos(start + cw * t * turns * 2 * math.pi) * r * (1 - t * 0.8),
             cy + math.sin(start + cw * t * turns * 2 * math.pi) * r * (1 - t * 0.8)) for t in np.linspace(0, 1, n)]


class Canvas:
    def __init__(self, w: int, h: int, ss: int = 3, wrap: bool = False, bg=None):
        self.w, self.h, self.ss, self.wrap = w, h, ss, wrap
        self.W, self.H = w * ss, h * ss
        self.rgb = np.zeros((self.H, self.W, 3), np.float32)
        self.a = np.zeros((self.H, self.W), np.float32)
        if bg is not None:
            self.rgb[:] = f3(bg)
            self.a[:] = 1.0

    # ---------------------------------------------------------------- masks
    def _offs(self):
        if not self.wrap:
            return [(0, 0)]
        return [(dx, dy) for dy in (-self.h, 0, self.h) for dx in (-self.w, 0, self.w)]

    def mask(self, fn) -> np.ndarray:
        im = Image.new("L", (self.W, self.H), 0)
        d = ImageDraw.Draw(im)
        s = self.ss
        for ox, oy in self._offs():
            fn(d, lambda pts: [((x + ox) * s, (y + oy) * s) for x, y in pts], s)
        return np.array(im) > 127

    def poly(self, pts, smooth=False, n=10):
        pts = catmull(pts, True, n) if smooth else list(pts)
        return self.mask(lambda d, T, s: d.polygon(T(pts), fill=255))

    def ellipse(self, x0, y0, x1, y1):
        x0, x1 = min(x0, x1), max(x0, x1)
        y0, y1 = min(y0, y1), max(y0, y1)
        return self.mask(lambda d, T, s: d.ellipse(sum(T([(x0, y0), (x1, y1)]), ()), fill=255))

    def circle(self, cx, cy, r):
        return self.ellipse(cx - r, cy - r, cx + r, cy + r)

    def rect(self, x0, y0, x1, y1):
        return self.mask(lambda d, T, s: d.rectangle(sum(T([(x0, y0), (x1, y1)]), ()), fill=255))

    def line_mask(self, pts, w, smooth=False):
        pts = catmull(pts, False, 8) if smooth else list(pts)

        def fn(d, T, s):
            tp = T(pts)
            d.line(tp, fill=255, width=max(1, int(round(w * s))), joint="curve")
            r = w * s / 2
            for x, y in (tp[0], tp[-1]):
                d.ellipse((x - r, y - r, x + r, y + r), fill=255)
        return self.mask(fn)

    def ring(self, cx, cy, r0, r1):
        return self.circle(cx, cy, r1) & ~self.circle(cx, cy, r0)

    # ---------------------------------------------------------------- fields
    @staticmethod
    def _bbox(m, pad=2):
        rows = np.flatnonzero(m.any(1))
        cols = np.flatnonzero(m.any(0))
        if len(rows) == 0:
            return None
        return (max(0, rows[0] - pad), rows[-1] + 1 + pad, max(0, cols[0] - pad), cols[-1] + 1 + pad)

    def dist(self, m: np.ndarray) -> np.ndarray:
        """Distance (in output pixels) from each masked pixel to the field's edge."""
        d = np.zeros(m.shape, np.float32)
        bb = self._bbox(m)
        if bb is None:
            return d
        y0, y1, x0, x1 = bb
        touches = self.wrap and (y0 == 0 or x0 == 0 or y1 >= self.H or x1 >= self.W)
        if touches:
            p = self.W // 4
            mp = np.pad(m, p, mode="wrap")
            d = ndimage.distance_transform_edt(mp)[p:-p, p:-p].astype(np.float32)
        else:
            sub = np.pad(m[y0:y1, x0:x1], 1)
            d[y0:y1, x0:x1] = ndimage.distance_transform_edt(sub)[1:-1, 1:-1]
        return d / self.ss

    def paint(self, m, col, shade=None, width=6.0, power=1.0, light=None, light_c=None, alpha=1.0):
        """Fill a field. `shade` darkens smoothly toward the edges over `width` px (wet
        shading); `light` = (dx, dy) brightens the side facing that way with `light_c`."""
        bb = self._bbox(m, 0)
        if bb is None:
            return m
        y0, y1, x0, x1 = bb
        sm = m[y0:y1, x0:x1]
        c = np.empty(sm.shape + (3,), np.float32)
        c[:] = f3(col)
        if shade is not None:
            t = np.clip(self.dist(m)[y0:y1, x0:x1] / max(0.01, width), 0, 1) ** power
            t = t * t * (3 - 2 * t)
            c = f3(shade) * (1 - t[..., None]) + c * t[..., None]
        if light is not None:
            ys, xs = np.nonzero(sm)
            cx, cy = xs.mean(), ys.mean()
            yy, xx = np.mgrid[0:y1 - y0, 0:x1 - x0]
            rad = max(np.ptp(xs), np.ptp(ys), 1) / 2
            k = np.clip(((xx - cx) * light[0] + (yy - cy) * light[1]) / rad, 0, 1) * 0.6
            c = c * (1 - k[..., None]) + f3(light_c or WHITE) * k[..., None]
        rgb = self.rgb[y0:y1, x0:x1]
        a = self.a[y0:y1, x0:x1]
        rgb[sm] = rgb[sm] * (1 - alpha) + c[sm] * alpha
        a[sm] = a[sm] * (1 - alpha) + alpha
        return m

    def gradient(self, m, stops, axis=1, lo=0.0, hi=None):
        """Linear gradient across output-pixel coordinate range [lo, hi] along y (axis 1) or x."""
        hi = hi if hi is not None else (self.h if axis == 1 else self.w)
        n = self.H if axis == 1 else self.W
        t = (np.arange(n) / self.ss - lo) / max(0.01, hi - lo)
        t = np.clip(t, 0, 1)
        cols = [f3(c) for c in stops]
        seg = t * (len(cols) - 1)
        i = np.minimum(seg.astype(int), len(cols) - 2)
        f = (seg - i)[:, None]
        g = np.array(cols)[i] * (1 - f) + np.array(cols)[i + 1] * f
        g = g[:, None, :] if axis == 1 else g[None, :, :]
        full = np.broadcast_to(g, self.rgb.shape)
        self.rgb[m] = full[m]
        self.a[m] = 1.0
        return m

    def ink(self, m, col=None, w=1.0):
        """Outline a field on its inside edge (w output px)."""
        if not m.any():
            return m
        col = col if col is not None else INDIGO
        e = m & (self.dist(m) <= w)
        self.rgb[e] = f3(col)
        self.a[e] = 1.0
        return m

    def fill_and_ink(self, m, col, shade=None, width=6.0, ink=None, w=1.0, **kw):
        self.paint(m, col, shade=shade, width=width, **kw)
        self.ink(m, ink if ink is not None else ink_for(col), w)
        return m

    def stroke(self, pts, col, w=1.0, smooth=False, clip=None):
        m = self.line_mask(pts, w, smooth)
        if clip is not None:
            m &= clip
        self.rgb[m] = f3(col)
        self.a[m] = 1.0
        return m

    def put(self, m, col):
        self.rgb[m] = f3(col)
        self.a[m] = 1.0

    def erase(self, m):
        self.rgb[m] = 0
        self.a[m] = 0

    def stipple(self, m, col, density=0.3, seed=0, size=1.0):
        """Dry-stippled tone: scattered dots of col inside m."""
        rng = np.random.default_rng(seed)
        noise = rng.random((self.H // self.ss + 1, self.W // self.ss + 1))
        big = np.kron(noise, np.ones((self.ss, self.ss)))[:self.H, :self.W]
        mm = m & (big < density)
        self.rgb[mm] = f3(col)
        self.a[mm] = 1.0

    @property
    def covered(self):
        return self.a > 0.5

    # ---------------------------------------------------------------- output
    def finish(self, mode="RGBA") -> Image.Image:
        pre = self.rgb * self.a[..., None]
        chans = [pre[..., i] for i in range(3)] + [self.a]
        out = []
        for ch in chans:
            im = Image.fromarray(ch.astype(np.float32), "F")
            if self.wrap:
                # pad by wrapping so the Lanczos kernel sees the neighbouring tile
                p = 4 * self.ss
                arr = np.pad(ch, p, mode="wrap")
                im = Image.fromarray(arr.astype(np.float32), "F").resize(
                    (self.w + 8, self.h + 8), Image.LANCZOS)
                arr = np.array(im)[4:-4, 4:-4]
            else:
                arr = np.array(im.resize((self.w, self.h), Image.LANCZOS))
            out.append(np.clip(arr, 0, 1))
        r, g, b, a = out
        rgb = np.stack([r, g, b], -1)
        if mode == "RGB":
            return Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
        a = np.where(a < 1.5 / 255, 0, a)
        un = np.where(a[..., None] > 0, rgb / np.maximum(a[..., None], 1e-6), 0)
        un = np.clip(un, 0, 1)
        # bleed: transparent pixels take the colour of the nearest visible one
        empty = a <= 0
        if empty.any() and (~empty).any():
            _, (iy, ix) = ndimage.distance_transform_edt(empty, return_indices=True)
            un = un[iy, ix]
        rgba = np.dstack([un, a])
        return Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA")


# ----------------------------------------------------------------------------- motifs

def lighten(c, k):
    return mix(c, WHITE, k)


def cloud_hd(c: Canvas, cx, cy, r, body=WHITE, under=None, ink=None, lobes=3, curl=True, clip=None):
    """A ruyi cloud: lobed body with wet shading into a coloured underside, ink contour,
    spiral curls in fine line."""
    under = under or M["sky_pale"]
    ink = ink or M["azurite"]
    if lobes == 3:
        offs = [(-0.95, 0.25, 1.0), (0, -0.3, 1.1), (0.95, 0.25, 1.0)]
    elif lobes == 4:
        offs = [(-1.45, 0.35, 0.9), (-0.5, -0.25, 1.05), (0.5, -0.25, 1.05), (1.45, 0.35, 0.9)]
    else:
        offs = [(-1.9, 0.4, 0.8), (-1.0, -0.1, 1.0), (0, -0.4, 1.1), (1.0, -0.1, 1.0), (1.9, 0.4, 0.8)]
    whole = np.zeros((c.H, c.W), bool)
    lobs = []
    for ox, oy, k in offs:
        m = c.circle(cx + ox * r, cy + oy * r, r * k)
        lobs.append((m, cx + ox * r, cy + oy * r, r * k))
        whole |= m
    if clip is not None:
        whole &= clip
    c.paint(whole, under)
    for m, x, y, rr in lobs:
        mm = m & clip if clip is not None else m
        # each lobe: white body, shading into the under colour at its lower edge
        c.paint(mm, body, shade=under, width=rr * 0.55, power=0.8)
    c.ink(whole, ink, max(0.6, r * 0.06))
    if curl:
        for m, x, y, rr in lobs[1:-1] if len(lobs) > 2 else lobs:
            c.stroke(spiral(x, y + rr * 0.1, rr * 0.55, 1.2, math.pi * 0.5), under, max(0.6, r * 0.07), clip=clip)


def flame_tongue_pts(x0, yb, w, h, curl=1, n=14):
    left, right = [], []
    for i in range(n + 1):
        s = i / n
        cx = x0 + curl * w * (0.55 * math.sin(s * math.pi * 0.9) - 0.35 * s ** 3)
        half = w * 0.5 * math.sqrt(max(0.0, 1 - s)) * (1 - 0.35 * s)
        left.append((cx - half, yb - h * s))
        right.append((cx + half, yb - h * s))
    tip = (x0 - curl * w * 0.25, yb - h * 1.02)
    return left + [tip] + right[::-1]


def flame_hd(c: Canvas, x0, yb, w, h, curl=1, cols=None, ink=LAC, gold=True):
    cols = cols or (M["cinnabar_deep"], M["minium_orange"], M["orpiment"])
    pts = flame_tongue_pts(x0, yb, w, h, curl)
    m = c.poly(pts)
    c.paint(m, cols[1], shade=cols[0], width=w * 0.35)
    inner = c.poly([(x0 + (x - x0) * 0.5, yb + (y - yb) * 0.6) for x, y in pts])
    c.paint(inner, cols[2], shade=cols[1], width=w * 0.2)
    c.ink(m, ink, max(0.7, w * 0.05))
    if gold:
        mid = [(x0 + curl * w * (0.55 * math.sin(s * math.pi * 0.9) - 0.35 * s ** 3), yb - h * s) for s in np.linspace(0.15, 0.85, 12)]
        c.stroke(mid, GOLD_HI, max(0.5, w * 0.04), clip=m)


def bleed_rgb(im: Image.Image) -> Image.Image:
    return im


class Rig:
    """Unit-space drawing on a Canvas: a figure is laid out 100 units tall (0 = crown,
    100 = soles), centred on x = 0. `s` is output pixels per unit."""

    def __init__(self, c: Canvas, s: float, ox: float, oy: float):
        self.c, self.s, self.ox, self.oy = c, s, ox, oy

    def T(self, pts):
        return [(self.ox + x * self.s, self.oy + y * self.s) for x, y in pts]

    def poly(self, pts, smooth=True, n=8):
        return self.c.poly(self.T(pts), smooth=smooth, n=n)

    def ell(self, cx, cy, rx, ry):
        (x0, y0), (x1, y1) = self.T([(cx - rx, cy - ry), (cx + rx, cy + ry)])
        return self.c.ellipse(x0, y0, x1, y1)

    def line(self, pts, w, smooth=True):
        return self.c.line_mask(self.T(pts), w * self.s, smooth)

    def stroke(self, pts, col, w, smooth=True, clip=None):
        return self.c.stroke(self.T(pts), col, w * self.s, smooth=smooth, clip=clip)

    def px(self, v):
        return v * self.s

    def ribbon(self, pts, w0, w1, wave=0.0, n=10):
        """A tapering band along a smooth centreline (scarves, limbs): width w0 -> w1 units,
        optionally swelling with `wave` (a fraction of the width) like silk turning."""
        cl = catmull(pts, False, n)
        L, R = [], []
        for i, (x, y) in enumerate(cl):
            t = i / max(1, len(cl) - 1)
            x2, y2 = cl[min(i + 1, len(cl) - 1)]
            x1, y1 = cl[max(i - 1, 0)]
            dx, dy = x2 - x1, y2 - y1
            ln = math.hypot(dx, dy) or 1
            nx, ny = -dy / ln, dx / ln
            w = (w0 + (w1 - w0) * t) * (1 + wave * math.sin(t * math.pi * 3)) / 2
            L.append((x + nx * w, y + ny * w))
            R.append((x - nx * w, y - ny * w))
        return self.c.poly(self.T(L + R[::-1]))
