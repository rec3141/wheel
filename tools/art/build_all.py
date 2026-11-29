#!/usr/bin/env python3
"""Regenerate every art asset under assets/ and the contact sheet.

    python3 tools/art/build_all.py            # everything
    python3 tools/art/build_all.py textures   # one stage: palettes textures sprites realm_sprites faces hud contact
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import contact  # noqa: E402
import faces  # noqa: E402
import hud  # noqa: E402
import palettes  # noqa: E402
import realm_sprites  # noqa: E402
import sprites  # noqa: E402
import textures  # noqa: E402

STAGES = {"palettes": palettes.build, "textures": textures.build, "sprites": sprites.build,
          "realm_sprites": realm_sprites.build, "faces": faces.build, "hud": hud.build,
          "contact": contact.build}


def main(argv):
    names = argv or list(STAGES)
    total = 0
    for n in names:
        out = STAGES[n]()
        total += len(out)
        print(f"{n}: {len(out)} files")
    print(f"done: {total} files")


if __name__ == "__main__":
    main(sys.argv[1:])
