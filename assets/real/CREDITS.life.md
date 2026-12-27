# Sources: the life of the race weekend (assets/real/models/life/)

- **People** (`models/life/*.res`, `far_*.png`): bodies from MakeHuman's base mesh, morph targets, skeleton and skin weights
  (https://github.com/makehumancommunity/makehuman, `makehuman/data`: 3dobjs/base.obj, rigs/default.*, targets/macrodetails,
  targets/breast), **CC0 1.0** (its LICENSE.ASSETS.md). None of MakeHuman's program code is used.
- Clothes, hair, hats, faces, colours, poses and movements, pictures for the distance, cloth folds: made here,
  `tools/real/life/` (body.py, looks.py, clips.py, view.py, bake.py, pack.gd).
- Birds, helicopter, skipper (`models/life/bird_*.res`, `heli.res`, `rotor.res`, `skipper.res`): made here, `tools/real/life/things.py`.
  Flags are drawn by `bake.py` (nations, plain ones, the marshals'); no team, maker or sponsor appears on anything.
- To make it all again: `bake.py`, `things.py`, then `pack.gd` (see their headers).
