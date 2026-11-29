#!/usr/bin/env bash
# Render a screenshot of a realm without a display.
#   tools/shot.sh <realm> <out.png> [yaw_deg] [frames] [seed]
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
realm="${1:-sandbox}"; out="$(realpath -m "${2:-shot.png}")"; yaw="${3:-0}"; frames="${4:-30}"; seed="${5:-7}"
xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 1280x720 -- \
  --realm "$realm" --shot "$out" --frames "$frames" --yaw "$yaw" --seed "$seed" 2>&1 | grep -E "ERROR|error" | head -20 || true
echo "$out"
