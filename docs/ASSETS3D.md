# 3D assets (Humans and Gods tiers)

The free-3D realms build from three kinds of assets: procedural generation (code, no files),
CC0 scan libraries (Poly Haven, ambientCG, Quaternius) and AI-generated 3D. This page is the
plumbing: how assets are fetched, licensed, imported, loaded and kept out of git.

**Rules**
- **CC0 only.** The fetcher refuses anything that is not CC0 1.0 and records the licence
  evidence it saw (`licence_seen`). AI-generated output is accepted only when the provider's
  terms give us the output, so that we can dedicate it CC0 ourselves (see below).
- **Binaries are never committed.** `assets3d/` is gitignored, except `assets3d/LICENSES.md`.
  The only committed record is `assets3d.lock.json`, with a sha256 for every file.
- **Everything has a fallback.** `Assets3D` returns plain stand-ins when files are missing, so a
  fresh clone, the tests and CI all run without fetching.

## Quick start

```sh
python3 tools/assets3d/fetch.py                  # fetch the lock (desktop tier), verify, write import settings
$GODOT --headless --path . --import              # let Godot import the new files
python3 tools/assets3d/fetch.py --tier web       # what the web build ships (1k, lossy)
python3 tools/assets3d/fetch.py check            # validate the lock, print tier sizes
```

Adding assets:

```sh
python3 tools/assets3d/fetch.py add polyhaven:crepe_satin --as silk_satin --res 2k --realm gods \
    --fallback '#c9a46a,0.35,0'
python3 tools/assets3d/fetch.py add ambientcg:Marble012 --as marble_polished --res 2k --web 1k
python3 tools/assets3d/fetch.py add polyhaven:qwantani_noon_puresky --as sky_clear --res 4k
python3 tools/assets3d/fetch.py add polyhaven:<model_id> --as my_prop --res 1k     # glTF models
python3 tools/assets3d/fetch.py add procedural:water_ripples --as water_ripples --param water=true
python3 tools/assets3d/fetch.py param sky_golden exposure=0.8                       # loader hints
python3 tools/assets3d/fetch.py remove <id>
```

`add` downloads every resolution it records (desktop and web), checks Poly Haven's md5 listing,
hashes the files and writes the lock; `--web none` keeps an asset off the web build; `--height`
also fetches the displacement map. Ids are ours (lower_snake_case); scene code uses them.

Python 3 standard library only (no `requests`); HTTPS proxies and `SSL_CERT_FILE` are honoured.

## Sources

| Source | What | How | Licence check |
|---|---|---|---|
| Poly Haven (`polyhaven:`) | HDRIs (.hdr), PBR textures (diffuse, GL normal, packed ARM), glTF models | api.polyhaven.com `/info`, `/files` | the API has no licence field; `add` checks polyhaven.com/license still says CC0, and refuses a `license` field if one ever appears that is not CC0 |
| ambientCG (`ambientcg:`) | PBR materials (zip of Color, NormalGL, Roughness, Metalness, AO, Opacity) | ambientcg.com/api/v3/assets; zips are hashed, members extracted to canonical names | docs.ambientcg.com/license must link CC0 1.0 |
| Quaternius (`quaternius:`) | low-poly glTF packs | **manual**: packs download from Google Drive folders, which cannot be scripted. Download the zip in a browser, then `add quaternius:<pack> --file pack.zip --mirror <url>` | the pack page (quaternius.com/packs/<pack>.html) must show the CC0 badge |
| procedural (`procedural:`) | materials built at runtime (`water_ripples`: seamless noise normals) | no files | ours |
| generated (`fetch.py generated`) | AI-generated GLB | see below | provider terms must give us the output |

Manual and generated assets need a `--mirror` URL (a GitHub release asset or a bucket) before CI
can fetch them; without one, `fetch.py` reports them `MISSING` and the game uses the fallback
(`--strict` turns that into an error).

ambientCG and Poly Haven ask nothing in return, but `assets3d/LICENSES.md` credits every asset
anyway (generated from the lock on every fetch).

## Lock file

`assets3d.lock.json` (schema in `tools/assets3d/lockfile.py`):

```json
"marble_polished": {
  "source": "ambientcg", "source_id": "Marble012", "kind": "material",
  "title": "Marble 012", "page": "https://ambientcg.com/a/Marble012",
  "licence": "CC0-1.0", "licence_seen": "https://docs.ambientcg.com/license/ says CC0 (checked 2026-11-29)",
  "authors": ["ambientCG (Lennart Demes)"], "attribution": "Marble 012 from ambientCG.com (CC0)",
  "realms": ["gods"],
  "res": {"desktop": "2k", "web": "1k"},
  "fallback": {"albedo": "#e9e6df", "roughness": 0.12, "metallic": 0.0},
  "params": {},
  "files": {"1k": {"archive": {"url": "...", "sha256": "..."}, "items": [{"path": "albedo.jpg", "member": "...", "sha256": "...", "size": 1220876}]},
            "2k": {...}}
}
```

Both the Python tool and the Godot loader (`Assets3D.parse_lock`) refuse an entry whose
`licence` is not `CC0-1.0` or that lacks `licence_seen`; the loader treats a refused entry as
missing (fallback) and warns.

## Folder layout and import conventions

```
assets3d/                       gitignored (except LICENSES.md)
  manifest.json                 tier fetched + lock hash
  LICENSES.md                   generated credits (committed)
  materials/<id>/albedo.jpg normal.jpg (OpenGL convention, +Y) arm.jpg (AO, roughness, metal)
                 | roughness.jpg metallic.jpg ao.jpg opacity.jpg height.jpg
  hdri/<id>/sky.hdr
  models/<id>/<name>.gltf + .bin + textures/       (or .glb)
  generated/<id>/model.glb + meta.json
  .cache/                       archives between add and fetch (.gdignore)
```

`fetch.py` writes a `<file>.import` next to every texture before Godot sees it, because the
project's importer defaults (lossless, no mipmaps) are for the pixel-art tiers:

| | desktop tier | web tier |
|---|---|---|
| albedo, ARM, roughness, ... | VRAM compressed (BPTC/S3TC), mipmaps | lossy WebP 0.8 in the pck (small download), mipmaps |
| normal maps | VRAM, BC5 (RG, Z rebuilt in the shader), mipmaps | lossy WebP, mipmaps |
| HDRIs | lossless (RGBE), no mipmaps (Godot builds the radiance map) | same, at 1k |

Colour space: albedo is sampled as sRGB by `BaseMaterial3D`; roughness, metal, AO and normals
are linear data. Nothing to set per file.

## Godot: `Assets3D` (render/assets3d.gd)

```gdscript
mesh.material_override = Assets3D.material("marble_polished")
floor.material_override = Assets3D.material("lapis_tile", {"world_triplanar": true})
pillar.material_override = Assets3D.material("gold_leaf", {"triplanar": true, "uv_scale": 0.5})
$WorldEnvironment.environment = Assets3D.environment("sky_golden")        # sky, IBL, filmic, exposure
var sun := Assets3D.sun_light("sky_golden")                              # matches the HDRI sun (or null)
add_child(Assets3D.model("some_prop"))                                    # glTF/GLB by id
add_child(Assets3D.generated("jewel_tree_01"))                            # normalised + validated
if Assets3D.is_fallback(mat): ...                                         # files missing
```

- `material(id, opts)`: `ORMMaterial3D` when the set has a packed ARM map (Poly Haven), else
  `StandardMaterial3D` with separate maps (ambientCG). Options, merged over the lock's `params`:
  `triplanar`, `world_triplanar` (scale from the source's real-world `tile_m` when known),
  `triplanar_sharpness`, `uv_scale` (float or [x, y, z]), `tint`, `roughness`/`metallic`
  (multipliers of the maps), `normal_strength`, `height` + `height_scale` (parallax), `ao`,
  `glass` (+ `alpha`; transparent, refraction on Forward+), `water` (procedural), `unshaded`,
  `cull: "disabled"`. Results are cached and shared: `duplicate()` before editing one.
- `fallback_material(id)`: the lock's `fallback` colour/roughness/metallic, meta
  `assets3d_fallback`. Unknown ids get neutral grey.
- `sky(id)` / `environment(id, opts)`: `PanoramaSkyMaterial` from the HDRI, ambient and
  reflections from the sky, filmic tonemap; per-HDRI `exposure` in the lock's params
  (overcast skies are bright: 0.55). `sky_yaw_deg` turns the sky. Missing HDRI: a
  `ProceduralSkyMaterial` in the fallback colours.
- `sun_direction(id, sky_yaw_deg)` / `sun_light(id, opts)`: `fetch.py add` finds the sun in the
  HDRI (centroid of the brightest pixels, `params.sun`); the light is aligned with it so shadows
  agree with the sky (checked with a chrome sphere in the preview's `--check-sun` mode).
  Overcast skies have no `sun` and return `null`. The sky still lights the scene too, so lower
  `energy` if the sun looks doubled.
- `model(id, part)`: imported `PackedScene`, or `GLTFDocument` at runtime if the file was
  fetched but not yet imported. Missing: a box placeholder with the fallback material.
- Textures fetched but not yet imported load straight from the file with a warning (dev only;
  an export contains only imported resources).

Tuning: `data/tuning.json` section `assets3d` (budgets, glass and water defaults, exposure).

## Size policy and tiers

- Fetched and generated binaries are never committed (`.gitignore`: `/assets3d/*`).
- Each lock entry records files for two tiers: `desktop` (2k textures, 2k-4k HDRIs) and `web`
  (1k), or `null` to leave an asset out of the web build. The tier is chosen by what is fetched
  before export: `fetch.py --tier web` for the web build, `--tier desktop` (default) otherwise.
  Switching tiers replaces the files and rewrites the import settings.
- Starter set today: desktop 116 MB of source files (162 MB imported, VRAM-compressed with
  mipmaps); web 28 MB of sources, **12.4 MB imported** into the pck.
- CI (`.github/workflows/pages.yml`): before export, `actions/cache` restores `assets3d/` keyed
  on `hashFiles('assets3d.lock.json')` (falling back to the newest cache), then
  `fetch.py --tier web` verifies every hash and downloads only what changed.
- The export preset includes `assets3d.lock.json` (the loader reads fallbacks and params from
  it) and `assets3d/generated/*/meta.json`, and excludes `tools/assets3d/`.

## AI-generated 3D (provider-agnostic)

Work order for a GPU agent running TRELLIS.2: [`docs/assets3d/TRELLIS_REQUESTS.md`](assets3d/TRELLIS_REQUESTS.md).

Any text-to-3D or image-to-3D service (or a local model) works if it can export **GLB**.

1. Generate. Keep the prompt and any reference image you used (references must be ours or CC0).
2. Make a folder with the GLB and a `meta.json`:

```json
{
  "title": "Jewel tree, coral and lapis",
  "provider": "TRELLIS.2 (local, MIT)",          // service or model, with version
  "provider_job": "run-2026-11-29-03",           // optional: job/task id at the provider
  "prompt": "a tree of coral branches with lapis leaves, thangka style",
  "reference": "docs/research/media/heaven/....jpg", // optional
  "date": "2026-11-29",
  "terms_url": "https://github.com/microsoft/TRELLIS.2/blob/main/LICENSE",
  "output_rights": "owned",                       // "owned" (terms give us the output) or "public-domain"
  "plan": "local",                                // the plan you were on: terms differ by plan
  "up_axis": "+y",                                // source up axis: +y (glTF standard), +z, -z, ...
  "yaw_deg": 0,                                   // turn so the model faces -Z (Godot forward)
  "target_height_m": 4.0,                         // or "unit_scale": 1.0
  "pivot": "bottom_center",                       // bottom_center | center | origin
  "tri_budget": 60000, "max_texture": 2048,       // optional, defaults in tuning.json
  "realms": ["gods"],
  "web": true                                     // false = leave out of the web build
}
```

3. Register it:

```sh
python3 tools/assets3d/fetch.py generated path/to/folder --as jewel_tree_01 --mirror <url of the GLB>
```

The importer (`tools/assets3d/glb.py`, standard library) refuses the model when: it is over the
triangle budget, a texture is larger than `max_texture` or undecodable, a texture file, buffer or
image reference is missing, it requires an unsupported glTF extension, or `meta.json` lacks the
provenance fields or `output_rights`. It computes the normalisation (up axis to +Y, yaw, scale
to the target height, pivot) from the bounding box and stores it in the meta, so the GLB stays
byte-for-byte what the provider produced (its sha256 is in the lock). `Assets3D.generated(id)`
applies that transform under a wrapper node, re-checks the budget on the loaded meshes, and
falls back to a box of the model's size when the file is missing. A model dropped in without the
importer is normalised at load time by the same rules.

Store the GLB somewhere CI can download it (a release asset is simplest) and pass `--mirror`.

### Licence rule for generated output

We accept generated output only when the provider's terms say **we own it** (or it is in the
public domain), and we then dedicate it CC0, so the "CC0 only" rule holds for every shipped
file. That excludes free tiers that keep ownership, license output CC BY (attribution) or
restrict commercial use. Record the plan you were on; terms change, so re-read them on the day
you generate and keep the URL in `terms_url`. Purely AI-generated material may not be
copyrightable at all (US Copyright Office, 2025), which is consistent with treating it as public
domain. Steam asks developers to disclose AI-generated content that players see (its content
survey, rewritten in January 2026); keep `meta.json` honest so the list can be produced from the
lock.

### Candidates (researched 2026-11-29; terms not legal advice, re-check before use)

| Provider | Kind | Output terms for game use | Fits our rule? |
|---|---|---|---|
| **Microsoft TRELLIS.2** (open weights, run locally) | image to 3D, PBR GLB | Code and weights under the MIT licence; no claim on outputs. Needs a Linux machine with a 24 GB NVIDIA GPU. | **Yes**: the cleanest option. |
| **Meshy** (meshy.ai) | text and image to 3D, GLB/FBX, PBR | Terms s.3.2: free plan, Meshy owns the output and licenses it CC BY 4.0 (credit Meshy); paid plans: "customers on a paid Meshy plan own their Customer Output". Terms also note output may not be protectable. | **Paid plan only.** |
| **Tripo** (tripo3d.ai) | text and image to 3D, GLB | Terms s.5.2.1 (as quoted on Tripo's help page): Tripo retains all rights in free users' inputs and outputs; paid users own theirs (s.5.2.2), not used for training. Some Tripo blog posts claim free = CC BY 4.0; the terms say otherwise. | **Paid plan only.** |
| **Hyper3D Rodin** (Deemos) | text and image to 3D, high quality PBR | Copyright licence: each purchase grants a licence, "not a transfer of title"; commercial use, modification and redistribution allowed; no use for training competing models; Chinese law. Free generation, paid download. | **No** as written (a licence, not ownership). Ask Deemos, or use only as a reference. |
| **Tencent Hunyuan3D 2.1** (open weights) | image to 3D, PBR | Tencent Hunyuan 3D 2.1 Community License: "Tencent claims no rights in Outputs", but the licence does not apply in the EU, UK or South Korea, needs a separate licence above 1M MAU, requires labelling machine-generated content, and bars using outputs to improve other models. | **Only outside the EU/UK/KR**, with care. A worldwide game should avoid it. |
| **Stability AI Stable Fast 3D / SPAR3D** (open weights) | image to 3D, fast, lower detail | Stability AI Community License: free commercial use (outputs included) for individuals and organisations under US$1M annual revenue; Enterprise licence above. | **Conditional** on revenue; acceptable for a small project, record it. |

Sources: [Meshy terms](https://www.meshy.ai/terms-of-use),
[Tripo: using models commercially](https://www.tripo3d.ai/help/privacy-policy/how-to-use-tripo-models-commercially),
[Tripo terms](https://www.tripo3d.ai/terms),
[Hyper3D copyright licence](https://hyper3d.ai/legal/copyright-license/embed),
[Hyper3D terms](https://hyper3d.ai/legal/terms),
[TRELLIS.2 licence](https://github.com/microsoft/TRELLIS.2/blob/main/LICENSE),
[TRELLIS.2 model card](https://huggingface.co/microsoft/TRELLIS.2-4B),
[Hunyuan3D 2.1 licence](https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1/blob/main/LICENSE),
[Stability AI licence](https://stability.ai/license),
[SPAR3D announcement](https://stability.ai/news/stable-point-aware-3d),
[Steamworks content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey),
[Steam disclosure update, Jan 2026 (PC Gamer)](https://www.pcgamer.com/software/ai/steam-updates-ai-disclosure-form-to-specify-that-its-focused-on-ai-generated-content-that-is-consumed-by-players-not-efficiency-tools-used-behind-the-scenes/).
Overviews used to find candidates: [ai-game.dev](https://ai-game.dev/blog/best-ai-3d-model-generators-for-games),
[cinevva](https://app.cinevva.com/guides/ai-asset-generators-games).

## Starter set

| id | source | for | desktop / web |
|---|---|---|---|
| `sky_clear` | Poly Haven qwantani_noon_puresky | clear midday | 2k / 1k, exposure 1.0, sun at 50 deg |
| `sky_golden` | Poly Haven qwantani_sunset_puresky | golden hour | 2k / 1k, exposure 0.8, sun at 6 deg |
| `sky_overcast` | Poly Haven kloofendal_overcast_puresky | soft overcast | 2k / 1k, exposure 0.55, no sun |
| `marble_polished` | ambientCG Marble012 | heaven | 2k / 1k |
| `gold_leaf` | ambientCG Foil002 | heaven | 2k / 1k |
| `gold_metal` | ambientCG Metal048A | heaven, town | 2k / 1k |
| `lapis_tile` | ambientCG Tiles135A | heaven | 2k / 1k |
| `silk_satin` | Poly Haven crepe_satin | heaven | 2k / 1k |
| `lacquered_wood` | Poly Haven lacquered_cherry_wood | heaven, town | 2k / 1k |
| `plaster_painted` | Poly Haven painted_plaster_wall | town, heaven | 2k / 1k |
| `concrete` | Poly Haven concrete_floor_02 | town | 2k / 1k |
| `asphalt` | Poly Haven asphalt_02 | town | 2k / 1k |
| `glass_smudged` | ambientCG Smear001 (roughness/normal on clear glass) | town, heaven | 2k / 1k |
| `foliage_ground` | ambientCG Grass004 | town, heaven | 2k / 1k |
| `water_ripples` | procedural (no CC0 water normal exists on Poly Haven or ambientCG) | both | runtime |

![Every material under each HDRI](screens/assets3d_preview.png)

## Preview (temporary tool, not part of the game)

```sh
GODOT=$GODOT tools/assets3d/preview.sh out.png [width]      # every material on a sphere under each HDRI
$GODOT --path . res://tools/assets3d/preview.tscn -- --hdri sky_golden --check-sun --out sun.png
```

The sheet turns each sky so its sun is behind the camera (front light). Check: albedo not washed
out or dark (sRGB), bumps visible and lit from the sun's side (normal maps, GL convention),
metals reflect the sky, glass and water transparent, no `(fallback)` labels.
