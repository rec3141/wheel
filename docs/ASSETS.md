# Asset manifest

Code refers to assets by name; this file is the contract between code and art/audio.
Missing assets fall back to generated placeholders, so code can land first.
Code agents: add every name you use under your realm. Asset agents: fill them.

Paths: `assets/textures/<set>/{wall,floor,ceil,door}.png` (64x64),
`assets/sprites/<name>.png` (about 32-64 px tall, transparent; `<name>_<n>.png` for steps),
`assets/palettes/<name>.png` (1 x N), `assets/hud/face_<mood>.png`, `assets/audio/<name>.ogg|wav`.

## Shared
- textures: `grey`
- sprites: `demon`, `lure`, `bystander`, `default`
- hud faces: `calm`, `hurt`, `dead`

## Echoes
- sprites: `echo` (a player-shaped silhouette, pale, drawn at alpha ~0.55), `echo_fire` (same silhouette, arm raised mid-shot)

## Hungry ghosts
- textures: `ghosts` (wall, floor, ceil; `door` is the side-passage door and should read almost as wall)
- palette: `ghosts` (desaturated green-grey)
- sprites (each with sharpening steps `<name>_1`, `<name>_2`, `<name>_3`; step 3 is the plain `ghosts` wall texture cut to the sprite's frame, so the lure "becomes wall"):
  - `ghost_figure`: a figure half-emerged from the wall, beckoning; vague at 0, sharper by 2
  - `ghost_glint`: non-figurative stand-in for the figure (content toggle): a warm glint or mosaic in the wall
  - `ghost_archway`: an inviting lit archway, warmer and brighter than the corridor
  - `ghost_pickup`: a health pickup (a bowl of food or a glowing flask), small; no steps needed
  - `hungry_ghost`: the preta who waits in the corridor: swollen belly, needle-thin neck, hand held out (Tend or a gift opens the way)
- hud faces: `hungry` (gaunt, wide-eyed)
- audio: `ghost_whispers` (looping whisper bed from wall emitters; volume follows the `whispers` level), `whispers_soften` (the bed thinning to a breath), `ghost_eat` (a hollow swallow, ash), `ghost_carry` (a bowl lifted, held), the gift (`ghost_given` event: a warm, filling tone)

## Asuras
- textures: `asuras` (clean, bright, regimental)
- sprites: `asura_soldier` (armed soldier, upright), `asura_soldier_surrender` (same soldier, weapon lowered, shoulders down, backing away),
  `asura_protected` (the unarmed person the player guards), `asura_rival` (a rival who looks like the player's own fighter), `asura_rival_fire` (rival mid-burst, muzzle flash)
- hud: `asura_gun`, `asura_gun_fire` (first-person gun, at rest and firing; `assets/hud/<name>.png`); face `rival` (proud, sidelong)
- audio: `asura_skirmish` (music cue: war drums), `asura_drop` (music cue: the drums drop out at the surrender), `asura_gunshot`, `asura_rival_shot` (a slightly different, sharper report), `asura_door` (a heavy bolt drawn back), `asura_bystander_dies` (cue)

## Render
Read by render/ (pipeline, world_view, assets.gd). All optional; fallbacks are generated.
- palettes: any `palette` named by a realm profile (`hell`, `ghosts`, ... see data/realms/*.json and data/render/presets.json).
  The quantiser reads an N x 1 strip (width = colour count, up to 64), nearest by weighted RGB, with 4x4 Bayer dither.
  No separate test palette is needed: `hell.png` (19 colours) is the reference check (`tools/shot.sh sandbox out.png 90 30 7 -- --profile hell`).
- sprites with generated fallbacks (a hot core and a solid halo): `lamp`, `flame` (about 24x32; billboards dither alpha, so keep halos opaque and let the bloom do the glow).
- Entity `state.light` makes a sprite a light source in profiles with `dynamic_lights` (the moth); its `tint` is the light colour.
- No textures are needed for the bat (it renders depth, not colour), the scent ribbons (procedural) or the safety limiter.

## Animals
- textures: `animals` (wall, floor, ceil, door). One set for all three bodies: the bat never sees colour, the dog sees it through a deuteranope filter (keep a clear blue vs yellow contrast), the moth sees it very dark except near lamps.
- sprites: `animal_trapped` (the creature in trouble: small, hurt, curled; about 0.8 m tall in world), `animal_creature` (a wandering animal, about 0.7 m: a hare, a rat), `lamp` (a lantern or lit window), `flame` (a candle or brazier flame, hotter and whiter than the lamps).
- cards: `card_bat`, `card_dog`, `card_moth` (`assets/sprites/card_<body>.png`, a black silhouette on transparent, roughly square; drawn on a pale card by ui/body_card.gd; the fallback is a drawn polygon).
- palettes (not used by default, available to the body profiles): `bat`, `dog`, `animals`.
- audio: `bat_click` (the echolocation click), `owl_strike` (the predator, sudden, short), `moth_singe` (the flame), `dog_breath`, `moth_wings`, `creature_settles` (the tend; its visual twin is the cue caption).

## Art status (tools/art, `python3 tools/art/build_all.py`)
All images below exist under `assets/`, built by `tools/art/` (see its README); contact sheet: `docs/screens/art_contact_sheet.png`.
- palettes, done: `thangka` (master 32), `hell` (19), `ghosts` (17: preta browns plus green-greys), `animals`, `asuras`, `gods`, `humans`, `bardo`, `dog`, `bat`
- textures (wall, floor, ceil, door), done: `grey`, `hell`, `hell_cold`, `ghosts` (door reads almost as wall), `animals` (+ spare `water.png`), `asuras`, `gods`, `humans`, `bardo`, `finale` (door identical to wall: the unmarked secret door), `practice`
- sprites, done: shared `demon`, `lure` (+`_1.._3`), `bystander` (+`_1`), `default`; echoes `echo`, `echo_fire`, `echo_still`;
  hell `demon_kneel`, `demon_face`, `messenger_infant|elder|sick|punished|corpse`, `cauldron`, `sword_tree`, wardens `warden_ox|tiger|bird`;
  ghosts `ghost_figure|ghost_glint|ghost_archway` (+`_1.._3`, step 3 = plain ghosts wall), `ghost_pickup`, `hungry_ghost`;
  animals `animal_trapped` (snared fawn), `animal_creature` (hare), `animal_predator` (tiger), `animal_goat`, `lamp`, `flame`, `card_bat|dog|moth`;
  asuras `asura_soldier`, `asura_soldier_surrender`, `asura_protected`, `asura_rival`, `asura_rival_fire`;
  gods `apsara_a|b|c`, `god_dancer`, `garland` (+`_1.._3` wilting), `god_garland`, `descent_stair`, `deva`;
  humans `human_parent|child|worker|neighbour`, `sight_old_age|sickness|death|renunciant`, `phone`, `bodhi_tree`, `renunciant`;
  bardo `bardo_white_light`, `bardo_smoky_light`, `mandala`, `light_<blue|white|yellow|red|green>`, `dull_<realm>`, `light_warm`;
  finale `morning_star`, `earth_witness`, `lotus_petals`, `mara_weapon`, `mara_boar`, `mara_tiger`, `flower`; practice `breath_ring`;
  messengers for any realm: `sage_<hell|ghosts|animals|asuras|gods|humans>` (the six munis, never enemies)
- resolution ladder, done (tools/art README): Hell's sets and sprites are cut to 32 px; `humans` surfaces are 256 px with ~128 px figures;
  `gods` and `finale` surfaces are 512 px with 256-384 px sprites; `face_serene` is painted at 56 px. High-resolution copies of the
  sprites the finale borrows: `demon_hd`, `ghost_figure_hd`, `ghost_archway_hd`, `ghost_pickup_hd`, `animal_predator_hd`, `asura_soldier_hd`,
  `asura_rival_hd`, `phone_hd` (the plain names stay pixel-sized for their own realms; data/realms/finale.json should name the `_hd` ones,
  keeping the plain name as `fallback`)
- hud, done: faces `calm`, `hurt`, `dead`, `hungry`, `rival`, `serene` (+ spare `angry`, `afraid`, `craving`, `bliss`, `sad`, `left`, `right`, `focus`), 28x28 for exact 2x;
  weapons `gun_raised`, `gun_lowered`, `gun_fire`, `asura_gun`, `asura_gun_fire` (64x64)

## Hell
- textures: `hell` (wall, floor, ceil, door; `door` is the gate and the dead end's doors: heavy iron, should read as a door when shut)
- palette: `hell` (160x90, reds and soot, used with ordered dither)
- sprites:
  - `demon`: the one demon type, mid-stride, weapon-hand raised; reads at 160x90
  - `demon_face`: the same demon wearing the player's HUD face (`face_calm`) as a mask (frustration stage 1; also the phantom of stage 3)
  - `demon_kneel`: the demon on one knee, head bowed, hands open (perturbation beat; also the wounded demon of hint stage 1, waiting to be healed)
  - `echo_still`: the player's silhouette standing still, arms down, pale, drawn at alpha 0.6 (stage 3)
  - `messenger_infant`, `messenger_elder`, `messenger_sick`, `messenger_punished`, `messenger_corpse`: the five divine messengers of the Devaduta Sutta (a helpless infant, a bent old person, a sick person lying down, a prisoner being punished, a corpse), each in need of help
  - `sufferer_harness`: a fellow prisoner bent under a cart harness, straining (the Jataka of the future Buddha in hell)
  - `sufferer_freed`: the same figure out of the harness, upright, fading (drawn at alpha 0.5)
  - `garland` with step `garland_3` (shared with Gods): the withered garland lying at your feet after falling from the gods
- hud: `gun_raised` (first-person gun held up), `gun_lowered` (gun lowered to the hip, drawn lower), `gun_fire` (gun up with muzzle flash); face `calm`
- audio: `hell_riff` (looping metal riff; music cues riff_start/riff_resume), `hell_riff_thin` (the riff stripped to one layer: riff_falter), riff_cut is silence with a short room tail,
  `gunshot`, `demon_die`, `demon_howl` (two more spawn; positional), `demon_strike`, `blow_pass` (a blow passing through: a soft rush of air), `demon_dissolve`,
  `demon_kneel`, `gate_open` (stone grinding), `gate_slam`, `gate_pass`, `ambush_slam`, `ambush_release`, `messenger_thanks`, `lash` (a whip crack, positional), `harness_take` (creak of leather and wood),
  `demon_whimper` (a wounded demon, small and hurt), `demon_healed` (a breath let out, the wound closing)
- `potion_health` (shared pickup, core/supply.gd): in Hell it glows (entity state.glow) when merit is high; no extra sprite needed

## Gods
- textures: `gods` (garden walls, flowered floor, sky ceiling); palette `gods` optional (the profile uses none)
- sprites:
  - `apsara_a`, `apsara_b`, `apsara_c`: celestial dancers, mid-dance, circling the room
  - `garland`, `garland_1`, `garland_2`, `garland_3`: one flower garland, fresh -> wilting -> brown -> withered (sprite_level follows the merit clock; tinted browner too)
  - `descent_stair`: a stair going down through a niche in the garden wall, with a little cool light coming up
- hud: face `serene`
- audio: `gods_layers` (layered loops with randomised entries; music cue gods_layers), `gods_deepen` (a layer drops as the melt deepens, per stage), `gods_fade` (the music thinning at the fall),
  `garland_rustle` (petals falling: the garland gaze), `decay_tone` (the merit clock runs out), `descend_bell` (a bell far below: the descent)

## Bardo (realms/bardo.gd)
- textures: `bardo` (dark hall; walls barely visible through fog)
- sprites: `bardo_white_light` (the dazzling white light, Day 2's mirror-like wisdom; glows, drifts; tinted and brightness-capped in code), `bardo_smoky_light` (the dull smoke-coloured light from Hell, a dim inviting ember), `mandala` (the breath practice offered at the threshold; glows)
- audio (music states via `music` {state}): `bardo` (dissonant chord, `chord: dissonant`), `bardo_clarity` (the chord resolves), `bardo_fade`; landmark loops `bardo_hush` (threshold), `bardo_drone` (hall); cues `bardo_chord`, `bardo_clarity` (visual twins)

## Breath practice (realms/practice_breath.gd)
- textures: `practice`
- sprites: `mandala` (scales with the breathing phase), `breath_ring` (the player's breath, drawn over the mandala; tint moves pale blue -> gold as they agree)
- audio: music state `practice_breath`; cues `breath_in`, `breath_out` (one per half-breath); landmark loop `practice_room_tone`

## Humans (realms/humans.gd)
- textures: `humans`
- sprites: `human_parent`, `human_child`, `human_worker`, `human_neighbour` (the four inhabitants on loops), `sight_old_age` (an old person walking very slowly), `sight_sickness` (a sick person lying down; needs help), `sight_death` (a corpse, still), `sight_renunciant` (the wanderer with bowl and staff who leads to the tree), `phone` (a buzzing phone on a desk, small), `bodhi_tree` (the tree, large: scale 2.2)
- audio: music state `humans`; cues `phone_buzz` (positional: payload pos), `cough` (the sick person, first seen); landmark loops `kettle` (kitchen), `clock` (home), `traffic` (street), `office_hum` (workplace), `leaves` (tree)

## Finale (realms/finale.gd)
- textures: `finale` (door identical to wall: the unmarked secret door)
- sprites: `bodhi_tree` (scale 2.6), `earth_witness` (the earth rising half-bodied from the ground to bear witness), `mara_weapon` (a thrown weapon), `lotus_petals` (what every weapon becomes near the seated one), `morning_star` (the ending image, glowing, rising over the tree); Mara's army reuses `demon`, `ghost_figure`, `ghost_archway`, `ghost_pickup`, `animal_predator`, `asura_soldier`, `asura_rival`, `god_dancer`, `god_garland`, `phone`, `mara_boar`, `mara_tiger` (each with a fallback in data/realms/finale.json)
- audio: music states `mara`, `earth`, `dawn`, `silence`; cues `mara_army` (an army approaches), `earth_rings` (the earth rings like struck bronze); `earth_speaks` carries each testimony line (voice or rumble; the caption is its twin); landmark loop `night_wind`

## Retry (ui/retry_prompt.gd)
- no assets: drawn with the default font outside the fiction

## Audio status (tools/audio, built by `python3 tools/audio/build_all.py`)
All audio is synthesized and checked in as Ogg Vorbis in `assets/audio/` (159 files, about 8.4 MB; mono, written for each realm's fidelity rung, with the god realm and finale in 48 kHz stereo; see the ladder in docs/ARCHITECTURE.md) with `assets/audio/manifest.json`.
The names realms use are mapped in `data/audio.json` (`sfx_names`, `cue_sounds`, music states and cues, landmark `sound` fields); `tests/test_audio.gd` fails if a mapped asset or a chunk sound is missing.
- Done, by the realm names above: hell (riff as stems `hell_riff`, `hell_chug` = the thin riff, `hell_drums`, `hell_bass`; `hell_fire`, `hell_chant`, `hell_drilbu`; every hell sfx name), ghosts (whispers as `ghosts_whisper_1..6` on wall emitters, `ghosts_hunger`, `ghosts_thirst`, `ghosts_voiced`, `ghosts_tingsha`, `ghosts_water`, `whispers_soften`, `ghost_eat`, `ghost_carry`, `ghost_given`), animals (`bat_click` + raycast `bat_echo`, `bat_wings`, `bat_cave`, `dog_pant` = dog_breath, `dog_bed`, `moth_flutter` = moth_wings, `moth_pull`, `owl_strike`, `moth_singe`, `creature_settles`, `animals_heart`, `animals_bell`), asuras (`asura_drums_a`/`_b`/`asura_brass` = asura_skirmish, `asura_drop`, `asura_gunshot`, `sfx_shot_rival` for rival_shot, `asura_door`, `asura_bystander_dies`, `asura_tree`), gods (`god_drone`, layers `god_bowl_a/b`, `god_plucks`, `god_line`, `god_pad`, `god_silnyen`, `god_tree`, `god_sour`, `god_reveal`, `garland_rustle`, `decay_tone`, `descend_bell`), humans (`human_street`, `human_kitchen`, `human_radio`/`_clear`, `phone_buzz`, `cough`), bardo (`bardo_chord`, `bardo_dark`, `bardo_tone_<realm>`), practice (`breath_in`, `breath_out`), finale (`finale_daughters`, `finale_earth`, `finale_dungchen`, `finale_drilbu`, `god_pluck_1..5` as flowers), stingers (`stinger_rebirth`, `bowl_home`, `stinger_ledger[_merit|_demerit]`, `stinger_gate_open`, `stinger_gate_slam`), weapons and impacts (`sfx_*`), footsteps `step_<realm>_1..3`, UI `ui_move`, `ui_select`, `ui_back`, `ui_message`.
- Landmark loops `lm_<sound>` for every chunk `sound`: drip, wind, hum_low, drone, bowl, fire, pulse, water, clock, kettle, leaves, night_wind, office_hum, traffic, practice_room_tone, bardo_drone, bardo_hush.
- Gaps: `earth_speaks` gets a soft bowl pluck per line, not a voice; `gods_deepen` drops layers through a `melt` parameter rather than a dedicated asset.
