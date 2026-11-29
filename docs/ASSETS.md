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
