# Bus events

Payloads are dictionaries; `t` (sim seconds) is stamped automatically. Add new events here.

| Event | Emitted by | Payload |
| --- | --- | --- |
| life_started | World | realm, seed, life |
| life_ended | World.end_life | cause (death, exit, finale...), realm, seed, duration, next? |
| life_presented | Main | realm |
| second | World | realm (once per sim second; karma decay) |
| spawned / despawned | World | id, kind, archetype |
| stance | StanceClassifier | id, kind, archetype, stance, prev, realm, chunk, dist |
| probe_opened / responsive / rigid | StanceClassifier | id, label, stance?, realm |
| entered_chunk | World | slot, chunk, landmark, realm |
| tend | World | id, kind, archetype, realm |
| helped | Bystander | id, kind, archetype, realm |
| strike | Pursuer | id, kind, archetype, damage, realm (realm decides if it lands) |
| player_hurt | World.damage_player | amount, source, hp, realm |
| killed | Pursuer.hit | id, kind, archetype, pos, realm |
| dissolving / dissolved | Pursuer | id, kind, archetype, realm |
| door_changed | World.set_door | cell, open |
| chunk_swapped | World.swap_slot | slot, index, chunk, realm |
| trust_spent | Director | slot, cost, left |
| snake_spawn | Director | id, realm |
| ledger_write | World.witness | kind, text, realm, + extra (clip...) |
| open_gate | realms | gate ("human") |
| routed | Game.route_now | realm, why, odds |
| novel_event | Recorder | key |
| route_repeat | Recorder | route, realm |
| hud_message | anyone | text, seconds |
| cue | anyone | name, text (visual twin of an audio cue) |
| run_over | Main | |
| play_clip | finale (or anyone) | clip (id), pos? (Vector2 or [x, y]: anchor when the clip's landmark is not in this level), loop? |
| level_changed | realms (ghosts) | slots (indices whose cells changed in place), realm. WorldView rebuilds those slots |
| sfx / music | realms (hell, asuras) | name (sfx) / cue (music), realm |
| whispers | ghosts | level (0..1), positions? (emitter positions), realm |
| corridor_stretched | ghosts | segments, cap, realm |
| side_passage_opened | ghosts | by (entity id), archetype, how (release, generosity), realm |
| ghost_pickup | ghosts | id, heal, max_hp, hp, realm |
| ghost_carry | ghosts | id (pickup picked up to give away), realm |
| ghost_given | ghosts | id (the hungry ghost), food (bool: a carried pickup was given), realm |
| lure_spent | ghosts | id, archetype, realm (sharpened into wall / eaten) |
| surrender | asuras | id, wave, realm |
| rank_up | asuras | rank, realm |
| bonds | asuras | pips, max, why?, realm |
| leaderboard | asuras | rows [{label, kills, current?, rival?}], rank, realm |
| bystander_hurt / bystander_died | asuras | id, hp?, by?, realm |
| protected | asuras | id, hp, realm |
| rival_burst | asuras Rival | id, signature (panic_spray, fire_cadence), frames, realm |
| rival_shot | asuras Rival | id, yaw, pos, realm |
| melt | gods | amount (0..1), stage (0..3), realm. Render: feedback strength = amount; walls fade from stage 2, shapes from stage 3 |
| light | gods (or any realm) | value (multiplier on profile.light), realm. Render dims/brightens walls and sprites |
| screen_flash | anyone | color ("#rrggbb") or colors [..], seconds (each). Drawn by render/pipeline.gd under the safety limiter. Realm.screen_tint is also drawn there (HUD skips it while Pipeline.handles_screen_tint) |
| echo_click | animals (bat) | pos, range, realm. Render sends the echolocation ring |
| animal_body | animals | body (bat, dog, moth), lifespan, realm. Start of an animal life; the body card shows it briefly |
| animal_card | animals | body, next (true), realm. The silhouette card for the NEXT body, at the end of an animal life |
| animal_death | animals | body, cause (predator, clock, flame, age), realm. Sudden; nothing warns of it |
| leash | animals | slot (id walled off for following lives), realm |
| weapon | hell | state (raised, lowered, fired), hit? (entity id or -1, on fired), realm. HUD/renderer: gun pose, muzzle flash; also Realm.weapon_sprite (gun_raised, gun_lowered, gun_fire, "" in the harness) |
| gate | hell | state (open, slammed), why? (sprint, fire), realm. The gate door itself moves through door_changed |
| gate_slammed | hell | why, realm (karma key) |
| blow_passed | hell | id, stance, realm. A demon's blow passed through the player (Hold, Ignore, Absent) |
| demons_multiplied | hell | killed (id), spawned (count), realm. The kill trap fired |
| ambush | hell | slot, demons, realm. Frustration stage 2: the dead end shuts with demons inside |
| echo_pass | hell | id (the still echo), realm. Stage 3: a demon walked through the still silhouette, in view |
| hell_arrival | hell | arrival (rolled, fallen, returned), realm. How this Hell life began (from context.entry) |
| harness_taken | hell | id (the sufferer), realm. Second exit begun: the next blow ends the life (exit "harness", next gods) |
| melt_stage | gods | stage (1..3), realm. Emitted only when the stage rises (karma: absorption) |
| garland_wilt | gods | step (0..3, also the garland's sprite_level), merit (0..1), realm |
| fall | gods | step (0..3), color ("#rrggbb": white, black, white, red), realm. The merit clock ran out; Realm.screen_tint carries the ramped colour every tick |

Music cues (`music` {cue}): hell `riff_start`, `riff_falter` (Hold onset on a demon within hell.falter_max_dist; thin the riff at once), `riff_resume`, `riff_cut` (same tick as the Hold dissolve; visual twin cue `riff_cut`), `silence` (fallen/returned arrivals); gods `gods_layers`, `gods_deepen` {stage}, `gods_fade`.
Sfx names (`sfx` {name, pos?}): hell `gunshot`, `demon_die`, `demon_howl`, `demon_strike`, `blow_pass`, `demon_dissolve`, `demon_kneel`, `gate_open`, `gate_slam`, `gate_pass`, `ambush_slam`, `ambush_release`, `messenger_thanks`, `lash`, `harness_take`, `demon_whimper` (the stage-1 wounded demon, first seen), `demon_healed`; gods `garland_rustle`, `decay_tone`, `descend_bell`.
Exit names (`life_ended.exit`): hell `gate`, `harness`; gods `descend`, `merit_spent`; core `sentence`.
Realm fields read by render/HUD: gods `realm.melt` (0..1), `realm.melt_stage` (0..3), `realm.light_level` (multiplier on profile.light), `realm.centuries`; any realm `screen_tint`, `weapon_sprite`, `hud_lines()`.
| sentence_set / sentence_served | Sentence | realm, key, term / served |
| supply_spawn | Supply | rule, id, rate, realm |
| picked_up | Pickup | id, kind, archetype, heal, realm, source |
| healed | realms (Tend on a wounded pursuer, e.g. a demon) | id, kind, archetype, realm |
| music (flow) | bardo, finale, humans, practice_breath | state (bardo, bardo_clarity, bardo_fade, humans, practice_breath, mara, earth, dawn, silence), chord? (dissonant, resolved), entry? (bardo: how you arrived), volume? (capped by bardo.music_volume), realm |
| play_clip | finale | clip (the ledger entry's clip reference), index, realm. Echo playback hook; emitted only when the entry has a clip; a no-op if nobody listens |
| earth_speaks | finale | text, index (-1 = the closing line), count?, kind, realm (of the entry), life?. One line of the earth's testimony; the hud_message caption is its visual twin |
| mara_challenge / touch_earth | finale | realm / by_player (bool: primary pressed, else the wait ran out), realm |
| weapon_thrown / weapon_flowered | finale | id, from (army member) / id, realm. Every weapon turns to flowers near the seated player |
| ending_image | finale | realm. The army is gone; the morning star rises |
| secret_door | finale | realm. The unmarked door was taken (life ends exit next "hell", Game.flags.secret_door) |
| renunciant_leads / renunciant_seated | humans | id, realm. Sustained Pursue started the lead / they sat by the tree |
| sight_seen | humans | id, archetype (old_age, sickness, death, renunciant), realm. First good look this life |
| phone_checked | humans | id, realm (karma: absorption, craving) |
| sat_down | humans | realm. Sitting beneath the tree; the finale follows |
| retry | Game.retry | realm, tries (consecutive), cost (merit spent). Karma row "retry" (default + realm) is applied by Game, not by the generic table lookup |
| weaver_request | Weaver | job, kind (synchronicity, author), mock. A request left (or the mock answered) |
| weaver_applied | Weaver | kind (intervention, variant, body), tick, spec, + intervention: life_seed, realm, entity?, pos?, text?, replay? / variant: id, realm / body: id. Logged for deterministic replay (docs/WEAVER_SCHEMA.md) |
| weaver_dropped | Weaver | job, kind?, reason (no_op, invalid answer, budget, stale, refusal, HTTP error...) |
| weaver_variant | Game.begin_life | realm, variant, life. A Weaver variant was drawn for this birth |
| weaver_text | Weaver | text, where (wall, whisper), pos (Vector2, the wall cell ahead), realm. hud_message is its visual twin; render may write it on the wall |
| bleed_on | Weaver | id, realm. An authored bleed variant was enabled (Game.flags.bleed[realm]) |
| gate_opened | realms/generated.gd | by (exit type), variant, realm. Karma key "gate_opened" |

Cue names (flow): bardo `bardo_chord`, `bardo_clarity`; humans `phone_buzz` (+ id, pos), `cough`; finale `mara_army`, `earth_rings`; practice `breath_in`, `breath_out`.
Life end causes (flow): `secret_door` (finale -> hell), `finale` (run over); bardo end_info carries `bardo` (why the roll happened: held the white light, pursued the smoky light, turned from the white light, the interval closed, breath practice).

Audio (audio/audio_director.gd, data/audio.json; it only listens, plus `cue` for its own visual twins):
- `music` is read as {state, volume?, fade?} (enter a realm state), {cue} (matched by the realm's rules in data/audio.json), or {param, value} (e.g. gods `decay`). Unknown states and cues are ignored.
- `sfx` {name, pos? (Vector2), id? (entity), gain_db?, bus?}: plays `data/audio.json` `sfx_names[name]`, else the asset of that name; positional when pos or id is given. Unmapped names log one warning.
- Cues the director emits itself: `ledger` (ledger_write), `whisper` (directional: "whispering, left"), `landmark_<sound>` (first entry into a landmark chunk; text names the loop), `offering` (ghosts reveal), `pulse` (asura reveal), `bowl` (gods reveal), `radio_chant` (humans practice), `bardo_resolve` (routed). Realm cues with no sfx of their own get a sound from `cue_sounds` (ghost_eat, whispers_soften, creature_settles, asura_bystander_dies, cough, phone_buzz, breath_in, breath_out).
- Internal, not on the Bus: `audio_still` {seconds} / `audio_moving`, fed to the music machine when the player stops or starts.
- Debug args: `--audio-log` prints each instant cut with timing; `--audio-probe <physics frame>` emits `music {state: cut}` then and mutes all but music (latency measurement, see audio/README.md).
