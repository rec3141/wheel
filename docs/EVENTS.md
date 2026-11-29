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
