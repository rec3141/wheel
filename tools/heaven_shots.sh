#!/usr/bin/env bash
# The god realm's three hero vistas (docs/research/heaven.md §4.4), reproducibly:
#   tools/heaven_shots.sh [out_dir] [resolutions...] [-- extra game args]
# Defaults: docs/screens, 1280x720 and 1920x1080. Writes heaven_<vista>_<w>x<h>.png.
# Extra args go to the game, e.g. -- --quality ultra, -- --decay 0.65.
# Vulkan (lavapipe in CI) is slow: about 2-4 minutes per frame set at 1080p.
set -e
cd "$(dirname "$0")/.."
out="${1:-docs/screens}"; shift || true
res=()
while [ $# -gt 0 ] && [ "$1" != "--" ]; do res+=("$1"); shift; done
[ "${1:-}" = "--" ] && shift
[ ${#res[@]} -eq 0 ] && res=(1280x720 1920x1080)
frames="${HEAVEN_FRAMES:-40}"
mkdir -p "$out"
for r in "${res[@]}"; do
  for vista in arrival dance descent; do
    SHOT_RES="$r" tools/shot.sh gods "$out/heaven_${vista}_${r}.png" - "$frames" 7 -- --camera "$vista" --nohud 1 "$@"
  done
done
