# The Weaver: agentic rebirths and synchronicity (optional, bring your own key)

The Weaver is a background agent that watches the player and writes the game while it is played.
It does two things:

1. **New rebirths.** It authors new variants of the six realms (a new animal body, a new hell,
   a new hungry-ghost lure) as data, which the router can pick at the next birth.
2. **Synchronicity.** During a life it places small, meaningful coincidences drawn from the
   player's own history: the lure they chased two lives ago appears as a creature in need, the
   echo of their panic spray plays in a corridor just as they hold still, the word on a wall
   matches the act they just did.

It is **off by default** and costs nothing without a key. The game is complete without it.
With a key (the player's own Anthropic API key) it calls the Claude Messages API directly
from the game (desktop or browser). There is no server.

## Principles

- **Data, never code.** The model's output is JSON that is validated against a fixed schema
  (`docs/WEAVER_SCHEMA.md`) and composed only from primitives the engine already implements
  (kit behaviours, senses, death rules, trap rules, exits, sprites from palette-index grids).
  Nothing it returns is executed. Anything that fails validation is dropped and logged.
- **Directors only change what is spawned or emphasised, never the rules** (design sketch).
  Synchronicity interventions go through the same director budgets (spatial trust, a per-life
  intervention budget) and the same stance/karma rules apply to whatever it spawns.
- **Never blocks play.** Requests run asynchronously. The sim never waits for the network;
  late answers are applied at the next safe point or discarded. Offline, rate-limited, refused
  or malformed responses degrade silently to the authored game.
- **Deterministic replay.** Every applied Weaver output is written to the semantic log with
  the tick it was applied at, so a seeded life can be replayed with the same interventions.
- **Respect the tradition.** The system prompt carries the sensitivity rules from
  `docs/research/visual.md` and `docs/research/literature.md` (no Buddhas or protectors as
  enemies; no mantras or liturgy; hungry ghosts are fed, not fought...).
- **Privacy.** The key is a local setting, not part of the save. It is stored in `user://`
  only if the player ticks "remember key"; otherwise it lives in memory for the session.
  What the Weaver sends is a compact digest of play (stance counts, signatures, ledger lines,
  realm, karma vector); never the save file, never anything outside the game.
  The save itself stays just realm + karma vector.

## Architecture

```
weaver/
  weaver.gd          Node (autoload or child of Main). Owns settings, budgets, the queue.
                     Subscribes to the Bus; builds digests; schedules requests; applies results.
  client.gd          Raw HTTP client for POST https://api.anthropic.com/v1/messages
                     (HTTPRequest; GDScript has no official SDK). Headers: x-api-key,
                     anthropic-version, content-type; in a web export also the header the API
                     requires for direct browser access (check the live docs).
  digest.gd          Play -> compact JSON: recent stance events, karma vector + merit,
                     signatures, ledger, realm/entry/exit history, names of existing variants.
  schema.gd          Validators for every output type (see WEAVER_SCHEMA.md). Pure functions
                     returning error lists; used by tests and at runtime.
  registry.gd        Accepted variants: realm variants, animal bodies, lures, sprites.
                     In memory for the session (not saved), optionally cached in user://.
  mock.gd            Deterministic stand-in that returns canned valid outputs; used when no
                     key is set and `weaver.mock` is on, and by every test.
realms/generated.gd  Data-driven realm interpreter: runs a validated realm-variant spec on the
                     chassis (level from chunks, spawns from kit, trap rules, exits) without
                     realm-specific code.
ui/weaver_settings.gd  Key entry, remember-key, model, on/off per feature, budget, "what the
                     Weaver sent" viewer (transparency).
```

### Calls
- One request kind per job, each a single Messages API call with **tools** the model must use
  to answer (`propose_variant`, `propose_body`, `place_synchronicity`, `no_op`), `strict: true`
  on each tool, `tool_choice: auto` (forced tool choice is not allowed on current models), and an
  instruction to call exactly one tool. Parse `tool_use.input` as JSON and validate it.
- Model: `claude-opus-5-5` by default (a setting; the player may pick a cheaper one).
  Thinking is adaptive/always on for it; set `output_config.effort` per job: `low` for live
  synchronicity (latency), `medium`/`high` for authoring a rebirth between lives.
  Include the server-side refusal fallback (`fallbacks`, beta header) per the API docs.
- Prompt caching: the system prompt (rules, schema, sensitivity notes, primitive vocabulary)
  is frozen and cached; the per-request digest comes after the breakpoint.
- Check `stop_reason` before reading content (`refusal`, `max_tokens`).

### When it runs
- **Between lives** (bardo): author at most one new variant for a realm the router is likely to
  pick next, ready for the following birth. Budget: N per session (setting).
- **During a life**: every ~30-60 s of play, or on salient events (first Hold, a death streak,
  a ledger write), request one synchronicity. Budget: a few per life, gated by the director's
  spatial trust. A `no_op` answer is fine and expected.

### Synchronicity vocabulary (what an intervention may do)
- place a salient from the kit (pursuer, bystander, lure, light, echo) with an archetype,
  sprite (existing name or a generated palette-grid sprite), position rule
  (`ahead_unseen`, `landmark`, `behind_unseen`, `near_player`), and a lifetime;
- replay an existing echo clip or signature in a landmark;
- write a short line of text on a wall or as a HUD whisper (max ~60 chars, no scripture
  presented as quotation unless from the public-domain quote list);
- tint/emphasise an existing salient, or swap a lure's archetype;
- enable an authored bleed variant.
It may not: change damage, stance rules, karma weights, routing, exits, or the save.

### Variants (what a rebirth may be)
A realm variant belongs to one of the six realms (the router still picks the realm; the
variant is drawn within it). It specifies: render profile parameters within allowed ranges,
texture set (existing) or palette tweak, level layout from existing chunks, spawns from the
kit with parameters, a trap rule and at least one exit from the fixed vocabularies, entry
flavour, karma-table overrides within bounds, and an animal body for the animal realm
(see the Animals schema). The sentence (core/sentence.gd) applies as usual.

## Tests
All tests run against `mock.gd`; no network in CI. Schema tests: every canned output valid;
mutated outputs rejected (unknown primitive, out-of-range number, too-long text, missing exit).
Budget tests: interventions respect spatial trust and the per-life cap. Replay test: a logged
intervention re-applies at the same tick.
