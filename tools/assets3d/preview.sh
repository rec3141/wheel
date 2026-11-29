#!/usr/bin/env bash
# Temporary material preview: render every lock material under each HDRI (Vulkan, headless via
# xvfb) and stack them into one contact sheet.  GODOT=... tools/assets3d/preview.sh out.png [width]
set -e
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
out="$(realpath -m "${1:-assets3d_preview.png}")"; width="${2:-960}"
tmp="$(mktemp -d)"
hdris=$(python3 -c "import json;a=json.load(open('assets3d.lock.json'))['assets'];print(' '.join(sorted(k for k,v in a.items() if v['kind']=='hdri')))")
for h in $hdris; do
  xvfb-run -a -s "-screen 0 1200x500x24" "$GODOT" --path . --rendering-driver "${WHEEL_DRIVER:-vulkan}" \
    --resolution 1200x500 --fixed-fps 60 res://tools/assets3d/preview.tscn -- --hdri "$h" --out "$tmp/$h.png" \
    2>&1 | grep -E "ERROR|saved" | grep -v ALSA | head -20 || true
done
python3 - "$out" "$width" "$tmp"/*.png <<'PY'
import sys
from PIL import Image
out, width, files = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
ims = [Image.open(f).convert("RGB") for f in files]
ims = [im.resize((width, round(im.height * width / im.width)), Image.LANCZOS) for im in ims]
sheet = Image.new("RGB", (width, sum(im.height for im in ims)))
y = 0
for im in ims:
    sheet.paste(im, (0, y)); y += im.height
sheet.save(out, optimize=True)
print(out, sheet.size)
PY
rm -rf "$tmp"
