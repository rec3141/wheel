# Heaven vertical slice: hero shots and pass notes

Milestone 4 of `docs/FIDELITY.md`. The god realm is drawn by the free-3D tier
(`render/tiers/world3d/`, scene spec `data/scenes/gods.json`) against the art bible
`docs/research/heaven.md`. The sim is unchanged: the court is exactly the chunk's open cells, and
the melt, merit clock, garland gaze, descent and fall run as before.

Reproduce (Vulkan through lavapipe here; about 2 to 4 minutes per 1080p frame):

```
GODOT=$GODOT tools/heaven_shots.sh                      # all three vistas, 1280x720 + 1920x1080
GODOT=$GODOT tools/shot.sh gods out.png - 40 7 -- --camera dance --nohud 1 [--quality ultra] [--decay 0.72]
```

Cameras live in the spec (`cameras`: arrival, dance, descent, plus overview, airavata, tree, sea
for look-dev). Other tools: `--stats 0.3` prints the budget line below, `--spec <file>` loads a
variant spec, `--w3d key=value,...` overrides preset keys.

| Shot | File |
|---|---|
| Vista A, arrival (on the axis, behind the arrival lotus) | `heaven_arrival_1280x720.png`, `heaven_arrival_1920x1080.png` |
| Vista B, the dance (stage, then Airavata on the same axis) | `heaven_dance_1280x720.png`, `heaven_dance_1920x1080.png` |
| Vista C, the descent (the plain stair, its hard shadow, the human world below) | `heaven_descent_1280x720.png`, `heaven_descent_1920x1080.png` |
| Decay at 0.72 (`--decay 0.72`) | `heaven_decay_1280x720.png` |
| Airavata close (look-dev camera) | `heaven_airavata_1280x720.png` |
| Web / Compatibility renderer (`WHEEL_DRIVER=opengl3`) | `heaven_arrival_web_1280x720.png` |

## What is built (bible primitive numbers in brackets)

- **Tier architecture.** `Pipeline._pick_view` swaps `WorldView` for `World3DView` when
  `profile.tier == "world3d"`; every other realm keeps the grid view unchanged (tested). The view
  reads the world only. Entities get stand-ins by archetype (deva, garland, marker, generic
  sprite card). Decay is `1 - realm.merit`, eased, turned into sign strengths by `W3DDecay`.
- **Presets** low/medium/high/ultra in `tuning.json world3d`, plus a `compat` overlay forced on the
  Compatibility renderer: SDFGI, volumetric fog, FogVolumes, SSR, FSR and TAA off, particle cap.
  Reduced motion scales every motion uniform; the safety limiter still runs after the view.
- **Court** [P3, P13]: one lapis tile per walkable cell, with the parallax golden lattice below,
  gold cords on the cell grid and seven-gem jewel knots. Vermilion and gold balustrade on every
  blueprint edge. The court floats as a lotus seat (a petal fringe) over the pond. A red dance
  carpet sits at the dance centre, and the arrival lotus at the player's start.
- **Pond of light** [P5, P6, P21]: an opaque, SSR-reflective water surface that draws the gold
  bed inside itself by refraction parallax, with caustics and sparkle; painted wave lines.
  260 emissive lotuses of the four colours on dark pads, with ray fans on the hero lotuses.
- **Seven-gem trees** [P1, P2, P14a]: two rows of seven. Part materials follow
  `GEMS[(part + tree) % 7]` literally (tested). The crown is stacked tufts of faceted gem leaves
  with peony blossoms and gem fruit. Hangings: pearl and gold festoons, crossed pearl strings,
  bells, tiered lanterns. A mass-gem shader fakes the interior with per-channel dispersion.
- **Architecture** [P10, P11, P12]: hexagonal pavilions (lapis plinth, cinnabar columns, gold
  brackets, glazed malachite roofs with upturned eaves, jewel finial) on S-curved banded cloud
  stems with ruyi curls. Vaijayanta sits on the axis: a six-storey tower, galleries, corner
  pavilions, on a lotus-fringed gold platform carried by three pairs of stems.
- **Sky and air** [P14b, P20, P22]: a banded sunless sky shader (lapis, white, gold; the cloud
  glow below) that is the main light. Indra's net is ray-traced in the quarter-res sky pass, each
  jewel reflecting its neighbours for 0 to 3 bounces by preset. Luminous depth fog, volumetric
  air, and FogVolumes for the pond glow and the stem wisps (high and ultra).
- **Clouds** [P18, P19]: a cloud sea of cellular cloud heads, painted like the lobes (white
  crowns, lapis-grey flanks), with the light inside glowing up through the gaps (gold, then rose,
  then violet). Hard thangka lobe clusters with striped comet tails: rim spill, banks, a far
  horizon ring, and drifting rafts carrying seated gold figures.
- **Bodies of light** [P16, P17, P29]: procedural devas (gold self-lit skin, robes with
  kirikane roundels, overskirt, sash, crown, hair, silk scarves that flutter with no wind,
  spoked halos, a shadowless lamp each). They hover, cast no shadow and never blink.
  The garland is a ring of marigold blossoms that wilts.
- **Living phenomena** [P23, P24]: GPU flower rain, a renewing flower carpet on a clock (flowers
  land, flare and vanish, then fall again; they sink under the foot), and lute, drum and mouth
  organ drifting on Lissajous paths with red ribbons.
- **Airavata** [P28]: one modelled head (double frontal dome, ears with pink insides, curling
  trunk, gold headdress) instanced 33 times: the great head on the body and 32 in three ranks
  like a mandorla. Seven tusks per head carry 231 gold lotus tanks, 1,617 lotuses and up to 17,787
  twinkling dancer glints (scaled by preset). The body stands in cloud.
- **Descent** [Vista C, P32]: plain grey-white steps and parapets, no gems, no emission. They
  are lit by the realm's only shadowing light (warm, low, from ahead, culled to the stair's
  layer), so they cast the realm's only hard shadow. Over the stair head is the creeper grove of
  the dying (gem vines, curled flowers). Below, the cloud sea parts over ochre and barley fields
  and a white house with a warm lamp.
- **Decay ladder** [P33, §7.2]. The thresholds are in the spec; five are marked major:
  - body light dims (emission falls, halo spokes thin, lamps dim);
  - the carpet stops vanishing and browns;
  - the garland withers (the sim's wilt step plus the sign; petals fall);
  - the player's shadow appears (a top light and a shadows-only body);
  - joyless: sky bands slide to night-teal and grey, cloud sea and water dull, the asura
    war-light flickers up through the clouds.

  Also wired: a slow dark blink, soiled robes, and companions turning their faces away. The
  melt (pipeline feedback post) runs on top and smears the dancers into gold.

## Passes (what changed, judged by screenshots)

1. **First build.** Everything rendered, but over-exposed and blurred. Indra's net read as a
   ceiling grid. The scarves were clumsy, and the devas looked like white chess pieces.
2. **Exposure and blur.** Far DOF plus TAA blurs the whole frame in Godot 4.3. Each alone is
   sharp, so DOF is off in every preset (wired, documented in `tuning.json`). ACES tonemap, lower
   exposure, gentler glow. The sky bands moved down so they read inside a 52-degree frame, and the
   net was thinned and faded with distance.
3. **Materials.**
   - A kirikane lattice bug turned every robe cream: fixed.
   - The gem crowns had black blotches: the blossom mesh carried a petal index in COLOR, which
     the gem shader read as a tint. Fixed with a colour parameter on `MeshKit.blossom`.
   - The pond read as sand. Rewritten as opaque, SSR-visible water that draws the gold bed by
     refraction parallax.
4. **Cloud sea.** It was flat grey plaster. Rebuilt as sparse cellular cloud heads whose gaps
   glow from inside, plus a far horizon ring of scalloped banks.
5. **Layout.** The pond was a huge empty plane. Now: a smaller pond, four times the lotuses,
   trees and palace brought in, the palace raised and centred.
6. **Bodies of light.** Devas became non-metallic self-lit gold with their own light pools, an
   overskirt, sash, crown and hair, and finer silk. Plinths fill the niche cells. Airavata was
   rebuilt around a modelled head in mandorla ranks.
7. **Composition.** Three arrival cameras were compared. The chosen one sits on the axis behind
   the arrival lotus, with the palace centred, framed by the two near pavilions, and the dance to
   the side. Also:
   - the rug went from loud stars to woven crimson;
   - the flower rain was thinned and coloured (at distance it read as snow);
   - halos are smaller, and the palace gained a lotus-petal fringe and a taller tower.
8. **Readability.** Airavata's ears now lie back with pink insides, the trunks are thicker and
   curl, the tusks are shorter, the tanks smaller and the glow lower. The descent got a reframed
   camera, a creeper grove with gem leaves, lapis coping, and no white lobe in the face. The
   decay shadow is stronger.

## Honest critique: what is still weak

- **It is not yet "the most beautiful thing the player has seen".** It reads as a coherent,
  colourful painted world, nearer a high-end stylised indie game than GTA-level craft. The
  biggest gaps:
  - **Figures.** Lathe-built devas read as elegant dolls: no faces, no cloth, a stiff sway loop.
    They need sculpted or AI-generated bodies (the importer exists) with vertex-animation dance
    loops and cloth scarves.
  - **Light.** The scene is evenly bright. Emissive geometry plus SDFGI does not yet give the
    warm-from-below light on undersides that the bible's rig promises. The air lacks the tower
    of rays and radial shafts (P21 layers 2 and 3 not built).
  - **Surface detail.** Big surfaces are flat procedural colour. There is no painted ornament on
    beams and brackets, no bell nets on eaves, no banners on staffs (P12), and no physical gold
    nets between trees (P14a).
  - **Sky.** The bands work, but the white band reads as a cloud wall, and Indra's net is too
    faint to notice in the vistas (it shows only when looking up). Flying apsaras and distant
    devas are missing from the sky.
  - **Airavata** reads as fantastical but toy-like: primitive forms, no caparison detail, and
    the dancers on the tusks are only glints.
  - **Descent.** The human-world slot reads as a patch of fields at cloud level rather than far
    below; it needs depth (a second, lower plane, haze, a smaller and warmer world).
- **Not built yet:**
  - the Parijata wish tree (P9);
  - water that obeys stance (P7);
  - footfall dents in the lapis (P4; only the carpet dents);
  - birds (P25);
  - mansions forming from merit (P27);
  - the Sudhamma hall and yellowstone throne (P30);
  - the thangka line pass;
  - screen-space droplets for "water clings".
- **Web build.** It runs and draws the same scene, but colours differ noticeably from Vulkan:
  more saturated, with a darker sky. It needs its own grade.
- **Tests.** The dummy renderer prints harmless `mesh_get_surface_count` errors when the scene is
  freed (no failures).

## Next pass

1. Real figures: devas and apsaras through `Assets3D.generated` with VAT dance loops and ribbon
   cloth, then tune the bodies-of-light shader on them.
2. Light rig: a tower of rays over the pond, ray-fan bloom, a Compositor radial-shaft pass, and
   SDFGI tuned so lotuses and gold visibly light the undersides of rails and roofs.
3. Ornament pass: bell nets, banners on paired staffs, painted brackets, gold nets between the
   trees, kirikane on architecture.
4. Sky pass: a lower, closer Indra's net band in the arrival frame, flying apsaras, instruments
   as sky silhouettes, and a crisper white band.
5. The Parijata tree at the NE as the one asymmetric element of Vista A.
6. Profile on real GPUs (RTX 3060/4070, Iris Xe/Radeon 680M) and recalibrate the presets.

## Budget sheet

Measured with `--stats 0.3` at the arrival camera, 1280x720, Vulkan (lavapipe, so no timings).
Triangles counts every instance in the scene; drawn primitives and draw calls are the renderer's
counts for that frame.

| Preset | Draw calls | Objects drawn | Primitives drawn | Scene triangles | MultiMesh instances | Meshes / MultiMeshes | Particles | Lights | FogVolumes | Video memory |
|---|---|---|---|---|---|---|---|---|---|---|
| low | 439 | 446 | 1.01M | 1.53M | 27.0k | 410 / 152 | 92 | 16 | 0 | 263 MB |
| medium | 443 | 447 | 1.96M | 2.62M | 43.2k | 412 / 152 | 172 | 17 | 0 | 310 MB |
| high | 446 | 452 | 4.03M | 4.92M | 67.1k | 420 / 152 | 332 | 17 | 5 | 741 MB |
| ultra | 444 | 450 | 7.40M | 8.59M | 97.9k | 423 / 152 | 524 | 17 | 5 | 1176 MB |

Airavata on every preset: 33 heads, 231 tusks, 231 tanks, 1,617 lotuses; dancer glints are
3.2k (low), 6.5k (medium), 11.3k (high), 17.8k (ultra). Video memory includes the SDFGI cascades
and the 8k shadow atlas on ultra.

Per-preset GI and effects (`tuning.json world3d.presets`):

| Preset | Target | Render scale | AA | SDFGI | Volumetric fog | FogVolumes | SSR | Shadow atlas | Indra bounces | Mesh detail | Particles / carpet / leaves |
|---|---|---|---|---|---|---|---|---|---|---|---|
| low | integrated laptop GPU, 1080p | 0.67 + FSR | FXAA | off | off | off | off | 1024 | 0 | 0.45 | 0.25 / 0.3 / 0.35 |
| medium | GTX 1660 class | 0.8 + FSR | TAA | off | 64x48 | off | 32 steps | 2048 | 1 | 0.7 | 0.5 / 0.55 / 0.6 |
| high | RTX 3060 class, 1440p | 1.0 | MSAA 2x + TAA | 4 cascades | 128x64 | on | 64 steps | 4096 | 2 | 1.0 | 1 / 1 / 1 |
| ultra | RTX 4070+ class, 1440p+ | 1.0 | MSAA 4x + TAA | 6 cascades | 192x128 | on | 96 steps | 8192 | 3 | 1.25 | 1.6 / 1.6 / 1.5 |
| compat (web) | any WebGL2 | as preset | none | off | off | off | off | as preset | 1 | as preset | particles capped at 0.5 |

Notes:
- Draw calls barely change between presets, because presets scale instance counts and
  tessellation, not node counts. The big multimeshes are leaves, lotuses, cloud lobes, glints
  and the carpet: one call each.
- Lights: one shadowless omni per hero emitter (stage, pond) plus one per dancer. All are
  clustered and cheap in Forward+. Two directional lights cast shadows: the stair's always, and
  the decay top light only from the shadow sign on.
- Biggest triangle costs, in order: cloud lobes (spheres, scaled by mesh_detail), Airavata's
  lotuses and glints, pond lotuses, tree leaves, the cloud sea plane. The next win is
  impostors or `visibility_range` on the far rings (horizon banks, palace detail, Airavata
  glints).
