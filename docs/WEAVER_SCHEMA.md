# Weaver schema

JSON the Weaver may produce. Everything is validated before use; anything that fails is dropped
and logged. Sections are owned by the realm that consumes them. See `docs/WEAVER.md`.

## Animal bodies

Consumer: `realms/animals.gd`. Registry: `realms/animal_bodies.gd` (`AnimalBodies`).
Shipped bodies: `data/bodies/bat.json`, `dog.json`, `moth.json` (read them as examples).

API (GDScript, static):
- `AnimalBodies.validate(d: Dictionary) -> Array` of error strings; `[]` means valid.
- `AnimalBodies.register(d: Dictionary) -> Array`: validates, then adds or replaces the body
  under `d.id`. Returns the errors (nothing registered if any).
- `AnimalBodies.unregister(id)`, `ids()` (sorted; the seeded draw indexes into it), `get_body(id)`, `has(id)`.

A new body joins the draw at the next animal life (each life draws its body, and the next
body for the silhouette card, from the life seed). A body is chosen for the next animal life
by setting `Game.flags.animals.next_body = id`.

```json
{
  "id": "bat",                       // required, lowercase identifier, unique (replaces on reuse)
  "name": "bat",                     // card label (default: id)
  "card": "card_bat",                // sprite for the silhouette card (assets/sprites/<card>.png); fallback is drawn
  "life": [60, 120],                 // seconds, each in [20, 600]; default tuning animals.life_min/max
  "profile": { ... },                // render profile, merged over the Animals realm profile
  "movement": { "speed_scale": 1.2 },// [0.2, 3.0]
  "sense": { "type": "echo", ... },  // required: how the hidden creature in trouble is perceived
  "steer": { "type": "light", ... }, // optional: a force added to the player's input
  "death": { "type": "meter", ... }  // required: the sudden death
}
```

### profile
Allowed keys only: `fov_deg` [40, 150], `eye_height` [0.2, 2.2] (metres), `light` [0, 2],
`fog` {color "#rrggbb", start, end}, `palette` (an `assets/palettes` name), `dither` (0..1),
`textures` (a texture set), `resolution` ([w, h] or "native"), `dynamic_lights` (bool),
`post` (list), `post_params` (object).
`post` effects: `echo`, `dichromat`, `scent`, `bloom`, `sharpen`, `fisheye`, `vignette`.
`post_params` keys (all optional; defaults in tuning.json "render"): `saturation`, `grade`
("#rrggbb" multiply), `vignette`, `fisheye` (0..1), `dichromat` (0..1), `bloom`, `bloom_threshold`,
`bloom_radius` (px), `sharpen`, `echo_speed` (m/s), `echo_fade` (s), `echo_range` (m),
`echo_fill`, `echo_front`, `echo_edge`, `echo_color`, `echo_mark_color`.
The sense switches on what it needs (`echo` adds the echo effect, `scent` the ribbons,
`lamplight` sets dynamic_lights).

### sense (fixed vocabulary)
| type | params | behaviour |
| --- | --- | --- |
| `echo` | `range` [2, 40] m | The screen is black. The primary action clicks: an expanding ring reveals depth-edge outlines; the creature in trouble is outlined in the mark colour when the ring reaches it with line of sight. |
| `scent` | `radius` [0.5, 12] m | Ribbons along creatures' recent paths; the creature in trouble lays a yellow trail to where it hides; it shows only within `radius`, in sight. |
| `lamplight` | `radius` [0.5, 12] m | The creature shelters by a lamp; lights light the walls; it shows only within `radius`, in sight. |
| `sight` | `radius` [0.5, 12] m | It shows only within `radius`, in sight. |

### steer (fixed vocabulary)
| type | params | behaviour |
| --- | --- | --- |
| `none` | | no force |
| `light` | `strength` [0, 10], `max` [0, 6] m/s, `falloff` [0.5, 30] m | Pull toward the brightest light in view: strength * intensity / (1 + (d / falloff)^2), capped at max. Looking away frees it. |

### death (fixed vocabulary); every body also dies when its life runs out ("clock")
| type | params | behaviour |
| --- | --- | --- |
| `clock` | | Only the lifespan. |
| `meter` | `per_action` [0, 1], `decay` [0, 1] per s | Each primary action fills a hidden meter; full = death. |
| `contact` | `with` (flame, lamp, creature, animal), `radius` [0.5, 12] m | Touching an entity of that archetype. One flame is always placed (an `o` marker near the start). |

Optional on any death: `sound` (an audio name, emitted as `sfx`) and `text` (its visual caption, `cue`).

### End info
Deaths end the life with `{cause: "death", death: <type>, body}`; the tend exit with
`{cause: "exit", exit: "tend", body}`; the karmic term with `{cause: "expired", exit: "sentence"}`.

## The Weaver's tools (wire format)

Owner: `weaver/` (Weaver agent). Validators: `weaver/schema.gd` (`WeaverSchema`); vocabulary:
`data/weaver/vocabulary.json`; canned examples: `weaver/mock.gd`. The model answers every job by
calling exactly one tool (`tool_choice: auto`, `strict: true`). Strict tool use supports no
numeric or length constraints and counts optional parameters, so **every property is required**
(neutral values where a field does not apply) and every range below is enforced by
`WeaverSchema`, not by the API. Enum casing is not guaranteed by the API: enum fields are
lower-cased before validation. Any failure drops the whole answer and logs `weaver_dropped`.

| Job | Tools offered | When |
| --- | --- | --- |
| `author` | `propose_variant`, `propose_body`, `no_op` | entering the bardo; per-session budget |
| `synchronicity` | `place_synchronicity`, `no_op` | during a life; per-life budgets |

Player-facing text (`name`, `entry_text`, `text`) must not contain `"`, curly quotes, `<>{}`,
backticks, tabs or newlines, links, or the banned words in the vocabulary (punish, sentenc,
deserv, damn, sinner, evil, mantra, om mani, padme). Scripture appears only by `quote_id` from
the public-domain list in the vocabulary (`docs/research/literature.md` §6.5).

### no_op
`{ "reason": string <= 160 }`. A good, common answer.

### propose_variant (realm variants)
Consumer: `realms/generated.gd` (interpreter), `weaver/registry.gd` (accepts),
`core/game.gd` + `Router.pick_variant` (drawn at a birth in that realm).

```json
{
  "reason": "why (not shown)",
  "id": "hell_cold_furnace",          // ^[a-z][a-z0-9_]{2,39}$, unique in the session
  "realm": "hell",                    // vocabulary.variant_realms: hell | ghosts | asuras
  "name": "The Cold Furnace",         // <= 32 chars
  "entry_text": "The fire here gives no heat.",  // <= 80 chars, HUD line on arrival
  "profile": {
    "palette": "hell",                // vocabulary.palettes ("none" = full colour)
    "textures": "hell_cold",          // vocabulary.textures (existing sets)
    "resolution": "low",              // low 160x90 | mid 320x180 | high 480x270
    "fog_color": "#0a1420", "fog_start": 3.0, "fog_end": 18.0,   // start [1,20], end [6,60], end >= start + 2
    "dither": 0.5,                    // [0, 1]
    "light": 0.8,                     // [0.4, 1.4]
    "grade": "#c0d8ff",               // colour grade (the palette tweak); #ffffff = none
    "speed_scale": 1.0                // [0.6, 1.4]
  },
  "layout": {
    "shape": "loop",                  // line (4 slots) | loop (6) | tee (5) | bend (5): vocabulary.layouts
    "start": "hell_start",            // landmark with a p marker: lm_start, hell_start, as_entry (E/W only), gh_start
    "exit": "lm_gate",                // landmark with a g marker: lm_gate, gh_side
    "middle": "lm_dead_end",          // none | lm_dead_end | lm_arena | as_arena
    "filler_tags": ["hell", "any"]    // >= 1 of any, hell, ghosts, animals
  },
  "spawns": [                         // 1..8 groups, total count <= 14
    { "kit": "pursuer",               // pursuer | bystander | lure (core/kit)
      "archetype": "warden",          // must belong to the kit (vocabulary.kits)
      "sprite": "warden_ox",          // the kit's sprites, or a w_ sprite defined in "sprites"
      "marker": "m",                  // m b l o x; missing markers fall back to seeded floor cells outside the start room
      "count": 2,                     // integer [1, 4]
      "speed": 2.4,                   // [1, 4] m/s
      "damage": 10,                   // [0, 20] (pursuer blow)
      "hold_seconds": 1.0,            // [0.5, 3] Hold that dissolves a pursuer
      "needs_help": false }           // bystander starts in need (Tend)
  ],
  "trap": { "type": "multiply_on_kill", "amount": 2 },
  "exits": [ { "type": "hold_pursuer", "seconds": 1.0 }, { "type": "tend", "seconds": 0 } ],
  "karma": [ { "event": "stance:hold:warden", "key": "aversion", "weight": -0.4 } ],
  "sprites": []                       // 0..3 generated sprites, see below
}
```

Pursuers may never be enlightened figures, protectors, Yama, or hungry ghosts: an archetype or
sprite matching `vocabulary.forbidden` (buddha, sage*, bodhisattva, tara, mahakala, yama,
protector, heruka, deity, hungry_ghost, preta, ...) is rejected with "forbidden", before the
"unknown primitive" check.

| trap.type | amount | behaviour (realms/generated.gd) |
| --- | --- | --- |
| `multiply_on_kill` | [1, 3] | every kill spawns `amount` pursuers in unseen cells (cap weaver.max_pursuers) |
| `snake` | [3, 12] s cooldown | Director: retreating spawns a hunter behind (spatial trust applies) |
| `lure_drain` | [0.02, 0.2] | each Pursue on a lure takes that fraction of maximum health |
| `shifting` | 0 | the Pig re-rolls unseen filler rooms |

| exits[].type | seconds | needs | opens the gate when |
| --- | --- | --- | --- |
| `hold_pursuer` | [0.5, 3] | a pursuer spawn | a pursuer dissolves under Hold (its hold time = seconds) |
| `tend` | 0 | a bystander with needs_help | a bystander is helped |
| `hold_lure` | [2, 8] | a lure spawn | Hold on a lure lasts `seconds` |
| `reach` | 0 | | at once (never the only exit) |

1..3 exits; at least one must not be `reach` ("missing exit" otherwise). Walking onto a gate
marker with the gate open ends the life: `{cause: "exit", exit: <type>, variant: <id>}` (then
the bardo as usual). Blows land on Attack, Charge or Retreat (stance majority) and pass through
Hold; the primary action hits a pursuer under Attack. The karmic term (`core/sentence.gd`)
applies by realm id: expiry ends the life `{cause: "expired", exit: "sentence"}`.

`karma` rows (0..8): `event` is one of `killed`, `helped`, `dissolved`, `tend`, `gate_opened`, or
`stance:<attack|charge|retreat|pursue|hold|ignore|tend|absent>:<kit or archetype>`; `key` one of
the six karma values; `weight` [-0.8, 0.8]. They override the realm's table for this variant only.

Acceptance also runs a **dry run**: the level is built on the chassis with a fixed seed and the
gate must be reachable from the start with closed doors blocking (`WeaverRegistry.dry_run`).
A variant is drawn only after the realm's authored version has been visited
`weaver.variant_min_visits` times, with probability `weaver.variant_chance`.
`WeaverRegistry.realm_data(spec)` turns a spec into ordinary realm JSON (with `variant` holding
the spec); World runs it with `realms/generated.gd` and `realm_id` = the routed realm.

### Generated sprites
`{ "id": "w_ember", "palette": ["#ffb040", "#ff6020"], "rows": ["..0..", ".010."] }`: id starts
with `w_`; 1..8 colours; 1..32 rows of equal width 1..24 of `.` (transparent) or a palette index.
Installed as `assets/sprites/<id>.png` in the texture cache (no file is written). The model is
told never to draw sacred figures or script; pixels cannot be checked, so generated sprites are
only usable as spawns of the kit lists above (never as a pursuer named after a forbidden figure).

### propose_body (animal bodies)
The stored format, the vocabularies and the API are the animals realm's: see
[Animal bodies](#animal-bodies) above. The tool uses a flat, all-required wire format that
`WeaverSchema.body_from_tool` converts before `AnimalBodies.validate` / `register`:

```json
{ "reason": "...", "id": "hare", "name": "hare", "card": "none",
  "life_min": 60, "life_max": 110, "speed_scale": 1.4, "fov_deg": 130, "eye_height": 0.4, "light": 1.0,
  "post": ["vignette"],
  "sense_type": "sight", "sense_value": 5.0,                      // -> sense {type, range|radius}
  "steer_type": "none", "steer_strength": 0, "steer_max": 0, "steer_falloff": 6,   // -> steer
  "death_type": "clock", "death_per_action": 0, "death_decay": 0, "death_with": "none", "death_radius": 0 }
```

### place_synchronicity
Consumer: `weaver/weaver.gd` (`apply_intervention`), at the next tick after the answer arrives.

```json
{ "reason": "...", "kind": "place_salient",
  "kit": "bystander", "archetype": "creature", "sprite": "animal_trapped",
  "position": "ahead_unseen", "lifetime": 40, "needs_help": true,
  "echo_source": "none", "clip": 0, "signature": "none",
  "text": "", "where": "none", "quote_id": 0,
  "target": "none", "tint": "#ffffff", "swap_archetype": "none", "bleed": "none" }
```

| kind | fields used | effect |
| --- | --- | --- |
| `place_salient` | kit (pursuer, bystander, lure, light), archetype, sprite, position, lifetime [5, 60], needs_help | a kit entity appears; fades after lifetime. A pursuer may not be `near_player` |
| `replay_echo` | echo_source (clip: an id from the digest's echo_clips; signature: panic_spray, corner_peek, fire_cadence), position (landmark, ahead_unseen), lifetime | an echo silhouette plays once |
| `text` | where (wall, whisper), text <= 60 chars with quote_id 0, or quote_id from the list | `weaver_text` + `hud_message` (+ `cue` for a whisper) |
| `emphasise` | target (nearest_lure, nearest_pursuer, nearest_bystander), tint, swap_archetype (lure archetypes or none) | tints an existing salient; a lure may become another lure archetype |
| `bleed` | bleed: an id the realm JSON declares under `"bleed"` (listed in the digest) | `Game.flags.bleed[realm]` gains the id; `bleed_on` |

Positions: `ahead_unseen` / `behind_unseen` are reachable cells the player cannot see,
weaver.unseen_min_cells..max_cells away, in front of / behind the facing; `landmark` is an
echo spot (x) of the nearest landmark room, else a floor cell there; `near_player` is a cell
within weaver.near_cells in line of sight. Cells are chosen with an RNG seeded from
(life seed, tick), so replays choose the same cell.

Budgets (`data/tuning.json` "weaver", player settings): at most `interventions_per_life`
applied per life, `min_gap_seconds` between them, and each costs spatial trust from the
Director in the slot it lands in (`trust_cost` per kind; the same 1.0 budget the Pig and the
Snake share). Answers for an earlier life, or older than `stale_seconds`, are discarded.
It may not change damage, stance rules, karma weights, routing, exits or the save.

### Logging and replay
Every accepted output is emitted as `weaver_applied` and lands in the semantic log
(`core/recorder.gd`):
`{kind: "intervention", tick, life_seed, realm, spec, entity?, pos?, text?}`,
`{kind: "variant", tick, id, realm, spec}`, `{kind: "body", tick, id, spec}`. A variant drawn at
birth logs `weaver_variant {realm, variant, life}`. `Weaver.load_replay(life_log)` re-applies
each logged intervention at its tick in a re-run of the same seed and input, with no network
and no budget checks (trust is still spent so the Director's state matches).
