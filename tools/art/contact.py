"""Contact sheet of every generated asset at 4x: docs/screens/art_contact_sheet.png."""
from __future__ import annotations

from PIL import Image, ImageDraw, ImageFont

from common import ASSETS, ROOT

S = 4
BG = (38, 34, 40)
FG = (243, 235, 220)


def _font():
    try:
        return ImageFont.load_default(size=14)
    except TypeError:
        return ImageFont.load_default()


def fit(im, box=256):
    """Small pixel art at 4x (nearest); large ladder art reduced to fit a 256 px box."""
    if max(im.size) * S <= box * 1.01 or max(im.size) <= 64:
        return im.resize((im.width * S, im.height * S), Image.NEAREST)
    k = box / max(im.size)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def build():
    font = _font()
    blocks = []  # (title, [(label, image)])
    pals = sorted((ASSETS / "palettes").glob("*.png"))
    blocks.append(("palettes", [(p.stem, Image.open(p).convert("RGB").resize(
        (Image.open(p).width * 24, 24), Image.NEAREST)) for p in pals]))
    for d in sorted((ASSETS / "textures").iterdir()):
        items = []
        for f in sorted(d.glob("*.png"), key=lambda p: ["wall", "floor", "ceil", "door"].index(p.stem)
                        if p.stem in ("wall", "floor", "ceil", "door") else 9):
            im = Image.open(f).convert("RGB")
            items.append((f"{d.name}/{f.stem} {im.width}px", fit(im)))
        blocks.append((f"textures: {d.name}", items))
    spr = []
    for f in sorted((ASSETS / "sprites").glob("*.png")):
        im = Image.open(f).convert("RGBA")
        spr.append((f.stem, fit(im)))
    blocks.append(("sprites", spr))
    faces = []
    for f in sorted((ASSETS / "hud").glob("*.png")):
        im = Image.open(f).convert("RGBA")
        faces.append((f.stem, im.resize((im.width * S, im.height * S), Image.NEAREST)))
    blocks.append(("hud", faces))

    width = 1600
    pad = 10
    # lay out
    rows = []
    y = pad
    for title, items in blocks:
        rows.append(("title", title, pad, y)); y += 22
        x = pad
        row_h = 0
        for label, im in items:
            if x + im.width > width - pad:
                x = pad; y += row_h + 22; row_h = 0
            rows.append(("img", (label, im), x, y))
            x += im.width + pad
            row_h = max(row_h, im.height)
        y += row_h + 22 + pad
    sheet = Image.new("RGB", (width, y), BG)
    d = ImageDraw.Draw(sheet)
    checker = Image.new("RGB", (8, 8), (96, 88, 80))
    for kind, val, x, yy in rows:
        if kind == "title":
            d.text((x, yy), val, fill=(242, 210, 122), font=font)
        else:
            label, im = val
            if im.mode == "RGBA":
                bgc = Image.new("RGB", im.size, (110, 100, 92))
                bgc.paste(im, (0, 0), im)
                im = bgc
            sheet.paste(im, (x, yy))
            d.text((x, yy + im.height + 2), label, fill=FG, font=font)
    out = ROOT / "docs" / "screens" / "art_contact_sheet.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out, optimize=True)
    return [out]


if __name__ == "__main__":
    print(build()[0])
