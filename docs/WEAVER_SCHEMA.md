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
