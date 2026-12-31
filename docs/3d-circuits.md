# The real circuits (v8.4): Silverstone, Spielberg, Le Mans

The last part of the owner's order: "The real life tracks should have more resemblance to their real life counterparts. The things like buildings and
ambiance should be a lot more detailed then now." Monaco is done (v8.0.0); these three follow. Read first: docs/3d-redesign.md (ground rules, tools, manners),
docs/3d-offroad.md (the data contract, the layers, budgets, "Everybody"), docs/3d-walled.md (race roads, stands, the town layer): **all of that holds here**; this
file says only what is different or new.

Decided: true size, true heights, the real course with its corners; real building outlines and landmarks; life everywhere; weather as a look only; times, medals and
opponents there start fresh; smooth on High on a mid-range PC. **No brands**: no sponsor, team, car or event names or logos, no bull, no tyre maker on a bridge. Place and corner
names are fine (Copse, Becketts, Schlossgold, Hunaudières, Arnage, Tertre Rouge).

## What is new: run-off instead of walls

A real circuit has no wall at the road's edge. These three get **real run-off**: beyond the white line and the kerb come asphalt, grass or gravel, and the barrier stands where it
really stands: close by on Le Mans' public roads and at pit walls, 10 to 60 m out at the fast corners of the other two. The rules are the ones the owner chose for off the road
(v8.2): nothing stops the car at the line; the whole car beyond it = the **red "+" counts up live, 1 s a second** after 0.3 s free (that is what track limits are); further
out than the barrier it can't go (it hits it like any wall); where no barrier stands within 60 m it is put back on the road.

**Data**: `data/sites/<id>/edges.json` (made by area **map**, read by **rules** and **road**):

```
{"step": 4.0,                                  metres along the lap between entries, entry k at s = k * step from the start line, floor(lap / step) entries
 "wall":  [[left ...], [right ...]],           metres from the road's edge to the barrier's face, 0 = at the edge; -1 = none within 60 m
 "kerb":  [[left ...], [right ...]],           width of the kerb outside the white line (0 = none, about 0.8 to 1.8); it belongs to the road's look, the car may use it: flat enough
 "kind":  [["aaaagggs..." ], ["..."]],          per entry what lies right beside the kerb: a asphalt, g grass, s gravel (stones), p pit lane or paved yard, e painted asphalt
 "to":    [[left ...], [right ...]],            metres from the edge where that ends and the second kind begins (999 = goes on to the barrier and beyond)
 "kind2": [["ggggss..."], ["..."]]              what lies from there to the barrier
}
```

Smooth along the road: no step of the wall line steeper than 1 m outwards per 4 m along (a car that slides along it must not catch), except where a barrier ends behind the next
one (then -1 between them). In game: `BuiltTrack.edges` (rules makes the reader, first thing, so that road can use it).

- **asphalt / painted**: grip 0.95 of the road, hardly any drag. **grass**: grip about 0.55, drags. **gravel**: grip about 0.5, slows hard (about 0.6 g more than rolling) but a car can always
  drive out by itself. Numbers are the rules area's to tune (`Surfaces`, same in `native/`).
- The ground there is `ground.bin` as on the off-road tracks: level with the road's edge for the first 10 m or so, then the real land. Houses, stands, big trees stand behind the barriers;
  what stands where a car can get is in `solids.json`.
- AI cars must keep to the road by themselves (`off_cost`), as on the off-road tracks.

## The three places

| Track (theme) | The place | Landmarks (spots `mark:*`) | Barriers, road, run-off | Weather, light |
| --- | --- | --- | --- | --- |
| silverstone (parkland) 5.89 km | A former bomber airfield on a flat plateau in Northamptonshire: wide grass, old runways across the infield, oak and ash woods beside it, hedgerows, fields of wheat and rape, a village and church towers far off, wind socks | `mark:wing` (the long white pit building with its sharp, folded, rising roof at the start between Club and Abbey), `mark:oldpits` (the old pit building, between Woodcote and Copse), `mark:bridge` (footbridges over the road), big stands at Copse, Becketts, Stowe, Club, Woodcote, Abbey, Village and Luffield, camp sites with thousands of tents, helicopters on the helipad, a control tower | blue-and-white and red-and-white kerbs, broad asphalt run-off with painted bands, gravel at Copse, Stowe, Club, Village; tyre barriers and catch fence behind | A breezy English July afternoon: fast white clouds, sun patches, long views |
| spielberg (styria) 4.32 km | A bowl on a hillside in the Mur valley at 680 m: the road climbs 65 m to Remus and falls back; meadows cut in stripes, spruce woods to the edge, farms with onion-domed chapels, the Seckau Alps (2,400 m, snow patches) to the north, the Zirbitzkogel to the south | `mark:sculpture` (a huge rusty steel arch, an own shape: two intertwined leaping deer or an abstract ribbon, 15-18 m high, on the meadow in the infield), `mark:pits` (the pit building with its wing-like roof and glass race control), `mark:grandstand` (the steep start stand with its curved roof), stands at Remus, Schlossgold, Rindt; the natural grass banks full of people | red-and-white kerbs with green behind, gravel at turns 1, 3, 4, 6, 9, 10; armco and tyres close by on the hill | A clear summer afternoon after a shower: crisp air, big white clouds over the Alps |
| le-mans (sarthe) 13.63 km | Half racetrack, half country road: from the pits under the footbridge down to the Esses and into pine woods, the 6 km Hunaudières road with its crash barriers, plane and oak trees close by, houses, cafés and garages behind the rails, two chicanes; the hump, Mulsanne, Indianapolis between banks of pines, Arnage, the fast curves of the south between concrete walls, the Ford chicanes | `mark:pits` (the long pit building with stands on its roof and the tower), `mark:grandstands` (the great stands opposite), `mark:footbridge` (a bridge over the road in the shape of a half tyre, plain, no name), `mark:funfair` (the big wheel, lit, and rides), `mark:village` (tents, trucks, merchants), camp sites with fires in the woods | public road: worn asphalt with a crown, white and yellow lines, triple armco 1-3 m from the edge most of the way; gravel at Mulsanne, Indianapolis, Arnage, the chicanes, Dunlop curve and Tertre Rouge; asphalt run-off at the Ford chicanes | The first evening of the 24 hours: low gold sun through the trees, long shadows, the wheel's and the stands' lights just on, a little haze; cars drive with headlights |

Data at hand (not in the repo): `/home/user/geo/<silverstone|spielberg|le-mans>/*.geojson` (Overture: building outlines, segment = public roads, land, land_use, water, infrastructure, place) and `dem.npz`
(Terrarium tiles z14; Silverstone 2 m lidar, Spielberg 10 m, Le Mans 25 m: smooth it), read by `tools/site/*.py`; `/home/user/geo/osm/*.json` (OpenStreetMap ways, WKT with tags, `t` = the place: `highway=raceway` with
corner names, `natural=shingle|sand` = gravel traps, `barrier=*`, `building=grandstand` with names); `/home/user/geo/{gb-1948,at-1969}.geojson` (centre lines, bacinger/f1-circuits, MIT).
Credits: OpenStreetMap contributors (ODbL), Overture Maps, f1-circuits (MIT), the height data's makers (Environment Agency lidar, OGL v3; Land Kärnten/data.gv.at CC BY; EU-DEM Copernicus) go into `assets/real/CREDITS.map.md`.

## The areas

Worktree `/home/user/w/<name>` on branch `r11/<name>`, started from `r11/base`; each owns its files, everyone else keeps out of them.

| Area | Owns | Task |
| --- | --- | --- |
| **map** | `tools/land/real*.py` (new), `tools/site/`, `tools/gen_tracks.gd`, `data/tracks.json`, `tools/land/{terrain,lib,make}.py`, `dump.gd`, `data/sites/<the 3>` | The three real roads as `points` with real heights, widths and `checkpoints` (**first, commit within 20 minutes**), `edges.json` (a first version with them, the real gravel and barriers next), then the land: real heights with the road cut in cleanly, `cover.png` from the real woods and fields, water, spots, `houses.json` = the real outlines within about 900 m (what they are, how high) |
| **rules** | `sim/`, `native/`, `ai/`, `modes/`, `game/`, `ui/race/`, `tools/opponents.gd`, `medals.gd`, tests of these | `edges.json` in the physics: barriers set back from the road, grip and drag of what lies between, sensors, put back, the penalty, cones none, native library the same to the last bit, the field's and training's behaviour; medals and a first opponent on each as a proof |
| **road** | `world/wild/road*`, `trackside*`, `tools/real/wild_road/`, `world/wild/land.gdshader*` only for the run-off's ground | kerbs, white lines, grid, run-off (gravel traps with raked furrows, painted asphalt, mown grass, worn strips where cars cut), barriers where `edges.wall` says (armco, tyre walls with belts, concrete, catch fence), marshal posts, brake boards, gantries, start lights, timing loops, service roads, advertising boards of invented brands; the public road of Le Mans |
| **buildings** | `tools/land/town.py`, `places*.py`, `world/wild/town*`, `village*`, `life*`, `tools/real/town/`, `tools/real/wild_places/`, their models | the landmarks of the table, stands full of people where they really are (outlines with names), pit lane life, paddock lorries and tents, camp sites, big wheel, footbridges, screens, the houses of `houses.json`, spectators, marshals, cars parked in fields |
| **nature** | `tools/land/{plants,look,far,rocks}.py`, `seen.*`, `world/wild/{plants,land}*`, `world/themes.gd`, `world.gd`, `world/real/air.gd`, `assets/real/sky/`, `assets/real/models/plants/` | woods, hedges, single trees where the map has them, fields and mown meadows, the airfield's runways; far land (the Alps from real heights!); sky, light, haze, clouds of the three |

Room in the game file: **30 MB as imported in all** (map 8, road 3, buildings 9, nature 10): reuse what is there. Budgets for a view as in docs/3d-walled.md: at most about 800 draw calls and 1.8 M triangles, shadows included.

## Everybody

As in docs/3d-walled.md ("Everybody"). The generated data is committed by **map** only; the others make it locally with `tools/land/make.py <track>` and merge `r11/map` when it has something new. Until the first map
commit, look at the old three or at coastal-gp. Finish in about 75 minutes; commit every working step; first all three places at a decent level, then the best-seen things better.
