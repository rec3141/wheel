#!/usr/bin/env python3
"""Wheel 3D asset fetcher: CC0 libraries + AI-generated models, driven by assets3d.lock.json.

  python3 tools/assets3d/fetch.py [--tier desktop|web] [--only id,id] [--realm gods] [--strict]
      Download every asset in the lock at the tier's resolution into assets3d/ (gitignored),
      verify sha256, write Godot import settings, assets3d/manifest.json and LICENSES.md.
  python3 tools/assets3d/fetch.py add polyhaven:<id> [--res 2k] [--web 1k|none] [--as my_id]
      [--realm gods] [--height] [--param key=value ...] [--fallback '#rrggbb,rough,metal']
  python3 tools/assets3d/fetch.py add ambientcg:<Id> ...         (same options)
  python3 tools/assets3d/fetch.py add quaternius:<pack> --file <zip> [--mirror <url>]
  python3 tools/assets3d/fetch.py add procedural:<generator> --as <id> [--param ...]
  python3 tools/assets3d/fetch.py generated <folder or .glb> --as <id> [--mirror <url>]
      Validate and register AI-generated 3D (see docs/ASSETS3D.md).
  python3 tools/assets3d/fetch.py param <id> key=value ...   (loader hints, e.g. exposure=0.7)
  python3 tools/assets3d/fetch.py check | licenses | remove <id>

Only CC0 assets are accepted; anything else is refused and nothing is written.
"""
import argparse
import datetime
import hashlib
import json
import os
import shutil
import sys
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402
import hdr  # noqa: E402
import lockfile  # noqa: E402
import net  # noqa: E402
import sources  # noqa: E402

ROOT = lockfile.ROOT
CACHE = os.path.join(lockfile.ASSET_DIR, ".cache")
TUNING = os.path.join(ROOT, "data", "tuning.json")
TEXTURE_ROLES = ("albedo", "normal", "orm", "roughness", "metallic", "ao", "opacity", "height", "texture")


def ensure_cache():
    """assets3d/.cache holds archives between add and fetch; Godot must not import it."""
    os.makedirs(CACHE, exist_ok=True)
    gd = os.path.join(CACHE, ".gdignore")
    if not os.path.exists(gd):
        open(gd, "w").close()


def log(*a):
    print(*a, flush=True)


def tuning(key, default):
    try:
        with open(TUNING, encoding="utf-8") as f:
            return json.load(f).get("assets3d", {}).get(key, default)
    except (OSError, ValueError):
        return default


# ------------------------------------------------------------------ Godot import sidecars

def import_params(role, tier):
    """Import settings per map role and tier. Desktop: VRAM compressed (BPTC/S3TC, BC5 normals)
    with mipmaps. Web: lossy WebP in the pck (small download), mipmaps. HDRIs: lossless."""
    if role == "sky":
        return {"compress/mode": "0", "mipmaps/generate": "false", "detect_3d/compress_to": "0"}
    p = {"compress/mode": "2" if tier == "desktop" else "1",
         "compress/lossy_quality": "0.8",
         "compress/normal_map": "1" if role == "normal" else "2",
         "mipmaps/generate": "true",
         "detect_3d/compress_to": "0"}
    return p


def read_params(path):
    out, sect = {}, None
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line.startswith("["):
                sect = line
            elif sect == "[params]" and "=" in line:
                k, v = line.split("=", 1)
                out[k] = v
    return out


def write_sidecar(file_path, role, tier):
    """Write <file>.import with our params unless an import with the same params exists."""
    if role not in TEXTURE_ROLES and role != "sky":
        return False
    want = import_params(role, tier)
    side = file_path + ".import"
    if os.path.exists(side):
        have = read_params(side)
        if all(have.get(k) == v for k, v in want.items()):
            return False
    with open(side, "w", encoding="utf-8") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n')
        for k, v in want.items():
            f.write("%s=%s\n" % (k, v))
    # force Godot to reimport with the new params
    imported = os.path.join(ROOT, ".godot", "imported")
    if os.path.isdir(imported):
        res_path = "res://" + os.path.relpath(file_path, ROOT).replace(os.sep, "/")
        base = "%s-%s." % (os.path.basename(file_path), hashlib.md5(res_path.encode()).hexdigest())
        for n in os.listdir(imported):
            if n.startswith(base):
                os.remove(os.path.join(imported, n))
    return True


# ------------------------------------------------------------------ fetch

def tier_files(e, tier):
    r = (e.get("res") or {}).get(tier)
    if not r:
        return None, None
    return r, e["files"][r]


def item_ok(path, sha):
    return os.path.exists(path) and net.sha256_file(path) == sha


def fetch_entry(aid, e, tier, strict):
    if e["source"] == "procedural":
        return "procedural"
    r, fs = tier_files(e, tier)
    dest = lockfile.dest_dir(aid, e)
    if r is None:
        if os.path.isdir(dest):
            shutil.rmtree(dest)
        return "skipped (not on %s tier)" % tier
    items = fs["items"]
    wanted = {it["path"] for it in items}
    missing = [it for it in items if not item_ok(os.path.join(dest, it["path"]), it["sha256"])]
    if missing:
        arch = fs.get("archive")
        if arch:
            ensure_cache()
            zpath = os.path.join(CACHE, arch["name"])
            if not item_ok(zpath, arch["sha256"]):
                src = arch.get("url")
                if not src:
                    msg = "no download url (manual asset: add a --mirror url, see docs/ASSETS3D.md)"
                    if strict:
                        raise RuntimeError("%s: %s" % (aid, msg))
                    return "MISSING: " + msg
                sha, _ = net.download(src, zpath)
                if sha != arch["sha256"]:
                    os.remove(zpath)
                    raise RuntimeError("%s: archive hash mismatch (%s)" % (aid, sha))
            with zipfile.ZipFile(zpath) as z:
                for it in missing:
                    out = os.path.join(dest, it["path"])
                    os.makedirs(os.path.dirname(out), exist_ok=True)
                    with z.open(it["member"]) as src, open(out, "wb") as dst:
                        shutil.copyfileobj(src, dst)
                    if net.sha256_file(out) != it["sha256"]:
                        raise RuntimeError("%s: %s hash mismatch after extract" % (aid, it["path"]))
            os.remove(zpath)
        else:
            for it in missing:
                out = os.path.join(dest, it["path"])
                if not it.get("url"):
                    msg = "%s has no download url (generated asset without a mirror)" % it["path"]
                    if strict:
                        raise RuntimeError("%s: %s" % (aid, msg))
                    return "MISSING: " + msg
                sha, _ = net.download(it["url"], out)
                if sha != it["sha256"]:
                    os.remove(out)
                    raise RuntimeError("%s: %s hash mismatch (got %s)" % (aid, it["path"], sha))
    # remove stale files from another tier (keep Godot sidecars of wanted files and meta.json)
    for base, _dirs, names in os.walk(dest):
        for n in names:
            rel = os.path.relpath(os.path.join(base, n), dest).replace(os.sep, "/")
            keep = rel in wanted or rel == "meta.json" or (rel.endswith(".import") and rel[:-7] in wanted)
            if not keep and not n.endswith((".tmp", ".part")):
                os.remove(os.path.join(base, n))
    for it in items:
        write_sidecar(os.path.join(dest, it["path"]), it.get("role", ""), tier)
    if e["kind"] == "generated":
        with open(os.path.join(dest, "meta.json"), "w", encoding="utf-8") as f:
            json.dump(e.get("meta", {}), f, indent=1)
            f.write("\n")
    return "fetched %d file(s)" % len(missing) if missing else "ok"


def cmd_fetch(args):
    lock = lockfile.load()
    only = set(filter(None, (args.only or "").split(",")))
    status, bad = {}, 0
    for aid, e in lock["assets"].items():
        if only and aid not in only:
            continue
        if args.realm and args.realm not in e.get("realms", []):
            continue
        try:
            st = fetch_entry(aid, e, args.tier, args.strict)
        except Exception as ex:  # report all failures, exit non-zero at the end
            st = "ERROR: %s" % ex
            bad += 1
        status[aid] = st
        log("  %-22s %s" % (aid, st))
    write_manifest(lock, args.tier)
    write_licenses(lock)
    total = dir_size(lockfile.ASSET_DIR)
    log("assets3d/: %.1f MB on disk (tier %s)" % (total / 1e6, args.tier))
    return 1 if bad else 0


def dir_size(d):
    n = 0
    for base, _dirs, names in os.walk(d):
        if ".cache" in base:
            continue
        for x in names:
            if not x.endswith(".import"):
                n += os.path.getsize(os.path.join(base, x))
    return n


def lock_hash():
    with open(lockfile.LOCK_PATH, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def write_manifest(lock, tier):
    os.makedirs(lockfile.ASSET_DIR, exist_ok=True)
    m = {"tier": tier, "lock_sha256": lock_hash() if os.path.exists(lockfile.LOCK_PATH) else "",
         "assets": {}}
    for aid, e in lock["assets"].items():
        r = (e.get("res") or {}).get(tier)
        if e["source"] == "procedural" or r:
            m["assets"][aid] = {"kind": e["kind"], "res": r or "procedural"}
    with open(os.path.join(lockfile.ASSET_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(m, f, indent=1)
        f.write("\n")


def write_licenses(lock):
    os.makedirs(lockfile.ASSET_DIR, exist_ok=True)
    out = ["# Third-party and generated 3D assets", "",
           "Generated by `python3 tools/assets3d/fetch.py` from `assets3d.lock.json`. Do not edit by hand.",
           "Every asset below is CC0 1.0 (public domain dedication); the tool refuses anything else.",
           "Attribution is not required by CC0 but we give it.", ""]
    titles = {"hdri": "HDRIs", "material": "PBR materials", "model": "Models", "generated": "AI-generated models"}
    for kind in ("hdri", "material", "model", "generated"):
        rows = [(aid, e) for aid, e in lock["assets"].items() if e["kind"] == kind]
        if not rows:
            continue
        out += ["## " + titles[kind], "", "| id | asset | source | authors | licence | realms | tiers |",
                "|---|---|---|---|---|---|---|"]
        for aid, e in rows:
            page = e.get("page", "")
            title = "[%s](%s)" % (e.get("title", aid), page) if page else e.get("title", aid)
            res = e.get("res") or {}
            tiers = ", ".join("%s %s" % (t, res[t]) for t in lockfile.TIERS if res.get(t)) or "runtime"
            out.append("| `%s` | %s | %s:%s | %s | %s | %s | %s |" % (
                aid, title, e["source"], e.get("source_id", ""), ", ".join(e.get("authors", [])) or "-",
                e["licence"], ", ".join(e.get("realms", [])) or "-", tiers))
        out.append("")
        for aid, e in rows:
            line = "- `%s`: %s. Licence evidence: %s" % (aid, e.get("attribution", ""), e.get("licence_seen", ""))
            if kind == "generated":
                m = e.get("meta", {})
                line += ". Provider %s, %s; prompt: \"%s\"; terms: %s (output rights: %s)" % (
                    m.get("provider"), m.get("date"), m.get("prompt"), m.get("terms_url"), m.get("output_rights"))
            out.append(line)
        out.append("")
    with open(os.path.join(lockfile.ASSET_DIR, "LICENSES.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(out))


# ------------------------------------------------------------------ add

def hash_entry_files(aid, e):
    """Download every resolution once, verify source md5 where given, record sha256 + size."""
    ensure_cache()
    for r, fs in e["files"].items():
        arch = fs.get("archive")
        if arch:
            zpath = os.path.join(CACHE, arch["name"])
            if arch.get("local"):
                net.copy(arch.pop("local"), zpath)
                sha, size = net.sha256_file(zpath), os.path.getsize(zpath)
            else:
                log("    download %s" % arch["url"])
                sha, size = net.download(arch["url"], zpath)
            arch["sha256"], arch["size"] = sha, size
            keep = []
            with zipfile.ZipFile(zpath) as z:
                names = set(z.namelist())
                for it in fs["items"]:
                    req = it.pop("required", True)
                    if it["member"] not in names:
                        if req:
                            raise sources.Refused("%s: %s missing from %s" % (aid, it["member"], arch["name"]))
                        continue
                    data = z.read(it["member"])
                    it["sha256"], it["size"] = hashlib.sha256(data).hexdigest(), len(data)
                    keep.append(it)
            fs["items"] = keep
        else:
            for it in fs["items"]:
                tmp = os.path.join(CACHE, "add.tmp")
                log("    download %s" % it["url"])
                sha, size = net.download(it["url"], tmp)
                md5 = it.pop("md5", None)
                if md5 and net.md5_file(tmp) != md5:
                    raise sources.Refused("%s: %s md5 does not match the source listing" % (aid, it["path"]))
                it["sha256"], it["size"] = sha, size
                if it.get("role") == "sky" and r == max(e["files"], key=sources.res_key):
                    sun = hdr.sun(tmp)   # direction of the sun in the HDRI, for a matching light
                    e.setdefault("params", {})["sun"] = sun
                os.remove(tmp)


def parse_params(pairs):
    out = {}
    for p in pairs or []:
        k, _, v = p.partition("=")
        try:
            out[k] = json.loads(v)
        except ValueError:
            out[k] = v
    return out


def parse_fallback(s):
    if not s:
        return None
    parts = s.split(",")
    fb = {"albedo": parts[0]}
    if len(parts) > 1:
        fb["roughness"] = float(parts[1])
    if len(parts) > 2:
        fb["metallic"] = float(parts[2])
    return fb


def cmd_add(args):
    src, _, sid = args.spec.partition(":")
    if not sid:
        log("spec must be <source>:<id>")
        return 2
    lock = lockfile.load()
    try:
        if src in sources.RESOLVERS:
            web = None if args.web == "none" else (args.web or min(args.res, "1k", key=sources.res_key))
            resolutions = sorted({args.res} | ({web} if web else set()), key=sources.res_key)
            e = sources.RESOLVERS[src](sid, resolutions, with_height=args.height)
            e["res"] = {"desktop": args.res, "web": web}
        elif src == "quaternius":
            e = sources.quaternius(sid, args.file, args.mirror)
            e["res"] = {"desktop": "src", "web": "src" if args.web != "none" else None}
        elif src == "procedural":
            e = {"source": "procedural", "source_id": sid, "kind": "material", "title": sid,
                 "licence": lockfile.ALLOWED_LICENCE,
                 "licence_seen": "made in-house at runtime by render/assets3d.gd (no external files)",
                 "authors": ["Wheel"], "attribution": "procedural (%s), Wheel" % sid, "res": {}, "files": {}}
        else:
            log("unknown source %r (polyhaven, ambientcg, quaternius, procedural; AI models: `generated`)" % src)
            return 2
        aid = args.as_id or sid.lower().replace("-", "_")
        if e["source"] != "procedural":
            hash_entry_files(aid, e)
    except sources.Refused as ex:
        log("REFUSED: %s" % ex)
        return 3
    if args.realm:
        e["realms"] = args.realm
    params = parse_params(args.param)
    if params:
        e.setdefault("params", {}).update(params)
    fb = parse_fallback(args.fallback)
    if fb:
        e["fallback"] = fb
    errs = lockfile.entry_errors(aid, e)
    if errs:
        log("REFUSED:\n  " + "\n  ".join(errs))
        return 3
    lock["assets"][aid] = e
    lockfile.save(lock)
    sizes = {r: sum(it["size"] for it in fs["items"]) for r, fs in e["files"].items()}
    log("added %s (%s:%s, %s) %s" % (aid, src, sid, e["kind"],
                                     ", ".join("%s %.1f MB" % (r, s / 1e6) for r, s in sizes.items())))
    return 0


# ------------------------------------------------------------------ generated (AI 3D)

def cmd_generated(args):
    """Register AI-generated 3D: <folder with model.glb + meta.json> or <file.glb> (+ --meta)."""
    src = os.path.abspath(args.path)
    if os.path.isdir(src):
        folder = src
        glbs = [n for n in sorted(os.listdir(folder)) if n.lower().endswith(".glb")]
        if not glbs:
            log("REFUSED: no .glb in %s" % folder)
            return 3
        model = os.path.join(folder, glbs[0])
        meta_path = args.meta or os.path.join(folder, "meta.json")
    else:
        model, meta_path = src, args.meta or os.path.join(os.path.dirname(src), "meta.json")
    if not os.path.exists(meta_path):
        log("REFUSED: meta.json missing (provider, prompt, date, terms_url, output_rights, ...)")
        return 3
    with open(meta_path, encoding="utf-8") as f:
        meta = json.load(f)
    aid = args.as_id or meta.get("id") or os.path.basename(os.path.dirname(model))
    budget = int(meta.get("tri_budget", tuning("tri_budget", 50000)))
    max_tex = int(meta.get("max_texture", tuning("max_texture", 2048)))
    rep = glb.validate(model, budget, max_tex)
    for w in rep["warnings"]:
        log("  warning: %s" % w)
    if rep["bbox"]:
        try:
            meta["normalise"] = glb.normalise(rep["bbox"], meta)
        except ValueError as ex:
            rep["errors"].append(str(ex))
    if rep["errors"]:
        log("REFUSED:\n  " + "\n  ".join(rep["errors"]))
        return 3
    meta["validated"] = {"triangles": rep["triangles"], "textures": rep["textures"],
                         "tri_budget": budget, "max_texture": max_tex,
                         "date": datetime.date.today().isoformat()}
    meta.setdefault("licence", lockfile.ALLOWED_LICENCE)
    if lockfile.normalise_licence(meta["licence"]) is None:
        log("REFUSED: meta.licence %r; generated output must be ours to dedicate CC0" % meta["licence"])
        return 3
    dest = os.path.join(lockfile.ASSET_DIR, "generated", aid)
    out = os.path.join(dest, "model.glb")
    sha, size = net.sha256_file(model), os.path.getsize(model)
    e = {"source": "generated", "source_id": meta.get("provider_job", aid), "kind": "generated",
         "title": meta.get("title", aid), "page": meta.get("page", ""),
         "licence": lockfile.ALLOWED_LICENCE,
         "licence_seen": "provider terms %s grant output rights: %s; dedicated CC0 by the project"
                         % (meta.get("terms_url"), meta.get("output_rights")),
         "authors": [meta.get("author", "Wheel")],
         "attribution": "%s, generated with %s (%s)" % (meta.get("title", aid), meta.get("provider"), meta.get("date")),
         "realms": meta.get("realms", []),
         "res": {"desktop": "src", "web": "src" if meta.get("web", True) else None},
         "files": {"src": {"archive": None, "items": [
             {"path": "model.glb", "role": "model", "url": args.mirror or meta.get("mirror_url", ""),
              "sha256": sha, "size": size}]}},
         "meta": {k: v for k, v in meta.items() if k not in ("id",)}}
    errs = lockfile.entry_errors(aid, e)
    if errs:
        log("REFUSED:\n  " + "\n  ".join(errs))
        return 3
    os.makedirs(dest, exist_ok=True)
    if os.path.abspath(out) != model:
        shutil.copyfile(model, out)
    with open(os.path.join(dest, "meta.json"), "w", encoding="utf-8") as f:
        json.dump(e["meta"], f, indent=1)
        f.write("\n")
    lock = lockfile.load()
    lock["assets"][aid] = e
    lockfile.save(lock)
    write_licenses(lock)
    n = meta["normalise"]
    log("registered generated:%s  %d tris, %d textures, size %s m, scale %.4g%s" % (
        aid, rep["triangles"], len(rep["textures"]), n["size_m"], n["scale"],
        "" if e["files"]["src"]["items"][0]["url"] else "  (no mirror url yet: CI cannot fetch it)"))
    return 0


# ------------------------------------------------------------------ misc

def cmd_check(_args):
    try:
        lock = lockfile.load()
    except lockfile.LockError as ex:
        log("lock INVALID:\n" + str(ex))
        return 3
    log("lock ok: %d assets" % len(lock["assets"]))
    for t in lockfile.TIERS:
        total = 0
        for e in lock["assets"].values():
            r, fs = tier_files(e, t)
            if fs:
                total += sum(it.get("size", 0) for it in fs["items"])
        log("  %s tier: %.1f MB of source files" % (t, total / 1e6))
    return 0


def cmd_licenses(_args):
    write_licenses(lockfile.load())
    log("wrote assets3d/LICENSES.md")
    return 0


def cmd_param(args):
    """Set loader hints on an existing entry: fetch.py param sky_golden exposure=0.7"""
    lock = lockfile.load()
    if args.id not in lock["assets"]:
        log("no asset %s" % args.id)
        return 1
    e = lock["assets"][args.id]
    params = e.setdefault("params", {})
    for k, v in parse_params(args.pairs).items():
        if v is None or v == "":
            params.pop(k, None)
        else:
            params[k] = v
    lockfile.save(lock)
    log("%s params: %s" % (args.id, json.dumps(params)))
    return 0


def cmd_remove(args):
    lock = lockfile.load()
    e = lock["assets"].pop(args.id, None)
    if e is None:
        log("no asset %s" % args.id)
        return 1
    lockfile.save(lock)
    d = lockfile.dest_dir(args.id, e)
    if os.path.isdir(d):
        shutil.rmtree(d)
    write_licenses(lock)
    log("removed %s" % args.id)
    return 0


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd")
    f = sub.add_parser("fetch", help="download the lock (default)")
    for q in (p, f):
        q.add_argument("--tier", choices=lockfile.TIERS, default=os.environ.get("WHEEL_ASSET_TIER", "desktop"))
        q.add_argument("--only", help="comma-separated ids")
        q.add_argument("--realm", help="only assets tagged with this realm")
        q.add_argument("--strict", action="store_true", help="fail on assets with no download url")
    a = sub.add_parser("add", help="add <source>:<id> to the lock")
    a.add_argument("spec")
    a.add_argument("--res", default="2k", help="desktop resolution (1k/2k/4k)")
    a.add_argument("--web", help="web resolution (default min(res, 1k)); 'none' = not on web")
    a.add_argument("--as", dest="as_id", help="id in the game (default: source id)")
    a.add_argument("--realm", action="append", help="realm tag (repeatable)")
    a.add_argument("--height", action="store_true", help="also fetch the height/displacement map")
    a.add_argument("--param", action="append", help="loader hint key=json (repeatable)")
    a.add_argument("--fallback", help="'#rrggbb,roughness,metallic' shown when files are missing")
    a.add_argument("--file", help="quaternius: the manually downloaded pack zip")
    a.add_argument("--mirror", help="quaternius: url CI can download the zip from")
    g = sub.add_parser("generated", help="validate + register an AI-generated model")
    g.add_argument("path")
    g.add_argument("--as", dest="as_id")
    g.add_argument("--meta")
    g.add_argument("--mirror", help="url CI can download the GLB from (release asset, bucket)")
    sub.add_parser("check", help="validate the lock, print tier sizes")
    sub.add_parser("licenses", help="regenerate assets3d/LICENSES.md")
    pp = sub.add_parser("param", help="set loader hints: param <id> key=json ...")
    pp.add_argument("id")
    pp.add_argument("pairs", nargs="+")
    r = sub.add_parser("remove")
    r.add_argument("id")
    args = p.parse_args(argv)
    try:
        return {"add": cmd_add, "generated": cmd_generated, "check": cmd_check, "licenses": cmd_licenses,
                "remove": cmd_remove, "param": cmd_param}.get(args.cmd, cmd_fetch)(args)
    except lockfile.LockError as ex:
        log("REFUSED: lock is invalid:\n" + str(ex))
        return 3


if __name__ == "__main__":
    sys.exit(main())
