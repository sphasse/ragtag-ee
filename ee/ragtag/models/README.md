# Models

Animated models, one folder each, installed to `scripts/ragtag/models/<model>/` and read by EmptyEpsilon from
there as `"ragtag/models/<model>/<file>"`. Every client draws them from its own copy, so this folder goes in the
client zip (`tools/package.py`, `CLIENT_FOLDERS`), like `img/` and `sfx/`. A client without it shows the model's
radar blip and nothing on the main screen.

| Model | Folder | Made by | Used by |
|---|---|---|---|
| Space whale (Kuri148, PR #2) | `whale/`: `whale_00.obj` .. `whale_23.obj` (one fin stroke), `whale.jpg` (skin), `whale_illumination.png` (glow) | `tools/make_space_whale.py` | `ee/ragtag/world/whales.lua` |

Its radar icon is `ee/ragtag/img/radar/whale.png` and its songs are in `ee/ragtag/sfx/` (`whale_song_*.ogg`,
`tools/make_whale_sounds.py`), with the other pictures and sounds.

## How an animated model works

EmptyEpsilon has no model animation: a mesh is a fixed shape, and a script can only move an entity, turn it about the
vertical axis and scale it. A model that bends is a flipbook, one mesh per pose. `FLIPBOOK`
(`ee/ragtag/world/shared/flipbook.lua`) makes each pose its own entity and shows one at a time by scale, because the
engine ignores a changed mesh name and never sends it to clients.

Two costs follow, and both grow with the number of poses times the triangles in each:

- The engine draws every pose every frame (it does not skip scale 0).
- It loads every pose the first time the model comes into view.

So keep a pose light. The whale's has 2,016 triangles: renders of a whole stroke showed no difference from 5,920.

## Adding one

1. Write a generator in `tools/` (stdlib for the meshes, so `check.py` can run it; Pillow is fine for textures) that
   writes this folder. Nobody edits the output by hand.
2. Write OBJ text compactly: each distinct position, UV and normal once, positions and normals to 2 decimals, UVs to
   3. EmptyEpsilon's binary `.model` format is larger, because it stores every triangle corner separately. Skins as
   JPEG (stock EmptyEpsilon's textures are); glow (illumination) maps as PNG if fine detail matters.
3. `FLIPBOOK.define("<model>", {frames = N, mesh = "ragtag/models/<model>/<model>_%02d.obj", texture = ...,
   illumination = ...})` in the file that uses it; then `FLIPBOOK.create`, `advance`, `place` and `destroy`.
4. Give the generator a `--check` and add it to `check.py` beside `check_models`. Compare numbers with a tolerance,
   so a last-digit rounding difference on another machine is not "stale".
5. Look at it on a real client screen before calling it done: a headless game draws nothing.

When the engine reloads a mesh whose name changes (`docs/BACKLOG.md`, "One entity per animated model"), `FLIPBOOK`
can switch to one entity per model, with no change to the code that uses it.
