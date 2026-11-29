"""Source adapters: turn `<source>:<id>` into a lock entry (urls, roles, licence evidence).

Each resolver returns an entry whose items still lack sha256; fetch.py `add` downloads them,
hashes them and writes the lock. Licence policy: refuse anything that is not CC0, and record
what was seen (lockfile.normalise_licence decides).
"""
import datetime
import fnmatch
import os
import re
import zipfile

import lockfile
import net

PH_API = "https://api.polyhaven.com"
ACG_API = "https://ambientcg.com/api/v3/assets"
# Site-wide licence pages, checked on every `add` (the APIs carry no per-asset licence field).
LICENCE_PAGES = {
    "polyhaven": ("https://polyhaven.com/license", r"\bCC0\b"),
    "ambientcg": ("https://docs.ambientcg.com/license/", r"creativecommons\.org/publicdomain/zero/1\.0"),
    "quaternius": ("https://quaternius.com/license.html", r"\bCC0\b"),
}
RES_ORDER = ["1k", "2k", "4k", "8k", "16k"]


class Refused(Exception):
    """The asset is not acceptable (licence, missing data)."""


def today():
    return datetime.date.today().isoformat()


def check_site_licence(source, page_text=None):
    url, pattern = LICENCE_PAGES[source]
    text = page_text if page_text is not None else net.get_text(url)
    if not re.search(pattern, text, re.I):
        raise Refused("%s: licence page %s no longer says CC0; refusing" % (source, url))
    return "%s says CC0 (checked %s)" % (url, today())


def res_key(r):
    return RES_ORDER.index(r) if r in RES_ORDER else 99


# ---------------------------------------------------------------- Poly Haven

PH_MAPS = [  # (api key, role, canonical name); arm = AO/Roughness/Metal packed (ORM)
    ("Diffuse", "albedo", "albedo"),
    ("nor_gl", "normal", "normal"),
    ("arm", "orm", "arm"),
]
PH_OPTIONAL = [("Displacement", "height", "height")]


def polyhaven(source_id, resolutions, with_height=False):
    info = net.get_json("%s/info/%s" % (PH_API, source_id))
    files = net.get_json("%s/files/%s" % (PH_API, source_id))
    seen = check_site_licence("polyhaven")
    if "license" in info and lockfile.normalise_licence(info["license"]) is None:
        raise Refused("polyhaven:%s licence %r is not CC0" % (source_id, info["license"]))
    t = info.get("type")
    kind = {0: "hdri", 1: "material", 2: "model"}.get(t)
    if kind is None:
        raise Refused("polyhaven:%s unknown type %r" % (source_id, t))
    authors = list((info.get("authors") or {}).keys())
    entry = {
        "source": "polyhaven", "source_id": source_id, "kind": kind,
        "title": info.get("name", source_id), "page": "https://polyhaven.com/a/" + source_id,
        "licence": lockfile.ALLOWED_LICENCE, "licence_seen": seen,
        "authors": authors,
        "attribution": "%s by %s, Poly Haven (CC0)" % (info.get("name", source_id), ", ".join(authors) or "Poly Haven"),
        "files": {},
    }
    dims = info.get("dimensions")
    if kind == "material" and dims:
        entry.setdefault("params", {})["tile_m"] = round(float(dims[0]) / 1000.0, 3)
    for r in resolutions:
        items = []
        if kind == "hdri":
            f = files["hdri"].get(r, {}).get("hdr")
            if not f:
                raise Refused("polyhaven:%s has no %s .hdr" % (source_id, r))
            items.append({"path": "sky.hdr", "role": "sky", "url": f["url"], "md5": f["md5"]})
        elif kind == "material":
            maps = PH_MAPS + (PH_OPTIONAL if with_height else [])
            for key, role, name in maps:
                f = (files.get(key) or {}).get(r, {}).get("jpg")
                if not f:
                    if role == "orm":  # no packed map: fall back to separate maps
                        for k2, role2, n2 in (("Rough", "roughness", "roughness"), ("AO", "ao", "ao"), ("Metal", "metallic", "metallic")):
                            f2 = (files.get(k2) or {}).get(r, {}).get("jpg")
                            if f2:
                                items.append({"path": n2 + ".jpg", "role": role2, "url": f2["url"], "md5": f2["md5"]})
                        continue
                    if role == "height":
                        continue
                    raise Refused("polyhaven:%s has no %s %s" % (source_id, r, key))
                items.append({"path": name + ".jpg", "role": role, "url": f["url"], "md5": f["md5"]})
        else:
            g = (files.get("gltf") or {}).get(r, {}).get("gltf")
            if not g:
                raise Refused("polyhaven:%s has no %s glTF" % (source_id, r))
            items.append({"path": source_id + ".gltf", "role": "model", "url": g["url"], "md5": g["md5"]})
            for rel, f in sorted(g.get("include", {}).items()):
                role = "normal" if "nor_" in rel else ("texture" if rel.endswith((".jpg", ".png")) else "buffer")
                items.append({"path": rel, "role": role, "url": f["url"], "md5": f["md5"]})
        entry["files"][r] = {"archive": None, "items": items}
    return entry


# ---------------------------------------------------------------- ambientCG

ACG_MAPS = [  # (zip member suffix, role, canonical name, required)
    ("_Color.jpg", "albedo", "albedo.jpg", True),
    ("_NormalGL.jpg", "normal", "normal.jpg", True),
    ("_Roughness.jpg", "roughness", "roughness.jpg", False),
    ("_Metalness.jpg", "metallic", "metallic.jpg", False),
    ("_AmbientOcclusion.jpg", "ao", "ao.jpg", False),
    ("_Opacity.jpg", "opacity", "opacity.jpg", False),
]
ACG_HEIGHT = ("_Displacement.jpg", "height", "height.jpg", False)


def ambientcg(source_id, resolutions, with_height=False):
    data = net.get_json("%s?id=%s&include=title,downloads,maps,dimensions" % (ACG_API, source_id))
    found = [a for a in data.get("assets", []) if a.get("id") == source_id]
    if not found:
        raise Refused("ambientcg:%s not found" % source_id)
    a = found[0]
    seen = check_site_licence("ambientcg")
    if "license" in a and lockfile.normalise_licence(a["license"]) is None:
        raise Refused("ambientcg:%s licence %r is not CC0" % (source_id, a["license"]))
    entry = {
        "source": "ambientcg", "source_id": source_id, "kind": "material",
        "title": a.get("title", source_id), "page": "https://ambientcg.com/a/" + source_id,
        "licence": lockfile.ALLOWED_LICENCE, "licence_seen": seen,
        "authors": ["ambientCG (Lennart Demes)"],
        "attribution": "%s from ambientCG.com (CC0)" % a.get("title", source_id),
        "files": {},
    }
    downloads = {d["attributes"]: d for d in a.get("downloads", [])}
    maps = ACG_MAPS + ([ACG_HEIGHT] if with_height else [])
    for r in resolutions:
        d = downloads.get(r.upper() + "-JPG")
        if not d:
            raise Refused("ambientcg:%s has no %s-JPG download" % (source_id, r.upper()))
        prefix = "%s_%s-JPG" % (source_id, r.upper())
        items = [{"path": name, "role": role, "member": prefix + suf, "required": req}
                 for suf, role, name, req in maps]
        entry["files"][r] = {"archive": {"url": d["url"], "name": os.path.basename(d["url"].split("file=")[-1]),
                                          "size": d.get("size")}, "items": items}
    return entry


# ---------------------------------------------------------------- Quaternius

def quaternius(pack, zip_path, mirror_url=None, include=("*.glb", "*.gltf", "*.bin", "*.png", "*.jpg")):
    """Quaternius packs download from Google Drive folders (no scripted download).
    Manual step: download the pack zip in a browser, then `fetch.py add quaternius:<pack> --file <zip>`.
    The pack page is checked for the CC0 badge. Give --mirror <url> (e.g. a release asset) so CI can fetch."""
    page_url = "https://quaternius.com/packs/%s.html" % pack
    page = net.get_text(page_url)
    if not re.search(r"publicdomain/zero/1\.0|>\s*CC0\s*<", page, re.I):
        raise Refused("quaternius:%s pack page does not show CC0; refusing" % pack)
    seen = "%s shows licence CC0 (checked %s)" % (page_url, today())
    if not zip_path or not os.path.exists(zip_path):
        raise Refused("quaternius:%s needs --file <downloaded zip> (manual step, see docs/ASSETS3D.md)" % pack)
    items = []
    with zipfile.ZipFile(zip_path) as z:
        for m in z.namelist():
            if m.endswith("/") or "__MACOSX" in m:
                continue
            if any(fnmatch.fnmatch(m.lower(), pat) for pat in include):
                items.append({"path": "/".join(p for p in m.split("/")[1:] if p) or os.path.basename(m),
                              "role": "model" if m.lower().endswith((".glb", ".gltf")) else "buffer",
                              "member": m})
    if not items:
        raise Refused("quaternius:%s zip has no glTF/GLB files" % pack)
    return {
        "source": "quaternius", "source_id": pack, "kind": "model",
        "title": pack, "page": page_url,
        "licence": lockfile.ALLOWED_LICENCE, "licence_seen": seen,
        "authors": ["Quaternius"], "attribution": "%s by Quaternius (CC0)" % pack,
        "files": {"src": {"archive": {"url": mirror_url or "", "name": os.path.basename(zip_path),
                                      "local": os.path.abspath(zip_path)}, "items": items}},
    }


RESOLVERS = {"polyhaven": polyhaven, "ambientcg": ambientcg}
