#!/usr/bin/env bash
# Render a screenshot of a realm without a display.
#   tools/shot.sh <realm> <out.png> [yaw_deg] [frames] [seed] [-- game args...]
# Game args (scenes/main.gd): --profile <preset|realm>, --flag key=value,
#   --script "look=0.01,move=0:1,20:action", --spawn a,b, --raw <png> (world image).
# Free-3D tier (render/tiers/world3d): --camera <name> frames a hero camera from
#   data/scenes/<realm>.json "cameras" (gods: arrival, dance, descent, overview);
#   --quality low|medium|high|ultra, --decay 0..1 (preview the signs of decay),
#   --nohud 1 (clean frame). tools/heaven_shots.sh renders the god realm's vistas.
# Runs at a fixed 60 fps delta, so effects develop by frame count, not wall time.
# yaw_deg "-" keeps the realm's own facing. Set SHOT_RES=WxH for another window size; SHOT_LOG=1 to see all output.
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
realm="${1:-sandbox}"; out="$(realpath -m "${2:-shot.png}")"; yaw="${3:-0}"; frames="${4:-30}"; seed="${5:-7}"
shift $(( $# < 5 ? $# : 5 ))
[ "${1:-}" = "--" ] && shift
res="${SHOT_RES:-1280x720}"
filter='ERROR|error'
[ -n "${SHOT_LOG:-}" ] && filter='.'
yawarg=(--yaw "$yaw"); [ "$yaw" = "-" ] && yawarg=()
# Under load xvfb sometimes hands back a blank (all clear-grey) frame: retry.
for attempt in 1 2 3 4; do
  xvfb-run -a -s "-screen 0 ${res}x24" "$GODOT" --path . --rendering-driver ${WHEEL_DRIVER:-vulkan} --resolution "$res" --fixed-fps 60 -- \
    --realm "$realm" --shot "$out" --frames "$frames" "${yawarg[@]}" --seed "$seed" "$@" 2>&1 | grep -E "$filter" | grep -v ALSA | head -40 || true
  python3 - "$out" <<'PY' && break
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB").resize((32, 18))
sys.exit(1 if len(set(im.tobytes()[i:i+3] for i in range(0, 32 * 18 * 3, 3))) <= 2 else 0)
PY
  echo "blank frame, retrying ($attempt)" >&2
done
echo "$out"
