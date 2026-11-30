# TRELLIS.2 model requests

A work order for an agent (or person) with a GPU. Each request below is one 3D model for Wheel,
made with Microsoft TRELLIS.2 (image-to-3D, MIT licence, runs locally). Update the **Status**
table as you go; that table is the source of truth for what is left. The lead merges results.

Read first: `docs/ASSETS3D.md` (the importer, `meta.json`, licence rule), `docs/FIDELITY.md`
(why: the upper realms are free 3D), `docs/research/heaven.md` (the god realm's art bible) and
`docs/research/visual.md` §sensitivity. The project repo is `rec3141/wheel`.

## Status

Statuses: `todo` · `concept` (image made, awaiting check) · `generated` (GLB made) ·
`registered` (in `assets3d.lock.json`, mirrored) · `rejected` (say why in Notes) · `blocked`.

| ID | Realm | Priority | Status | Notes |
| --- | --- | --- | --- | --- |
| `airavata_base` | gods | P1 | registered | Tuskless by design: the game builds 7 tusks per head (heaven_notes P28). Concept tusks removed with Qwen-Image-Edit-2511. |
| `lotus_open` | gods | P1 | registered | Tiny tears on a few inner petals. |
| `lotus_bud` | gods | P1 | registered | |
| `deva_dancer_a` | gods | P1 | registered | Forehead mark painted out of the concept. |
| `deva_dancer_b` | gods | P1 | registered | Forehead mark painted out of the concept. |
| `deva_dancer_c` | gods | P2 | todo | |
| `mandarava_garland` | gods | P1 | registered | TRELLIS laid it flat: `up_axis` +z. Two tiny specks off the ends. |
| `vina_flying` | gods | P2 | todo | |
| `flute_flying` | gods | P2 | todo | |
| `waist_drum_flying` | gods | P2 | todo | |
| `jewel_bell` | gods | P2 | todo | |
| `parasol_finial` | gods | P2 | todo | |
| `victory_banner` | gods | P3 | todo | |
| `earth_witness` | finale | P2 | todo | |
| `mara_boar` | finale | P3 | todo | |
| `mara_tiger` | finale | P3 | todo | |
| `mara_warden` | finale | P3 | todo | |
| `asura_soldier` | asuras | P2 | todo | |
| `asura_matchlock` | asuras | P2 | todo | |
| `human_elder` | humans | P2 | todo | |
| `human_renunciant` | humans | P2 | todo | |
| `human_worker` | humans | P3 | todo | |

## Pipeline

### 0. Setup (once)
- Linux, NVIDIA GPU with ≥ 24 GB, CUDA 12.4 toolkit.
- ```sh
  git clone -b main https://github.com/microsoft/TRELLIS.2.git --recursive
  cd TRELLIS.2
  . ./setup.sh --new-env --basic --flash-attn --nvdiffrast --nvdiffrec --cumesh --o-voxel --flexgemm
  ```
  No flash-attn support on your GPU: install xformers and set `ATTN_BACKEND=xformers`.
- Clone `rec3141/wheel` alongside it for the importer (`tools/assets3d/fetch.py`, Python stdlib only).

### 1. Concept image (TRELLIS.2 is image-to-3D only)
Make one input image per request:
- **Text-to-image:** use a model whose licence gives you the output and allows commercial use.
  Suggested: FLUX.1 [schnell] (Apache-2.0); **verify the licence on the day** and record it in
  `meta.json` → `"concept_model"`. Do not use non-commercial models.
- **Framing rules for TRELLIS:** one object, whole object in frame, centred, three-quarter view
  from slightly above, soft even studio light with no hard shadows, plain light-grey background,
  no text or watermark, no other objects, no cropping. Square, 1024 px.
- **Background removal:** cut out to RGBA before TRELLIS, with a tool whose licence permits
  commercial use (e.g. BiRefNet, MIT; **verify**). Avoid non-commercial models such as RMBG-2.0.
- Use the request's **Concept prompt** plus the shared style suffix below. Generate 4 to 8
  candidates; keep the best; save it as `concept.png` next to the model.
- You may instead use a crop from a CC0 painting in `docs/research/media/heaven/` as reference,
  but flat thangka paintings usually make poor TRELLIS inputs; prefer a rendered concept that
  follows the painting.

**Shared style suffix (gods, finale):** `, designed after Tibetan thangka painting: mineral
pigments (lapis blue, malachite green, cinnabar red, orpiment yellow), fine gold line ornament,
jewelled detail, idealised and serene, rendered as a physical sculpted object with real
materials, studio product shot`

**Shared style suffix (humans, asuras):** `, realistic modern game asset, physically based
materials, neutral studio lighting, product shot`

### 2. Generate
Per request, with the settings given in its spec (the defaults are below):
```python
import os
os.environ["PYTORCH_CUDA_ALLOC_CONF"] = "expandable_segments:True"
from PIL import Image
from trellis2.pipelines import Trellis2ImageTo3DPipeline
import o_voxel

pipeline = Trellis2ImageTo3DPipeline.from_pretrained("microsoft/TRELLIS.2-4B")
pipeline.cuda()
mesh = pipeline.run(Image.open("concept.png"))[0]
mesh.simplify(16777216)                      # nvdiffrast limit
glb = o_voxel.postprocess.to_glb(
    vertices=mesh.vertices, faces=mesh.faces, attr_volume=mesh.attrs,
    coords=mesh.coords, attr_layout=mesh.layout, voxel_size=mesh.voxel_size,
    aabb=[[-0.5, -0.5, -0.5], [0.5, 0.5, 0.5]],
    decimation_target=TRI_BUDGET,            # from the request (triangles)
    texture_size=TEXTURE,                    # from the request; never above 2048
    remesh=True, remesh_band=1, remesh_project=0, verbose=True)
glb.export("model.glb", extension_webp=False)  # PNG textures: our importer does not accept
                                               # EXT_texture_webp as a required extension
```
Defaults: `TRI_BUDGET = 50000`, `TEXTURE = 2048`. If the pipeline exposes a seed or resolution
option in your version, record the values in `meta.json` → `"provider_job"`.

**Check before registering:** look at the model from several sides (render a turntable with
`render_utils.render_video` or open it in Blender). Reject and regenerate when: the silhouette
is wrong from the back, there are holes in visible surfaces, faces are melted, the texture has
baked-in shadows or background, or anything violates the sensitivity notes.

### 3. Register
1. Folder `<id>/` with `model.glb`, `concept.png` and `meta.json`:
```json
{
  "title": "<from the request>",
  "provider": "TRELLIS.2-4B (local, MIT)",
  "provider_job": "<date, seed/resolution if known>",
  "prompt": "<the full concept prompt you used>",
  "concept_model": "<text-to-image model and its licence>",
  "reference": "<optional repo path of a reference image>",
  "date": "YYYY-MM-DD",
  "terms_url": "https://github.com/microsoft/TRELLIS.2/blob/main/LICENSE",
  "output_rights": "owned",
  "plan": "local",
  "up_axis": "+y",
  "yaw_deg": 0,
  "target_height_m": 0.0,
  "pivot": "bottom_center",
  "tri_budget": 50000, "max_texture": 2048,
  "realms": ["gods"],
  "web": false
}
```
   Fill `target_height_m`, `pivot`, budgets, `realms` and `web` from the request. Set `yaw_deg` so
   the model faces −Z (its front toward the viewer in Godot).
2. Upload `model.glb` as an asset of the GitHub release **`assets3d-generated`** in
   `rec3141/wheel` (create the release once if it does not exist). Copy the asset URL.
3. In the wheel checkout:
   ```sh
   python3 tools/assets3d/fetch.py generated <id>/ --as <id> --mirror <release asset URL>
   ```
   Fix whatever it refuses (budget, texture size, missing provenance) and rerun.
4. Commit **only** `assets3d.lock.json`, `assets3d/LICENSES.md` and the request's row in this
   file (status → `registered`), on a branch, and open a pull request. Never commit the GLB.
   Put `concept.png` in the PR description (or the release) so the art can be reviewed.

## Sensitivity (applies to every request)
- No Buddha, bodhisattva or protector deity as a model, a prop or an enemy. Deva figures are
  gods of the desire realm: beautiful, crowned, adorned, but not enlightened beings, so no
  ushnisha, no urna, no Buddha hand gestures.
- No mantras, seed syllables or legible Tibetan script on anything. No swastikas.
- Mara's army is fair to make fearsome, but not with wrathful-deity iconography (no skull
  crowns, flaming aureoles or third eyes): it is Mara's army, not dharma protectors.
- Bodies are dignified; nothing sexualised.

## Requests

Heights are in metres; the game scales to `target_height_m`. Budgets are triangles. `web: false`
means the model is left out of the web build.

### `airavata_base` (P1)
- **Title:** Airāvata, Indra's elephant, base body
- **Use:** the god realm's centrepiece behind the dance (art bible §1.4, §3 "Airāvata's dance").
  The game adds the seven tusks' lotus ponds, flowers and dancers procedurally, so model the
  elephant itself.
- **Concept prompt:** a majestic pure white elephant standing calmly, four legs planted, trunk
  curling down, seven long ivory tusks fanning out in a crescent, draped in a net of gold and
  pearls with jewelled tassels, a gold and coral headdress, a saddle cloth of lapis brocade
- **Target height:** 9.0 · **Pivot:** bottom_center · **Tris:** 120000 · **Texture:** 2048 · **Web:** false

### `lotus_open` (P1)
- **Title:** Lotus, fully open, a seat for a god
- **Use:** the arrival vista: the player wakes in an opening lotus on the pond's axis. Also
  scattered on the pond, tinted per colour by shader (blue, yellow, red, white).
- **Concept prompt:** a single huge lotus flower fully open, three rings of broad pointed
  petals curving outward, a golden seed pod at the centre, petals white blushing to pink at the
  tips with fine gold edges, seen from above at an angle
- **Target height:** 1.2 (diameter ~3) · **Pivot:** bottom_center · **Tris:** 40000 · **Texture:** 2048 · **Web:** true

### `lotus_bud` (P1)
- **Title:** Lotus bud on its stalk
- **Concept prompt:** a single closed lotus bud on a tall smooth green stalk, petals pale pink
  with gold edges, slightly parted at the tip, one round lotus leaf at the base of the stalk
- **Target height:** 1.6 · **Pivot:** bottom_center · **Tris:** 15000 · **Texture:** 1024 · **Web:** true

### `deva_dancer_a`, `deva_dancer_b`, `deva_dancer_c` (P1, P1, P2)
- **Title:** Deva dancer, poses A, B and C
- **Use:** the dance (art bible §1.6, §2.3). The game renders them as bodies of light (emissive
  shader, no shadow, feet just off the ground), so clean forms matter more than texture.
  Static poses; rigging comes later.
- **Concept prompt:** a graceful celestial dancer of the gods, slender, crowned with a gold
  and jewel diadem, long dark hair, bare-chested with jewelled necklaces and armlets, a long
  silk skirt of {A: malachite green, B: lapis blue, C: cinnabar red} with gold brocade, a long
  silk scarf floating in curves around the arms, dancing pose {A: one arm raised holding a
  flower, weight on one leg; B: both arms out, turning; C: playing small cymbals at the chest},
  serene face, eyes half closed
- **Target height:** 1.9 · **Pivot:** bottom_center · **Tris:** 60000 · **Texture:** 2048 · **Web:** true

### `mandarava_garland` (P1)
- **Title:** The never-fading garland
- **Use:** the hero object of the dance and the merit clock; it wilts in steps by shader as
  merit runs out (art bible §7.2), so model it fresh.
- **Concept prompt:** a thick celestial flower garland hanging in a U-shape, made of large
  white and coral-red five-petalled flowers and small gold blossoms, threaded with pearls,
  fresh and luminous
- **Target height:** 1.1 · **Pivot:** center · **Tris:** 40000 · **Texture:** 2048 · **Web:** true

### `vina_flying`, `flute_flying`, `waist_drum_flying` (P2)
- **Use:** instruments that hang in the air and play themselves (art bible §0.8).
- **Concept prompts:**
  - vina: an Indian vina, a long-necked stringed instrument with two round gourd resonators,
    lacquered red and gold with inlaid jewels and silk tassels
  - flute: a long transverse bamboo flute bound with gold bands, with a silk ribbon and pearl
    tassel
  - waist drum: a slender hourglass-shaped waist drum, red lacquer with gold ornament, laced
    with coloured cords and silk streamers
- **Target height:** 1.2 / 0.7 / 0.6 · **Pivot:** center · **Tris:** 25000 · **Texture:** 1024 · **Web:** true

### `jewel_bell` (P2)
- **Use:** hangs by the hundred from the nets between the trees; instanced.
- **Concept prompt:** a small bell of gold, round and slightly flared, with a jewelled loop on
  top and a pearl clapper visible inside, fine engraved lotus pattern
- **Target height:** 0.25 · **Pivot:** center · **Tris:** 3000 · **Texture:** 512 · **Web:** true

### `parasol_finial` (P2)
- **Use:** crowns the floating pavilions.
- **Concept prompt:** a tiered ceremonial parasol finial of gold, a round canopy with hanging
  silk valance in five colours and jewel pendants, on a short gold pole
- **Target height:** 1.5 · **Pivot:** bottom_center · **Tris:** 15000 · **Texture:** 1024 · **Web:** true

### `victory_banner` (P3)
- **Concept prompt:** a cylindrical victory banner of layered silk flounces in five colours on a
  gold pole, topped with a small jewel, hanging still
- **Target height:** 2.5 · **Pivot:** bottom_center · **Tris:** 15000 · **Texture:** 1024 · **Web:** true

### `earth_witness` (P2)
- **Use:** the finale: the earth goddess rises half-bodied and wrings a flood from her hair
  (literature brief §4).
- **Concept prompt:** a serene earth goddess rising from the ground to the waist, kneeling,
  twisting a long rope of black hair with both hands so that water streams from it, adorned
  with simple gold ornaments, skin of warm ochre
- **Target height:** 2.2 · **Pivot:** bottom_center · **Tris:** 60000 · **Texture:** 2048 · **Web:** false

### `mara_boar`, `mara_tiger`, `mara_warden` (P3)
- **Use:** Mara's army in the finale (shown on the gods' tier). Fearsome, not wrathful-deity
  iconography.
- **Concept prompts:**
  - boar: a huge armoured war boar, bristling dark hide, iron tusks, a lacquered red saddle
    cloth, snarling, charging pose
  - tiger: a giant striped tiger in battle harness of black lacquered plates, leaping pose
  - warden: an ox-headed infernal warden, muscular, in a short tiger-skin skirt and iron armour,
    holding a hooked spear, menacing stance
- **Target height:** 2.0 / 2.0 / 2.6 · **Pivot:** bottom_center · **Tris:** 60000 · **Texture:** 2048 · **Web:** false

### `asura_soldier`, `asura_matchlock` (P2)
- **Use:** the asura realm on tier 3 (modern free 3D, sterile targeting overlay).
- **Concept prompts:**
  - soldier: a lean, proud warrior of the asuras in lamellar armour of blue-green lacquered
    plates with brass edging, a crested helmet, a matchlock rifle on a forked rest slung on the
    back, standing at ease
  - matchlock: a long Tibetan matchlock rifle with a forked wooden rest, brass bands and a
    turquoise-inlaid stock
- **Target height:** 1.85 / 1.6 (length) · **Pivot:** bottom_center / center · **Tris:** 50000 / 10000 · **Texture:** 2048 / 1024 · **Web:** true

### `human_elder`, `human_renunciant`, `human_worker` (P2, P2, P3)
- **Use:** the human realm on tier 3: the four sights and the inhabitants (literature brief
  §4). Ordinary and contemporary, plainly beautiful.
- **Concept prompts:**
  - elder: a very old man with a cane, thin, stooped, in a worn grey cardigan and trousers,
    contemporary
  - renunciant: a calm wandering renunciant in a simple saffron robe, shaven head, holding an
    alms bowl, barefoot, contemporary setting
  - worker: a tired office worker in a white shirt and dark trousers, lanyard, holding a phone
- **Target height:** 1.6 / 1.75 / 1.75 · **Pivot:** bottom_center · **Tris:** 50000 · **Texture:** 2048 · **Web:** true

## Adding requests
The lead (or the creator) adds rows to the Status table and a spec section here. Keep each spec
to: title, use, concept prompt, height, pivot, triangle budget, texture size, web.
