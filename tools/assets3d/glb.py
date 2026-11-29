"""Minimal glTF 2.0 / GLB reader for validation (standard library only).

validate(path, tri_budget, max_texture) -> report dict:
  triangles, textures [{name, w, h}], bbox [min, max] (in glTF space, metres, +Y up),
  errors [...] (budget exceeded, missing/oversized/undecodable textures, bad references),
  warnings [...]
"""
import base64
import json
import math
import os
import struct

GLB_MAGIC = 0x46546C67


def read(path):
    """Return (gltf json, [buffer bytes], base dir)."""
    base = os.path.dirname(os.path.abspath(path))
    with open(path, "rb") as f:
        data = f.read()
    bufs = []
    if len(data) >= 12 and struct.unpack_from("<I", data, 0)[0] == GLB_MAGIC:
        _, version, length = struct.unpack_from("<III", data, 0)
        if version != 2:
            raise ValueError("GLB version %d (need 2)" % version)
        off, doc, binchunk = 12, None, None
        while off + 8 <= min(length, len(data)):
            clen, ctype = struct.unpack_from("<II", data, off)
            chunk = data[off + 8: off + 8 + clen]
            if ctype == 0x4E4F534A:
                doc = json.loads(chunk.decode("utf-8"))
            elif ctype == 0x004E4942:
                binchunk = chunk
            off += 8 + clen  # chunks are 4-byte aligned by spec
        if doc is None:
            raise ValueError("GLB has no JSON chunk")
    else:
        doc = json.loads(data.decode("utf-8"))
        binchunk = None
    for i, b in enumerate(doc.get("buffers", [])):
        uri = b.get("uri")
        if uri is None:
            bufs.append(binchunk or b"")
        elif uri.startswith("data:"):
            bufs.append(base64.b64decode(uri.split(",", 1)[1]))
        else:
            p = os.path.join(base, uri)
            bufs.append(open(p, "rb").read() if os.path.exists(p) else None)
    return doc, bufs, base


def image_size(b):
    """(w, h, format) from PNG / JPEG / WebP / KTX2 header bytes, or None."""
    if b[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack(">II", b[16:24])
        return w, h, "png"
    if b[:2] == b"\xff\xd8":
        i = 2
        while i + 9 < len(b):
            if b[i] != 0xFF:
                i += 1
                continue
            marker = b[i + 1]
            if marker in (0xD8, 0x01) or 0xD0 <= marker <= 0xD7:
                i += 2
                continue
            seg = struct.unpack(">H", b[i + 2:i + 4])[0]
            if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
                h, w = struct.unpack(">HH", b[i + 5:i + 9])
                return w, h, "jpeg"
            i += 2 + seg
        return None
    if b[:4] == b"RIFF" and b[8:12] == b"WEBP":
        kind = b[12:16]
        if kind == b"VP8 ":
            w, h = struct.unpack("<HH", b[26:30])
            return w & 0x3FFF, h & 0x3FFF, "webp"
        if kind == b"VP8L":
            v = struct.unpack("<I", b[21:25])[0]
            return (v & 0x3FFF) + 1, ((v >> 14) & 0x3FFF) + 1, "webp"
        if kind == b"VP8X":
            w = int.from_bytes(b[24:27], "little") + 1
            h = int.from_bytes(b[27:30], "little") + 1
            return w, h, "webp"
    if b[:12] == b"\xabKTX 20\xbb\r\n\x1a\n":
        w, h = struct.unpack("<II", b[20:28])
        return w, h, "ktx2"
    return None


# ------------------------------------------------------------------ matrices (column-major 4x4)

def mat_mul(a, b):
    return [sum(a[k * 4 + r] * b[c * 4 + k] for k in range(4)) for c in range(4) for r in range(4)]


def node_matrix(n):
    if "matrix" in n:
        return list(map(float, n["matrix"]))
    t = n.get("translation", [0, 0, 0])
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    s = n.get("scale", [1, 1, 1])
    r = [1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w),
         2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w),
         2 * (x * z + y * w), 2 * (y * z - x * w), 1 - 2 * (x * x + y * y)]
    return [r[0] * s[0], r[1] * s[0], r[2] * s[0], 0,
            r[3] * s[1], r[4] * s[1], r[5] * s[1], 0,
            r[6] * s[2], r[7] * s[2], r[8] * s[2], 0,
            t[0], t[1], t[2], 1]


def transform(m, p):
    return [m[0] * p[0] + m[4] * p[1] + m[8] * p[2] + m[12],
            m[1] * p[0] + m[5] * p[1] + m[9] * p[2] + m[13],
            m[2] * p[0] + m[6] * p[1] + m[10] * p[2] + m[14]]


IDENT = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]


def walk(doc):
    """Yield (node, world matrix) for every node in the default scene."""
    nodes = doc.get("nodes", [])
    scenes = doc.get("scenes", [])
    roots = scenes[doc.get("scene", 0)]["nodes"] if scenes else list(range(len(nodes)))
    stack = [(i, IDENT) for i in roots]
    seen = 0
    while stack and seen < 100000:
        i, parent = stack.pop()
        seen += 1
        n = nodes[i]
        m = mat_mul(parent, node_matrix(n))
        yield n, m
        for c in n.get("children", []):
            stack.append((c, m))


def validate(path, tri_budget=50000, max_texture=2048):
    rep = {"path": path, "triangles": 0, "textures": [], "bbox": None, "errors": [], "warnings": []}
    err, warn = rep["errors"].append, rep["warnings"].append
    try:
        doc, bufs, base = read(path)
    except Exception as ex:
        err("cannot read: %s" % ex)
        return rep
    for i, b in enumerate(bufs):
        if b is None:
            err("buffer %d missing (%s)" % (i, doc["buffers"][i].get("uri")))
    acc = doc.get("accessors", [])
    meshes = doc.get("meshes", [])
    lo, hi = [math.inf] * 3, [-math.inf] * 3
    for n, m in walk(doc):
        if "mesh" not in n:
            continue
        if n["mesh"] >= len(meshes):
            err("node references missing mesh %d" % n["mesh"])
            continue
        for prim in meshes[n["mesh"]].get("primitives", []):
            mode = prim.get("mode", 4)
            pos = prim.get("attributes", {}).get("POSITION")
            count = acc[prim["indices"]]["count"] if "indices" in prim else (acc[pos]["count"] if pos is not None else 0)
            rep["triangles"] += count // 3 if mode == 4 else (max(0, count - 2) if mode in (5, 6) else 0)
            if pos is not None and "min" in acc[pos] and "max" in acc[pos]:
                a, b = acc[pos]["min"], acc[pos]["max"]
                for cx in (a[0], b[0]):
                    for cy in (a[1], b[1]):
                        for cz in (a[2], b[2]):
                            p = transform(m, [cx, cy, cz])
                            for k in range(3):
                                lo[k], hi[k] = min(lo[k], p[k]), max(hi[k], p[k])
    if lo[0] != math.inf:
        rep["bbox"] = [lo, hi]
    else:
        warn("no bounding box (no POSITION min/max)")
    if rep["triangles"] > tri_budget:
        err("%d triangles over budget %d" % (rep["triangles"], tri_budget))
    if rep["triangles"] == 0:
        err("no triangles")
    # textures
    images, textures = doc.get("images", []), doc.get("textures", [])
    for i, im in enumerate(images):
        name = im.get("name") or im.get("uri") or "image%d" % i
        data = None
        if "bufferView" in im:
            bv = doc["bufferViews"][im["bufferView"]]
            buf = bufs[bv["buffer"]] if bv["buffer"] < len(bufs) else None
            if buf is not None:
                o = bv.get("byteOffset", 0)
                data = buf[o:o + bv["byteLength"]]
        elif str(im.get("uri", "")).startswith("data:"):
            data = base64.b64decode(im["uri"].split(",", 1)[1])
        elif "uri" in im:
            p = os.path.join(base, im["uri"])
            if os.path.exists(p):
                data = open(p, "rb").read(1 << 16)
            else:
                err("missing texture file %s" % im["uri"])
                continue
        if data is None:
            err("image %s has no data" % name)
            continue
        sz = image_size(bytes(data[:1 << 16]))
        if sz is None:
            err("image %s: unknown format" % name)
            continue
        w, h, fmt = sz
        rep["textures"].append({"name": name, "w": w, "h": h, "format": fmt})
        if max(w, h) > max_texture:
            err("texture %s is %dx%d (max %d)" % (name, w, h, max_texture))
        if w & (w - 1) or h & (h - 1):
            warn("texture %s is %dx%d (not power of two)" % (name, w, h))

    def tex_ok(ref, what):
        if ref is None:
            return
        ti = ref.get("index")
        if ti is None or ti >= len(textures):
            err("%s references missing texture %s" % (what, ti))
            return
        t = textures[ti]
        src = t.get("source")
        for ext in (t.get("extensions") or {}).values():
            src = ext.get("source", src)
        if src is None or src >= len(images):
            err("%s texture %d has no image" % (what, ti))

    for mi, mat in enumerate(doc.get("materials", [])):
        pbr = mat.get("pbrMetallicRoughness", {})
        what = "material %s" % (mat.get("name") or mi)
        tex_ok(pbr.get("baseColorTexture"), what)
        tex_ok(pbr.get("metallicRoughnessTexture"), what)
        for k in ("normalTexture", "occlusionTexture", "emissiveTexture"):
            tex_ok(mat.get(k), what)
    if not doc.get("materials"):
        warn("no materials")
    for ext in doc.get("extensionsRequired", []):
        if ext not in ("KHR_texture_transform", "KHR_materials_emissive_strength", "KHR_mesh_quantization"):
            err("requires unsupported extension %s" % ext)
    return rep


# ------------------------------------------------------------------ normalisation

UP_ROT = {  # rotation (deg, XYZ) that turns the source up axis into +Y
    "+y": [0, 0, 0], "-y": [180, 0, 0], "+z": [-90, 0, 0], "-z": [90, 0, 0],
    "+x": [0, 0, 90], "-x": [0, 0, -90],
}


def _rot_point(deg, p):
    x, y, z = p
    ax, ay, az = (math.radians(d) for d in deg)
    y, z = y * math.cos(ax) - z * math.sin(ax), y * math.sin(ax) + z * math.cos(ax)
    x, z = x * math.cos(ay) + z * math.sin(ay), -x * math.sin(ay) + z * math.cos(ay)
    x, y = x * math.cos(az) - y * math.sin(az), x * math.sin(az) + y * math.cos(az)
    return [x, y, z]


def normalise(bbox, meta):
    """Transform to apply on load: rotation_deg (XYZ euler, applied X then Y then Z), uniform scale,
    then offset. Up axis -> +Y, yaw, scale to target height (or unit_scale), pivot to bottom
    centre / centre / origin. Returns dict or raises ValueError."""
    up = str(meta.get("up_axis", "+y")).lower()
    if up not in UP_ROT:
        raise ValueError("up_axis must be one of %s" % ", ".join(UP_ROT))
    rot = list(UP_ROT[up])
    yaw = float(meta.get("yaw_deg", 0.0))
    lo, hi = bbox
    corners = [[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    pts = [_rot_point([0, yaw, 0], _rot_point(rot, c)) for c in corners]
    plo = [min(p[k] for p in pts) for k in range(3)]
    phi = [max(p[k] for p in pts) for k in range(3)]
    height = phi[1] - plo[1]
    scale = float(meta.get("unit_scale", 1.0))
    if meta.get("target_height_m"):
        if height <= 0:
            raise ValueError("model has zero height")
        scale = float(meta["target_height_m"]) / height
    pivot = meta.get("pivot", "bottom_center")
    cx, cz = (plo[0] + phi[0]) / 2, (plo[2] + phi[2]) / 2
    if pivot == "bottom_center":
        off = [-cx * scale, -plo[1] * scale, -cz * scale]
    elif pivot == "center":
        off = [-cx * scale, -(plo[1] + phi[1]) / 2 * scale, -cz * scale]
    elif pivot == "origin":
        off = [0.0, 0.0, 0.0]
    else:
        raise ValueError("pivot must be bottom_center, center or origin")
    size = [(phi[k] - plo[k]) * scale for k in range(3)]
    return {"rotation_deg": rot, "yaw_deg": yaw, "scale": round(scale, 6),
            "offset": [round(v, 6) for v in off], "size_m": [round(v, 4) for v in size]}
