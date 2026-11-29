"""HTTP helpers (standard library only; honours HTTPS_PROXY and SSL_CERT_FILE)."""
import hashlib
import json
import os
import shutil
import tempfile
import time
import urllib.request

USER_AGENT = "wheel-assets3d-fetcher/1.0"


def _open(url, timeout=120):
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    return urllib.request.urlopen(req, timeout=timeout)


def get_json(url):
    with _open(url) as r:
        return json.loads(r.read().decode("utf-8"))


def get_text(url):
    with _open(url) as r:
        return r.read().decode("utf-8", "replace")


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def md5_file(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def download(url, dest, retries=3):
    """Download url to dest atomically. Returns (sha256, size)."""
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    last = None
    for attempt in range(retries):
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(dest), suffix=".part")
        try:
            h = hashlib.sha256()
            size = 0
            with os.fdopen(fd, "wb") as out, _open(url, timeout=300) as r:
                while True:
                    block = r.read(1 << 20)
                    if not block:
                        break
                    h.update(block)
                    size += len(block)
                    out.write(block)
            os.replace(tmp, dest)
            return h.hexdigest(), size
        except Exception as ex:  # network hiccup: retry
            last = ex
            if os.path.exists(tmp):
                os.remove(tmp)
            time.sleep(1 + attempt * 2)
    raise RuntimeError("download failed: %s (%s)" % (url, last))


def copy(src, dest):
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    shutil.copyfile(src, dest)
