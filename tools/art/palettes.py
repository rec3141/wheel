"""Palette strips (1 x N PNG) for the post-process quantiser.

Source: docs/research/visual.md sections 3.4-3.5 and 9. The Hell strip adds a
lac brown, an ochre and two malachites to the brief's 15 colours so that the
green hell wardens and W45161's ochre ground survive the 160x90 quantiser.
"""
from PIL import Image

from common import M, hx, save

PALETTES = {
    # The master palette, in the brief's order.
    "thangka": [M[k] for k in M],
    "hell": [hx(c) for c in (
        "#0c0a0e", "#2a1416", "#5a1e1a", "#7f4330", "#a7261e", "#cf3a2c", "#e2682b",
        "#e8b23a", "#faeab8", "#c28560", "#4a4744", "#8c8a86", "#1b2a4a", "#395064",
        "#5d76a3", "#a9c3d8", "#f3ebdc", "#1f5a3c", "#3c8a5c")],
    # The brief's preta browns plus the desaturated green-greys the Ghosts realm asks for.
    "ghosts": [hx(c) for c in (
        "#1a1512", "#1c2320", "#3a2a20", "#543a26", "#835739", "#ce9e6d", "#e9d3a6", "#f3ebdf",
        "#c9bfb0", "#3a4a40", "#6b7a66", "#a8b09a", "#29535f", "#a7261e", "#e2682b", "#e8b23a",
        "#d8c27a")],
    "animals": [hx(c) for c in (
        "#10202e", "#1d3745", "#255073", "#456e90", "#6991b3", "#f3ebdc", "#1f5a3c",
        "#3c8a5c", "#7fbf8a", "#6d583b", "#ae7b55", "#debd7e", "#24519a", "#7aa86a")],
    "asuras": [hx(c) for c in (
        "#121a19", "#192523", "#214a5e", "#4f839a", "#493627", "#734a34", "#b25b38",
        "#a7261e", "#d9a92e", "#f2d27a", "#1f5a3c", "#3c8a5c", "#e2682b", "#dedad0")],
    "gods": [hx(c) for c in (
        "#f8f4ea", "#f3ebdc", "#faeab8", "#f2d27a", "#c8962e", "#1f3f9a", "#3a64c0",
        "#8fb0e0", "#cf3a2c", "#e8a4a0", "#3c8a5c", "#7fbf8a", "#b9d6c8", "#d8d2c8")],
    "humans": [hx(c) for c in (
        "#14121a", "#24519a", "#a9c3d8", "#f3ebdc", "#cfc3ae", "#3c8a5c", "#7fbf8a",
        "#1f5a3c", "#8a2f28", "#5a1e1a", "#e8b23a", "#c8962e", "#a8714a", "#d9b48a",
        "#6b4630", "#b8c8e8")],
    # Void, then the five dazzling wisdom lights, then the six dull realm lights.
    "bardo": [hx(c) for c in (
        "#05060c", "#0b0f22", "#1b2a4a",
        "#1f4dff", "#f8f8ff", "#ffd23a", "#ff2a1a", "#18e070",
        "#d8d6cc", "#6e6a66", "#7d8fb0", "#7c9a76", "#c9b56a", "#b06a5e")],
    # Blue-yellow dichromacy: red/green axis collapsed to an olive ramp.
    "dog": [hx(c) for c in ("#14204a", "#3a5aa0", "#8fa8e0", "#3a3420", "#7a6c3a", "#c8b45a", "#efe2a0")],
    # Echolocation: line art on a black field.
    "bat": [hx(c) for c in ("#05060c", "#1b2a4a", "#5a1e1a", "#8fb0e0", "#f3ebdc")],
}

# Wisdom and dull lights by name, for sprites (bardo lights).
WISDOM = {"blue": hx("#1f4dff"), "white": hx("#f8f8ff"), "yellow": hx("#ffd23a"),
          "red": hx("#ff2a1a"), "green": hx("#18e070")}
DULL = {"gods": hx("#d8d6cc"), "hell": hx("#6e6a66"), "humans": hx("#7d8fb0"),
        "animals": hx("#7c9a76"), "ghosts": hx("#c9b56a"), "asuras": hx("#b06a5e")}


def build():
    out = []
    for name, cols in PALETTES.items():
        im = Image.new("RGB", (len(cols), 1))
        im.putdata([tuple(c) for c in cols])
        out.append(save(im, f"palettes/{name}.png"))
    return out


if __name__ == "__main__":
    for p in build():
        print(p)
