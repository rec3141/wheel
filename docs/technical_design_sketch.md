# Wheel: Technical Design Sketch

Nov 28, 2026 · @Eric Collins

## The calls

Build Wheel in a stock 3D engine dressed as a raycaster, with one shared "stance" classifier feeding every system. Nearly everything the design doc asks for reduces to one question: what is the player doing relative to the thing in front of them? Answer that once, well, and the rest is data.

| Design doc asks for | This sketch does | Why |
| --- | --- | --- |
| A raycaster chassis | Godot 4, grid levels, low-res render target, billboard sprites, yaw-only look | Same look; shaders, rumble, audio and export come free |
| A maze that exists only where you look | Swap whole authored chunks once they are out of sight; landmark rooms never change | Cheap, testable, and reachability can be checked after every swap |
| Gaze | A cone around the crosshair plus line of sight | No eye tracking; one number to tune |
| Telling presence from an idle controller | Threats and lures drift, so holding gaze needs small corrections | No inference about intent; idle input simply loses the target |
| Micro-signatures | Five hand-written detectors, played back slightly exaggerated | A general habit-miner is a research project |
| Weighted karmic routing | A softmax over a tuning table, with a debug overlay | Tunable in a text file during playtests |
| Truthful witnesses | An append-only ledger written at the moment of each act; the finale only reads it | Cannot fabricate, cannot be empty |
| Scope of the first build | All six realms, each at one map, one trap, one exit | A complete thin wheel tests rebirth; depth is added where playtests ask for it |
| Bardo direct liberation | Cut for now | One ending path to build and test |
| Asura zero bonds | A consequence, not an exit requirement | Avoids gating on a symbolic meter |

## Engine and chassis

Use Godot 4, or Unity if the team already knows it; nothing below depends on the choice. Do not write a real column raycaster. The cow's fisheye, the god-realm melt, the bat's outlines and per-realm resolution are all post-processing on a render target. Building them into a custom renderer costs weeks and the player sees no difference.

Chassis rules:

- **Grid world.** Cells of about 2 m, one wall height, flat floors. This keeps visibility, pathfinding and chunk swapping trivial.
- **Yaw-only look.** True to DOOM, and it makes gaze a one-dimensional measurement.
- **Three verbs.** Move, look, and one primary action whose meaning each realm sets: fire in Hell, echolocate as a bat, reach down at the tree. A separate interact button covers doors and helping.
- **Fixed 60 Hz simulation, seeded per life.** The seed is logged, so any playtest moment can be reproduced.
- **Realms are data.** A realm is a render and movement profile, a tuning table, a spawn table and a list of hint stages. No realm-specific engine code beyond its trap logic.
- **One event bus.** Systems never call each other directly.

Data flow each tick:

1. Input goes to the player controller.
2. The perception service works out what is visible and where each salient thing sits relative to the crosshair.
3. The stance classifier labels what the player is doing toward each one.
4. Stance events go on the bus.
5. Damage rules, karma vector, recorder, directors and witness ledger all subscribe.

A debug overlay ships with the first prototype: current stances, vector values, routing odds, director levels. Without it this game cannot be tuned.

## World and geometry

Levels are graphs of authored chunks on the grid, in two classes: landmarks that never change and filler that can be re-rolled.

- **Chunks.** Hand-built rooms and corridors of 8 to 16 cells with door sockets. A generator assembles them from the life's seed.
- **Landmarks.** Fixed layout, fixed ID, identical across lives. Each has a unique look and a looping sound. They anchor the player's sense of place and are the only rooms where echo clips play back.
- **Filler.** Everything else. Eligible for the Pig.

**The Pig rebuild.** A filler chunk can be swapped when none of its cells has been visible for about 8 seconds, the player is not in it, and it holds no hunter or creature in need. It is replaced by another chunk with matching sockets. After every swap, pathfinding confirms the exit and all landmarks are still reachable; if not, the swap is reverted. This is the "every exit is reachable" pillar enforced in code.

**Telegraphing.** The doorway into a swapped chunk carries a seam shimmer and an acoustic shift for about 20 seconds. Corridors are authored with bends, so a swap never has to happen in view.

**Variants on the same machinery:**

- Preta stretching hallway: a corridor chunk that appends tile segments at its far end while the player pursues, up to a cap, and stops when they stop pursuing.
- Animal leash: each loop removes the filler chunk farthest from the player's most-used route.

Navigation is A\* on the grid, recomputed after swaps. Maps are small enough that this costs nothing.

## Perception and stance: measuring the Gap

The Gap is implemented as a stance classifier: for every salient thing nearby, the game labels what the player is doing toward it. This is the one system that must feel right, so it gets built first and tuned longest.

**Perception service.** Each tick it produces:

- The set of visible cells, from a fan of about 90 grid rays across the field of view. The Pig, the Snake and gaze all read this.
- For each salient (demon, lure, creature, light, door, echo): in view or not, angle from crosshair, distance, closing speed, dwell time.

"Gaze" means within about 12 degrees of the crosshair with line of sight. The width is a setting, widened by accessibility options.

**Stances**, judged over a sliding window of about 0.75 seconds:

| Stance | Detected as |
| --- | --- |
| Attack | Firing at it or toward it |
| Charge | Closing fast while facing it |
| Retreat | Distance growing, or moving while facing away |
| Pursue | Closing on something that recedes or lures |
| Hold | Gaze on it, nearly still, input alive |
| Ignore | Out of gaze, moving on another course |
| Tend | Interacting to help |
| Absent | No input for 5 seconds or more |

**Forgiving by default.** Retreat and Charge need 0.3 seconds to register. Stick deadzone is generous. When a blow lands, it resolves against the majority stance of the last second, and ambiguous cases count in the player's favour. A wrongly dealt hit reads as cheating; a wrongly withheld one reads as a clue.

**Presence without mind-reading.** Three plain devices replace any attempt to infer equanimity:

1. Threats weave and lures drift, so Hold needs small look corrections. An idle controller loses gaze within a second and becomes Absent: no damage, no dissolve, no credit.
2. Every exit needs a deliberate follow-up, such as stepping through the opened door.
3. Each realm has a few authored perturbation beats where the context changes mid-stance: a creature cries out during stillness, a threat surrenders mid-fight. Each beat lists the stances that count as responsive. Changing stance emits a Responsive event; carrying on emits Rigid.

The third device is the whole measure of "flexibility". It is a handful of authored probes, not a model of the player's mind.

## Karma vector, routing and the bardo

The vector is six numbers updated only by stance events, and routing is a weighted dice roll over a table a designer can edit.

- **Six values:** aversion, craving, repetition, comparison, absorption, responsiveness. Each keeps a fast average (half-life about 90 seconds) and a slow one (about three lives).
- **Updates** come through a per-realm weight table in a data file. Retreat from a demon raises aversion; Pursue on a lure raises craving; the same chunk route three times raises repetition; a Responsive event raises responsiveness.
- **No single event moves a value more than about 5%.** That is how isolated actions go unpunished.

**Routing at death.** Each realm's score is its weights times the vector, blending 60% fast and 40% slow. A softmax turns scores into odds and the life seed rolls. The temperature setting controls how much chance matters; start high and lower it as playtests show whether rebirth feels earned.

**Human birth** is left out of the roll unless a gate is open: slow responsiveness above a threshold with no poison dominant, or the white light held in the bardo. There is no pity timer. When a player is stuck, the Frustration Director schedules more perturbation beats, which are more chances to earn the gate.

**Bleed.** A short table of threshold rules switches on authored variants in the current realm, such as high craving in Hell making ammo pickups glitter. Cap it at two or three per realm; each one is content someone has to build.

**The bardo** is a tiny realm on the same chassis. The white light and the warm light are both salients, and the usual classifier applies. Hold on the drifting white light for about 6 seconds opens the clarity interval and the human gate. Pursuing the warm light or retreating from the white hands over to the routing roll. Contrast comes from surrounding darkness and a dissonant chord, with brightness and volume capped.

Every routing decision writes one "why this realm" line to the log for playtest review.

## Recording, signatures and the witness ledger

Nothing replays raw input. The game keeps three small stores and one ledger, all local.

**1. Semantic log.** Every stance event with time, realm, chunk ID and salient type. A few kilobytes per life. With consent, the same log is the playtest export.

**2. Echo clips.** A rolling 10-second buffer of position, yaw and action flags at 20 Hz, stored in landmark-local coordinates. It is saved on death and at turning points, only inside a landmark. Playback is a silhouette replaying in that same unchanged room, so nothing is retargeted. Level design should put likely deaths in landmarks: arenas, dead ends, gates.

**3. Signatures.** Five detectors, each storing a few parameters and a count:

| Signature | Captured as | Played back by |
| --- | --- | --- |
| Panic spray | Yaw offsets and timing of a burst fired with nothing in gaze | Asura rival, hell echoes |
| Weapon-cycle tic | Switch frequency and order | Rival idle behaviour |
| Favourite lure | Archetype with the longest dwell | Hungry ghosts fixate on it |
| Corner-peek rhythm | Timing of strafe-out, strafe-back pairs | Any pursuer |
| Favourite route | Most repeated chunk sequence | Animal leash, rival pathing |

Play them back 20 to 30% exaggerated and pair them with the HUD face. Recognition is the point, and subtle will not land. Prototype 3 tests exactly this before anything depends on it.

**The witness ledger.** An append-only list written at the moment of each turning point: first Hold in Hell, first lure passed, white light held, every Tend act, anyone protected. Each entry stores realm, time and a clip reference where one exists. The finale reads it in order: compassionate acts first, then firsts.

It cannot be empty. Reaching the tree requires the human gate, and opening the gate writes entries. That answers the messy-run question structurally; what remains for playtests is how few entries still land emotionally.

**Limits.** Keep about 30 clips; drop the oldest that no ledger entry points to. One reset option wipes preferences, echoes and signatures.

## Directors

One director module holds three budgets. It only ever changes what is spawned or emphasised, never the rules.

**Spatial trust.** Each chunk has an unreliability budget of 1.0 that refills over about 20 seconds. A Pig swap costs 0.7 and a rear hunter spawn costs 0.7. The two can never both hit one corridor at full strength, which is the guardrail from the design doc as a single number.

**The Snake.** When the player Retreats from a salient, or turns sharply away from it, a hunter spawns in a non-visible cell 6 to 10 cells behind, budget permitting. Hold on a hunter for about 1.5 seconds dissolves it using the same light effect the lures use.

**Adaptive temptation.** Lure archetypes carry tags. Dwell and Pursue raise a per-tag score, and spawns are a weighted draw with about 20% reserved for exploration. For greedy players the sharpening rate goes up; for calm players it stays low and ambiguous. Scores live in the local save only.

**Frustration.** Per realm, the director counts lives and minutes since the log last showed a new event type. That sets a level from 0 to 3, which selects authored hint stages. Hell's might be:

1. Demons take on the HUD face.
2. An ambush in a dead end where flight is impossible and standing still is the only thing left untried.
3. An echo of the player stands still while a demon passes through it.

The level drops after any discovery. Stage 2 matters most: thirty years of FPS habit means few players will hold still by choice, so the level has to corner them into finding out.

## Rendering and audio

One pipeline serves every realm: world camera, low-res render target, post-processing chain, nearest-neighbour upscale, then UI drawn on top at native resolution. The UI never passes through the distortion, which keeps critical cues and accessibility overlays readable.

**Realm profile.** One data resource per realm: internal resolution, palette lookup, dither, fog, field of view, post chain and its parameters, movement tuning, audio bus snapshot. A rebirth transition is a blend between two profiles across the bardo. Animal bodies are profiles too.

| Effect | Technique |
| --- | --- |
| Hell's coarse pixels | 160 x 90 target, restricted palette, ordered dither |
| Preta sharpening | Lure sprites have four resolution levels picked by dwell; the last is plain wall texture |
| Bat echolocation | Black screen; a click sends an expanding ring that reveals depth-edge outlines, fading over 2 seconds |
| Dog scent | Blue-yellow palette; particle ribbons laid along other creatures' recent paths |
| Moth | Bloom on lights; a steering force toward the brightest visible light is added to the player's input |
| God-realm melt | Feedback buffer: the previous frame is warped and blended in, strength driven by seconds of stillness; walls, then shapes, fade in stages |
| Asura | Native resolution, sharpening, sterile HUD overlay |
| Human | Native resolution, no post chain at all |

**Safety limiter.** A final pass caps frame-to-frame brightness change and flash rate. It is always on. A reduced-motion setting scales every post effect to about 30% strength without touching the rules.

**Audio.** Stems per realm on separate buses with a small music state machine. The hard requirement is cutting the Hell riff within about 100 ms of the first Hold. God-realm music is layered loops with randomised entries, which passes for generative at a fraction of the work. Whispers are positional emitters placed in wall cells. The engine's built-in audio is enough for the slice.

Before commissioning art, run one grey-box scene through every profile. That is the cheapest test of whether rebirth feels like a change of perception.

## Realm-by-realm notes

All six realms ship in the first build, each cut to one small map, one trap and one exit. A life should last 3 to 6 minutes. What makes six affordable is that every realm is the same four parts reskinned.

**Shared kit.** Built once, used everywhere:

- **About 12 chunk shapes**, reused by every realm with its own texture set.
- **Pursuer.** Approaches on a weaving path, strikes, dissolves under Hold. Reskinned as demon, hunter, predator, asura soldier and Mara's army.
- **Bystander.** Walks a waypoint loop, can enter a needs-help state, completes on Tend. Reskinned as messenger, creature in trouble, protected person, inhabitant and renunciant.
- **Lure.** Drifts, sharpens with dwell, recedes under Pursue.

A realm is then a profile, a texture set, a spawn table, one trap script and one exit condition.

### Hell

- **Map:** six chunks, including a dead-end landmark and a gate landmark. One demon type, one gun, unlimited ammo.
- **Trap:** every kill spawns two more. Blows land on Attack, Charge or Retreat and pass through Hold.
- **Exit:** Hold for 0.8 s lowers the weapon, cuts the riff and dissolves the demon; the gate opens. Walk through; sprinting or firing slams it. On later visits the gate also needs one Tend on a messenger, drawn from the five.
- **Cut for now:** four gates, corpses rising as their killers.

### Hungry ghosts

- **Map:** five chunks, one stretching corridor, one side-passage landmark. Three lures: a figure in the wall, a health pickup, an inviting archway.
- **Trap:** figures sharpen into plain wall, the archway recedes, pickups heal less each time and shave 10% off maximum health. No timer, no damage.
- **Exit:** Hold on a drifting lure for 4 s without Pursue. Whispers soften, the corridor stops stretching, the side passage opens. Walk through it.
- **Cut for now:** the "close eyes" verb (turning away already feeds the Snake), echoes piling up outside, lures borrowed from other realms' audio. Adaptive temptation is a weighted draw among the three lures by dwell.

### Animals

- **Map:** one shared five-chunk map. Bodies: bat, dog, moth, chosen at random per life. Lives last 60 to 120 seconds.
- **Trap:** death is sudden and teaches nothing. Bat clicks fill a predator meter, the dog's clock simply runs out, the moth is steered into the flame. A silhouette card shows the next body. Each life removes one chunk.
- **Exit:** one bystander in trouble, detectable only through that body's sense: an outline on the bat's click, a scent ribbon for the dog, a shape near the moth's light. Tend it.
- **Cut for now:** the four extended animals, the bestiary, the hare life. The ending falls back to the quiet moon.

### Asuras

- **Map:** one arena landmark and two corridors. A rival, built on the pursuer with a gun and the player's panic-spray signature, always one kill ahead. The HUD leaderboard lists the player's own past lives by kill count.
- **Trap:** one skirmish with a protected bystander and three soldiers; the last one surrenders with an audio drop, lowered posture and retreat. Fighting on raises rank and spawns another wave. Refusing to fight at all lets the bystander die.
- **Bonds:** five HUD pips. Pursue on a fleeing soldier or Attack on a surrendered one adds a pip; protecting removes one. They are feedback only.
- **Exit:** bystander alive, and no Attack for 5 s after the surrender. A door opens.
- **Cut for now:** verse duel, churning of the ocean, Rahu, the Gītā and ship-captain layer.

### Gods

- **Map:** one garden room, no enemies.
- **Trap:** stillness melts the screen through three stages over about 60 s while a century counter climbs. A merit clock of about 4 minutes shows as fading light and one wilting garland. At zero the screen goes white, black, white, red, and the next life is Hell.
- **Hidden detail:** the garland is a salient inside the dance. Two seconds of gaze on it writes a ledger entry.
- **Exit:** a descend point at the room's edge, always available. Using it writes a ledger entry and opens the human gate for the next bardo. That last part is my reading of "leaving Tusita for a human birth"; change it if descent should only improve the odds.
- **Cut for now:** the formless stages past the third, the other four signs of decay.

### Humans

- **Map:** one block of about 24 x 24 cells in five chunks: home, street, workplace, kitchen, tree. Four inhabitants on 4-minute loops. The four sights are four more bystanders placed inside those loops.
- **Trap:** none scripted. One buzzing-phone lure stands in for the earlier realms. Nothing pushes the player anywhere, and death routes as usual.
- **Exit:** follow the renunciant (sustained Pursue) to the tree, then interact to sit. The finale begins.
- **Cut for now:** the other low-dose mechanics, longer routines.

### Bardo, finale and practices

The bardo and the finale are as described above and need only staging; Mara's army is the pursuer and lure sprites from all six realms on screen at once. The secret ending is one unmarked door back to Hell after the last image, added last. Of the six practices, only the breath exercise ships in this pass, offered at the bardo threshold.

## Practices, input, accessibility, save

Target PC with a gamepad first and full keyboard-and-mouse support; mobile is out of scope. That settles the platform question until the slice is proven.

**Practices.** Each is a small scene on the chassis that emits no events to the karma vector, which is what "unscored" means in code. Mettā is the one exception in effect: it changes how stored echoes are drawn, not any score.

- Breath: analog trigger value compared with the mandala's phase. On keyboard, hold and release a key.
- Haptic clarity and dissolution: plain two-motor rumble is enough. On most pads the left motor is heavy and the right is light, so players may tell sides by feel as much as by position; test this. Every pulse has a panned-audio and an on-screen twin, which also covers keyboard players.
- Walking: the move input is split into three presses for the length of one threshold corridor.

**Accessibility, from prototype 1:**

- Remappable controls, hold or toggle for every held input.
- Adjustable gaze cone and stance timing windows.
- Reduced motion and brightness cap, through the safety limiter.
- A visual twin for every audio cue. The Hell riff falling silent is the central discovery cue, so it needs one most of all.
- A content toggle that swaps figure lures for non-figurative archetypes. The mechanic is unchanged.

**Save.** Autosave at every bardo: vector, ledger, clips, signatures, preferences, director state. Quitting mid-life resumes at the start of that life with the same seed. Pause is a normal menu outside the fiction.

**Telemetry.** Off by default. Playtest builds export the semantic log with consent; lure preferences never leave the machine.

## Build order and risks

Build the wheel end to end with three realms first, then add the other three thin, then playtest the whole loop before deepening anything.

1. **Chassis and shared kit.** Grid world, movement, low-res pipeline, perception, stance classifier, event bus, debug overlay; pursuer, bystander and lure behaviours.
2. **Hell.** Tests the damage rule, auto-lowering and the idle-controller case.
3. **Gods.** Adds profile switching and the stillness melt. Tests whether two opposite stillness rules read as a habit rather than an if/else.
4. **Vector, routing, bardo.** Rebirth between two realms.
5. **Recorder and ledger.** Semantic log, one echo clip, the panic-spray signature.
6. **Humans and finale.** The game is now completable.
7. **Animals.** Bat first, then dog and moth as profiles.
8. **Hungry ghosts.** Lures, stretching corridor, content toggle.
9. **Asuras.** Last, because the rival depends on signatures from step 5.

| Risk | Mitigation |
| --- | --- |
| Stance misreads feel like cheating | Forgiving defaults, the overlay, testing with worn sticks and unusual play styles |
| Nobody discovers non-aggression in Hell | Dead-end ambush as a director stage; author corridors that corner the player |
| Six thin realms feel like one realm in six skins | Each trap must punish what an earlier realm rewarded; check this as soon as step 6 is playable |
| Thin realms wear out on repeat visits | Short lives; bleed variants are the first depth to add |
| Players do not recognise their own signatures | Exaggerate playback; prove it in step 5 before building the rival |
| Chunk swaps read as bugs | Telegraphs and landmarks; if that fails, restrict the Pig to one or two realms |
| Routing feels random | Lower the softmax temperature; lean harder on bleed so rebirth is foreshadowed |

**Still open after this sketch:**

- How few ledger entries still make the finale land.
- Whether descending from the god realm should guarantee the human gate or only improve the odds.
- Starting values for the gaze cone, stance windows and routing temperature. All are guesses until step 2 is in players' hands.
- Whether left-versus-right rumble is distinguishable enough on common pads for the haptic clarity practice.
