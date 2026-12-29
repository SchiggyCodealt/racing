# Realistic cars: how they are made

A car is built by Python scripts (numpy, and Blender's `bpy` for a few things), baked, and packed by a Godot script into
one file: `assets/real/cars/<car>.res`. The game reads it through `world/car_real.gd`; a car without a file keeps its look
from `world/car_shapes.gd`.

## Once: the tools

    python3 -m venv --system-site-packages /opt/bpyenv
    /opt/bpyenv/bin/pip install bpy==5.3.1 numpy scipy scikit-image shapely pillow trimesh embreex

## Rebuild the Racer (about a minute)

    /opt/bpyenv/bin/python tools/real/car/racer.py /tmp/car/racer
    godot --headless --path . --script res://tools/real/car/pack_car.gd -- in=/tmp/car/racer car=racer
    /opt/bpyenv/bin/python tools/real/car/atlas.py assets/real/cars/car_atlas.png     # only when the lettering changes
    godot --headless --path . --import                                                # (after the atlas)

Look at it: `tests/visual/car_sheet.gd` (several views, liveries, upgrades, ghost, low detail on one sheet),
`tests/visual/real_shots.gd` (on a track), or without Godot `preview.py` (Cycles).

## The files

| File | What |
|---|---|
| `lib.py` | a Part (triangles, normals, material kind, bone, colour) and the primitives: lathe, tube, prism, rbox, sheet, soft shapes from distance fields, sharp colour borders |
| `surf.py` | the body's skin: a smooth surface through a net of points, cut into panels with rounded, folded edges |
| `pieces.py` | parts any racing car needs: louvres, lamps, wings, latches, tow loops, fillers, grilles |
| `wheels.py`, `cockpit.py`, `driver.py`, `rig.py` | the wheels with brakes and suspension; the cockpit; the driver; where they all are |
| `racer_body.py`, `racer_ext.py`, `racer.py` | the Racer: its skin's net and openings; its outside; all put together, its decals, side view and the AI fleet's simple shape |
| `apex*.py`, `sarthe*.py` | the Apex (a single-seater: a tub and a cover as two skins, halo, wings) and the Sarthe (a closed prototype: body and cabin as two skins) |
| `aero.py` | what those two share: wing elements lofted from sections, wishbones with a wing's section, spoked rims with an aero ring, a part cut into two kinds along a line |
| `cabin.py` | closed cabins: windows, lining, roll cage, dashboard, wipers, the inside mirror |
| `rally.py` | the rally cars' kit: a body from its feature lines, box arches, gravel tyres, lamps, mud flaps, a scoop, cage, seats, levers, round dials; `far_wheel` for `bake.far()` (a car's own coarse levels, `"small": True`) |
| `atlas.py` | a car's texture: lettering, its number, labels, the displays, the helmet |
| `bake.py` | joins the parts, bakes ambient occlusion into the vertices, writes `car.bin` + `car.json` |
| `pack_car.gd` | levels of detail, the lighter meshes, the resource |

## Rules

- Metres; x = left, y = up, z = forward; the origin on the road between the axles. Wheels stay where `car_shapes.gd` has them (the physics know them).
- Material kinds and bones are `world/car_kit.gd`'s; kinds 11 to 22 are new (`lib.py`), drawn by `world/shaders/car_real.gdshader`.
- One opaque surface, one glass surface, one shadow mesh: three draw calls. At most 150,000 triangles (`racer.py` THIN names
  the parts that give half of theirs).
- The lighter meshes (rivals, low graphics) are simplified by a program that tears thin tubes, helmets and rims apart. `lib.stand_in(m, part, tris)`
  gives such a part a coarse copy for them; `lod |= 1` keeps a part out of them. Both only count with `pack_car.gd -- ... marks=1` (kestrel, dune).
- From about 15 m on a car is drawn from parts of its own: `bake.coarse(m, skins, wheels, ...)` cuts the big skins again coarsely, puts simple wheels in and thins the
  rest part by part (`bake.far`); saved with `"small": True`. Without it wheels, lamps and wings vanish from 30 m (kestrel, dune: stand-ins do the same).
- `rig["eye"]` is the driver's eyes, for a cockpit camera (hide the head: scale bone 11 to nearly 0). The instruments
  take speed, gear, revs and boost from `CarModel.update()`'s state.
- Upgrade pieces (below) are drawn with the same shader and must touch the body: `tests/test_world.gd` checks it.

## The upgrades' pieces

`upgrades.py` models every piece at every level once (with a light model for low graphics); `world/car_parts.gd` puts them on each car:
its `SPOTS` over the car's own `rig["mounts"]`, and what `fit_upgrades.gd` measured on it (`assets/real/cars/upgrades_fit.res`).

    /opt/bpyenv/bin/python tools/real/car/upgrades.py /tmp/car/up                                      # after a change to a piece
    godot --headless --path . --script res://tools/real/car/pack_upgrades.gd -- in=/tmp/car/up
    godot --headless --path . --script res://tools/real/car/fit_upgrades.gd [-- car=<car>]             # after a change to a car's body, mounts or SPOTS
    godot --headless --path . --script res://tests/run_tests.gd -- world                               # touching, inside out, growing, triangles

A new car needs its entry in `SPOTS`; until its `.res` is there it has the old pieces (`world/car_parts_old.gd`: goes when all nine are done).

## Another car

[docs/3d-cars.md](../../../docs/3d-cars.md) says what a finished car has. In short: `<car>_body.py` (the net and the openings), `<car>_ext.py`, `<car>_inside.py`, `<car>.py` with
`ATLAS` (its number, helmet, tyres); closed cabins with `cabin.py`; the wheels stay where `car_shapes.gd` has them. Then

    /opt/bpyenv/bin/python tools/real/car/<car>.py /tmp/car/<car>
    godot --headless --path . --script res://tools/real/car/pack_car.gd -- in=/tmp/car/<car> car=<car>
    /opt/bpyenv/bin/python tools/real/car/atlas.py assets/real/cars/car_atlas_<car>.png <car>
    godot --headless --path . --import

The game uses `assets/real/cars/<car>.res` as soon as it is there.
