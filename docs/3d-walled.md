# The other eight invented tracks (v8.3): circuits, a city, the coast

The second half of the owner's order "the version with the new tracks" (docs/3d-offroad.md was the first): the **8 invented tracks with asphalt and walls
all the way** get better roads, real land, buildings, plants and life, as realistic as Monaco and the 11 off-road tracks. Read first: docs/3d-redesign.md
(ground rules, tools, "Working together") and docs/3d-offroad.md (the data contract, the layers, budgets, "Everybody"): **all of that holds here**; this file
says only what is different or new. The owner decided: "same idea, better road" (name, theme, best-known parts and about the same length stay; real hills,
new corners where a road is flat or dull); life everywhere; weather as a look only; smooth on High on a mid-range PC.

## What is different

- **Walls**: `t.open_edges` is false: the car hits the road's edge (`half_w`, `t.walls`) all the way, there is no driving off, `t.land` is null. So nothing beside
  the road needs to be solid, no "10 m clear" for the car's sake (keep 3 m clear of big things for the camera and the eye), and what stands at the edge must **look like a
  wall that a car bounces off**: a barrier belongs along every metre of both edges, its face at the edge. Scenery never changes how a track drives, so its medals and
  opponents depend only on the road.
- `site.json` kind is still "wild", so `Site.of`, `RealTrack` (layers `world/wild/*.gd`) and `make.py` work as they are. `t.fences` and `t.fenced` are filled (the whole way, both sides) for the
  look; `def.open`/`def.fenced` ranges work too. Loose-ground arrays (`t.surface`, `t.surf_w`) are **empty** on these tracks: ask `t.has_surfaces()` first.
- The eight have stand-ins everywhere (`lib.STAND_IN`: farmland looks like highland, ...; `world/themes.gd` "a stand-in until ..."): every area replaces its own by real rows, and
  takes the theme out of the stand-in loop of its file when done.
- **The sea** is new: `site.json` `water` may hold one `{kind: "sea", level, out: [x, z], shore: [[x, z], ...]}`: where the ground lies below `level`, and everywhere beyond the map on the seaward
  side (`out` = unit vector out to sea, `shore` = the waterline as a polyline, ends run off the map). Until roads has it, ground builds against a made-up one.
- New layer **`world/wild/town.gd`** (area city; `RealTrack.WILD_LAYERS` has it, with an empty first version), data `town.json` from `tools/land/town.py` (a step in make.py after `places`).

## The eight places

| Track (theme) | The place | Landmarks (spots `mark:*`) | Barriers, road | Weather, light |
| --- | --- | --- | --- | --- |
| rookie-oval (farmland) | A small club circuit in rolling green farmland: hedgerows, big single oaks, meadows with cows and round bales, a stream, a village with a church in the distance | `mark:clubhouse` (45: paddock, timing hut, small wooden grandstand, vans and club cars, tea tent), `mark:windmill` (15) | green and white armco, tyre stacks at the bends, painted kerbs, grass up to the rail | early summer morning, fresh, light clouds |
| banked-speedway (speedway) | An American-style superspeedway in open flat country: huge grandstands full of people, infield with campers, garages and a lake, pine woods round it | `mark:grandstand` (long, along the start straight), `mark:tower` (scoring pylon and control tower), `mark:infield` (60) | white concrete walls with catch fence above, painted apron, floodlight masts, flags | dusk: glowing horizon, floodlights on, long blue shadows |
| technical-trial (quarry) | A disused stone quarry: terraces cut in ochre and grey rock, a turquoise lake at the bottom, haul roads, spoil heaps, scrub taking it back | `mark:crusher` (40: crusher, conveyor belts, silos), `mark:digger` (25: a huge excavator, dump trucks), `mark:lake` | concrete blocks and armco, dust on the asphalt, tyre stacks | hot midday sun, dust in the air, a clear blue sky |
| grand-marathon (vineyards) | Point to point through a wine country: vineyards on the slopes, stone villages, olive and cypress rows, sunflower and lavender fields, a river with an old stone bridge, forest on the tops | `mark:castle` (45, on a hill, seen for a long way), `mark:bridge` (stone viaduct over the river), `mark:winery` (35), `village` x 2-3 the road runs through | stone walls in the villages, wooden rails and armco outside, hay bales at bends | late summer afternoon, warm, towering far clouds |
| coastal-gp (bay) | A grand prix through a Mediterranean harbour town: pastel houses up the hillside, palms and a promenade, a marina with sailing boats and fishing boats, a breakwater with a light, terraces with parasols | `mark:harbour` (80), `mark:church` (20: dome or bell tower), `mark:hotel` (30), `mark:stand` (temporary grandstands) | concrete blocks with catch fence, armco, painted kerbs, street furniture behind | sunset over the sea: gold light, first lights in the windows |
| night-highway (city) | A motorway ring through a big city at night: towers with lit windows, a river with their lights in it, a cut-and-cover tunnel, flyovers, a railway with a passing train, traffic on the other carriageway, neon and shop signs | `mark:towers` (skyline seen down the long straight), `mark:bridge` (a cable-stayed bridge), `mark:station` | concrete step barriers, noise walls, lane lines, overhead sign gantries, street lamps | clear night after rain: wet asphalt with reflections, a glow over the city |
| lighthouse-bay (cliffs) | An Atlantic coast: grass on top of high cliffs, sea stacks, surf below, stone cottages, dry-stone walls, sheep, a fishing village round a small harbour | `mark:lighthouse` (15, tall, white and red, on the headland), `mark:harbour` (40), `village` | stone walls and low armco with a view over it to the sea, whitewashed posts | breezy and bright: fast clouds, sun patches, haze over the sea |
| seaside-stunts (beach) | A summer seaside resort: a long sandy beach with bathers and parasols, dunes, a pier, beach huts, an amusement park; the road runs along the front, its ramps are part of the show | `mark:pier` (a long one on piles, out to sea), `mark:funfair` (60: ferris wheel turning, roller coaster, carousel), `mark:huts` | white-red blocks, stunt-show banners, steel and timber ramps with lights | high summer noon, blue sky, small white clouds, turquoise water |

General spots stay as they are (`start`, `finish`, `lookout`, `village`, `farm`), sizes as the place needs. On circuits `start` is a pit lane building and paddock beside the start straight where it fits the place.

## The areas

Worktree `/home/user/w/<name>` on branch `r10/<name>`; each owns its files, everyone else keeps out of them.

| Area | Owns | Task |
| --- | --- | --- |
| **roads** | `tools/gen_tracks.gd`, `turtle.gd`, `data/tracks.json`, `tools/land/terrain.py`, `lib.py`, `make.py`, `dump.gd`, `data/sites/<the 8>` | the 8 new roads (**first, commit within the first 20 minutes**: the medals and opponents wait for them), then their land: hills, cliffs, quarry terraces, shore and sea bed, cover, spots |
| **ground** | `world/wild/land*`, `far.py`, `look.py`, `rocks.py`, `tools/real/wild_land/`, `assets/real/tex/land/` | the look of the ground in eight biomes (meadow and crops, vineyard soil, quarry rock and dust, sand and wet sand, cliff turf, city ground: paving, asphalt lots, lawns); **the sea** with waves, surf, foam at rocks, colour by depth, reflections, its horizon; cliffs, sea stacks, quarry faces; the far land (coast lines, islands, hills, for the city a far skyline with lights) |
| **road** | `world/wild/road*`, `trackside*`, `tools/real/wild_road/` | race asphalt, motorway, town streets, village cobbles; kerbs, painted lines, aprons; every barrier of the table with catch fences and tyre stacks; gantries, marshal posts, brake boards, advertising of invented brands, floodlight masts and street lamps (lit), start/finish line and gate, tunnel tube, bridges and viaducts under the road, flyovers over it, stunt ramps; wet asphalt at night |
| **plants** | `tools/land/plants.py`, `seen.*`, `world/wild/plants*`, `tools/real/plants/`, `assets/real/models/plants/` | vines in rows, sunflowers, lavender, wheat and maize, hedgerows, oaks and limes, olives, cypresses, umbrella pines, palms, city plane trees in rows, park lawns, dune grass, sea-side turf and thrift, quarry scrub and birch, pine woods round the speedway |
| **country** | `tools/land/places*.py`, `world/wild/village*`, `life*`, `tools/real/wild_places/`, `assets/real/models/wild/` | farms, villages, castle, winery, windmill, church, cottages, lighthouse, fishing harbours with boats, clubhouse, quarry machines, beach life (parasols, bathers, huts, lifeguards), animals, gulls, people everywhere; trailers, vans and campers of the race crowd |
| **city** | `tools/land/town.py`, `world/wild/town*`, `tools/real/town/`, `assets/real/models/town/` | grandstands (small wooden, big steel ones, full of people), pit buildings, control tower, scoring pylon; the city at night (towers, blocks, shops, neon, the station and train, cable-stayed bridge, traffic with lights on the other carriageway and flyovers); the harbour town's houses on the slope (Monaco's `world/real/city*.gd` are a good base), marina, promenade, hotel; the funfair and the pier |
| **sky** (when a place is free) | `world/themes.gd`, `world.gd`, `world/real/air.gd`, sky shaders, `assets/real/sky/`, `tools/real/sky/` | light, sky, clouds, haze, night glow of the eight |

People come from `world/real/life_crowd.gd` and the `life_folk` tables, cars from `world/real/life_moving.gd` and `life_cars.gd`: use them, don't make new ones.

Room in the game file for this step: **60 MB as imported in all**: ground 10, road 8, plants 10, country 12, city 14, sky 8. Reuse what is there (textures above all). Budgets for one view at High as in
docs/3d-offroad.md; **sun shadows cost most** (software-drawn here, but true on a card too): small things cast none, far things a simple shape; town 700k triangles / 200 draw calls with its shadows.
What draws leaves with `alpha_to_coverage` must be drawn before the haze veil (`air.gd` sees to it for everything in the tree when a track is built).

## Everybody

As in docs/3d-offroad.md ("Everybody"), and:

- Four background processes (`opponents.gd`, nice 19) train the opponents all the time: leave them alone.
- Make the land yourself: `/opt/bpyenv/bin/python tools/land/make.py <track>` (30-60 s; `--from places` etc. for parts). Don't commit `data/sites/` (only **roads** does, and not before the end); merge `r10/roads` into your
  branch when it has new roads (`git merge r10/roads`), it stays small.
- Pictures: `tests/visual/real_shots.gd`, helper `/tmp/all/pics6.sh <out folder> "<spots>" <track> ...` with `ROOT=<your worktree>` (640x360; `pics.sh` 960x540): spots like `~450` (the player's view behind the car at 450 m) or `@METRES+LEFT+UP+YAW`.
  Judge the ordinary view from behind the car first: that is what the owner sees all the time.
- Tests before the last commit: `ROOT=<worktree> T=300 /tmp/all/ut.sh <name> world` (and `places` or `air` where you touch them); no script errors in any log.
- Finish in about 60-75 minutes. Commit every working step. A good whole beats one perfect corner: first all eight places at a decent level, then the best-seen things better.
