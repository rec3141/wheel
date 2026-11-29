# The fidelity ladder

Rebirth upward is a change of *rendering era*, not just of resolution. Each realm is drawn with
the technology of its rung, so climbing the wheel is felt as thirty years of graphics history,
and the god realm is genuinely, startlingly beautiful: a thangka made real.

Four tiers, stacked as the wheel is painted: devas > humans, asuras > pretas, animals > hells.
(The tiers set fidelity only; rebirth odds keep their own six-step order.)

| Tier | Realms | Era | Renderer and geometry |
| --- | --- | --- | --- |
| 1 | Hell | 1993 | grid raycaster look, 160x90, palette + dither, billboards; crushed mono chiptune |
| 2 | Hungry ghosts, Animals | late 1990s | grid, 320x180; tracker / FM sound |
| 3 | Humans, Asuras | ~2020 | **free 3D**: grid becomes the walkable blueprint; PBR, real lights, GI; clean sound |
| 4 | Gods (and the finale) | 2026 | **free 3D**, Forward+: SDFGI, volumetric light and cloud, SSR, refraction, particles, fantastical procedural forms; wide stereo |
| (Bardo) | between | — | darkness, light only; 480x270 |

The simulation never changes: the grid, stances, karma, exits and tests are the same on every
rung. Only the *view* climbs. A realm's view tier is data (`profile.tier`).

## Decisions (from the creator)
- **Look:** a thangka made real. Photoreal light and materials (gold, lapis, silk, marble, mist,
  nectar water) with the forms, colours and compositions of thangka painting. Not a nice Earth:
  the heavens are made of things that cannot exist (jewel trees, lotus lakes of light, palaces
  floating on cloud, rains of flowers, bodies of light).
- **Platform:** desktop is the real game (Forward+ on Vulkan/Metal/D3D12). The web build runs
  Compatibility and shows a lighter fallback of the same scenes. CI produces desktop builds.
- **Assets:** procedural generation (architecture grammar, mandala layouts, gem trees, cloud
  volumes, ornament), CC0 scan libraries (Poly Haven, ambientCG, Quaternius) and AI-generated 3D
  (provider chosen later; the importer is provider-agnostic). Large binary assets are fetched by
  script from a lockfile, not committed.
- **Geometry:** rungs 1-4 stay on the grid; from Humans up the grid is only the blueprint.
- **Scope:** months, not one shot. Quality bar is set by hero screenshots reviewed each step.

## Architecture
```
render/tiers/            one view per tier; Pipeline picks by profile.tier
  grid_view.gd           rungs 1-4 (today's WorldView)
  world3d/               rungs 5-6
    world3d_view.gd      builds a 3D scene from the grid blueprint + the realm's scene spec
    environment.gd       sky, sun, GI, fog, post, quality presets
    build/*.gd           procedural builders: architecture grammar, terrain, cloud sea,
                         gem trees, lotus water, ornament, particles
    actors/*.gd          3D stand-ins for entities (salients keep their stance logic)
data/scenes/<realm>.json scene specs: what to build where, palettes, moods
assets3d/                fetched (gitignored) + lockfile assets3d.lock.json with licences
tools/assets3d/          fetchers (polyhaven, ambientcg, quaternius), AI-3D import, licence manifest
```
Quality presets (low/medium/high/ultra) scale GI, volumetrics, shadow and particle budgets; the
settings menu exposes them. Every tier honours the safety limiter and reduced motion.

## Milestones
1. Renderer switch (Forward+ desktop, Compatibility web) with the old look intact. **Done.**
2. Heaven art bible (research, with vision on pure-land paintings).
3. 3D asset pipeline (CC0 fetch with licences, AI-3D importer, size policy). Desktop CI builds.
4. Heaven vertical slice: one garden of the god realm, hero-shot quality, playable with the real
   sim (melt, merit clock, garland, descend). **First slice built** (render/tiers/world3d,
   data/scenes/gods.json); hero shots and pass notes in docs/screens/heaven_notes.md.
5. Humans on the free-3D tier (modern, plain, beautiful in an ordinary way).
6. Finale and bardo on the high tier; asuras gains real-time lights and normal maps (2008 look).
7. Iterate on hero shots until the god realm is the most beautiful thing the player has seen.
