# The off-road tracks (v8.2): open land, new roads, new rules

Asked by the owner (their words): "The maps should feel more lively and detailed. The maps which have offroad sections should
have less cones, the time penalty should be a red plus number next to the time and it should change live. The offroad shouldnt
have a barrier and make it less slidy. The maps with offroad shouldnt only have cones but have normal barriers in the regular
sections. ... The things like buildings and ambiance should be a lot more detailed then now." The look: **realistic**, as Monaco has it
(docs/3d-redesign.md: its ground rules, tools, budgets and the "Working together" manners hold here too; read it first).

This step rebuilds the **11 tracks with loose ground**. The other 8 invented tracks follow with the same tools ("wild" land, but
walled roads), so everything is data-driven: a biome table, not eleven one-offs.

## What the owner decided

- Roads: "same idea, better road": name, theme, best-known parts and about the same length stay; real hills and valleys, new
  corners where a road is flat or dull.
- Off the road: about **60 m of open land** on both sides, no wall. Further out (or behind a barrier) the car is **put back on the road**
  where it left it.
- Penalty: only being off the road counts: **+1.0 s per second** while the whole car is off the road, first 0.3 s of each trip free, jumps
  don't count. A **red "+" number next to the time, counting live**. Cones cost nothing any more.
- Cones stand only at sharp corners, a few on the inside. **Normal barriers along the asphalt stretches.**
- All loose ground grips clearly better (dirt 70 -> 85 % of asphalt, others in step; ice and snow stay the slipperiest).
- Big trees, rocks and houses are solid; the first 10 m beside the road are clear of them. Bushes, signs and fences give way.
- Life everywhere, weather as a look only (never changes the grip).
- Smooth on High on a mid-range PC (RTX 3060, 1080p). The whole game stays under about 400 MB (now 212).

## The contract

**Data**, `data/sites/<track id>/`, made by `/opt/bpyenv/bin/python tools/land/make.py [track ...] [--from terrain|places|plants|solids]`
(about 5 s a track; needs only Godot headless and numpy/scipy). First versions of every step are there and work; each step has an owner:

| File | Made by | What |
| --- | --- | --- |
| `.land/<id>.json` | `tools/land/dump.gd` | the road as built, per sample (`lib.Road`); not in git |
| `site.json` | `terrain.py` | `{kind: "wild", biome, weather, water}`; `site.info` in the game. `water`: `{kind: "lake", level, poly: [[x, z], ...]}` or `{kind: "river" or "wash", line: [[x, z, level, half width], ...]}` (downstream; the bed is in the ground, the ends may run off the map; a wash is a dry bed: gravel, no water; `frozen: true` = ice on it, no waves). frozen-lake's ice is ground, not water: cover's B 1 where it lies |
| `ground.json/.bin` | `terrain.py` | heights every 4 m, ~700 m beyond the road; **the cars drive on it** (`sim/land.gd`), the look must lie on it |
| `cover.png` | `terrain.py` | one pixel a grid point: R woods, G stones and rock, B water (1) and wet ground (0.3-0.7), A the biome's open ground (never 0: a zero alpha would lose the other channels) |
| `spots.json` | `terrain.py` | level places for buildings and people `[{kind, x, z, r, y, yaw, s, side}]` (table below); `mark:oasis` also has `pond`, the radius of the water in its middle |
| `places.json` | `places.py` | what stands there: `things [[kind, x, z, y, yaw, scale]]`; more keys as its owner needs |
| `plants.json` | `plants.py` | trees, bushes, stones, grass, in the format of `world/real/plants.gd` |
| `solids.json` | `make.py` | trunks, rocks, buildings a car hits: `round [x, z, radius, height, kind]`, `box [x, z, half length, half width, yaw, height, kind]` |

Nothing solid within `lib.CLEAR` = 10 m of the road's edge; solids are needed up to 85 m out. What looks solid must be in there, and the other way
round. The generated data is committed only by the Land area (roads change under everybody's feet); the others make it locally
(`git checkout data/sites` before a merge) and commit their scripts. Everything is generated again when the areas are put together, so scripts must
work for any road, by rules (surface, curvature, slope, spots, distance), never by hand-written coordinates.

**The game**: `BuiltTrack` has `land` (sim/land.gd: `height`, `slope`, solids), `fenced` (per sample: bit 1 left, bit 2 right), `fences`
(the barriers' lines, `TrackBuilder._build_fences`: along asphalt stretches of 60 m or more, ending 8 m before loose ground, open ends leading 5 m
away from the road over 24 m). Physics and look both use these lines. `Site.of(track)` works for wild land (`site.kind == "wild"`, `site.info`,
`height`, `near`, `json`). `RealTrack` builds the layers `world/wild/<land|road|trackside|village|plants|life>.gd`
(`static build(node, site, c)`, optional `apply_quality(node, q)`; may run on a worker thread); the first versions there are plain stand-ins.
`TrackMesh.touch(pos, vel)` is called for cars every step: things that give way (bushes, signs, fences) add a Callable to `node.touchers`.
Reuse what Monaco has in `world/real/`: `mats.gd`, `kit.gd` (+ `barriers.gd`, `gates.gd`), `road_mesh.gd` and its shaders, `plants.gd`/`plants_view.gd`,
`life_crowd.gd`, `life_moving.gd`, `air.gd`. Extend them only so that Monaco stays as it is.

## The eleven places

Spots: every track gets the general ones `start` (r 30, beside the start: people, tents, service vans; both sides if there is room), `finish` (sprints),
3-6 x `lookout` (r 10, spectators at good corners and jumps, 12-25 m from the road's edge), 1 x `village` (r 60-80, level or gently sloping, 25-150 m out) and 2-4 x `farm`
(r 25) where it says so, and its landmark `mark:<name>` (seen from afar, near the road's best view).

| Track (theme) | The place | Landmark spots (radius) | Village | Weather, light |
| --- | --- | --- | --- | --- |
| hairpin-valley (alpine) | A high Alpine valley in the first snow: brown-green meadows and larches below, snow from half-way up, jagged peaks behind; switchbacks up a real mountainside | `mark:chapel` (15), `mark:cablecar` (25, the valley station; cables up the slope) | chalets, farms | crisp, sunny, light high cloud |
| ramp-rally (desert) | Red and ochre desert plain with mesas, dry washes, boulders; the jumps are real earth ramps | `mark:fuel` (25, an old filling station), `mark:dish` (30, a radio telescope) | adobe and tin-roof hamlet | hot, hazy, thin clouds |
| mountain-pass (pass) | Up from spruce woods over bare rock to a snowy summit and down again; big drops, scree, a mountain lake | `mark:hospice` (30, the pass house at the summit), `mark:dam` or `mark:viaduct` (40) | stone village at the foot | cloud banks round the tops, sunny gaps |
| canyon-run (canyon) | A gorge between banded red cliffs, hoodoos, a dry river bed, junipers | `mark:mine` (35, headframe and sheds), `mark:arch` (25, a rock arch) | none; 2 farms (ranches) | late golden sun, deep shadows |
| forest-rally (autumn) | Rolling beech and maple woods in full autumn colour, clearings, streams, stone walls | `mark:sawmill` (35), `mark:mill` (20, a watermill) | half-timbered village, farms | soft morning sun, mist in hollows, falling leaves |
| northern-lights (arctic) | Lapland at night: snowy fells, birch and spruce under snow, frozen river, warm windows | `mark:lodge` (35, log lodge, glass igloos), `mark:mast` (12) | red cabins | clear night, aurora, moonlight on snow |
| summit-rush (highland) | From green glens with stone walls and heather through dark woods to a snowy top with a view | `mark:observatory` (30, at the top), `mark:castle` (35, a ruin by the start) | stone village, farms with sheep | broken clouds, passing rain, sun shafts |
| pine-ridge (pinewood) | Tall pine woods on sandy ridges, lakes between, log piles, wide gravel road | `mark:firetower` (12), `mark:logging` (30) | wooden houses by a lake | bright summer morning, sun through the trunks |
| dune-sea (dunes) | A sea of real dunes (long crests, steep lee sides), a white dry lake bed, an oasis | `mark:oasis` (45, palms, water, tents), `mark:fort` (40, mud-brick) | mud-brick village at the oasis or fort | low warm sun, blowing sand |
| frozen-lake (frozen) | Out over the clear ice of a big lake (level, dark ice with cracks and snow drifts) and along a snowy wooded shore with cliffs | `mark:icecamp` (30, fishing huts and flags on the ice), `mark:lighthouse` (12) | fishing village on the shore | pale low sun, light snowfall |
| monsoon-trail (jungle) | Steep green hills, giant trees, red mud, puddles, a brown river, terraces | `mark:temple` (40, an overgrown stone temple), `mark:bridge` (25, a rope bridge beside the road) | houses on stilts, rice terraces | heavy rain, mist in the trees |

## The areas

Each area has its own worktree `/home/user/w/<name>` on branch `r9/<name>`; it owns its files, everyone else keeps out of them.

| Area | Owns | Task |
| --- | --- | --- |
| **physics** | `sim/` (except tracks' data), `native/`, `ai/`, `modes/`, `ui/race/`, `game/`, tests of these | driving off the road, solids, barriers, put back, penalty + HUD, grip, cones, training, native library |
| **roads** | `tools/gen_tracks.gd`, `turtle.gd`, `data/tracks.json`, `tools/land/terrain.py`, `lib.py`, `make.py`, `dump.gd`, `data/sites/<the 11>` | the 11 new roads and their land: heights, cover, spots |
| **ground** | `world/wild/land*.gd`, `far*.gd`, `rocks*`, their shaders, `tools/real/wild_land/` | how the ground looks in ten biomes, cliffs, water, the hills and mountains far away |
| **road** | `world/wild/road*.gd`, `trackside*.gd`, `barriers*.gd`, `cones*`, road shaders, `tools/real/wild_road/` | the road's look: asphalt, dirt, gravel, sand, snow, ice, mud with ruts; edges, kerbs, barriers, cones, signs, start and finish, jumps |
| **plants** | `tools/land/plants.py`, `world/wild/plants*.gd`, `world/real/plants*.gd`, `assets/real/models/plants/`, `tools/real/plants/` | trees, bushes, grass, fallen logs, boulders and stones of ten biomes |
| **places** | `tools/land/places.py`, `world/wild/village*.gd`, `life*.gd`, `world/real/life*.gd`, `assets/real/models/wild/`, `tools/real/wild_places/` | villages, farms, landmarks, spectators, animals, vehicles, signs of life; things that give way |
| **sky** (starts when a place is free) | `world/themes.gd`, `world.gd`, `world/real/air.gd`, sky shaders, `assets/real/sky/`, `world/car_effects.gd`, `screen_grime.gd` | light, sky, weather, haze of the 11 places; dust, spray, snow and mud from the wheels |

Size, as imported in the game file: ground 25 MB, road 10, plants 30, places 25, sky 25. Budgets for one view at High, camera pass: land 250k triangles / 60 draw calls,
road + trackside 400k / 150, places 500k / 200, plants 900k / 150, life 250k / 80. A layer builds in at most ~1.5 s here; bake slow things in the tools.

## Everybody

- Machine: 4 cores, 15 GB, no graphics card, shared by six. Small, few pictures (`tests/visual/real_shots.gd -- track=<id> spots=@METRES+LEFT+UP+YAW ...`, one Godot at a
  time per area, 960x540, only the layers you need); **look at every picture you take**, from the driver's height, beside the road and off it.
  Judge it as the owner will: does this look like a photograph of the place, is it alive, is anything floating, tiled, flat or repeated?
- Commit early and often on your branch, in small working steps (your session can be cut off at any time; what is not committed is lost). No pushes, no
  other branches, never `git stash`/`reset` others' work. Only stop processes you started yourself.
- Don't touch the owner's shared folder `/mnt/project-files`.
- Code: GDScript, typed, tabs, header comments, British spelling, names as in the code around it. CC0 sources only (Poly Haven through `tools/site/polyhaven.py`) or
  made by scripts here; write them into `assets/real/CREDITS.<area>.md`. No real brands.
- The report (under 300 words): what is there, numbers (triangles, draw calls, MB, build time), what is weak, what others must know, paths of the three best pictures.
