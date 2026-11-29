"""assets3d.lock.json: schema, licence policy, load/save.

The lock is the only committed record of fetched or generated 3D assets. Binaries live in
assets3d/ (gitignored) and are re-fetched from the lock, hash-verified.

Schema (version 1):
{
  "version": 1,
  "assets": {
    "<id>": {
      "source": "polyhaven" | "ambientcg" | "quaternius" | "url" | "generated" | "procedural",
      "source_id": "<id at the source>",
      "kind": "material" | "hdri" | "model" | "generated",
      "title": "...", "page": "https://...",
      "realms": ["gods", "humans"],
      "licence": "CC0-1.0",                 # the only accepted value
      "licence_seen": "<where and what the tool saw>",
      "attribution": "...", "authors": [...],
      "res": {"desktop": "2k", "web": "1k"},  # resolution per export tier; null = not shipped on that tier
      "params": {...},                      # loader hints (render/assets3d.gd)
      "fallback": {"albedo": "#rrggbb", "roughness": 0.5, "metallic": 0.0},
      "files": {"<res>": {"archive": null | {"url", "sha256", "size", "name"},
                          "items": [{"path", "sha256", "size", "url"? , "member"?, "role"?}]}},
      "meta": {...}                         # generated only: provider, prompt, date, terms ...
    }
  }
}
"""
import json
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LOCK_PATH = os.path.join(ROOT, "assets3d.lock.json")
ASSET_DIR = os.path.join(ROOT, "assets3d")

ALLOWED_LICENCE = "CC0-1.0"
SOURCES = ("polyhaven", "ambientcg", "quaternius", "url", "generated", "procedural")
KINDS = ("material", "hdri", "model", "generated")
TIERS = ("desktop", "web")
KIND_DIR = {"material": "materials", "hdri": "hdri", "model": "models", "generated": "generated"}
ID_RE = re.compile(r"^[a-z0-9][a-z0-9_]*$")
SHA_RE = re.compile(r"^[0-9a-f]{64}$")
# Generated assets: the provider's terms must give us the output (we then dedicate it CC0).
GENERATED_META_REQUIRED = ("provider", "prompt", "date", "terms_url", "output_rights")


class LockError(Exception):
    pass


def normalise_licence(text):
    """Map what a source says to an SPDX id, or None when it is not CC0."""
    t = (text or "").strip().lower()
    if t in ("cc0", "cc0-1.0", "cc0 1.0", "cc0 1.0 universal", "public domain (cc0)",
             "creative commons zero", "cc-zero") or "publicdomain/zero/1.0" in t:
        return ALLOWED_LICENCE
    return None


def entry_errors(aid, e):
    """Every reason this lock entry is not acceptable (empty list = fine)."""
    errs = []
    where = "asset %r" % aid
    if not isinstance(e, dict):
        return [where + ": not an object"]
    if not ID_RE.match(str(aid)):
        errs.append(where + ": id must be lower_snake_case")
    if e.get("source") not in SOURCES:
        errs.append(where + ": unknown source %r" % e.get("source"))
    if e.get("kind") not in KINDS:
        errs.append(where + ": unknown kind %r" % e.get("kind"))
    lic = e.get("licence")
    if lic != ALLOWED_LICENCE:
        errs.append(where + ": licence %r refused (only %s is allowed)" % (lic, ALLOWED_LICENCE))
    if not str(e.get("licence_seen", "")).strip():
        errs.append(where + ": licence_seen missing (record what the source said)")
    if e.get("source") == "generated":
        meta = e.get("meta") or {}
        for k in GENERATED_META_REQUIRED:
            if not str(meta.get(k, "")).strip():
                errs.append(where + ": generated meta.%s missing" % k)
        if meta.get("output_rights") not in (None, "owned", "public-domain"):
            errs.append(where + ": generated meta.output_rights must be 'owned' or 'public-domain'")
    res = e.get("res") or {}
    if e.get("source") != "procedural":
        if not isinstance(res, dict) or not any(res.get(t) for t in TIERS):
            errs.append(where + ": res needs at least one tier of %s" % (TIERS,))
        files = e.get("files") or {}
        for t in TIERS:
            r = res.get(t) if isinstance(res, dict) else None
            if r and r not in files:
                errs.append(where + ": res.%s=%r has no files entry" % (t, r))
        for r, fs in files.items():
            arch = fs.get("archive")
            if arch and not SHA_RE.match(str(arch.get("sha256", ""))):
                errs.append(where + ": %s archive sha256 missing" % r)
            items = fs.get("items") or []
            if not items:
                errs.append(where + ": %s has no items" % r)
            for it in items:
                p = str(it.get("path", ""))
                if not p or p.startswith("/") or ".." in p.split("/"):
                    errs.append(where + ": bad item path %r" % p)
                if not SHA_RE.match(str(it.get("sha256", ""))):
                    errs.append(where + ": %s/%s sha256 missing" % (r, p))
    return errs


def validate(lock):
    errs = []
    if not isinstance(lock, dict) or lock.get("version") != 1:
        return ["lock: version must be 1"]
    assets = lock.get("assets")
    if not isinstance(assets, dict):
        return ["lock: assets must be an object keyed by id"]
    for aid, e in assets.items():
        errs.extend(entry_errors(aid, e))
    return errs


def empty():
    return {"version": 1, "assets": {}}


def load(path=LOCK_PATH, check=True):
    if not os.path.exists(path):
        return empty()
    with open(path, encoding="utf-8") as f:
        lock = json.load(f)
    if check:
        errs = validate(lock)
        if errs:
            raise LockError("\n".join(errs))
    return lock


def save(lock, path=LOCK_PATH):
    errs = validate(lock)
    if errs:
        raise LockError("\n".join(errs))
    lock["assets"] = dict(sorted(lock["assets"].items()))
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(lock, f, indent=1, ensure_ascii=False)
        f.write("\n")
    os.replace(tmp, path)


def dest_dir(aid, e, root=ASSET_DIR):
    return os.path.join(root, KIND_DIR[e["kind"]], aid)
