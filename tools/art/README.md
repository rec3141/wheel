# Art generators

Every image under `assets/palettes`, `assets/textures`, `assets/sprites` and `assets/hud` is drawn by
these scripts. Nothing is hand-painted, so change the code and rebuild:

    python3 tools/art/build_all.py                 # everything (a few seconds)
    python3 tools/art/build_all.py textures hud    # some stages only

Stages: `palettes textures sprites realm_sprites faces hud contact`. Needs Python 3.10+, Pillow and
numpy. The output is deterministic: every random choice uses a fixed seed, so two runs give
byte-identical PNGs. After a rebuild run `$GODOT --headless --path . --import`.

The art direction is `docs/research/visual.md`: flat mineral colours, gold line work, indigo
(`#1b2a4a`) outlines on cool areas and lac (`#5a1e1a`) on warm ones. Black is used only for hair and
pupils. Asset names come from `docs/ASSETS.md` and the realm code.

| File | Writes |
|---|---|
| `common.py` | master palette `M`, output paths, `Tile` (a 64x64 canvas where every primitive wraps, so textures tile) and `Fig` (a sprite canvas: each part is a filled mask with a 1-px ink border and an optional one-sided shadow band) |
| `motifs.py` | thangka motifs for tiles: flame tongues, ruyi clouds, brocade bands, lotus friezes, stepped mandala gates, blue-green mountains |
| `palettes.py` | `assets/palettes/<name>.png`, 1 x N strips: `thangka` (master 32), `hell`, `ghosts`, `animals`, `asuras`, `gods`, `humans`, `bardo`, `dog`, `bat` |
| `textures.py` | `assets/textures/<set>/{wall,floor,ceil,door}.png` for `grey hell hell_cold ghosts animals asuras gods humans bardo finale practice` (plus `animals/water.png`, a spare wave tile) |
| `sprites.py` | shared figures: `demon` and the wardens, `lure` and its steps, `bystander`, `default`, `echo`, the six sages `sage_<realm>`, bardo lights, props |
| `realm_sprites.py` | the sprites each realm script names (hell messengers, hungry-ghost lures with steps, animals, asura fighters, apsaras and the wilting garland, the humans and the four sights, mandala, bodhi tree, finale figures) |
| `faces.py` | `assets/hud/face_<mood>.png`, 28x28 (the HUD draws them at exactly 2x) |
| `hud.py` | first-person weapons `assets/hud/{gun_raised,gun_lowered,gun_fire,asura_gun,asura_gun_fire}.png`, 64x64 |
| `contact.py` | `docs/screens/art_contact_sheet.png`: everything at 4x |

## Conventions the code relies on

- **Wall UVs.** Walls and doors are mapped v = 0..1.2 over 2.4 m (`render/world_view.gd`), so the
  top ~13 rows of each wall and door texture show again at the foot of the wall. Every wall
  texture puts a cornice band in rows 0-11, so it doubles as a plinth.
- **Sprite scale.** The renderer maps a sprite's height to 1.6 m x `scale`. Figures are 48 px tall
  (about 3.3 cm per pixel). Props that realms draw at scale 1 (bowl, jar, infant, sick figure)
  sit low in a 48-px-tall canvas. Things the realm data scales (`bodhi_tree` 2.6, `animal_trapped`
  0.5, `animal_creature` 0.45, `morning_star` 0.5) fill their canvas.
- **Steps.** `<name>.png` is step 0 and `<name>_<n>.png` are steps 1..3. Hungry-ghost lures
  (`lure`, `ghost_figure`, `ghost_glint`, `ghost_archway`) go from coarse blocks to medium blocks,
  then full detail with rock showing through, and step 3 is the plain `ghosts` wall texture cut to
  the frame. `garland_1..3` wilt.
- **Tinted sprites.** Sprites the code tints (`echo*`, `bardo_*`, `mandala`, `breath_ring`,
  `lotus_petals`, `earth_witness`, `morning_star`) are drawn light so the tint shows.
- **Hell** is quantised to the `hell` palette at 160x90, so the `hell` set uses only that palette's
  colours and keeps its shapes large.
- **Sensitivity** (visual.md section 7): Buddhas and sages appear only as messengers on lotus seats
  with halo and mandorla. The enemies are hell wardens, Mara's army and asura soldiers. Wardens get
  no flame aureole. There is no script or swastika anywhere, and nothing sacred on a floor tile.
