# The 3D redesign (v8): how the realistic world is built

Asked by the owner on 2026-12-27: redesign the 3D look from the ground up. **Realistic**: photo textures, real-looking
buildings, trees and light, a lively and detailed world, real tracks that look like the real places. Step 1 is a finished
sample: **Monaco and the Racer**. The owner judges it before the other 22 tracks and eight cars follow, so everything made for
the sample must be reusable: a data-driven kit, not a one-off.

## Ground rules

- **The look**: a sunny late-May afternoon on the Riviera, believable at a glance from the chase camera at 100-250 km/h and
  still good when the car stands. Real proportions, real materials, dirt and wear, no flat colours, no visible tiling,
  no floating or sunken things, no z-fighting, nothing on the road.
- **No real brands**: no sponsor, team, car-maker, hotel-chain or event names or logos. Invented names on banners are fine
  (they exist: "Track Rush", see `world/textures.gd`). Place and street names are fine.
- **Free assets only**: CC0 (Poly Haven: `tools/site/polyhaven.py find|tex|model|hdri`), map data (Overture/OSM, ODbL), or made
  here (Blender: `python3 -c "import bpy"` works, 5.3.1; or numpy/PIL for textures). Write every source into
  `assets/real/CREDITS.<area>.md`. No copies of existing game or commercial models.
- **The simulation is not touched**: `sim/`, `ai/`, `native/`, `data/tracks.json` stay as they are. Walls stand at the road's
  edge (`track.hw[i]` from the middle on both sides, all the way round); the car can't get past them, so everything beyond is
  only for looks, but nothing may stand inside them.
- **Runs on a mid-range PC** (RTX 3060, 1080p, High, 60 fps+). Budgets for what one view draws at High (camera pass):
  land 250k triangles / 60 draw calls, road + trackside 600k / 250, city 900k / 250, landmarks 500k / 150, plants 700k / 120,
  life 300k / 100, the player's car 150k. Use MultiMesh for repeated things, mesh LODs (`ImporterMesh.generate_lods`, or glTF
  import does it), visibility ranges, and split big things into chunks of 150-250 m so the camera and shadows can skip them.
  Shadow passes count too: small things far away don't cast. "low" must stay light: `apply_quality(node, q)` thins or hides.
- **Size**: the whole game may reach about 400 MB. This sample: at most 25 MB of textures and models an area (as imported:
  a 1k set of albedo + normal + arm is 2.8 MB, a 2k set 11 MB). 2k only for what the camera is close to all the time.
- **Loading**: a layer builds in at most ~1.5 s on this machine; bake what is slow into `.res`/`.scn`/`.glb`/JSON files.

## The pieces

- `data/tracks.json`: Monaco is the real road now (traced, 1.9-44 m above the sea); `def.site = "monaco"` switches the new world
  on. The frame: x = east, z = south, y = metres above the sea, origin 7.4240 E, 43.7370 N. 1 unit = 1 m, true size.
- `world/site.gd` **Site**: `height(x, z)`, `near(x, z)` (distance to the road's edge), `json(name)`, `ll(lon, lat)`.
- `data/sites/monaco/`: `road.json`, `ground.bin/json` (heights every 4 m), `buildings.json` (2,274 outlines, `d` = metres from the road).
- `world/real/real_track.gd`: the layers and their contract. `world/real/mats.gd` **Mats**: shared materials.
- `world/track_ctx.gd` (TrackCtx `c`): `P(i, lat, dy)` a point on the road at sample i, `kappa` curvature, `corner`, `near_gate`.
- `assets/real/`: `tex/<poly haven id>/` (via the tool), `models/`, `sky/`; own textures in `assets/real/tex/tr_<name>/`
  with the same three files (`albedo`, `normal`, `arm` .jpg) and the tool's `imp()` for the `.import` files.
- Raw map data (not in the repo): `/home/user/geo/monaco/*.geojson` (building, building_part, segment = streets, water, land =
  trees and cliffs, land_use = parks and pitches, infrastructure = benches, lamps, piers, walls, bridges; place = names) and
  `dem.npz` (heights, about 25 m, roofs included). `tools/site/` has the scripts that made and read them.

Distances along the lap, m from the line: Sainte-Dévote 200, Beau Rivage 230-650, Massenet 720, Casino 830-900, Mirabeau 1080,
the Grand Hotel hairpin 1230, Mirabeau Bas 1320, Portier 1400-1440, the tunnel 1480-1840, the harbour chicane 2090, Tabac 2400,
the swimming pool 2530-2720, Rascasse 2930, Antony Noghès 3010, the pit straight 3050-3307 and 0-190. Clockwise, the harbour on the right after
the tunnel.

## Working together

Six people work at once, each in an own git worktree and branch, each owning files nobody else edits:

| Area | Branch, worktree | Owns |
| --- | --- | --- |
| Land | `r8/land`, `/home/user/w/land` | `world/real/land.gd`, `land_*.gd`, `ground.bin`, `data/sites/monaco/land*`, `tunnel*`, the tunnel, sea, quays, cliffs, retaining walls, streets and squares |
| Road and trackside | `r8/road` | `world/real/road.gd`, `trackside.gd` and their helpers: asphalt, paint, kerbs, barriers, fences, gates, pits, stands, marshal posts, street furniture |
| City | `r8/city` | `world/real/city.gd` and helpers: every ordinary building |
| Landmarks | `r8/landmarks` | `world/real/landmarks.gd`, helpers, `landmarks.json` (incl. `replaces`: building ids the city leaves out), harbour boats |
| Atmosphere and plants | `r8/sky` | `world/world.gd`, `themes.gd` (`riviera`, quality levels), sky shaders, `world/real/plants.gd` |
| Car | `r8/car` | `world/car_*.gd`, `world/shaders/car*.gdshader`, `assets/real/cars/` |

- Shared files (`mats.gd`, `site.gd`, `real_track.gd`, `real_shots.gd`, `project.godot`): add, never change what others rely on; keep it
  small, say so in the report. Don't touch files of another area: write what you need from it in the report.
- `ground.bin` gets better on `r8/land`. Always ask `site.height()` when building, never store heights that would go stale.
- Commit often on your own branch (never on main, no pushes, no amending others' work).
- Files over 50 MB don't go into git. Sources (Blender scripts) go to `tools/real/<area>/`, so everything can be made again.

## Tools

- Godot: `/opt/godot/Godot_v4.7.2-stable_linux.x86_64`. After new files, or a new `class_name`: `--headless --path . --import` (twice when scripts
  depend on new ones). Errors in its output are real errors.
- Pictures: `xvfb-run -a -s "-screen 0 1280x720x24" <godot> --path . --resolution 960x540 --script res://tests/visual/real_shots.gd --
  spots=casino,harbour layers=land,road,city out=/tmp/<area>/shots` (see its header). There is no graphics card: software Vulkan on four cores shared
  by everyone, so take few and small pictures, only the layers you need, and **look at every picture you take** (Read the PNG).
  Take a 1280x720 one at the end. Real frame rates can't be measured here: count triangles and draw calls.
- Code: GDScript, typed, tabs, a header comment as in the other files, British spelling, names as in the code around it.
- Before you finish: `--headless --path . --script res://tests/run_tests.gd -- world` passes (except checks about the old Monaco look: name them),
  no `SCRIPT ERROR` or `ERROR` in the import and picture runs.

## The report

End with, in under 300 words: what is there, triangle and draw call counts at the busiest spots, build time, size of the
imported assets, what is still weak, what you need from others, and the paths of your three best pictures. Be honest: the
pictures get looked at.
