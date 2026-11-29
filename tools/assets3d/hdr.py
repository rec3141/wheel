"""Radiance .hdr (RGBE) reader, enough to find the sun in an HDRI (standard library only).

sun(path) -> {"dir": [x, y, z], "elevation_deg", "azimuth_deg", "peak", "median"} or None
when the sky has no distinct sun (overcast). Directions use Godot's panorama convention
(PanoramaSkyMaterial): the image's left/right edge is -Z (forward), its centre +Z, +Y up. "dir" points towards the sun;
a DirectionalLight3D matching it looks along -dir (render/assets3d.gd sun_light()).
"""
import math


def read(path):
    with open(path, "rb") as f:
        data = f.read()
    pos = 0
    fmt_ok = False
    while True:
        end = data.index(b"\n", pos)
        line = data[pos:end].strip()
        pos = end + 1
        if line.startswith(b"FORMAT=") and b"32-bit_rle_rgbe" in line:
            fmt_ok = True
        if line == b"":
            break
    end = data.index(b"\n", pos)
    res = data[pos:end].split()
    pos = end + 1
    if not fmt_ok or len(res) != 4 or res[0] != b"-Y" or res[2] != b"+X":
        raise ValueError("unsupported .hdr layout")
    h, w = int(res[1]), int(res[3])
    rows = []
    for _y in range(h):
        if data[pos] == 2 and data[pos + 1] == 2 and (data[pos + 2] << 8 | data[pos + 3]) == w:
            pos += 4
            chans = []
            for _c in range(4):
                ch = bytearray()
                while len(ch) < w:
                    n = data[pos]
                    pos += 1
                    if n > 128:
                        ch.extend(bytes([data[pos]]) * (n - 128))
                        pos += 1
                    else:
                        ch.extend(data[pos:pos + n])
                        pos += n
                chans.append(ch)
            rows.append(chans)
        else:  # flat scanline
            flat = data[pos:pos + 4 * w]
            pos += 4 * w
            rows.append([flat[0::4], flat[1::4], flat[2::4], flat[3::4]])
    return w, h, rows


def luminance_rows(w, h, rows, step=1):
    out = []
    for y in range(0, h, step):
        r, g, b, e = rows[y]
        line = []
        for x in range(0, w, step):
            if e[x] == 0:
                line.append(0.0)
            else:
                f = math.ldexp(1.0, e[x] - 136)
                line.append((0.2126 * r[x] + 0.7152 * g[x] + 0.0722 * b[x]) * f)
        out.append(line)
    return out


def uv_to_dir(u, v):
    phi = u * 2 * math.pi   # Godot sky.glsl: u = atan(x, -z) / 2pi wrapped to [0, 1); u = 0 is -Z
    theta = v * math.pi
    s = math.sin(theta)
    return [s * math.sin(phi), math.cos(theta), -s * math.cos(phi)]


def sun(path, ratio=50.0):
    w, h, rows = read(path)
    step = max(1, w // 512)
    lum = luminance_rows(w, h, rows, step)
    hh, ww = len(lum), len(lum[0])
    flat = sorted(v for line in lum for v in line)
    median = flat[len(flat) // 2]
    peak = flat[-1]
    if median <= 0 or peak < median * ratio:
        return None
    # centroid of the pixels within half of the peak (the sun disc)
    sx = sy = sz = 0.0
    for y in range(hh):
        for x in range(ww):
            if lum[y][x] >= peak * 0.5:
                d = uv_to_dir((x + 0.5) / ww, (y + 0.5) / hh)
                sx, sy, sz = sx + d[0], sy + d[1], sz + d[2]
    n = math.sqrt(sx * sx + sy * sy + sz * sz) or 1.0
    d = [sx / n, sy / n, sz / n]
    return {"dir": [round(c, 4) for c in d],
            "elevation_deg": round(math.degrees(math.asin(max(-1.0, min(1.0, d[1])))), 2),
            "azimuth_deg": round(math.degrees(math.atan2(d[0], -d[2])), 2),
            "peak": round(peak, 1), "median": round(median, 4)}


if __name__ == "__main__":
    import json
    import sys
    for p in sys.argv[1:]:
        print(p, json.dumps(sun(p)))
