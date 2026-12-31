# Handoff notes

Status notes for whoever (person or AI agent) picks this project up next.
Read this first, then [README.md](README.md) for how the game works and how to run everything.
The history of versions 1-5 (the browser game) is in [web/HANDOFF.md](web/HANDOFF.md).

_Last updated: 2026-12-31 (v8.4.0: release 3 of the 3D redesign, the last: Silverstone, Spielberg and Le Mans on their real roads in real land, with
real run-off instead of walls; see [The 3D redesign](#the-3d-redesign-v800-on). All 23 tracks and nine cars have the new look; nothing else is asked for.
v8.3.0: release 2b, the 8 invented tracks with walls all the way on new roads in real land.
v8.2.0: release 2a, the 11 tracks with loose ground on new roads in real land, with the off-road rules.
v8.1.0: release 1, all nine cars with new bodies, cockpits, three cameras and new upgrade pieces, and the new Monaco.
v8.0.0: a sample on a branch, Monaco and the Racer.
v7.6.0: more settings for an AI's training; see [Training controls](#training-controls-v760).
v7.5.0: round 11, item 4 of 4, the last: an AI that brakes instead of leaning on the walls: walls cost
points in the training, a 20th sense, the braking margin (`Sensors.speed_plan`, sensor version 4, FleetSim 8), and the 108
opponents on the 12 tracks with walls trained again (`tools/opponents.gd --tune`); see
[An AI that brakes](#an-ai-that-brakes-v750).
Older versions, newest first:
v7.4.0: round 11, item 3 of 4: the newer upgrade parts on the car's model, a piece for each of the
eleven parts on all nine cars (`world/car_parts.gd`); see [Round 11](#round-11-presets-garage-parts-a-braking-ai-v730-on);
v7.3.0: round 11, item 2 of 4: presets, up to three set-ups (tyres and wing) a car keeps by
name (`SaveData.get_presets` / `set_preset` / `put_setup`, `ui/preset_screen.gd`, `ui/kit/slots.gd`);
v7.2.0: the UI redesign, step 3 of 3, the last: an AI's training, `ui/pages/train_page.gd` and
`ui/pages/train_run_page.gd`; see [An AI's training](#an-ais-training-v720). It replaced `train_dashboard`, `car_chip`,
`check_toggle`, `pad_ring` and `train_fitness_chart`, which the older sections below still name;
v7.1.0: the UI redesign, step 2 of 3: the race display, a pause menu on Esc in every race and
the results, all in `ui/race/`; see [The UI redesign](#the-ui-redesign-v700-on). It replaced `finish_panel`, `result_row`,
`cup_table`, `rev_bar`, `nitro_gauge` and `medal_dot` and moved `race_hud`, `race_minimap` and `timing_tower` there; the
older sections below still name them where they were;
v7.0.0: the UI redesign, step 1 of 3: the whole menu built again on one set of parts, `ui/kit/`
and `ui/pages/`. It replaced `race_screen`, `car_screen`, `garage_screen`,
`cup_screen`, `cup_cabinet`, `records_screen`, `settings_screen`, `controls_screen`, `dialog_screen`, `track_tile`, `car_card`,
`part_chip` and `volume_bar`, which the older sections below still name;
v6.43.0: round 10, item 2 of 2, the last: the garage (`ui/garage_screen.gd` `GarageScreen`, a
DialogScreen after the car page in the menu's children, so it draws over it): the picked car on a turntable
(`ui/car_stand.gd` `CarStand`: a CarModel with its levels and looks in a SubViewport with its own world), the looks
buttons and the eleven part chips, both the car page's own controls reparented into it, each chip on a row with its
key and a line from `GarageScreen.part_line` (the next level, now, what a shut part needs, the arrow trial); opened by
U or the Garage button on the menu and on the car page (`CarScreen.garage_asked`, `MainMenu.show_garage`); the car page
shows an upgrades line instead of the chips; v6.42.0: round 10, item 1 of 2: the race page (`ui/race_screen.gd` `RaceScreen`, a DialogScreen
over the menu like the car page): a click on the selected track, Enter or the side panel's RACE button opens it; four
cards (Time trial with the ghost option, Race the AI, Race the field, Watch the AI) and the AI driver row, all the
menu's own controls reparented into it (`add_card`, `add_ai`); 1-4, arrows, Enter, Esc; the car page opens over it and
its Back returns to it; v6.41.0: round 9, item 7 of 8: looks per car (`sim/looks.gd` `Looks`): 14 paints, five
liveries drawn by the car shader inside the body's box (`livery`, `body_box`, `trim` uniforms; `CarBuild.body_box`)
and on the card's silhouette (`UiWidgets.livery_shapes`), and an underglow (a Decal and an OmniLight3D under the car);
kept in `career.looks {car: {paint?, livery?, glow?}}` (`SaveData.get_looks` / `set_look`), the car page's Looks row
(P, V, G; Shift or a right click back), looks only; v6.40.0: round 9, item 6 of 8: the nitro tune, an eleventh part (`PARTS[10]`, id
`nitrotune`, five levels of +12 % nitro push: `nitroForce` and `nitroPower`, opens at nitro 5, fitted with the trial
like the supercharger; key - on the car page); v6.39.0: round 9, item 5 of 8: tyre compounds (`sim/tyres.gd` `Tyres`): Soft, Medium
(stock), Hard or Rally per car and track (`setups.compound`, the car page's Tyres row, T / Shift+T), free; grip on
asphalt and loose ground by compound (`Tyres.fit`), wear by distance in races (`Car.fit_tyres`, `Car.tyre_grip`;
never in training or FleetSim), the race screen's tyre note; v6.38.0: round 9, item 4 of 8: the wing, a tenth part (`PARTS[9]`, id `wing`, five levels
of downforce worth 5 % of the car's weight at 180 km/h with 2 % more drag each, open from the start, bought with no
trial; key 0 on the car page) and the first per-car, per-track setup: the car page's Wing row (F / Shift+F) sets how
many of the bought levels the car uses on the race's track (`SaveData.get_setup` / `set_setup`, `career.setups`,
`Upgrades.with_setup` / `race_levels`); v6.37.0: round 9, item 3 of 8 (item 2, the gearbox, skipped by the owner): the suspension,
a ninth part (`PARTS[8]`, id `suspension`, five levels of -6 % nose dive (new CarSpec field `brake_dive`, also in
native FleetSim) and softer landings, open from the start, bought with no trial; the maxed Drifter's and Dune's landing
spins are gone); v6.36.0: round 9, item 1 of 8: the brakes, an eighth part (`PARTS[7]`, id `brakes`, five
levels of +8 % brake force, open from the start, bought with no trial, priced by its own `share` list); v6.35.0: round 8, item 2 of 2, the last: the aero tune, a seventh part (`PARTS[6]`, id
`aero`, five levels of -6 % drag with the top gear longer by the cube root, opens at weight 5), the same trial;
v6.34.0: round 8, item 1 of 2: the supercharger, a sixth upgrade part (`sim/upgrades.gd`
`PARTS[5]`, id `supercharger`, five levels of +6 % power on top of the engine, opens at engine 5: `needs`), fitted
through a trial of arrows (`sim/tune_trial.gd` `TuneTrial`, `ui/trial_screen.gd` `TrialScreen`, `GameApp.start_trial` /
`trial_done`); a miss pays half back (`Economy.buy_upgrade(car, part, fitted = false)`);
v6.33.0: round 7, item 4 of 4, the last: Le Mans as track 23 (laid out by hand in
`tools/gen_tracks.gd`, theme `sarthe`, 13.63 km, one lap) and endurance races: Race the field on a circuit with a race
length of 10 / 20 / 30 / 40 laps, ten cars (`Field.ENDURANCE_AI`), the chequered flag (`RaceState.flag`,
`FieldRace.endurance`), a pause on Esc, pay by place (`Economy` `endu-` ids); no records or medals from them;
v6.32.0: round 7, item 3 of 4: top-10 lists of laps and sectors per track (`sim/top_lists.gd`,
`SaveData.get_tops` / `submit_tops`, save section `tops`), each place paying career points 25-18-15-12-10-8-6-4-2-1; the
Records screen shows a track's four lists;
v6.31.0: round 7, item 2 of 4: your nitro back in Race the AI (`PlayMode.nitro_on` always
true there; the AI ghost's tank stays empty, no refill); field races and cups stay without;
v6.30.0: round 7, item 1 of 4: $1 per ms under the author time, once per track and car
(`Economy.under_ms`, reward id `under-<ms>`), and $1 per 100 points of every run's score (`Economy.score_money`);
v6.29.0: round 6, item 3 of 3, the last: a ninth car, the Sarthe, a Le Mans prototype
(`sim/cars.gd`, `world/car_shapes.gd`, `audio/engine_voice.gd`), $50,000, with medal times, upgrades, AI opponents and a
field driver; the car page three cards to a row;
v6.28.0: round 6, item 2 of 3: three real grand-prix circuits as tracks 20-22, Monaco,
Silverstone and Spielberg (the Red Bull Ring, named by its town), traced from bacinger/f1-circuits (MIT, `data/CREDITS.md`)
into turtle programs in `tools/gen_tracks.gd`; two laps each (`laps` in a design); three themes (`riviera` with a
`town` of houses, `world/shaders/town.gdshader`; `parkland`; `styria`); the Grand Prix Cup; medal times and AI opponents;
v6.27.0: round 6, item 1 of 3: no barriers on the 11 tracks with loose ground: cones
(`sim/cones.gd`, 0.5 s each) and a gravel-trap run-off (`sim/car.gd` `VERGE_*`), the medal times and those tracks' AI
networks redone; checkpoint gates and the CP counter gone, minimap top left, timing tower top right;
v6.26.0: round 5, item 9 of 9, the last: a minimap with three sectors on the race screen
(`sim/sectors.gd`, `ui/race_minimap.gd`) and a Sector records screen on the menu (`ui/records_screen.gd`, R) with the
fastest time of every sector of every track, the car and its upgrades (`SaveData.get_sectors` / `submit_sectors`);
v6.25.0: round 5, item 8 of 9: faster, closer AI opponents: every level a step faster
(`sim/opponents.gd` `LEVELS`), the AI's cars with every part at upgrade level 3 (`Opponents.UPGRADES`, `Opponents.spec`),
all 152 networks trained on in those cars (`tools/opponents.gd --tune`), a closer field (`sim/field.gd` `PACE`) and two
more drivers (the Apex and the Quadra);
v6.24.0: round 5, item 7 of 9: an eighth car, the Quadra, a boxy 1980s rally coupe with
all-wheel drive and a five-cylinder turbo (`sim/cars.gd`, `world/car_shapes.gd`, `audio/engine_voice.gd`), with its
medal times, upgrades and AI opponents;
v6.23.0: round 5, item 6 of 9: four rally stages on four new road surfaces, gravel, sand,
ice and mud (`sim/surfaces.gd`, `tools/gen_tracks.gd`, `world/shaders/road_surface.gdshader`, `world/textures.gd`), a
Rally Cup, and a fix for a not-a-number fault in the physics (braking on loose ground with no load on the front axle);
v6.22.0: round 5, item 5 of 9: a seventh car, the Apex formula car (`sim/cars.gd`,
`world/car_shapes.gd`); v6.21.0: round 5, item 4: the weight upgrade, a fifth part (`sim/upgrades.gd`);
v6.20.0: round 5, item 3 of 8: the F1-style leaderboard: a timing tower on the HUD
(`ui/timing_tower.gd`) and results / standings tables as rows (`ui/result_row.gd`);
v6.19.0: round 5, item 2 of 8: the car page (`ui/car_screen.gd`): track and race first, the
car last, and before every race of a cup; a tidier Home;
v6.18.0: round 5, item 1 of 8: Settings has a **Reset all progress** button (asks twice, then
`SaveData.reset_everything`), and a terminal command that asks first takes `yes` as the answer;
v6.17.0: round 4, item C, the last: the terminal's `reset everything` puts the game back to
a fresh install (career, records, ghosts, scores, medals, trophies, AI networks), keeps the settings, and writes a
backup of the save next to it first; v6.16.0: round 4, item B: upgrades to level 10: seven more levels per part, each adding
less (level 10 = 6.5 steps) and costing more (levels 8-10 a late-career goal), ten pips on the car picker; v6.15.0: round 4, item A: the trained AI uses nitro (a tank input and a nitro output,
sensor version 3, FleetSim "trackrush-native 5", the tank refilled by clean checkpoints and laps), older networks widened
with zero weights; no nitro for anyone in races against AI cars (Race the AI, Race the field, cups), the HUD and menu say
so; v6.14.0: round 3, item 2: championships: five cups of three tracks raced back to back
against the same five AI drivers at a picked level, 10-8-6-5-4-3 points, standings between the races that set the next
grid, a trophy moment on the podium with gold, silver and bronze trophies, a cup payout by final place, a trophy cabinet
on the menu's Cups button, a cup in progress kept in the save file; v6.13.0: round 3, item 1: Race the field: you against five AI drivers on a two-wide starting
grid with solid cars (deterministic capsule contacts, only in this mode), a light traffic layer and a watchdog for the
AI, the place and standings on the HUD, the finishing order on the finish panel, a podium, pay by place; v6.12.0: round 2, item 3 of 3: sound and music: every car's engine synthesized live from the
sim's rpm, throttle, load, gear and nitro (six characters), tyres, gravel, snow, wind, walls, landings, nitro, the
race's cues, the menus' clicks and the shop's cash, four synthesized music loops, Master / Music / Effects / Engines
volumes and a background mute in Settings; v6.11.0: round 2, item 2 of 3: car upgrades: engine, tyres, nitro and loose grip, three
levels each, bought on the car picker, shown on the stat bars and the model; medal times and AI opponents stay stock;
v6.10.0: round 2, item 1 of 3: dirt and snow polish: mud and snow on the screen instead of
the camera rumble, richer dirt and snow textures, ragged surface changes, dirty and slidier barriers, better brakes on
loose ground; v6.9.0: feature 9 of 9, the last of the first round: a faster bronze medal, 1.3 × the author time instead of
1.5 ×; v6.8.0: feature 8, the tracks open one at a time: a bronze or better on a track opens the next; v6.7.0: feature 7, a terminal in Settings and on the `` ` `` key for money, points, cars
and unlocks; v6.6.0: feature 6, the tightest corners of five old tracks made more forgiving; v6.5.0: feature 5, money and career points from medals and AI opponents, a car shop; v6.4.0: feature 4, three new
tracks on three new themes; v6.3.0: feature 3, road surfaces: dirt and packed snow; v6.2.0: feature 2, AI training
with every car; v6.1.0: feature 1, two more cars and detailed car models with a moving driver; v6.0.0 was the port
from the browser to the Godot 4.7 engine)._

## The 3D redesign (v8.0.0 on)

Asked 2026-12-27: realistic cars, tracks and towns from the ground up. The brief every part was built to, with the budgets, the
contracts and who owns which file, is [docs/3d-redesign.md](docs/3d-redesign.md). The owner's decisions:

- **Look** realistic; own models (Blender scripts, numpy) and CC0 photographs. Mid-range PC (RTX 3060 class) for High; Low light; a new Ultra.
- **Real tracks**: true heights, real building outlines, landmarks. **Invented tracks**: the roads are reshaped too, "same idea, better road".
- **Off-road** (step 2): about 60 m of open land without a wall, further out the car is put back on the road. A red `+` number beside the time
  counts up while the whole car is off the road (1.0 s a second, the first 0.3 s free, jumps don't count). Cones cost nothing and stand only at
  sharp corners. Barriers on the asphalt parts. All loose ground grips better (dirt 70 to 85 % of asphalt, the others in step). Big trees,
  rocks and houses are solid, the first 10 m beside the road are clear.
- **Cars**: new bodies for all nine; names, handling, prices and upgrades stay. Cockpit and bonnet cameras. **Life** everywhere, weather as a look.
- Changed tracks start fresh and pay again; money, cars and open tracks stay. Download up to about 400 MB.
- **Order since 2026-12-29**: the sample (v8.0.0, done); **release 1, the cars** (v8.1.0, done; the new Monaco goes with it); **release 2a**, the 11
  tracks with loose ground reshaped, with the off-road rules above, life and weather there (v8.2.0, done); **release 2b**, the other 8 invented tracks ("same
  idea, better road"; v8.3.0, done); **release 3**, Silverstone, Spielberg, Le Mans (v8.4.0, done). Each went to `main` with a Windows zip. The owner's words (2026-12-29): "do not ask
  for permission or stop to ask if i have enough usage anymore moving forward", so go straight on from one to the next.

What is there (step 1): a track whose definition has `site` is built by `world/real/real_track.gd` in layers (`land road trackside city
landmarks plants life`, each a script with `build` and, if it needs one, `apply_quality`) from `data/sites/<id>/`; `world/real/air.gd` makes its
light, haze, weather, tunnel and reflections. Everything that made the data and models is in `tools/site/` and `tools/real/<area>/`, their sources in
`assets/real/CREDITS.<area>.md` (the settings' About page and the zip's CREDITS.txt show them). The Racer is `assets/real/cars/racer.res`, made by
`tools/real/car/` (README there); `CarModel` uses such a file where a car has one. `tests/visual/real_shots.gd` takes pictures from named places.

- **Load at High** (camera and shadows): 1.5 to 2.9 M triangles and 650 to 1,430 draw calls from the chase camera, 3.2 M sideways at the hairpin.
  No graphics card here: the frame rate on a real one is the owner's to tell.
- **Closing** goes through `game/leave.gd`: Godot 4.7.2 can hang while it closes with shaders still in its queue; every picture and e2e script uses it too.
- **Saves**: `SaveData._start_fresh` puts what a rebuilt track (`Tracks.rebuilt`) had paid into `career.paid_before`, once, after a copy of the file.
- **Starting a race while its track is still being built** (a click right after picking Monaco) used to freeze the game: the main thread waited for the
  builder, which waited for the renderer. `GameApp._finish_build_task` keeps answering the renderer (`RenderingServer.force_sync`) until it is done.
  (v8.2.0) That was not all: on a worker thread `load()` of a shader with an `#include` comes back only after the main loop has gone round, so it still froze
  on tracks whose first look that was. `GameApp._hold_shaders` loads every shader under `world/` at the start (10 ms) and keeps them.
- **The tunnel's reflections** need about 150 drawn frames after they come in sight: pictures taken sooner show a blue road.
- Known to be weak: heights of most houses are estimated; Low still draws about 520,000 triangles at the Casino; nobody walks; the ghost Racer shows
  some of its inside; rain does not wet the road yet.

### Release 1, the cars (v8.1.0)

- **How a car is made**: [docs/3d-cars.md](docs/3d-cars.md) (the plan every car was built to, with its mounts) and `tools/real/car/README.md`. A car is the
  scripts `tools/real/car/<id>*.py` -> `car.bin` -> `pack_car.gd` -> `assets/real/cars/<id>.res`; `CarReal.has` looks for that file. Kestrel and Dune are packed
  with `marks=1`. About 145,000 triangles close up, 9,700 from about 15 m, 4,500 from about 30 m, 32,000 or fewer at Low.
- **Far levels** (`bake.py` `far`, `coarse`): simplifying a whole car at once made its wheels, lamps and wings vanish from 30 m. Now the big skins are cut again
  coarsely, the wheels are simple ones of their own and every other part is thinned by itself; `pack_car.gd` takes them with `"small": true`.
- **Cameras** (`world/car_views.gd`, `ChaseCamera`): V / LB, or Settings, Camera. The cockpit camera follows the body with a calm neck and looks a little into the
  corner. A blower on the bonnet has the bonnet camera before it (`CarParts.blower_front`).
- **Upgrade pieces** (`world/car_parts.gd`): made by `tools/real/car/upgrades.py`; `fit_upgrades.gd` measures where they sit on every body: **run it again after any change
  to a car's body or mounts**, else the world tests say which piece floats. The purple springs are gone: dark coil springs inside the arches.
- **Known to be weak**: panel gaps look dotted from afar; springs on the closed cars can hardly be seen; the gear levers of the Quadra and the Drifter are hidden; the mirrors
  show the sky, not the cars behind; nothing in the settings turns `ChaseCamera.reduce_motion` on.
- **Checked**: menu, ui, race_ui, world, game and ai tests; in the real game every car to the finish on Rookie Oval, a grid race, a cup race, an endurance race, every upgrade
  bought and driven, the economy, the unlocking, the terminal, the settings, the cones, the cameras on Monaco with the Thunder; pictures of each car stock and with every
  piece from outside, the cockpit and the bonnet, and from 15 and 30 m. Not checked: the .exe on Windows, the frame rate on a graphics card.

### Release 2a, off the road: the physics and the rules (v8.2.0)

The land itself (roads, heights, looks) is in [docs/3d-offroad.md](docs/3d-offroad.md). What the cars do on it, in `sim/` and, bit for bit the same, in `native/` (version 10):

- **How far** (`TrackBuilder._build_runoff`): `track.runoff[2 i + side]` is how far a car can go at sample i, up to RUNOFF 60 m, at most half way to another part of
  the road less a metre and never past the middle of a bend, so the nearest sample is one place only and `locate` cannot jump. A move that would skip more than
  CUT_MAX 25 samples counts as having left.
- **The ground** beyond the edge is `track.land` (`Land.height`, `slope`), blended in over the shoulder; the height, pitch, roll and gravity along it come from there
  (`Car._attitude`). It takes off over a crest there too (LAND_LIFT, LAND_LOSS, LAND_CRASH). A track with open edges but no land (test roads) stays flat.
- **Put back** (`Car._beside_the_road`): beyond the limit, or behind a barrier (FENCE_BEHIND, unless it flies over, FENCE_OVER), the step ends with the car on the road where
  it left it, along it, at BACK_V 8 m/s: `car.put_back` for that step, `car.put_backs` counts. Everything that follows a car (camera, ghosts' recorder, sound, HUD) looks at `put_back`.
  A player who stands against a tree or a slope out there for 2 s with the pedal down is put back too (`PlayMode._stuck_outside` sets `car.give_up`).
- **Drag and grip out there**: VERGE_ROLL 13 x the rolling resistance (.17 g), VERGE_GRIP .8 of the loose surface beside it.
- **Barriers**: collisions on these tracks use `track.fence_grid` near `track.fence_near`; the AI's sensors and raycasts keep the road's edges (`track.grid`). Their ends open
  over FENCE_LEAD 24 m (16 m stopped a car that came along the edge). **Solids**: `Collision.collide_solids(land, ...)` for the two circles of the car, by the same wall contact; `hit_solid`.
- **The clock** (`RaceState.off`, `penalty`, `penalties`; OFF_RATE 1, OFF_FREE .3): `penalty` is in `time`, splits and finish. Records and ghosts keep it as `pen` (a ghost is
  shorter than its time by it), field boards and results have `pen`. The style score (`counts.off`, `counts.backs`) loses the combo and the clean lap as at a wall, no points.
- **Cones** (`sim/cones.gd`): SHARP 60 m or TURN 50 degrees in 40 m, on the inside, FEW 3 to MANY 5, sharp pieces within JOIN 30 m are one corner; none at a barrier. They cost nothing.
- **Grips**: `Surfaces.DEFS` and the cars' `dirtGrip`, `snowGrip`: most cars lost half of their gap to asphalt on dirt and a third on snow; Vortex, Apex and Sarthe a third and a quarter:
  with half of it the Apex and the Sarthe, with their wings, beat the Dune and the Quadra on every stage. `brake` went down to 1.05 (ice 1.08), else every car stopped shorter on dirt than on asphalt.
  The loose grip upgrade closes 10 % a level of the gap. Asphalt is bit for bit as in v8.1.0: the opponents and medals of the 12 all-asphalt tracks stay.
- **Training**: `off_cost` (what a second off the road costs, 1), "crash" also ends a run at a tree and at being put back. A network's old score doesn't count on open tracks (no `offCost` in its settings).
- **Tests**: `tests/test_offroad.gd` (finds its places on whatever road and land there is), `_app_offroad` in `tests/test_game.gd`, e2e `scenario=offroad`. Checks with numbers of the old
  roads drive on `tests/fixtures/roads_v81.json` (`v81()` in `tests/test_sim.gd`).
- **After any change to the roads or the land** of the 11 tracks: `tools/medals.gd -- --update --tracks=...` (about 25 min for all, three threads), then `tools/opponents.gd -- --train`, the levels. Until then
  the tests that count medals and opponents fail. A first `--train` on the first new roads beat the gold time on all 11 with the Racer in 80 generations (40 to 90 s a track).
- **Known to be weak**: a barrier touched at more than about 20 degrees stops a car as it does on the walled tracks; in dense woods (Pine Ridge, Monsoon Trail) a tree ends most trips
  long before the limit; the Dune gains nothing on dirt from the loose grip upgrade (it already keeps 99 %).

### Release 2a, the land of the 11 tracks (v8.2.0)

- **Data**: `data/sites/<id>/`, made by `/opt/bpyenv/bin/python tools/land/make.py <track>` (30-60 s each; needs numpy, scipy, Pillow, a C++ compiler for `seen.cpp`); the format is in
  docs/3d-offroad.md. **The heights and solids are part of the physics**: a new `ground.bin` or `solids.json` changes the track's signature, so medals and opponents of that track are due again.
- **Layers** `world/wild/*.gd` (land, road, trackside, village, plants, life), chosen by `RealTrack.layers`. A layer may add a Callable to `node.touchers` (called with every car's place each
  step: bushes, signs and fences give way) and to `node.resetters` (a restart).
- **What a view costs** (`tests/visual/frame_cost.gd -- track=<id> at=<metres> hide=<layers>`, software-drawn, only good for comparing): the forests cost five times Monaco at first, nearly all
  of it in the **sun's shadows**, not in the camera pass. What helped: `tools/land/seen.py` leaves out trees and bushes that show less than a tenth of themselves from anywhere on the road (all
  within 66 m stay), a cheap path in the leaf shaders for the shadow pass (`IN_SHADOW_PASS`), simple shapes as casters. Now a dense view costs about twice Monaco's.
- **Haze and leaves**: leaves with `alpha_to_coverage` are drawn in the transparent pass, after the haze veil, unless their render priority is lower. `Air._leaves_first` sets it for everything with such
  a material when the world is built; new leaf materials added later need `render_priority = RENDER_PRIORITY_MIN` themselves. Without it far woods stand dark before the haze.
- **Headlights**: the beam is a projector picture (`tools/real/headlight.py`); Godot shows a projector only on a light with shadows on, so they are on with `shadow_caster_mask = 0`.
- **Tests that build these worlds** can hang or abort when they end: `tests/run_tests.gd` leaves through `game/leave.gd`.
- **README tables**: `tools/readme_tables.gd` writes the author times, the track list and the shares of the surfaces. Run it after medals or roads change.
- **Opponents**: one `--train` pass (80 generations; 4 processes, `--share=k/4 --threads=1`, 1 h 50 min in all), then `--missing` for the levels, no `--tune` yet: every network beats the author time
  (by 0.5 to 22 %). `--tune` may make the Elite level a little faster still.
- **Known to be weak**: no graphics card here, so the frame rate is the owner's to tell; sheep, people and boats are simple up close; Pine Ridge and Forest Rally are the heaviest views.

### Release 2b, the 8 walled tracks (v8.3.0)

The plan and who built what: [docs/3d-walled.md](docs/3d-walled.md). Everything of release 2a's land holds here too (data by `tools/land/make.py`, layers `world/wild/`), and:

- **Walls**: `t.open_edges` is false, `t.land` is null: the car hits the road's edge as before, nothing beside the road is part of the physics. So only the road (`data/tracks.json`)
  makes medals and opponents due again; the look can change freely. `t.fences` runs along both sides the whole way, for the look (`world/wild/road_race.gd`, `trackside_race.gd`).
- **New in the kit**: the sea (`land_sea.gd`, `site.json` `water` kind "sea"), towns (`world/wild/town*.gd`, data `town.json` / `city.bin` by `tools/land/town.py`: stands, pits, the night city with its
  traffic and train, harbour, pier, funfair), fields in rows (`tools/land/fields.py`, class "crop" in `plants.gd`), bridges, a tunnel and stunt ramps (`road_works.gd`).
- **Trees in a sunset's shadow maps**: counts of calls and triangles don't show what is drawn on top of each other. `tests/visual/frame_cost.gd` (pictures timed beside Monaco's)
  found Banked Speedway (sun at 5 degrees) at twice Monaco's dearest view: every wood on the sun's side lay in each of the four shadow maps, one tree behind the other. `plants_far.gdshader`
  now draws in a map only trees whose shadow can reach its piece of ground (at most 100 m further): 8.2 to 2.5 s here at 30 m, 7.7 to 4.5 s at 800 m (Monaco 840 m: 4.3 s), the same picture.
- **What a view costs**: `tests/visual/what_costs.gd -- track=<id> at=<m,m> by=calls` says in seconds, without drawing, which parts are in sight and in the sun's shadow maps. Draw calls went down by
  `world/wild/shade.gd`: what stands still throws its shadow as one plain mesh a patch, whatever its kind. `village_kit.gd` `many(..., shades)` gathers houses by their simple shapes and small things
  (up to PLAIN triangles) as they are; roads throw shadows only at ramps.
- **The download**: the menu's pictures are packed lossily (`compress/mode=1` in their `.import`), Monaco's leaf normals are half as large, `tools/pack_ground.gd` packs the heights in the
  release's copy of the project (`Land.read_heights` reads both forms, bit for bit the same; the files in git stay plain numbers) and `tools/release.sh` zips with 7-Zip where it is there.
  All that took 22 MB off, so that the zip is 383 MB (8.2.0: 355).
- **Opponents**: `--train` (80 generations) for all 72, `--tune` for those that leaned on walls, then the levels. Elite is 3 to 11 % under the author time. Eight levels of six pairs still stood 0.9 to 1.1 s
  against a wall; `--tune --walls-cost=4 --patience=60 --tune-gens=200 --from=<copy>` for those six (12 to 43 minutes each) and `--missing` cured it: 30 of 30 races without touching one.
- **Menu pictures**: `tools/photos.gd` SHOTS; `try=8 quality=low` shows eight places of a track to pick from. `docs/screenshots/<track>.jpg` are the same shots at 1280x720.
- **Known to be weak**: no graphics card here, so the frame rate is the owner's to tell. A view costs 330 to 970 draw calls and 0.7 to 1.75 million triangles, the sun's shadows
  included (the most calls at Technical Trial 1300 m and Seaside Stunts 800 m, the most triangles at Grand Marathon 200 m); graphics memory about 350 MB a track, given back when it is left.
- **Checked**: all unit tests (`AI_ONLY=<part,part>` runs only some of the AI's, `SIM_PART=k/n` and `GAME_ONLY=` were there already), the real game's scenarios at 640x360 on Low, the exported game itself.
  Each window of the real game takes 6 to 7 GB of memory where there is no graphics card: not more than two at a time here.

### Release 3, the real circuits (v8.4.0)

The plan and who built what: [docs/3d-circuits.md](docs/3d-circuits.md). Silverstone, Spielberg and Le Mans; Monaco came with v8.0.0 and keeps its walls.

- **The course** (`data/sites/<id>/road.json`): `tools/site/extract.py` (trims the big map files to `tools/site/raw/`, which is in git), `tools/site/circuits.py` (centre line, width, heights,
  checkpoints), then `tools/gen_tracks.gd`. Metres from the origin in road.json, x east, z south, y above the sea minus `zero` (130, 660, 40).
- **The land**: `tools/land/make.py <track>` as for the others, with `real.py` (heights, woods, fields, water, the real outlines) and `real_edges.py` (edges.json); `town_real.py` puts the stands, pits, camps,
  car parks and landmarks on their outlines (`built.bin`, drawn by `world/wild/town_built.gd`). About 1 minute each, Le Mans 3.
- **Run-off** (`sim/track_edges.gd`, `BuiltTrack.edges`, format in the brief): kerb, first ground, second ground and where the barrier stands, every 4 m on both sides. `t.open_edges` is true and
  `t.edges` is not null there: neither the walls of the walled tracks nor the open land of the off-road ones. The rules off the road are v8.2's (the red penalty, put back where no barrier stands within 60 m).
  The same in `native/` (library version 11), bit for bit: `tests/test_circuits.gd`.
- **ground.bin, edges.json and solids.json are part of the track's signature.** Making the land again can move a stone or a log and so ask for new medals and opponents. A change of looks alone can be made in the
  data by hand: the larches of Spielberg were toned green in `plants.json` that way (`plants.py` has the same change).
- **Medals**: `tools/medals.gd -- --update --tracks=silverstone,spielberg,le-mans` takes about 27 min with 4 threads.
- **Opponents**: `--train` for the 27 pairs, all under the author time at once. Three at Spielberg (apex, quadra, sarthe) then ran into the gravel at the slower levels' speeds, so `--tune --walls-cost=4
  --patience=60 --tune-gens=160` for that track (about 45 minutes a car in one process) and `--missing`: every level within 2 % of its target. Beside gravel the braking margin plans with 9 % less speed than beside a wall.
- **What a view costs**: Silverstone 5800 m 762 draw calls and 1.49 million triangles with the sun's shadows, Le Mans 800 m 709 and 1.2 million, Spielberg 480 m 543 and 0.82 million (before the crowd's cars, tents and
  lorries got a plain shadow under them instead of one in the shadow map: 818 and 2.3 million at Silverstone); about 350 MB of graphics memory a circuit.
- **No brands**: no sponsors, teams, makers or events; the bridge at Le Mans is half a tyre without a name, Spielberg's sculpture is an own shape.
- **Checked**: every unit test file; in the real game (software drawing, Low) the time trial on all three (the medal autopilot's time to the last step, the ghost, the results), e2e `scenario=runoff` (over the
  kerb, through the run-off into the barrier, Enter, on to the end: the red seconds and the results), a race against five AI cars at Spielberg, the money and shop run; the time trials once more with the exported pack.
  Not seen: a frame rate on a real graphics card.

## Status: v7.6.0, the training controls done (see [Training controls](#training-controls-v760)); round 11 done (the MIT licence; presets; the newer upgrade parts on the car; an AI that brakes) (see [Round 11](#round-11-presets-garage-parts-a-braking-ai-v730-on)); the UI redesign done (the menus; the race display, a pause menu and the results; an AI's training) (see [The UI redesign](#the-ui-redesign-v700-on)); round 10 done (the race page; the garage with a turning car) (see [Round 10](#round-10-the-race-page-and-the-garage-v6420-on)); round 9 items 1, 3, 4, 5, 6 and 7 of 8 done (the brakes; the suspension; the wing; the tyre compounds; the nitro tune; the looks; item 2, the gearbox, skipped by the owner; item 8, the presets, came with v7.3.0) (see [Round 9](#round-9-eight-upgrade-ideas-v6360-on)); round 8 done (the supercharger with its trial of arrows; the aero tune); round 7 done (money for the author margin and the score; nitro back in Race the AI; top-10 laps and sectors with points; Le Mans and 10-car endurance races); round 6 done (cones and run-off instead of barriers on loose tracks, the HUD moves; Monaco, Silverstone and Spielberg; the Sarthe, a Le Mans prototype); round 5 done (all 9: the Reset button, the car page and tidier menu, the F1-style leaderboard, the weight upgrade, the Apex formula car, four rally stages, the Quadra rally car that the owner added on 2026-11-13, faster and closer AI opponents, the minimap with sectors and the sector records); round 4 done (AI nitro, upgrades to 10, reset everything); round 3 items 1-2 done (Race the field, championships); round 2 done (dirt and snow polish, car upgrades, sound and music); before them all nine features of round 1 (two more cars and detailed models; AI training with every car; dirt and snow; three new tracks; money, points and AI opponents; more forgiving corners; a terminal; tracks that open one at a time; a faster bronze)

Round 11 (asked on 2026-12-26): the MIT licence (done), presets (v7.3.0, done), the newer upgrade parts on the garage's car
(v7.4.0, done), an AI that brakes instead of leaning on the walls (v7.5.0, done): see [Round 11](#round-11-presets-garage-parts-a-braking-ai-v730-on).

The UI redesign (asked on 2026-12-21): the menus (v7.0.0, done), the race display with a pause menu and the results
(v7.1.0, done), an AI's training (v7.2.0, done): see [The UI redesign](#the-ui-redesign-v700-on).

Round 10 (asked on 2026-12-01): the race page (v6.42.0, done) and a garage window for the upgrades and looks with a turning car (v6.43.0, done): see [Round 10](#round-10-the-race-page-and-the-garage-v6420-on).

Round 9 (asked on 2026-11-20): eight upgrade ideas, one release each (v6.36.0 to v6.41.0, the gearbox skipped, the presets in v7.3.0): see [Round 9](#round-9-eight-upgrade-ideas-v6360-on).

Round 8 (asked on 2026-11-20): the supercharger with a trial (v6.34.0, done) and the aero tune (v6.35.0, done): see [Round 8](#round-8-supercharger-and-aero-tune-v6340-on).

Round 5 (asked on 2026-11-12, eight items, built one at a time and pushed after each): see
[Round 5](#round-5-nine-items-v6180-on) for the list, the order, the defaults chosen and what is done.
Round 4 (asked on 2026-11-10): A. **the AI uses nitro, none in races against the AI (v6.15.0, done)**, B. **upgrades
to level 10 (v6.16.0, done)**, C. **a `reset everything` command (v6.17.0, done)**. See [Round 4](#round-4-ai-nitro-upgrades-to-level-10-reset-everything-v6150-v6170).
Round 3, item 2: **Championships (v6.14.0, done)**. See [Round 3, item 2](#round-3-item-2-championships-v6140) and
[How v6.14.0 was verified](#how-v6140-championships-was-verified).
Round 3, item 1: **Race the field (v6.13.0, done)**. See [Round 3](#round-3-race-the-field-v6130) and
[How v6.13.0 was verified](#how-v6130-race-the-field-was-verified).
Round 2 (asked on 2026-11-04, built one at a time in this order): 1. **dirt and snow polish (v6.10.0, done)**,
2. **car upgrades (v6.11.0, done)**, 3. **sound and music (v6.12.0, done)**. See [Round 2](#round-2-the-owners-three-new-items).

The owner (on Windows, not a programmer by trade) asked to "port it to an engine", and listed nine new features
for after the port (see [Next](#next-the-owners-nine-features)). v6.0.0 was the port: the Godot game does
everything the browser game v5.0.0 does, plays the same and looks at least as good. v6.1.0 adds feature 1: the
**Dune** (a soft, forgiving buggy) and the **Vortex** (a light, twitchy hypercar), and new models for all six cars
with spinning and steering wheels, suspension, head and brake lights, body detail and a driver who steers, looks
into corners, leans and pumps a fist at the finish. The Racer is unchanged bit for bit, so old records, ghosts and
networks still count. v6.2.0 adds feature 2: the AI trains with any of the six cars (a car choice on the training
screen, FleetSim and the GDScript trainer take the car's spec as data), every car keeps its own AI network in the
save file, and Watch the AI / Race the AI ghost use the picked car's network driving that car. Racer networks
(old saves, old files, the browser's) drive exactly as before. v6.3.0 adds feature 3: road surfaces as data
(`sim/surfaces.gd`: asphalt, dirt, packed snow), with less grip (each car its own share: the Dune keeps 97 % on
dirt, the Vortex 55 %), more rolling resistance and easier slides, mixed per axle and blended over about 10 m;
dirt on Ramp Rally, Canyon Run and Mountain Pass, packed snow on Hairpin Valley and Mountain Pass's summit; dirt and
snow roads, dust, snow spray, coloured tyre marks and a camera rumble; the menu names a track's surfaces. Those four
tracks are new versions: records, scores and ghosts now carry the track's signature, and old ones move to an
archive in the save file. The eight all-asphalt tracks and every car on them run the v6.2 physics bit for bit.
v6.4.0 adds feature 4: tracks 13-15 after Seaside Stunts, harder from one to the next, each on a new data-driven
theme: **Forest Rally** (difficulty 3, a 3-lap circuit, 88 % dirt, autumn woods), **Northern Lights** (4, a 3-lap
circuit, 79 % packed snow in banked bowls, an arctic night with the northern lights) and **Summit Rush** (5, a
4.38 km sprint on asphalt, dirt and snow up to 18 m, highland). Medal times for all six cars; the first 12 tracks,
their signatures and medal times are bit for bit those of v6.3 (tests). The menu lays 15 tiles out as three rows of
five, which fit 1280 x 720 without scrolling. The snow spray is blue-grey now, so it shows on the white road.
v6.5.0 adds feature 5: a career. Medals (bronze to author) and wins against five AI opponents (Rookie, Amateur, Pro,
Expert, Elite) pay money and career points from one data table (`sim/economy.gd` `REWARDS`), once per track, car and
medal or AI level, more on later tracks (× 1 + 0.1 × the track's index). Money buys cars: a new player owns the Racer,
the other five cost $10,000-30,000 on the car picker (locked cards show a padlock and the price; Drive becomes BUY,
which asks first). The AI opponents are 90 shipped networks (`data/opponents/<car>.json`, one per track and car,
trained with FleetSim on that track with that car); a level is that network with a speed cap calibrated so its race
takes 1.6 / 1.4 / 1.25 / 1.13 / 1.0 × the author time, and its race time is stored. The menu's AI block picks the
opponent (or My AI, the player's own network as before); Race the AI is the old Race the AI ghost path; the finish
panel shows the payout. The save file is `VERSION` 4 (a `career` section); older saves are paid once for the medals
they hold, own only the Racer, and get a one-time message.
v6.6.0 adds feature 6: the corners that caught cars out the most on five of the old tracks are more forgiving. Every
hairpin is at least 24 m round (were 13-19 m) on a road 2-3 m wider: Hairpin Valley (switchbacks 16 → 22 m, hairpins
17 → 24 m, 15 m road; the snowy ridge corner keeps 40 m but is 15 m wide and banked 12°), Technical Trial (hairpins
15 → 24 m, 16 m road), Grand Marathon (its hairpin 16 → 24 m and the corners beside it 20 → 24 m, 17 m road),
Mountain Pass (six hairpins 18-19 → 24-25 m, 15 m road) and Canyon Run (the tongue's hairpin 13 → 24 m and its
rights 20 → 26 m on 13 m, the gravel turnaround 22 → 28 m on 12 m). The straights beside each corner are shorter by
as much as it grew, so the tracks keep their shape, start, dirt and snow; the other ten tracks are bit for bit as in
v6.5.0. Measured with the medal autopilot over all 50 sweep settings and six cars (`tools/corners.gd`, new), wall
contact per lap drops 6-41 % on the five tracks and the hairpins are taken 10-17 km/h faster. The five tracks have
new signatures (old records, scores and ghosts move to the archive), new medal times and new AI opponents (30
networks retrained, levels recalibrated); rewards already paid on them stay paid, on purpose (see Known
limitations). The tests and the parity tools compare with the browser game on its own layouts
(`Tracks.build_web`).
v6.7.0 adds feature 7: a terminal. Settings has a Career section with a Terminal row (Open, or A on the pad), and the
`` ` `` key (the key under Esc, by physical position) opens it on the menu and on Settings; in a race `` ` `` does nothing. It
is a console in the dialogs' style (`ui/terminal_screen.gd`): a scrolling log, a one-line input with a blinking
caret, history on Up / Down, Tab completion of command names and their first argument, Esc or `` ` `` to close. The
commands are one table in `game/terminal.gd` (name, usage, help, method, Tab words, `wipes`): `help [command]`,
`money <n>` / `money set <n>`, `points <n>` / `points set <n>`, `car <name> | all`, `buy <car>`, `unlock all | cars |
tracks`, `status`, `reset career` (asks: `reset career confirm`), `clear`, `exit`. Each prints what it did and the new
value and goes through the save file's own functions (`SaveData.add_money`, `add_points`, `give_car`, the new
`unlock_tracks` and `reset_career`, `Economy.buy`); the menu redraws at once. `unlock all` also sets a new
`career.tracks_unlocked` flag in the save file (version 4 kept: absent = off) for item 8 to read.
v6.8.0 adds feature 8: the tracks open one at a time, in menu order (`sim/unlocks.gd`). A new career has Rookie Oval;
a bronze or better (`Unlocks.MEDAL`) on a track, with any car, opens the next one for good: the finish claims it
(`Unlocks.claim`, from the medal the payout used) and the save file keeps the opened tracks in `career.tracks_open`
(version 4 kept), so a later version that makes bronze faster (item 9) or changes a track never locks one again.
A save from v6.7.0 or older (every track was open) gets the list once from its best times: every track it has a best
time on (current or archived, any car) and the track after every bronze or better (archived times against today's
bronze). The terminal's `unlock tracks` flag opens everything; `reset career` turns it off but keeps the tracks medals
opened. Locked tiles are darker with a padlock and "Bronze on 02"; a locked track can still be picked (keys, pad,
mouse), its panel says what opens it, and Drive reads LOCKED; Drive and Race the AI there are refused with a message
(`GameApp.play`), as is Race it while an AI trains; Watch the AI and Train the AI work on every track. The
finish panel says "Ramp Rally unlocked" and the new tile is NEW until it is picked or the menu is left. The terminal's
`status` counts the open tracks and names what opens the next one.
v6.9.0 adds feature 9, the last of the nine: a faster bronze medal. Bronze is 1.3 × the author time, rounded up to a
whole second (it was 1.5 ×, as in the browser version): `Medals.FACTORS.bronze`, and `data/medals.json`'s 90 bronze
times worked out again from the stored author times with the new `tools/medals.gd --factors` (no sweep; gold, silver,
author times and runs untouched), 13-54 s faster (Rookie Oval with the Racer: 2:39 instead of 3:03). Medals are
worked out from best times when shown, so saved records re-rate themselves: a best time that was a bronze at 1.5 × but
is slower than the new bronze holds no medal now, but the tracks it opened stay open (v6.8.0's `career.tracks_open`)
and what it paid stays paid (a new bronze there pays nothing again). The AI levels were not recalibrated: their
measured times sit where they did, so the Amateur (1.39-1.41 × the author time) is now a little slower than bronze
and the Pro (1.24-1.27 ×) between silver and bronze; the menu's level texts say so (tests check them against every
track and car). The browser comparison (`tools/medals.gd --js`) checks author, gold and silver only
(`Medals.WEB_FACTORS` keeps the browser's 1.5 ×). With this, the nine features the owner asked for after the port
are all done: see [Next](#next-the-owners-nine-features) for what is left open across them.
v6.10.0 is round 2's item 1, dirt and snow polish. The owner: "instead of shaking the camera on bad terrain add a
particle or mud\snow overlay to the screen also make the textures for mud and snow more complex / more random. Make
the change from normal terrain a little prettier than just a straight line. The walls should also be slidier on mud
and snow make the dirty as well. Improve the brake handling a little as well on bad roads". What it does:
- **Mud and snow on the screen** (`world/screen_grime.gd`, a CanvasLayer at layer 4 under the interface, made by
  `modes/play_mode.gd` only on a track with surfaces; shaders `world/shaders/screen_splat.gdshader`, one
  MultiMeshInstance2D quad per splat, and `screen_film.gdshader`, a full-screen ColorRect): mud splats (metaball
  lumps with droplets, some with a drip that runs down) and a film of dried mud and specks from the corners and the
  bottom on dirt; flecks of snow that melt into clear drops and frost from the corners on snow; a few clods or flakes
  flying past. It builds with speed and sliding (from the surfaces' new look column `grime`, which replaces v6.3's
  `rumble`: dirt 1, snow 0.85) and with the AI opponent close ahead (`ScreenGrime.ahead_of`: within 28 m, in your lane,
  at speed on loose ground; the opponent's ghost now throws up dust and snow too, `CarModel` opts `dust`, the best-run
  ghost stays clean); on asphalt the splats age 3 × faster and slide outward and the film and frost fade (all gone
  within about 2.5 s). Nothing is ever drawn inside a keep-out ellipse around the middle of the screen (`KEEP_C`,
  `KEEP_R`: 34 % × 31 % of the screen's width and height as radii): splats are placed and kept outside it, flyers
  start on its edge and leave, the film and frost stop at it. At most 40 splats and 12 flyers at High, scaled by
  `CarEffects.spark_share` (12 and 4 at Low). Settings has a new row **Screen dirt and snow** (setting `grime`, on by
  default, `SaveData.SETTINGS` and `UiData.SETTING_DEFAULTS`; `GameApp` sets `ScreenGrime.enabled`). The camera's
  ground rumble is gone (`ChaseCamera.ground_rumble` removed); wall hits and scrapes still shake it.
- **Richer textures**: `Tex.loose()` is now 512 px (R: dirt detail with cracks and clustered rounded pebbles; G: big
  patches; B: snow detail with glints; A: medium noise) with a normal map from its height; the road shader
  (`world/shaders/road_surface.gdshader`, rewritten) mixes two samples at different scales and angles by a large
  noise (no visible tile), drifts the dirt's colour over 50-200 m, and draws procedural wheel ruts (two lanes of two
  tracks, wandering, stronger in some places than others), damp patches, small dark puddles in the ruts; on snow
  packed tracks, loose powder at the sides, glints that twinkle with the view (a little emission), glossy ice and
  bluish hollows; the normals follow (rut walls, flat puddles and ice).
- **Prettier surface changes**: the road's vertices carry `CUSTOM0` = (lateral fraction, half width, the *wide*
  weights of surfaces 1 and 2), the wide weights being the surface shares smoothed with a triangle filter over ±10
  samples (about ±20 m, `TrackMesh.wide_weights()`). The shader's `cover()` puts the 50 % line where mix(wide,
  physics, 0.35) crosses 0.5, made ragged by big patches, tongues stretched along the road (dirt carried along the wheel
  tracks, snow drifting in from the edges) and scattered clumps, with a dusty or frosted film on the tarmac round it.
  The physics blend is unchanged (±2 samples, about 10 m), and the look's middle follows it, so look and feel agree.
  On asphalt away from any surface (both wide weights 0) the road is exactly the old asphalt.
- **Dirty barriers**: on a track with surfaces the barriers use `world/shaders/barrier_grime.gdshader`: the plain
  colours times the detail texture as before, and the vertex alpha says what the road beside them throws at them (0.5
  nothing, 1 dirt, 0 snow, from the wide weights, so it fades in and out): along dirt dust darkening the lower half,
  smears and procedural drops of mud, wet mud at the foot, grime streaks from the top; along snow a crust on the top
  faces, snow piled at the foot, rime and flecks low down, a glossy glaze of ice. All-asphalt tracks keep the plain
  StandardMaterial3D.
- **Slidier walls** (physics column `wall`: dirt 0.55, snow 0.45; `sim/car.gd` `_impulse` and `_rub` on loose ground):
  the linear wall friction of a hit and the rub are scaled, the crush term (the speed going into the wall) is not, so
  a wall still costs time (`tests/test_sim.gd`: the medal autopilot beats never braking with the Racer on all seven
  surface tracks).
- **Better brakes on loose ground** (physics columns `brake`: dirt 1.24, snow 1.28; `abs`: asphalt 0.97, loose 0.9):
  on loose ground the brake force × `brake`, the rear's longitudinal limit and the front's braking limit are `abs` ×
  `brake` × the tyre's grip, and a braked front tyre keeps its cornering grip on a friction ellipse (semi-axis `brake`
  × grip) instead of the circle. The autopilot plans its braking with grip × `brake` × `abs` / 0.97. Every car stops
  12-14 % shorter from 100 km/h on dirt and 15 % on snow; braking flat out in a 120 m curve from 0.45 g no car spins
  any more (v6.9.0: five of six on snow, two on dirt). Asphalt is untouched (the `_env_loose` branch), so the eight
  all-asphalt tracks run bit for bit as before.
- **FleetSim** mirrors it (`native/src/`: `surf_brake`, `surf_abs`, `surf_wall`, `version()` "trackrush-native 4");
  all four libraries rebuilt. `Car.PHYSICS_VERSION` stays 3 on purpose: asphalt is unchanged, and on the surface tracks
  old records and ghosts (which store positions) keep counting against the new medal times.
- **Knock-on**: medal times of the seven surface tracks worked out again (`tools/medals.gd --update`; the eight
  asphalt tracks unchanged to the byte), their 42 AI opponents recalibrated (`tools/opponents.gd --tracks=...`) and
  the Drifter's Forest Rally network retrained (its Elite had fallen to 1.066 × the author time, slower than gold);
  `--check` reproduces every stored race.

v6.11.0 is round 2's item 2, car upgrades. The owner: "Car upgrades: engine, tyres, nitro tank and dirt/snow grip,
three levels each, so money is still useful once all six cars are bought." What it does:
- **The parts are data** (`sim/upgrades.gd`, `class_name Upgrades`): `PARTS` (id, name, short letter, `step` per level,
  `cost` weight, aliases for the terminal, the texts), `MAX_LEVEL` 3, `LEVEL_SHARE` [0.1, 0.2, 0.35] (a level's price
  as a share of the car's price), `FREE_CAR_BASE` 12000 (what the free Racer counts as). A car's levels are 4 ints
  [engine, tyres, nitro, loose, weight (v6.21)]. `Upgrades.spec(car, levels)` is `CarSpec.make(changes, Cars.spec(car))`, built once
  per car and levels (cached under a mutex, so training threads can share it); level 0 everywhere returns the stock
  spec object itself, so stock runs are bit for bit as before.
  - **Engine**: the torque curve × (1 + 0.05 × level). **Tyres**: `mu` × (1 + 0.04 × level), with the dirt and snow
    shares divided by the same factor, so the grip on loose ground is the loose grip part's alone. **Nitro**:
    `nitro_time` and the new `CarSpec.nitro_refill` (1.0 stock; `sim/score.gd` multiplies the tanks a banked point
    buys by it) × (1 + 0.1 × level). **Loose grip**: `dirt_grip` and `snow_grip` × (1 + 0.05 × level), never above 1 (the
    asphalt grip). `max_speed` (the AI's speed input scale), the mass, brakes and steering never change.
  - Measured (`tools/upgrades.gd`, new: `tools/car_stats.gd`'s measurements of the upgraded specs; the engine and
    tyre levels are stored in `Upgrades.MEASURED` for the picker's bars and checked by a test): each engine level is
    4-8 % quicker to 200 km/h and 1-2 % faster at the top, each tyre level about 3-5 % more grip on the skidpads, loose
    grip about +15 % at level 3 on dirt and snow (the Dune +2 % on dirt, capped by its asphalt grip), nitro level 3 a
    30 % longer tank. The nitro steps are 10 %, not 3-5 %: at 5 % a level the part did next to nothing on a lap (see
    the verification).
- **Prices** scale with the car's price and rise per level: base × `LEVEL_SHARE`[level-1] × the part's `cost`
  (engine 1.25, tyres 1.0, nitro 0.6, loose 0.75), rounded to $50. Racer $1,500 / $3,000 / $5,250 for the engine;
  every part of a car $23,450 (Kestrel) to $70,250 (Vortex), all six $248,200 against $94,000 for the cars (3.4 gold +
  Expert careers' money with one car, 2.0 author + Elite ones, cars included).
- **The save file is `VERSION` 5**: `career.upgrades {car: [e, t, n, l]}`, only owned cars, stock entries dropped,
  cleaned on load (`_repair_career`); older files start with `upgrades = {}` (every car stock). `SaveData.get_upgrades`,
  `purchase_upgrade(car, part, level, price)` ("" or unknown / locked / max / order / money, one write) and
  `set_upgrades` (the terminal). `reset_career` makes every car stock. Records and ghosts carry `up` (the run's levels,
  only when not stock) for information: ghosts store poses, so they replay exactly whatever the car has now.
  `Economy.upgrade_price` / `buy_upgrade`; `UiData` has the same for the menu (and an in-memory version for the tests).
- **Where they apply**: `modes/play_mode.gd` builds the player's car with its upgrades (`levels`, `car_spec`), and the
  player's own network's car too (My AI: Watch the AI, Race my AI, Watch it / Race it from the training); an AI
  opponent (`level` set) always drives the stock car, so its stored race is the one `tools/opponents.gd` measured.
  `modes/train_mode.gd` gives the trainer `opts.spec` (the upgraded car; `Trainer` takes it only for its own car id), so
  FleetSim gets the upgraded spec as data (v6.15.0: `nitroRefill` included, the AI's tank refills with it). No
  native change. Medal times (`tools/medals.gd`) and opponents (`ai/opponent_race.gd`) use `Cars.spec`: stock.
- **The car picker** (`ui/main_menu.gd`, `ui/part_chip.gd`, `ui/car_card.gd`): a row under the cards with an
  "Upgrades" caption and four chips (name, three level pips, the next price in the accent / grey, MAX), which emit
  `upgrade(part)`; `GameApp.offer_upgrade` asks first (or says the car is locked, at the top, or how much is missing)
  and `buy_upgrade` buys. A locked car's chips are off. Under 760 px of window height (1280 x 720) the row replaces the
  description line for an owned car (a locked car shows its description); from 760 px both show. The pad goes down
  from the picked car to the chips and up again; A buys. The card's bars draw the stock value and, in `UiStyle.GOOD`
  green, what the upgrades add (`Upgrades.bars`: `Cars.stat_bars` of the measured stats with the levels); the top
  speed is the upgraded one, green when higher; the tooltip lists the levels.
- **On the model** (`CarBuild.upgrades(id, levels, detail)`, `CarModel` opts `levels`, one more skinned mesh "Upgrades"
  with the car's material; not on ghosts): bigger polished exhaust tips per engine level, a yellow sidewall ring on
  every tyre (wider per tyre level, on the spinning bones), a blue band round each tail pipe per nitro level, mud
  flaps with an accent strip behind the rear wheels for loose grip on cars with arches and no flaps of their own
  (shape key `mudflaps`: the Drifter has them; the open-wheeled Dune gets none). 840-2,736 triangles more with everything
  at level 3 (the Thunder has four tail pipes). Since v7.4.0 the pieces of all eleven parts are in `world/car_parts.gd`: see
  [The upgrades' pieces](#the-upgrades-pieces-v740).
- **The terminal**: `upgrade` (every car's levels), `upgrade <car>` (its levels and next prices), `upgrade <car>
  <part> <0-3>`, `upgrade <car> max | stock`, `upgrade all max | stock` (owned cars, free), `buy <car> <part>` (with
  money), and an Upgrades row in `status` (each upgraded car's code, "Racer E3 T3 N3 L3", and what its parts cost).
- **A v6.10.0 layout slip fixed on the way** (`ui/settings_screen.gd`): since v6.10.0's Screen dirt and snow row the
  Settings screen was 20 px too tall for 1280 x 720 (740 px of content, the e2e `terminal` scenario's fit check, which
  v6.10.0 did not run); short windows (760 px and less) now pad a row 4 px above and below (was 6; 1024 x 600 already
  had 4), so every setting fits again.

v6.12.0 is round 2's item 3, sound and music (the game had none before). The owner: "Sound and music: engine sound
that follows the revs, tyre squeal, gravel and snow crunch, wall hits, nitro, music and volume sliders." What it does:
- **Buses** (`audio/game_audio.gd`, `class_name GameAudio`, one per game: `GameApp.audio`): Music, SFX and Engine send
  to Master, which has an `AudioEffectHardLimiter` (ceiling -0.5 dB, release 80 ms; `setup_buses()` is idempotent and
  works without a game, for tests). Volumes are settings 0..1 in tenths (`vol_master` 1.0, `vol_music` 0.7, `vol_sfx`
  0.8, `vol_engine` 0.8 by default) applied as `volume_db = linear_to_db(v²)` (half way is -12 dB; 0 mutes the bus);
  `mute_unfocused` (on) mutes Master on `NOTIFICATION_APPLICATION_FOCUS_OUT` until focus comes back. Effects play from
  pools made once (14 plain players, 8 positional), each sound with a level, a random pitch spread, a shortest gap
  and a voice limit (the oldest stops) from `audio/sound_bank.gd` (data); `play_after()` queues the finish's stingers;
  `history` / `total` / `sounds_since()` let tests see what played. Music: two players cross-fading (1.2 s), a level
  per context (`music_level`: races -3 dB) and `duck()` (the finish panel -8 dB). `shutdown()` stops everything, every car's sound too
  (the `CarAudio.GROUP` nodes; on `NOTIFICATION_WM_CLOSE_REQUEST`; the e2e harness calls it before quitting, see
  Known limitations). The settings are applied when the save file has been read (`GameApp._ready`).
- **Engines** (`audio/engine_voice.gd`, `class_name EngineVoice`, plain RefCounted maths, no nodes): synthesized live
  into an `AudioStreamGenerator` (24 kHz for the player's car, 16 kHz for the AI car) by a source-filter model: one
  pressure pulse per cylinder firing (`firing_hz = rpm / 120 × cylinders`, the per-car firing intervals and pulse
  sizes give the V8's burble and the buggy's lope), low-passed brighter with load, revs and nitro, plus combustion
  noise, through an exhaust-pipe feedback comb and three fixed body resonances (so the timbre stays put while the
  pitch follows the revs), plus intake roar, a whine locked to the revs (the nitro adds one an octave up), a turbo
  whistle with spool, a rattle, crackle pops after a lift from high revs, the rev limiter's ignition cut, a DC blocker
  and a soft clip. Each car is one `ENGINES` entry (data: cylinders, intervals, amps, jitter, pulse, pipe, body,
  intake, whine, turbo, rattle, crackle, limiter, gain): Racer race V6, Kestrel high-revving four (loud intake),
  Thunder cross-plane V8 (uneven firing, the lowest pipe, most crackle), Drifter turbo four (spool whistle, blow-off),
  Dune air-cooled buggy four (jitter, rattle), Vortex V12 (bright, whine). `follow(car)` reads `car.rpm`, `throttle`,
  `gear`, `_shift` (the load is 0 while a gear change runs, so the drop and pick-up come from the sim itself) and
  `boost`. Every car is calibrated to about -17 dBFS RMS on load at two thirds of its redline (`gain`).
- **A car's sounds** (`audio/car_audio.gd`, `class_name CarAudio`, a child of the car model, fed once a frame from
  `PlayMode.render`): the engine (rendered 2.5 frames, 50-120 ms, ahead of what has played; `queued()` and `skips()`
  say how far ahead and how often it ran dry), loops on SFX with level
  and pitch from the sim (tyre squeal from `car.slip` on the asphalt share, gravel and snow from the surface weights
  under the car × speed × slip, road roar, wind from speed, scrape from `car.wall_scrape`, nitro rush from
  `car.boost`), one-shots (wall hits light / medium / heavy by the speed into the wall from `car.wall_impact` and the
  wall normal, landings by the speed down, the nitro lighting, the turbo's blow-off on a lift at spool > 0.45). A
  respawn or restart (a jump of more than 20 m) starts it over without a hit. The AI car you race gets a positional
  one (`AudioStreamPlayer3D`, 0.6 level; the chase camera is the listener); the best-run ghost has none (silent: it
  would double your own engine). In the countdown the throttle revs the engine freely (72 % of the rev range).
- **The race's cues** (`modes/play_mode.gd`): "count" at 3, 2, 1 and "go", "checkpoint" / "lap" in the step a gate is
  taken, "finish", then 0.9 s later "medal" (a new medal) or "best" (a new best time without one) and "unlock" (a
  track opened) after it; the music ducks under the finish panel; R drops the queued stingers; Esc stops the car.
  The menu plays `SoundBank.MENU_MUSIC`, a race its theme's (`SoundBank.RACE_MUSIC`: meadow, seaside, highland →
  Overdrive; night, dusk, arctic → Neon Rush; desert, canyon, alpine, autumn → Dust Devil).
- **The interface** (`ui/ui_sound.gd`, `class_name UiSound`: a static `player` Callable the app points at
  `GameAudio.play_ui`, so `ui/` doesn't depend on `audio/`; `played` keeps the last names for tests): "ui_move" when a
  selection or value moves, "ui_confirm" when a button or screen opens, "ui_back" on close, "ui_error" with
  every refusal message (`GameApp.refuse()`), "cash" when a car or upgrade is bought, "key" / "key_enter" in the
  terminal.
- **Settings** (`ui/settings_screen.gd`): a `slider` row type (`ui/volume_bar.gd`: ten slanted blocks and the per cent;
  keys and pad step 10 %, a click or drag sets it), the Audio section (Master, Music, Effects, Engines, Mute in the
  background) and two columns from 1100 px of width (`TWO_COLUMNS`; Audio and Career in the right one, set by the
  section's `"column": 1`; the keys still go through `ROWS` in order). Narrower windows keep one column, which now
  scrolls at 1024 x 600; the picked row is kept in view.
- **Files** (`tools/gen_sounds.py`, Python + numpy, ffmpeg for Ogg; deterministic, about a minute): 32 effects
  (`assets/audio/sfx/*.wav`, 16-bit mono 44.1 kHz, 3.0 MB; imported as QOA, the 7 loops with `edit/loop_mode=2`) and 4
  music loops (`assets/audio/music/*.ogg`, Vorbis q5 stereo, 3.4 MB, `loop=true`): "Pit Lane" (menus, 108 BPM house,
  16 bars, 35.6 s), "Overdrive" (128 BPM electro house), "Neon Rush" (138 BPM trance), "Dust Devil" (164 BPM
  breakbeat), each 32 bars with reverb and delay tails wrapped round so they loop without a seam. All synthesized;
  nothing downloaded (`assets/audio/CREDITS.md`). `tools/engine_preview.gd` renders the engines to WAV and measures them.

| Area | State | Where |
| --- | --- | --- |
| Game logic without graphics: tracks (builder, collision), car physics and nitro, the six cars, race timing, points, ghosts, medals, save file, autopilot | done; the four browser cars checked number for number against the browser version, the Dune and Vortex (v6.1.0) by tests and the medal sweep | `sim/`, `data/tracks.json`, `data/medals.json` |
| 3D world: track mesh, terrain and scenery for 10 themes (3 new in v6.4.0), sky (v6.4.0: northern lights), lighting, glow, car models, smoke, skid marks, sparks, nitro flames, chase camera, AI fleet, sensor rays, quality levels (high / medium / low) | done, compared with v5 screenshots at 14 moments | `world/` |
| Car models (v6.1.0): one skinned mesh per car (17 bones) with spinning / steering wheels, suspension, head and brake lights, panel lines, a driver who moves; headlights at night and dusk; a cheaper level of detail on low and for the AI fleet | done, checked by tests and screenshots (software rendering only) | `world/car_shapes.gd`, `world/car_build.gd`, `world/car_kit.gd`, `world/car_model.gd`, `world/shaders/car*.gdshader` |
| Interface: menu (1 Track / 2 Car / 3 Drive; track tiles in full rows of up to six, 15 tracks as three rows of five; six car cards, three a row from a 780 px wide picker), Controls and Settings screens, HUD, finish panel, pad navigation, Barlow fonts | done, layout checked at 6 window sizes | `ui/`, `assets/fonts/` |
| AI: network, evolution, sensors and driver, trainer (walls ride / crash, multi-track), the training at 1× / 6× / Max on a background thread | done, lockstep-identical to the browser version (the Racer) | `ai/`, `modes/train_mode.gd`, `ui/pages/train_page.gd`, `ui/pages/train_run_page.gd` |
| Road surfaces (v6.3.0): the surface table, per-sample surfaces and blend weights on `BuiltTrack`, per-axle physics (GDScript and FleetSim), track signatures on records / scores / ghosts with an archive, dirt and snow road shader, dust and snow spray, tinted tyre marks, camera rumble, the menu's surface line | done, FleetSim bit-identical on the surface tracks for all six cars, asphalt tracks bit-identical to v6.2; new medal times for the four changed tracks | `sim/surfaces.gd`, `sim/car.gd`, `sim/track_builder.gd`, `sim/save.gd`, `sim/tracks.gd`, `native/src/`, `world/track_mesh.gd`, `world/shaders/road_surface.gdshader`, `world/car_effects.gd` |
| Tracks 13-15 (v6.4.0): Forest Rally, Northern Lights, Summit Rush in `tools/gen_tracks.gd`; themes autumn, arctic, highland (`woods`, `sky.aurora`, `ground.roadSnow`, scenery species `build` / `leaf` / `onSnow`); medal times; the menu's grid as full rows | done; design rules, signatures, medal entries, menu fit and the AI's first finish are tests; the 12 old tracks bit-identical | `tools/gen_tracks.gd`, `data/tracks.json`, `data/medals.json`, `world/themes.gd`, `world/track_scenery.gd`, `world/track_terrain.gd`, `world/shaders/sky.gdshader`, `ui/main_menu.gd` |
| AI with every car (v6.2.0): the training screen's car tiles, a session per car, one network per car in the save file, network files that name their car, Watch / Race the AI with the picked car's network | done, every car checked in lockstep (FleetSim against GDScript) and by a short training run; since v7.2.0 the car is picked in the AI lab | `modes/train_mode.gd`, `sim/save.gd`, `game/app.gd` |
| FleetSim: the C++ GDExtension that steps the whole population (sensors, network, physics, rules) on several threads | done, bit-identical to the GDScript simulation for all six cars; Linux and Windows libraries built | `native/`, `bin/`, `trackrush.gdextension` |
| Game shell: modes (menu, Drive, Race the AI ghost, Watch the AI, training), keyboard and gamepad, threaded track loading, quality governor, fullscreen / vsync, network files, messages | done | `main.tscn`, `game/`, `modes/` |
| New in the Godot version: Settings screen (quality, fullscreen, vsync, interface size, ghost), native file dialogs for networks, the save file instead of browser storage | done | `ui/settings_screen.gd`, `game/app.gd`, `sim/save.gd` |
| Career (v6.5.0): money and points (the reward table, paid once), the car shop, the save file's `career` (VERSION 4, migration pays held medals once), the menu's wallet and locked cards, the finish panel's payout | done; reward table, paid-once rule, shop, migrations (v1-v3) and junk are tests; prices checked against a simulated career | `sim/economy.gd`, `sim/save.gd`, `sim/cars.gd` (`price`), `ui/main_menu.gd`, `ui/car_card.gd`, `ui/finish_panel.gd`, `game/app.gd`, `game/message_screen.gd` |
| AI opponents (v6.5.0): 90 shipped networks with five levels each (a speed cap and the race's time), the menu's opponent chips, Race / Watch the AI against a level | done; every level of every track and car finishes and is slower than the one above (tests); stored races re-run to the millisecond | `data/opponents/`, `sim/opponents.gd`, `ai/opponent_race.gd`, `ai/sensors.gd` (`AIDriver.speed_cap`), `tools/opponents.gd`, `modes/play_mode.gd`, `game/ai_link.gd` |
| Reworked corners (v6.6.0): five old tracks with rounder, wider hairpins in `tools/gen_tracks.gd`; their medal times and AI opponents; `tools/corners.gd` (each corner's radius, width and how the medal autopilot takes it); `Tracks.build_web` (the browser's layouts for the parity checks) | done; the new minimum radius and width, the unchanged hairpin count and surfaces, the ten untouched tracks and their medal entries, and a v6.5 save's archive and paid rewards are tests | `tools/gen_tracks.gd`, `data/tracks.json`, `data/medals.json`, `data/opponents/`, `tools/corners.gd`, `sim/tracks.gd` |
| Faster bronze (v6.9.0): `Medals.FACTORS.bronze` 1.3, `Medals.WEB_FACTORS` (the browser's), `tools/medals.gd --factors` (gold / silver / bronze from the stored author times, no sweep) and `--js` comparing only the medals whose factor is the browser's; `data/medals.json`'s bronze times; the AI levels' menu texts | done; the factors, the file, every bronze, a v6.8.0 player whose bronze no longer counts (open tracks and paid rewards kept), the level texts against every track and car are tests; e2e `unlock` takes the new bronze | `sim/medals.gd`, `tools/medals.gd`, `data/medals.json`, `sim/opponents.gd` |
| Unlocking tracks (v6.8.0): the rule and the claim at the finish, the save file's `career.tracks_open` (with the one-time upgrade from best times), the menu's locked and NEW tiles and lock note, the refusals in the app and on the training screen, the finish panel's line, the terminal's `status` row | done; the rule, stickiness across a medal-time change and a changed track, the upgrade (current and archived times, unknown cars, junk), the flag and the reset, the refusals, Watch / Train on a locked track, the menu and the finish panel are tests; e2e `unlock` | `sim/unlocks.gd`, `sim/save.gd`, `ui/ui_data.gd`, `ui/track_tile.gd`, `ui/main_menu.gd`, `ui/finish_panel.gd`, `ui/widgets.gd`, `modes/play_mode.gd`, `modes/train_mode.gd`, `game/app.gd`, `game/terminal.gd` |
| Terminal (v6.7.0): the console screen (log, input, history, Tab), the commands table, the Settings row, the `` ` `` key on the menu and Settings, the save file's tracks flag and career reset | done; every command with good and bad input, Tab, the save effects, the keys that open and close it, `` ` `` in a race are tests; e2e `terminal` | `game/terminal.gd`, `ui/terminal_screen.gd`, `ui/settings_screen.gd`, `ui/main_menu.gd`, `ui/menu_input.gd`, `sim/save.gd` |
| Dirt and snow polish (v6.10.0): the screen overlay and its setting, the loose texture and road shader, the ragged surface changes (`CUSTOM0`, wide weights), the barrier grime shader, wall friction, brake and ABS columns (GDScript, autopilot and FleetSim), the AI opponent's dust; new medal times and AI levels for the seven surface tracks | done; overlay (builds, fades, quality, setting, the middle kept clear, the car ahead), barriers, no ground rumble, brakes against v6.9.0, curve braking, wall scrape, walls cost time, FleetSim parity are tests; e2e `surfaces`, `settings1/2` | `world/screen_grime.gd`, `world/shaders/screen_*.gdshader`, `world/shaders/road_surface.gdshader`, `world/shaders/barrier_grime.gdshader`, `world/textures.gd`, `world/track_mesh.gd`, `sim/surfaces.gd`, `sim/car.gd`, `sim/autopilot.gd`, `native/src/`, `modes/play_mode.gd`, `ui/settings_screen.gd` |
| Car upgrades (v6.11.0): the parts table, upgraded specs, prices, the save file's `career.upgrades` (VERSION 5), the picker's part chips and green bars, the app's ask-first purchase, play and train modes driving the upgraded car (opponents stock), records and ghosts tagged with the levels, the parts on the model, the terminal's `upgrade` / `buy <car> <part>` / `status` row, `tools/upgrades.gd` | done; specs per part / level / car, measured effects, laps, stability (jumps, lane keeping, curve braking on three surfaces), prices and buying, migration and junk, an upgraded ghost replaying exactly, FleetSim parity with upgraded specs, the app, the terminal, the picker and the model are tests; e2e `upgrades` | `sim/upgrades.gd`, `sim/car_spec.gd`, `sim/score.gd`, `sim/save.gd`, `sim/economy.gd`, `sim/replay.gd`, `sim/autopilot.gd`, `ai/trainer.gd`, `modes/play_mode.gd`, `modes/train_mode.gd`, `ui/part_chip.gd`, `ui/main_menu.gd`, `ui/car_card.gd`, `ui/ui_data.gd`, `game/app.gd`, `game/terminal.gd`, `world/car_build.gd`, `world/car_model.gd`, `world/car_shapes.gd`, `tools/upgrades.gd` |
| Sound and music (v6.12.0): buses with a limiter, volumes and the background mute (settings), pooled effects, music with cross-fade and ducking, the live engine synthesizer (six characters), a car's loops and one-shots from the sim, the race's cues, the interface's clicks, the shop's cash, the Settings sliders in two columns, the generated effects and music | done; buses, volumes, saving, the mute, every file, pools, the queue, music, the engines (pitch against rpm, levels, gear change, limiter, crackle, turbo, nitro), a car's events and loops, the app's sounds of a race and the shop, the sliders are tests; e2e `audio` under Movie Maker (levels, clipping, pitch against the sim's rpm, cues on time, the mute) | `audio/`, `assets/audio/`, `tools/gen_sounds.py`, `tools/engine_preview.gd`, `ui/volume_bar.gd`, `ui/ui_sound.gd`, `ui/settings_screen.gd`, `ui/main_menu.gd`, `ui/terminal_screen.gd`, `game/app.gd`, `game/message_screen.gd`, `modes/play_mode.gd`, `sim/save.gd`, `ui/ui_data.gd` |
| Tests: headless suite (1,125 checks as of v6.26.0), end-to-end tests of the real game, CI | done | `tests/`, `.github/workflows/test.yml` |
| Exports: Windows (`TrackRush.exe` + DLL, zip with a README.txt) and Linux | done (built on Linux; the Windows build was never run on Windows) | `export_presets.cfg`, `build/` (not in git) |
| README, this file, screenshots | done | `README.md`, `HANDOFF.md`, `docs/screenshots/` |
| Project licence | MIT, chosen by the owner on 2026-12-26 | `LICENSE`, the README's licence section, the credits in `docs/windows-readme.txt` |

The browser game is kept unchanged in `web/` (Godot ignores it through `web/.gdignore`); its CI job still runs.

## How the port was verified

Each part was ported line by line from `web/src` and compared with the browser version by running both on the
same inputs (the scripts are in `tools/parity/`: `.mjs` files run the browser code in Node.js, `.gd` files the
Godot code; numbers travel as hex bits because Godot's JSON reader is not exact for 17-digit numbers).

| What | Compared | Result |
| --- | --- | --- |
| Track data | `tools/gen_tracks.gd` output against the JS `TRACKS` | identical: 12 tracks, 4,275 points, 0 differences; the design-rule report is byte-identical |
| Built tracks | 684,227 numbers (centre line, normals, widths, banking, gates, kickers, wall grid) | identical, except segment / lap lengths on 4 tracks that differ by at most 1.1e-11 m (`pow()` in a different maths library) |
| Collision | 4,800 random locate / raycast / capsule queries, 66,216 numbers | 1 number differs, by 1 unit in the last place |
| Car physics | 34 scenarios (autopilot on every track, every car, kickers, random keyboard tapes with handbrake, nitro, reverse, walls) stepped in lockstep from the JS states | 39,906 of 46,200 steps bit-identical, the largest difference 8.3e-11; in free runs 48 full races (12 tracks × 4 cars) finish on the same step with the same wall-contact counts |
| Race timing and points | 72 runs, 2,964 events (48 medal-autopilot races + 24 random-key tapes with respawns) | 71 runs identical (every event, total, breakdown, split, nitro); 1 random wall-banging tape has one wall-contact end 2 steps later after 90 s |
| Ghosts | recorded runs packed by both | byte-identical (format 3 = the browser's format 2 bytes in base64); replay within 3 cm of the run (8 mm measured) |
| Car stats | `tools/car_stats.gd` against `web/tools/carStats.mjs` | identical, 4 cars × 12 stats (the Dune and Vortex have no browser counterpart) |
| Medal times | `tools/medals.gd` (50 autopilot runs per track and car) | 47 of 48 identical; Technical Trial with the Racer 3:45.083 against 3:44.033 (see Known limitations). The v6.1.0 sweep for six cars left the 48 old entries unchanged. (v6.3.0 put dirt and snow on four tracks, which have new times; the parity scripts compare the all-asphalt versions, `Tracks.build_asphalt`. Since v6.9.0 bronze is 1.3 × the author time here and 1.5 × in the browser, so `--js` compares author, gold, silver and the runs, not bronze, and says so: 4 of 4 entries identical on Rookie Oval and Banked Speedway with the Racer and the Kestrel) |
| AI | sensors and network in lockstep (683k inputs, 76k controls); the browser's saved network driving from two track starts | 0 differences, bit for bit; GDScript and FleetSim give the same numbers at every step |
| Interface | screenshots against the approved v5 ones | about 4 % of pixels differ on the menu (font rendering); 0 layout problems at 1024x600 to 1920x1080 |
| 3D world | 14 moments side by side with the browser version | close; draw calls 158-216 at high (web 106-127), 74-99 at low (web 78-102) |
| The whole game | `tests/e2e/game_e2e.gd races`: the medal autopilot drives through the game's own input layer | finishes exactly on the author time for every car on 3 tracks, then the record, score, ghost and menu are checked |

Speed (one 4-core Linux machine, software rendering): GDScript `Car.step` 37-48 µs against 0.94 µs in the browser
(about 40 times slower), fine for the player, ghosts and AI ghosts (a race frame takes about 1.3 ms of script
time, 2.5 ms with an AI ghost). That is why training uses FleetSim: 80 cars run 66-78× real time on 1 thread,
200-250× on 4 (benchmark), about 120-150× at Max in the game (the browser's Max: 32-37×). Without FleetSim,
GDScript trains at about 1.2× real time.

v6.0.0 (2026-10-28): a fresh import in the checkout opened without errors or warnings (editor and main scene); the
Windows and Linux release exports were made from a fresh import and the Linux one was run as a smoke test (menu, a
drive with nitro, training at Max: 130× real time with the native library).

v6.1.0 (2026-10-28): the headless suite passes (437 checks: sim 50, ui 120, world 126, game 66, ai 75); the
end-to-end scenarios pass (races: 18 races, every car on Rookie Oval, Seaside Stunts and Mountain Pass, 324 checks;
modes 29, menu 24, settings1 5 + settings2 6, perf 1: 1.37 ms of script time a race frame, shots 5); the Windows
release export was made from a fresh import (not started: no Windows here).

v6.2.0 (2026-10-28): the headless suite passes (509 checks: sim 52, ui 120, world 126, game 76, ai 135); the
end-to-end scenarios pass (cars 17 with the Vortex and a trained network on Lighthouse Bay, 16 with the Dune on
Rookie Oval; modes 29, menu 24, races 108: every car on Rookie Oval, shots 4); the four FleetSim libraries were
rebuilt; the Windows release export was made from a fresh import (no errors or warnings) and zipped as
`build/TrackRush-6.2.0-windows.zip` (not started: no Windows here).

v6.3.0 (2026-10-29): the headless suite passes (534 checks: sim 64, ui 123, world 133, game 76, ai 138); the
end-to-end scenarios pass (surfaces 13 with `gfx=high`; races 324: every car on Rookie Oval, Seaside Stunts and
Mountain Pass, which now has dirt and snow, finishing exactly on the new author times; modes 29, menu 24, cars 16,
perf 1: 1.65 ms of script time a race frame on Ramp Rally with the dust, 1.36 ms on Night Highway); the four FleetSim
libraries were rebuilt; the Windows release export was made from a fresh import (no errors or warnings) and zipped
as `build/TrackRush-6.3.0-windows.zip` (not started: no Windows here).

v6.4.0 (2026-10-29): the headless suite passes (587 checks: sim 75, ui 137, world 160, game 76, ai 139); the
end-to-end scenarios pass (races 432: every car on Rookie Oval, Seaside Stunts, Mountain Pass and Summit Rush,
finishing exactly on the author times; menu 28 with the 15-track fit check, cars 16 with the Dune on Forest Rally,
surfaces 13 with `gfx=high`, modes 29, perf 1: 1.60 ms of script time a race frame on Forest Rally, shots with
`gfx=high` on the three new tracks); the FleetSim libraries were not touched; the Windows release export was made
from a fresh import (no errors or warnings) and zipped as `build/TrackRush-6.4.0-windows.zip` (not started: no
Windows here).

v6.5.0 (2026-10-29): the headless suite passes (640 checks: sim 84, ui 155, world 160, game 93, ai 148; 5 min 56 s
after a fresh import); `tools/opponents.gd --check` reproduces all 450 stored opponent races; the end-to-end
scenarios pass at 1280 x 720 (economy 19 with `gfx=high`; races 216: every car on Rookie Oval and Summit Rush on the
author times; modes 29, menu 28, cars 16, settings 5 + 6, shots 2 with `gfx=high`, perf 1: 1.44 ms of script time a
race frame on Night Highway); the FleetSim libraries were not touched (the speed cap is only in the GDScript driver,
which the opponents use in the game); the Windows release export was made from a fresh import (no errors or
warnings; the opponents' data and scripts are in the pack) and zipped as `build/TrackRush-6.5.0-windows.zip` (not
started: no Windows here).

v6.7.0 (2026-10-29): the headless suite passes (733 checks: sim 88, ui 187, world 160, game 150, ai 148; 312 s); the
end-to-end scenarios pass at 1280 x 720 (terminal 34 with `gfx=high`, menu 28, settings1 5 + settings2 6, economy 19,
modes 29); the FleetSim libraries were not touched (nothing in the simulation changed); the Windows release export
was made from a fresh import (no errors or warnings) and zipped as `build/TrackRush-6.7.0-windows.zip` (not
started: no Windows here).

v6.8.0 (2026-11-04): the headless suite passes (766 checks: sim 93, ui 198, world 160, game 166, ai 149; 421 s); the
end-to-end scenarios pass at 1280 x 720 (unlock 17, economy 21, menu 28, settings1 5 + settings2 6, modes 29, races
72 on Hairpin Valley and Summit Rush with the Racer and the Dune, all with `gfx=low`; terminal 34 with `gfx=low` and
again with `gfx=high` for its screenshot; surfaces 13 with `gfx=high`). With `gfx=low`, `scenario=surfaces` failed its
snow-spray check (7 puffs alive, 8 wanted) twice; v6.7.0 from `git archive` passed it once with 8 at the same spot.
Low graphics emits 30 % of the spray, about 7.8 puffs alive on average there, so with `gfx=low` that check is a coin
flip in either version (nothing in v6.8.0 touches the effects): run `surfaces` with `gfx=high` (17 puffs). The FleetSim
libraries were not touched (nothing in the simulation changed); the Windows release export was made from a fresh
import (no errors or warnings; `sim/unlocks.gd` is in the pack) and zipped as `build/TrackRush-6.8.0-windows.zip`
(not started: no Windows here).

v6.9.0 (2026-11-04): the headless suite passes (770 checks: sim 96, ui 198, world 160, game 166, ai 150; 434 s); the
end-to-end scenarios pass at 1280 x 720 with `gfx=low` (unlock 17, economy 21, surfaces 13 twice, menu 28, races 72
on Rookie Oval and Hairpin Valley with the Racer and the Dune, modes 29) and with `gfx=high` (terminal 34, for its screenshot); the FleetSim libraries
were not touched (nothing in the simulation changed); the Windows release export was made from a fresh import (no
errors or warnings; the pack's `data/medals.json` has bronze 1.3) and zipped as `build/TrackRush-6.9.0-windows.zip`
(not started: no Windows here).

v6.10.0 (2026-11-04): the headless suite passes (784 checks: sim 98, ui 201, world 168, game 166, ai 151; 353 s); the
end-to-end scenarios pass at 1280 x 720 (surfaces 16 with `gfx=high`; races 108 on Hairpin Valley, Northern Lights
and Ramp Rally with the Racer and the Dune, settings1 6 + settings2 7, menu 28, modes 29, economy 21 with `gfx=low`);
all four FleetSim libraries were rebuilt ("trackrush-native 4") and match the GDScript simulation step for step on
the surface tracks; the medal times of the seven dirt and snow tracks and their AI opponents were redone (`--check`
reproduces every stored time); the Windows release export was made from a fresh import (no errors or warnings; the
new shaders and `world/screen_grime.gd` are in the pack) and zipped as `build/TrackRush-6.10.0-windows.zip` (not
started: no Windows here).

v6.11.0 (2026-11-04): the headless suite passes (845 checks: sim 110, ui 209, world 170, game 194, ai 162; 410 s);
the end-to-end scenarios pass at 1280 x 720 with `gfx=low` (upgrades 15, menu 28, economy 21, terminal 34, settings1 6
+ settings2 7; `upgrades` also ran with `gfx=high` for its screenshots: 14 of 15, the one failure the first draft's 2 %
line, see below); the FleetSim libraries were not touched (an upgrade only changes spec numbers FleetSim already
takes); the Windows release export was made from a fresh import (no errors or warnings; `sim/upgrades.gd` and
`ui/part_chip.gd` are in the pack) and zipped as `build/TrackRush-6.11.0-windows.zip` (not started: no Windows here).

v6.12.0 (2026-11-05): the headless suite passes (929 checks: sim 110, ui 224, world 199, game 234, ai 162; 554 s; no
audio errors with the dummy driver); the end-to-end scenarios pass at 1280 x 720 with `gfx=low` and
`--audio-driver Dummy` (settings1 7 + settings2 8, menu 28, terminal 34, upgrades 15, economy 21, perf 1: 1.9 ms of
script time a race frame at 60 fps with the sound) and `surfaces` 16 with `gfx=high`; `audio` 54 under Movie
Maker at 640 x 360 (see below); the FleetSim libraries were not touched; the Windows release export was made from a
fresh import (no errors or warnings; the 4 music and 32 effect files and `audio/` are in the pack, 43.5 MB zipped)
and zipped as `build/TrackRush-6.12.0-windows.zip` (not started: no Windows here).

v6.14.0 (2026-11-07): the headless suite passes (1002 checks: sim 142, ui 239, world 199, game 258, ai 164; 413 s);
the end-to-end scenarios pass at 1280 x 720 (cup 16 with `gfx=low` and `gfx=high`, menu 28, field 10, economy 21 with
`gfx=low`); the FleetSim libraries were not touched (no physics change); the Windows release export was made from a fresh import
(no errors or warnings; `sim/cups.gd`, `sim/cup_run.gd`, `ui/cup_*.gd` and `world/trophy.gd` are in the pack; the exe
115,032,704 bytes) and zipped as `build/TrackRush-6.14.0-windows.zip` (43.6 MB; not started: no Windows here).

v6.15.0 (2026-11-10): the headless suite passes (1026 checks: sim 142, ui 239, world 199, game 267, ai 179); the
end-to-end scenarios pass at 1280 x 720 (modes 30 with `gfx=high` and a trained network that fires nitro, economy 21,
field 10, cup 13 with `races=1`, menu 28 with `gfx=low`); `tools/opponents.gd --check` reproduces all 450 stored
opponent races; all four FleetSim libraries were rebuilt ("trackrush-native 5") and match GDScript step for step
(the lockstep tests now also check that nitro is used and refilled); the Windows release export was made from a
fresh import (no errors or warnings; the exe 115,032,352 bytes) and zipped as `build/TrackRush-6.15.0-windows.zip`
(43.8 MB; not started: no Windows here).

v6.16.0 (2026-11-10): the headless suite passes (1029 checks: sim 142, ui 240, world 199, game 269, ai 179); the
end-to-end scenarios pass at 1280 x 720 (upgrades 15 with `gfx=low`: 40 clicks buy every level, the same autopilot 2.9 %
quicker, the ghost replays the level-10 run within 0.7 cm; with `gfx=high` it took the screenshot but ran past the
25-minute limit after 12 checks; menu 28, terminal 34 with `gfx=low`, its Tab test fixed: `cup` (v6.14) made it list
car, cup, clear); `tools/upgrades.gd` measured the new levels (stats 1,759 s, `--quick`
laps 1,227 s); the FleetSim libraries were not touched (upgrades are spec data); the Windows release export was made
from a fresh import (no errors or warnings; the exe 115,033,984 bytes) and zipped as
`build/TrackRush-6.16.0-windows.zip` (43.8 MB; not started: no Windows here).

v6.17.0 (2026-11-10): the headless suite passes (1037 checks: sim 145, ui 240, world 199, game 274, ai 179; new: a
reset with everything filled in, the backup's contents, the file read back, a second reset keeping the first backup,
no reset when the backup can't be written, the terminal asking first, the app dropping the network and cup it held);
the end-to-end terminal scenario passes at 1280 x 720 (38 with `gfx=low`: `reset everything` typed in asks first,
`reset everything confirm` redraws the menu's header at $0 / 0 pts at once, the backup holds the old career, the
settings stay; screenshot `terminal_reset_everything`); the FleetSim libraries were not touched; the Windows release
export was made from a fresh import (no errors or warnings; the exe 115,037,136 bytes) and zipped as
`build/TrackRush-6.17.0-windows.zip` (43.6 MB; not started: no Windows here).

## How v6.14.0 (championships) was verified

- **The cups and the maths** (`tests/test_sim.gd` `_cups`, 16 checks): five cups of three tracks covering all 15
  tracks once, rising difficulty (mean 2.0, 2.7, 3.7, 4.0, 4.7), each opening with its last track (3, 10, 12, 13, 15);
  points 10-8-6-5-4-3 and 0 for a DNF; ties: equal points go to the better best place, then to the latest race
  (four constructed ties); a cup run: the same five drivers in every race with their paces, the grid after race 1 in
  standings order, a JSON round trip, damaged runs rejected, a whole cup's table (you 4th with 16 points, the leader
  23).
- **The grid with you anywhere** (`Field.grid` with an anchor): on all 15 tracks for your slot 0-4 (every car on
  asphalt with 1 m to spare beside the widest car, at least 2 m apart, at most 20° of turn, alternating sides, located
  back on the right sample); a race from pole on Rookie Oval: the four AI behind the line cross it without counting
  an early lap. The v6.13 field grid (you last) is unchanged: the field tests in sim, game and ai pass as before.
- **Pay and the cabinet**: a 3rd then a win in the Pro Rookie Cup pays $1,500, then $4,800 ($6,300 and 166 points in
  all, as a win straight away); the same again pays nothing; 5th and 6th nothing; later cups and harder levels more
  (a Rookie-level Rookie Cup win $2,520, an Elite Grand Finale win $25,200); the cabinet survives a restart, keeps the
  best place, `reset career` keeps trophies and clears cup payouts and the run, a damaged `career.cups` is repaired,
  an old save has none.
- **The game** (`tests/test_game.gd` `_app_cup`, 11 checks, through the app): the empty cabinet, T opens the picker,
  a locked cup refused naming its tracks, Enter starts race 1 (you last, the cup in the save file), race 1 driven by
  the medal autopilot to the finish (paid as a field race, the panel's points line and "Enter: standings"), R ignored
  after the finish, Enter: the standings (table, next track picked behind them, the save file), race 2 from your
  standings slot on the usual start spot with the cars ahead of you in the standings ahead of you, Esc mid-race not
  counted, the trophy moment (podium trophies gold / silver / bronze, `cup_final`, the cup's pay ids, the cabinet, the
  run gone from the save), Enter: the menu with the trophy, the same place pays nothing again, Quit cup asks and pays
  nothing. The terminal's `cup` (2 checks). `tests/test_ui.gd` `_cup_ui` (9 checks): the picker's rows and keys, the
  standings table and keys, the cabinet button's cells and tooltip, the final-standings panel docked right at
  1280 x 720 (131-590 px) and fitting 800 x 600.
- **E2E** (`scenario=cup`, xvfb and llvmpipe, 1280 x 720, the Rookie Cup at Rookie with the Racer, every race driven
  by the author run's medal autopilot; 16 of 16 checks at `gfx=low` in 155 s and at `gfx=high` in 1018 s): the menu
  fits 1280 x 720 with the Cups button (content 720 of 720 px); the picker fits (panel 68-651 px, no scrolling); race 1
  from last on the grid: 1st in 2:07.383; the standings fit (144-575 px); race 2 from pole: 1st in 3:56.850; race 3
  from pole: 1st in 3:13.400; the trophy moment (gold, silver, bronze on the podium; you 1st with 30 points); the
  menu's cabinet shows the Rookie Cup's gold. Money $0 to $9,780: $7,260 from the three races (medals and places),
  $2,520 from the cup. The Controls screen (with the new row) fits 1280 x 720 at 714 px after a shorter terminal tip.
  The e2e `menu` (28), `field` (10) and `economy` (21) scenarios pass unchanged at `gfx=low`.
- Not verified: a cup at a level where you don't win (a grid with you in the middle in 3D: covered by the sim test on
  every track only), a gamepad in hand, a real graphics card, Windows.

## How v6.13.0 (Race the field) was verified

- **Contacts** (`tests/test_sim.gd`, `sim/car_contact.gd`): two cars 0.3 m into each other are pushed apart exactly,
  shared by mass (Racer 0.171 m, Thunder 0.129 m), the closing speed mostly gone, no energy made; flat (no vertical
  speed, no launch); no sticking once apart; a car 1.3 m higher flies over; `collide(a, b)` and `collide(b, a)` give
  the same cars bit for bit (20 glancing hits) and the same again on a re-run; no tunnelling at 92 m/s (rear-end,
  head-on, T-bone: each car ends on its own side; what the push's limit of 0.5 m a car leaves after a deep first step is
  gone the step after); 30 random hits between all six cars: never more kinetic energy, finite, yaw kick ≤ 1.5 rad/s.
- **The grid on every track** (15 tracks, 6 cars): the player on the usual start spot (right lane), the AI ahead
  alternating sides 10 m apart, all on asphalt road with 1 m to spare beside the widest car, before the first
  checkpoint, at least 2 m apart, on a stretch that turns at most 20°.
- **Whole AI field races** (`tools/field.gd`, every car driven by its AI opponent network, the player's slot too at the
  level's cap; the Racer; 5 tracks: Rookie Oval, Hairpin Valley, Forest Rally, Coastal GP, Summit Rush):
  - 25 races (all five levels): every AI finished in every race (125 of 125), 0 stuck or wrong-way respawns, 62 new
    AI-AI contacts a race (8.5 closing faster than 3 m/s), 30 with the player's car; the finishing order follows the
    drivers' paces in 84 % of AI pairs (the whole order in 10 of 25 races); about 1.0 ms of script time a step for the
    six cars on one thread.
  - 15 races (Rookie, Pro, Elite, after the cap fix below, `--solo`): 75 of 75 finished, 0 respawns, 75.6 AI-AI
    contacts a race (9.2 hard), 30.9 with the player; pace order in 83 % of pairs (5 of 15 races exactly); against each
    AI's own race alone with the same cap the order is kept in 83 % of pairs and a field race is 1.1 % off the solo
    time on average (the traffic costs little time).
  - A contact is counted each time two cars start touching, so rubbing side by side counts many times; "hard" ones are
    the real knocks.
  - `tests/test_ai.gd` runs three of them (Pro oval, Elite Forest Rally, Elite Summit Rush: all finish) and one twice
    (the same finish times bit for bit).
- **The game** (`tests/test_game.gd`, through the app): the menu button (off with My AI, refused asking for a level,
  a locked track refused, an unowned car offered), a Pro field on Rookie Oval driven by the medal autopilot: the grid,
  the HUD's field block, the finish (place, the place rewards, money, the panel docked right), the medal, record and
  Hairpin Valley opened as in Drive, the podium with every AI finished out of sight, R and Esc. `tests/test_ui.gd`: the
  HUD's block (P3/6, ahead / behind, standings with +12.5 and "out") and the finish panel's rows ("racing…", gaps),
  docked right at 1280 x 720 and full width in a narrow window. `tests/test_sim.gd`: lineup, cap_for, five identical
  autopilots 0.25 s apart (gaps), standings with finished and out cars, the traffic layer braking and steering to the
  free side, pay by place (paid once, a better place pays the difference, levels and tracks scale).
- **E2E** (`scenario=field`, xvfb and llvmpipe, 1280 x 720, Elite field on Rookie Oval, the author run's medal
  autopilot; one run at gfx=low, one at gfx=high, 10 of 10 checks): the grid during the countdown, a battle (P3/6
  side by side with Nils Haugen, 0.01 s), a win in 2:02.733 paying $4,600 with the gold (five place rewards), the
  podium (You, Nils Haugen, Kai Ostrom), R, Esc. Script time: the field's step 1.05-1.11 ms (six cars, the
  autopilot's input included); the AI engines 1.04-1.18 µs a sample, 1.24-1.42 ms a frame at 60 fps for the 3 voices
  heard (the two farthest are paused); with the player's car (0.75 ms in v6.12.0) and the rest a frame stays far under
  16 ms. Not measured on a real graphics card. The e2e `menu`, `economy`, `upgrades` and `terminal` scenarios pass
  unchanged.

## How v6.12.0 (sound and music) was verified

Nobody listened: everything here is measured (see Known limitations). The game's sound was recorded with Movie Maker
(`scenario=audio` under `--write-movie`, lockstep: every frame 1/60 s of game and 800 samples at 48 kHz) on a copy of
the project at 640 x 360, and analysed in Python (levels of the recorded AVI's audio, the engine's pitch against the
rpm the frames logged, spectrograms with the firing frequency drawn over them).
- **Engines** (`tests/test_world.gd`, each car on load at a third and two thirds of its redline): the firing
  frequency stands out of the spectrum by 25-44 dB and doubles exactly with the rpm (Racer 144 / 287 Hz, Kestrel 110
  / 219, Thunder 175 / 350, Drifter 89 / 177, Dune 79 / 159, Vortex 322 / 644); levels -15.2 to -18.3 dBFS RMS
  (within 3.1 dB of each other); a gear change 369 → 262 Hz (× 0.71, the rpm's ratio) with the load gone in the
  shift; the limiter cuts 64 of 219 firings; the Thunder pops 11 times on a lift, never on load; the Drifter's turbo
  spools to 0.83 and falls to 0.10 on a lift (one blow-off); nitro 4.0 dB louder and 2.1 dB brighter; engine braking
  -22.8 dBFS; the same inputs give the same samples. Script time 1.4-2.0 µs a sample (0.6-0.8 ms a frame at 24 kHz).
- **In a race** (Movie Maker, the medal autopilot; Seaside Stunts with the Drifter, Mountain Pass with the Dune): the
  engine's pitch is within 50 cents of the sim's firing frequency in 99 % of 679 and 1,125 windows (median error 3.1
  and 2.3 cents); at every upshift (7 and 19) the pitch drops, 57-58 ms after the rpm does (median; 3.5 frames: the 50
  ms the engine is rendered ahead and the mix); the engine never ran dry. The first recording found it 8 frames late: an
  `AudioStreamGenerator`'s ring is a power of two (8,191 frames for 0.25 s at 24 kHz), so `CarAudio` filled it 91 ms
  further than meant; it now counts from the empty ring (`queued()`; `tests/test_world.gd` checks 50 ms).
- **Levels** (the recording, after the master volume, defaults): menu music RMS -23.5 dBFS (peak -10.2); race 1
  -18.6 dBFS (peak -1.4), race 2 -18.9 (peak -1.1), engine bus -17.9 / -18.2, effects -20.0 / -21.0, music -18.7 /
  -18.5; a flat-out wall hit with the Thunder at 64 m/s peaks at -0.5 dBFS (the limiter's ceiling; nothing at full
  scale anywhere); Music at 0: the mix silent (-200 dBFS); the window in the background: digital silence.
- **Timing**: the countdown's beeps 1.000-1.017 s apart; every checkpoint, lap and finish chime in the frame its gate
  is taken (7 of 7, 12 of 12), the checkpoints raising the effects bus 4.4-17.3 dB within 83 ms; the medal stinger
  0.883 s after the finish (`STINGER_AT` 0.9 s, within a frame) with the music down to -11 dB; the wall hit in its
  contact frame, +9.1 dB within 83 ms; the races' events: 9 blow-offs, 6 landings, 16 and 14 nitro lightings, gravel
  on 586 frames of dirt and snow on 1,189 frames of snow (none on 4,865 of asphalt), wind up to 0.49.
- **The AI car** (`Race the AI` with a Racer network): its engine positional (`AudioStreamPlayer3D` at the AI car's
  model, level 0.6, 16 kHz, 482 updates in the run), the best-run ghost silent. All 54 checks of the third recording
  pass (the second stopped race 2 after 1,200 s of real time: the limit is in game time now).
- **Headless** (`tests/test_game.gd`): buses and the limiter, the volume law, saved volumes (and applied when the
  game starts: the first e2e `settings2` run found they weren't, `GameAudio._ready` ran before the save was read), the
  background mute, every file, the pools and voice limits, the queue, music levels and cross-fades, an app race's
  sounds step by step, the shop's sounds, quitting mid-race. No audio errors with the dummy driver.
- **Settings** (`tests/test_ui.gd`, e2e `settings1` / `settings2` and `audio`): the five rows, keys, pad, a click on a
  bar, two columns at 1280 x 720 (a real frame: every row on screen, no scrolling), one column at 1024 x 600 (scrolls,
  the picked row kept in view); the Music volume and the mute off survive a restart.
- **Cost** (e2e `perf`, Night Highway): 1.9 ms of script time a race frame at 60 fps, of which the car's sound is
  0.75 ms (1.8-1.9 µs a sample); 1.4-1.6 ms before v6.12.0.
- Clips (not in git): the menu music, the first 30 s of both races and the wall hit as Ogg files, the races' Engine
  bus as float WAV.

## How v6.11.0 (car upgrades) was verified

- **What a level does** (`tools/upgrades.gd`, new, 447 s on 3 threads: `tools/car_stats.gd`'s measurements of every
  car stock, engine 1-3, tyres 1-3, nitro 3 and everything at 3; the engine and tyre rows are `Upgrades.MEASURED`,
  `--check` compares): to 200 km/h, engine 3 against stock, Racer 9.78 → 8.33 s, Kestrel 11.28 → 9.30, Thunder 8.20 →
  7.18, Drifter 9.23 → 7.98, Dune 12.68 → 10.28, Vortex 6.22 → 5.40 (each level 4-8 % on the one before); top speed
  277.7 → 289.5, 230.2 → 237.7, 312.7 → 327.9, 264.3 → 275.7, 222.4 → 231.6, 321.4 → 342.0 km/h; tyres 3, the 30 m / 120 m
  skidpads, Racer 1.68 / 1.58 → 1.89 / 1.73 g, Kestrel 1.78 / 1.59 → 2.00 / 1.71, Thunder 1.47 / 1.56 → 1.69 / 1.74,
  Drifter 1.59 / 1.52 → 1.82 / 1.67, Dune 1.71 / 1.43 → 1.92 / 1.58, Vortex 1.68 / 1.75 → 1.90 / 1.98 (2.6-5.0 % a
  level); nitro 3: every tank 30 % longer (Racer 5.0 → 6.5 s, 145 → 223 m on one tank). Loose grip 3 on dirt (30 m
  skidpad / 100-0 km/h): Racer 1.15 → 1.32 g / 29.8 → 27.2 m, Kestrel 1.26 → 1.45, Thunder 0.90 → 1.04, Drifter 1.15
  → 1.32, Dune 1.63 → 1.67 (capped at its asphalt grip), Vortex 0.89 → 1.03; on snow +14-16 % for every car (the Dune
  1.21 → 1.40). Tyres 3 change nothing on dirt and snow (within 0.7 %), as meant. Drift held changes little (Racer
  0.83 → 0.73 s with everything at 3; the Vortex's engine 3 alone 1.22 → 1.55 s: more power holds a slide longer).
- **Laps** (`tests/test_sim.gd`, the medal autopilot at 20 m/s² and lookK 0.75 with nitro, everything at 3 against
  stock): Rookie Oval Racer 2:11.417 → 2:06.283, Thunder 2:09.717 → 2:04.950, Dune 2:19.683 → 2:12.433; Ramp Rally
  Racer 3:10.833 → 2:56.717, Thunder 3:17.417 → 3:05.733, Dune 3:03.383 → 2:55.117. `tools/upgrades.gd --laps --quick` (the medal autopilot's best race of 10 settings with nitro, 4 tracks × 6 cars,
  863 s on 3 threads): everything at 3 is 4.0-8.1 % quicker for every car on every track (Rookie Oval 5.3-7.1 %,
  Technical Trial 4.8-6.9 %, Ramp Rally 4.1-8.1 %, Hairpin Valley 5.6-7.0 %; the Racer on Rookie Oval 2:11.417 →
  2:03.138, on Ramp Rally 3:09.200 → 2:53.932); one part at level 3: tyres 3.4-5.4 % on the two asphalt tracks
  (0.5-3.7 % on the dirt and snow ones), engine 0.6-2.2 %, loose grip 1.2-4.1 % on Ramp Rally and Hairpin Valley (the
  Dune 0.25 % on Ramp Rally; nothing on asphalt, as meant), nitro 0-0.8 % (the Vortex 0.18 % slower on Technical
  Trial: noise of the setting search). The steps against a wall and the largest sideslip of the fastest run go both
  ways (the Racer on Ramp Rally 279 → 0 wall steps, the Thunder on Technical Trial 138 → 47; the Drifter on Rookie
  Oval 39 → 103, its slip on Hairpin Valley 25° → 38°): the autopilot's settings were tuned on stock cars and the
  tool keeps the fastest run, not the cleanest (see Known limitations).
- **Stability** (`tests/test_sim.gd`, every car with everything at 3): 240 jumps, no bounce, no spin, at most 29.5° of
  turn with a steer key held (limit 35°); braking hard in a 120 m curve from 0.45 g no car spins (sideslip at most
  1.2° on asphalt, 1.5° on dirt, 1.9° on snow); keyboard lane keeping: no slide, and no car weaves more than 0.5°
  beyond its stock self (the Racer with tyres 3 weaves 5.05° against 4.89° at 120 km/h with a 20 m look-ahead,
  sliding 2°: the old fishtail test's 5° line counted it as one, see Known limitations).
- **Specs** (`tests/test_sim.gd`): every part, level and car changes only its own keys by the exact formula; max_speed,
  mass and brakes never; tyres + loose grip on dirt = loose grip alone; level 0 is the stock spec object; on all-asphalt
  Rookie Oval loose grip 3 gives the Dune's race bit for bit; nitro 3 refills 1.30 × the tank for the same points.
- **FleetSim** (`tests/test_ai.gd` "FleetSim with upgraded cars"): every car at 4 upgrade sets reaches FleetSim with
  every number the same; lockstep training of an upgraded Racer on Ramp Rally and an upgraded Thunder on Hairpin
  Valley: states, sensor inputs, fitness, reasons and history the same; every car with everything at 3 over Ramp
  Rally's dirt, sliding (12 drives of 600 steps, 4038 with an axle on dirt): the same at every step. No native change.
- **Prices and buying** (`tests/test_sim.gd`): rising, multiples of $50, the Racer's base $12,000, the Vortex's engine 3 ×
  3 the Kestrel's; $248,200 for everything against $94,000 for the cars, 3.4 gold + Expert careers (2.0 author +
  Elite) with the cars; buying: not without the money (says how much), in order, not past 3, not for a car not owned,
  read back from the file; the save migration from versions 4 and 3 and 5 kinds of junk; reset makes every car stock.
- **Ghosts**: an upgraded Racer's run on Ramp Rally (2:56.717 against 3:10.833 stock) is saved with `up` [3, 3, 3, 3]
  on the record and the ghost; after the car went back to stock the ghost replays it within 2.3 cm at every step.
- **The app and the terminal** (`tests/test_game.gd`): the chips through the app (locked, short of money, asks first,
  Cancel, yes, MAX), Drive / Race the Rookie AI (its car stock) / Watch the AI and Race my AI with the upgraded car;
  every `upgrade` form, 11 bad lines, `buy <car> <part>`, the `status` row, Tab, reset.
- **The picker** (`tests/test_ui.gd`): four chips at level 0 with prices in place of the description at 1280 x 720,
  tooltips, the store's buying, grey prices when short, MAX, the card's green bars and upgraded top speed, a locked
  car's chips off and its description shown, the pad down to the chips and up again, both rows at 1366 x 768.
- **The model** (`tests/test_world.gd`): no parts on a stock car or a ghost; with everything at 3, 840-2,736 more
  triangles in one more skinned mesh with the car's material; mud flaps on four cars; fewer on low detail.
  `tests/visual/car_studio.gd up=3,3,3,3` was looked at from the side and behind.
- **End to end** (`tests/e2e/game_e2e.gd` `upgrades`, 205 s with `gfx=low`): a new career at $0 shows the Racer's four
  chips greyed and the Kestrel's off; the medal autopilot drives the stock Racer's author run on Rookie Oval (2:01.867,
  the author time, clean); with the money it earned and more from the terminal ($33,050) the chips fit 1280 x 720,
  each of the 12 clicks asks first and buys ($28,050), the chips read MAX and the card's bars grow (speed 0.60 →
  0.69, acceleration 0.51 → 0.81, grip 0.55 → 0.85, nitro 0.74 → 0.97); the same autopilot settings in the upgraded
  car: 2:00.250, 1.3 % quicker (the check asks for 0.5 %: this run touched the walls 9 times, the stock one never;
  the first draft's 2 % line failed once with `gfx=high`), an author medal, the record's `up` [3, 3, 3, 3]; R races
  its ghost, at most 0.006 m from the car. Screenshots: `docs/screenshots/upgrades.png` (every part at MAX) and the
  ask, race and finish screens, all looked at.

## How v6.10.0 (dirt and snow polish) was verified

- **Brakes** (`tests/test_sim.gd`, against the v6.9.0 distances it keeps as a table, `V69_BRAKE100`;
  `tools/car_stats.gd --surface=dirt|snow`): 100-0 km/h on dirt 29.8 / 27.3 / 37.7 / 30.0 / 27.4 / 37.2 m (Racer,
  Kestrel, Thunder, Drifter, Dune, Vortex; v6.9.0 34.0 / 31.2 / 43.0 / 34.8 / 31.2 / 42.4: 12-14 % shorter), on snow
  36.6 / 32.8 / 47.1 / 34.5 / 28.7 / 47.1 m (43.0 / 38.5 / 55.2 / 40.5 / 33.8 / 55.2: 15 % shorter). The test wants
  10-20 % on every car and surface, the Dune shortest on snow and within 0.2 m of the shortest on dirt, the Thunder
  and the Vortex longest. Asphalt is bit for bit as before (`car_stats.gd` on asphalt gives v6.9.0's numbers for all
  six cars: 30.7 / 27.7 / 33.8 / 33.1 / 31.7 / 28.8 m; the medal times of the eight asphalt tracks are byte for byte
  the same and the v6.5 medal hashes of the asphalt tracks still match). Braking flat out from 0.45 g in a 120 m
  curve: in v6.9.0 five of six cars spun on snow and the Thunder and Vortex on dirt; now none, at most 1.7° of
  sideslip on dirt and 2.5° on snow (a test).
- **Walls** (`tests/test_sim.gd`): coasting at 108 km/h into a wall at 11° and scraping it for 2 s, the Racer loses
  11.3 m/s on asphalt (as before), 7.1 on dirt (v6.9.0 10.7) and 5.4 on snow (7.1). Walls still cost time: the medal
  autopilot's lap against never braking (riding the walls), Racer, one lap: Hairpin Valley 1:21.967 / 1:26.900, Ramp
  Rally 1:05.950 / 1:09.233, Mountain Pass 1:55.217 / 1:58.283, Canyon Run 1:29.950 / 1:39.300, Forest Rally 1:09.683
  / 1:11.633, Northern Lights 1:07.650 / 1:07.783 (v6.9.0: +0.433 s, now +0.133 s), Summit Rush 1:49.317 / 1:53.017.
  With the Vortex and the Thunder never braking is faster on Northern Lights (see Known limitations).
- **FleetSim** (`tests/test_ai.gd` "FleetSim on dirt and snow: every car", now with Northern Lights): every car over
  the entries and exits of the loose stretches of Ramp Rally, Hairpin Valley, Mountain Pass and Northern Lights (72
  drives of 900 steps; 38231 steps with an axle on loose ground, 3962 of them braking, 891 touching a wall) is the
  same in FleetSim as in GDScript at every step. All four libraries were rebuilt (Linux and Windows, debug and
  release; `version()` "trackrush-native 4", checked by a test).
- **Medal times** (`tools/medals.gd --update --jobs=3` for the seven surface tracks): the eight asphalt tracks'
  entries are unchanged (JSON compared); the new author times (Racer / Kestrel / Thunder / Drifter / Dune / Vortex,
  against v6.9.0): Hairpin Valley -3.68 / -4.10 / -3.27 / -4.33 / -1.82 / -3.73 s, Ramp Rally -1.48 / -1.57 / -2.57 /
  -2.17 / +0.03 / -3.87, Mountain Pass -0.70 / -0.12 / -1.27 / -0.50 / -0.05 / -0.98, Canyon Run -0.42 / -0.95 / -1.52
  / -0.15 / +1.78 / -0.93, Forest Rally -3.45 / -2.33 / -7.73 / -1.35 / +2.00 / -8.28, Northern Lights -2.53 / -1.35 /
  -6.22 / -0.53 / -0.25 / -9.32, Summit Rush -1.88 / -1.57 / -2.85 / -2.62 / +0.67 / -3.80.
- **AI opponents** (`tools/opponents.gd levels` for the seven tracks, all six cars): all 42 recalibrated; the
  Drifter's Forest Rally network was retrained (`--train --retrain`, 80 generations, 3:11.133 against the author's
  3:14.500) because its Elite came out at 1.066 × the author time, slower than gold. Rookie 1.582-1.618 × the author
  time, Amateur 1.384-1.415, Pro 1.238-1.261, Expert 1.118-1.143, Elite 0.988-1.021, each level slower than the one
  above on every track and car; `--check` reproduces every stored time (496 s). Opened tracks and paid rewards are in
  the save file and nothing touches them (`Car.PHYSICS_VERSION` stays 3, so records and ghosts set before still
  count).
- **The screen overlay** (`tests/test_world.gd`, a ScreenGrime fed car poses on Ramp Rally and Hairpin Valley): 3 s on
  dirt at speed, 20 splats and a film of 0.66; after 2.5 s on asphalt none left and the film at 0.12, nothing at all
  after 6.5 s; nothing inside the keep-out ellipse at any time; the AI car close ahead raises it (standing on the
  dirt: no mud; a car 12 m ahead at 108 km/h: 0.82 of its dust, 10 splats; none from a car behind or on asphalt, none
  from 50 m); Low graphics keeps it at 8 or fewer (cap 12); the setting off draws nothing; 4 s on snow: 21 flecks and
  frost at 0.65, no mud. The chase camera stays still on dirt at 126 km/h (no rumble) and still shakes on a wall hit.
  The AI opponent's ghost throws up dust on dirt (19 puffs); the best-run ghost none.
- **The barriers** (`tests/test_world.gd`): on a surface track they carry the grime shader with the same vertex
  colours as the track built all-asphalt and the dirt and snow weights in the alpha (Ramp Rally: 30632 vertices dirty;
  Hairpin Valley: 17248 snowy); an all-asphalt track keeps the plain material.
- **Settings and jumps** (`tests/test_ui.gd`): the new row is on by default, Enter turns it off and on and emits the
  setting; the rows below moved one down. Jumps (`tests/test_sim.gd`, every car): the test's slow driver now takes a
  surface track's grip into account (`Autopilot.basic` with the car's spec), as the Vortex hit a wall on Forest
  Rally's dirt at 41 m/s with the old one and took off sideways; 240 jumps, no bounce, no spin, at most 28.5° of turn.
- **End to end** (1280 x 720): `surfaces` with `gfx=high` 16 passed (Ramp Rally with the Dune: 64 dust puffs, 28 mud
  splats and a film of 0.70 on the dirt, none in the middle, no camera shake; back on asphalt the screen was clean
  after 22.8 s of real time at the software renderer's frame rate (the overlay's step is capped at 0.1 s a frame, so
  about 2 s of its time); Hairpin Valley with the Racer: 26 snow puffs, 19 flecks, frost 0.55); `races` 108 passed
  with `gfx=low` on Hairpin Valley, Northern Lights and Ramp Rally with the Racer and the Dune (every finish equals
  the new author time to the millisecond, e.g. Hairpin Valley 3:54.500 and 3:48.050); `settings1` 6 + `settings2` 7
  (the new row turned off, still off after a restart and in the save file); `menu` 28, `modes` 29, `economy` 21. The
  first `surfaces` run failed only its wait for the clean screen (20 s of real time at about 0.7 frames a second); it
  now waits up to 120 s and reports the time.
- **Pictures** (`tests/visual/world_preview.gd`, now with `grime=` and `slip=`, and the e2e shots at 1280 x 720,
  `gfx=high`, all looked at): the overlay was toned down twice (its first shapes read as leaves and bubbles, the frost
  as lightning; now metaball lumps with droplets and drips, and a grainy frost haze), the barrier mud went from
  blotches to drops. `docs/screenshots/screen_mud.png` and `screen_snow.png` are from `scenario=surfaces`;
  `border_old.png` (v6.9.0, from a copy of that version) and `border_new.png` are `world_preview` from the same camera
  on Ramp Rally.

## How v6.9.0 (a faster bronze) was verified

- **The medal times** (`tools/medals.gd -- --factors`, about a second): 90 of 90 bronze times rewritten, 0 gold, 0
  silver; a diff with the bronze values masked shows only the method line (the factors line says 1.3); recomputed
  independently (1.3 × the author time, rounded to the millisecond half up as JS does, then up to a whole second):
  0 differences; 13-54 s faster than before. `-- --factors --check` reports a file made with other factors as out of
  date (exit 1). `tests/test_sim.gd` "a faster bronze medal": the factors (gold 1.06, silver 1.2 unchanged), the file's
  factors and method (and `method_text()` makes the same line), Rookie Oval with the Racer 2:01.867 / 2:10 / 2:27 /
  2:39, all 90 bronzes faster than before and slower than silver; the v6.5 medal hashes of the ten kept tracks still
  match once their bronze is put back to 1.5 × (`Medals.WEB_FACTORS`), and every track's bronze is 1.3 ×.
- **The browser comparison** (`node tools/parity/dump_medals.mjs` then `tools/medals.gd -- --tracks=rookie-oval,banked-speedway
  --cars=racer,kestrel --js=...`, 100 s): 4 of 4 entries identical (author, gold, silver, winning setting, steps, wall
  steps), "not compared: bronze (1.3 × the author time here, 1.5 × in the browser)", exit 0. The test checks that
  `compared_medals()` is author, gold and silver.
- **A player from before** (`tests/test_sim.gd`, its own save file): a v6.8.0 save with 3:03.000 on Rookie Oval (the
  old bronze), Hairpin Valley opened and the bronze paid: no medal now and the next medal to aim for is bronze at
  2:39, Hairpin Valley still open, $300 / 10 pts still there; the same time again pays and opens nothing; a 2:39
  bronze pays nothing (paid before) and a silver then pays only silver ($500). A save from v6.7.0 with the same 3:03
  (no `tracks_open` yet) opens nothing after Rookie Oval; a track with a best time (Ramp Rally) stays open. The v6.8.0
  stickiness test (bronze patched 30 s faster) still passes.
- **The AI levels** (all 90 tracks × cars, their stored times against the new medals): Rookie 1.58-1.62 × the author
  time, slower than bronze everywhere (at least 1.212 × bronze); Amateur 1.385-1.414 ×, slower than bronze
  everywhere (at least 1.058 ×), so "between silver and bronze pace" had become false; Pro 1.237-1.265 ×, between
  silver and bronze everywhere (was "about silver medal pace"); Expert between gold and silver; Elite at gold or
  faster (36 at the author time or under). Not recalibrated; the Amateur's and Pro's texts changed and
  `tests/test_ai.gd` checks every level's text against every track and car.
- **End to end**: `scenario=unlock` takes the new bronze with a faster slow autopilot (`Autopilot.basic`, corner grip
  13 m/s², 50 m/s at most): 2:32.900 against bronze 2:39 and silver 2:27, the same to the millisecond as a headless run
  (which also gave v6.8.0's 2:49.750 for 11 m/s² and 40 m/s; 55 m/s with 11 m/s² only reaches 2:38.283); its 17 checks
  pass, the finish panel shows a bronze and Hairpin Valley unlocked. `economy` (21) pays and opens as before; the
  HUD's target in its race reads BRONZE 2:39.000. `surfaces` with `gfx=low` passes twice: the snow-spray check now
  takes the most puffs alive over 12 frames (8 and 9) against a threshold scaled by the quality's share (3 at low, 6
  at medium, 8 at high); the dust peaked at 19. Screenshots retaken: `docs/screenshots/menu.png` and `finish.png`
  (from `economy`: Seaside Stunts' medal times 1:08.233 / 1:13 / 1:22 / 1:29), `locked.png` (from `unlock`: Hairpin
  Valley 5:10) and `terminal.png` (`terminal` with `gfx=high`: the Rookie Oval panel behind it).

## How v6.8.0 (unlocking tracks) was verified

- **The rule and the save file** (`tests/test_sim.gd` "tracks open one at a time", on its own save file): a new
  career has only Rookie Oval open; no medal opens nothing; bronze (and author) on Rookie Oval opens Hairpin Valley
  once (announced once: `claim` returns the id only when it was locked); a medal on a locked track opens nothing;
  silver on Hairpin Valley opens Ramp Rally; the list is in the file's career (still version 4) and read back; the
  last track opens nothing. **Sticky**: the bronze that opened Hairpin Valley earns no medal once `medals.json`'s
  bronze is 30 s faster (patched in memory), and Hairpin Valley stays open; also when the record moves to the archive
  (another signature). **The upgrade** of a v6.7 save: Rookie Oval at bronze, Hairpin Valley driven without a medal,
  an archived Ramp Rally time under today's bronze, an archived Technical Trial time without a medal, an unknown car
  on Coastal GP, the Kestrel's bronze on Canyon Run and three kinds of junk open exactly Hairpin Valley, Ramp Rally,
  Banked Speedway, Technical Trial, Coastal GP, Canyon Run and Night Highway (8 open), stored in the file; a version 3
  save the same way; the flag opens all 15. **Junk**: five non-lists are worked out again; a list keeps known and
  unknown ids once each. **Terminal and reset**: `unlock tracks` opens all 15, a gold while the flag is on opens the
  next track for good without an announcement, `reset_career` turns the flag off and keeps what medals opened.
- **The menu and the finish panel** (`tests/test_ui.gd` "locked tracks", the in-memory store): its default is every
  track open (so the older interface tests are unchanged); with Hairpin Valley opened, tiles 3-15 are locked with
  "Bronze on 02" ... "Bronze on 14" and a tooltip; 3 picks locked Ramp Rally (its panel's note, Drive LOCKED, not the
  primary style); Enter still emits drive (the app refuses); the arrows move over locked tiles; Race the AI's tooltip
  says the track is locked, Watch the AI's doesn't; a car for sale shows LOCKED / BUY first on a locked track; NEW
  until picked or the menu is left. The finish panel's line ("Lighthouse Bay unlocked", "track 11 is open: pick it
  on the menu"; only the first part 480 px wide) with the tallest payout fits: 693 px at 1280 x 720 (+30), 522 at
  800 x 600 and 1024 x 600 (+26), 795 at 480 x 800 (+30).
- **In the app** (`tests/test_game.gd` "the app: the tracks open one at a time", a new save file): 14 tiles locked;
  Hairpin Valley picked: the panel's note, Drive LOCKED; Drive, Race the Rookie AI and Enter are refused with the
  message; Watch the Rookie AI drives Hairpin Valley; Train the AI opens on it; Rookie Oval drives, the medal
  autopilot's run opens Hairpin Valley (finish state and panel, read at 1280 x 720: the headless window the panel
  gets depends on the tests run before it, and 520 px or narrower shows only "Hairpin Valley unlocked"), the tile is NEW, picking it clears NEW and Drive
  reads DRIVE, leaving the menu clears a NEW too. The career test opens Seaside Stunts first and checks its author run
  opens Forest Rally; the terminal tests check the new `status` row, the reset warning and that a reset keeps the
  medal-opened track. `tests/test_ai.gd`: the training screen's Race best races on Rookie Oval and, on locked Hairpin
  Valley, gives a note instead (Watch best still works there).
- **End to end** (`scenario=unlock`, 1280 x 720, 17 checks, 175 s with `gfx=low`): a new career shows 14 locked tiles;
  2 picks Hairpin Valley (its note, LOCKED); with the lock note on each of the 14 locked tracks the menu still fits
  without scrolling (the lowest button ends at 718 px; the note is 66 px high, above the stats); Enter and a click on
  Race the Rookie AI are refused with the message; Watch the Rookie AI (clicked) drives Hairpin Valley, Train the AI
  (clicked) opens there; a slow autopilot (`Autopilot.basic`, 40 m/s at most) takes bronze on Rookie Oval in 2:49.750
  (bronze 3:03): the finish panel says Hairpin Valley unlocked; back on the menu it is NEW and Ramp Rally locked;
  2 picks it (NEW gone), Enter drives it; the save file holds `tracks_open: ["hairpin-valley"]`. `scenario=economy`
  now also checks that its Elite gold opened Hairpin Valley and, after opening tracks 3-12 itself, that the Seaside
  Stunts run opened Forest Rally (the menu: Forest Rally NEW, the last two locked). The other scenarios open every
  track first (`unlock tracks`). Screenshots: `docs/screenshots/menu.png` and `finish.png` (from `economy`, new: the
  NEW tile, the locked tiles and the unlock line; the five reworked tracks' minimaps are current), `locked.png`
  (from `unlock`) and `terminal.png` again (from `terminal` with `gfx=high`: `status` now ends with the Tracks row,
  "1 of 15 open; next: Hairpin Valley (bronze on Rookie Oval)", and the tiles behind it are locked).

## How v6.7.0 (the terminal) was verified

- **Commands** (`tests/test_game.gd` "the terminal's commands", on its own save file): the table (10 commands, each
  with help, usage and a method), an empty line, `help` and `help money`, an unknown command (`mony 5000`: "Did you
  mean money?"; `xyzzy`: no guess), money and points up, down (stopping at 0 and saying so), `set`, any case,
  commas / sign / `$` / `_`, the largest amount (1,000,000,000 at a time), 14 bad amounts (letters, decimals, two
  numbers, none, below 0 for `set`, too big, `5k`, full-width digits) each giving one error and changing nothing;
  `car` (the list), `car Vortex`, again, `car bus`, two cars, `car all`; `buy` short of money (it says how much and
  what to type), bought, again, unknown; `unlock` / `unlock everything` (errors), `unlock tracks`, `unlock cars`,
  `unlock all` (in the file, version 4), again; `status` with a gold and a bronze on Rookie Oval (`medal_counts`);
  `reset career` (only warns), bad `reset` / `confirm` lines, `Reset Career CONFIRM` (records stay); `clear`, `exit`;
  15 Tab cases; 18 odd lines (control characters, BBCode, 300 characters, emoji) answered with known line kinds.
- **The save file** (`tests/test_sim.gd`): a v6.6 file has the flag off; `unlock_tracks` turns it on once, it is in
  the file's career (still version 4) and read back; off removes the key; five junk values read as off;
  `reset_career` gives $0, 0 points, only the Racer, the flag off and nothing paid (a gold pays $1,600 again on
  Rookie Oval) while the record, settings and AI network stay.
- **The screen** (`tests/test_ui.gd`, key events pushed through the viewport to the focused input): typing and
  Enter run a line, the log shows it and the result (a table row too), `changed` is emitted, the history keeps a
  repeated line once and the last 50, Up / Down step through it and back to the draft, Tab completes and lists
  several matches, `` ` `` and Esc type nothing into the input, Backquote / Escape / PadB / PadStart close it and release
  the focus, other keys don't, a command can clear or close it, Ctrl+L clears, the log keeps the last 300 lines, no
  commands is not an error. On the menu: `` ` `` opens it; O, H, C, 3, Enter and → typed into it never reach the menu; Esc
  closes it; `` ` `` over Settings opens and closes it; the pad's A on the Terminal row opens it, B closes it and then
  Settings; `` ` `` on the Controls screen does nothing; `exit` + the Enter that ran it closes it without driving (that
  frame's keys are dropped: `MainMenu._terminal_was_open`), the next Enter drives; leaving the menu closes it.
  `MenuInput.key_code(KEY_QUOTELEFT)` is "Backquote" and `menu_terminal` maps the key.
- **In the app** (`tests/test_game.gd` "the app: the terminal"): the app hands over the commands; money, points,
  `car dune`, `buy kestrel`, `reset career confirm` (the picked Dune shows LOCKED) and `unlock all` change the
  menu's header and Drive button at once; `` ` `` over Settings and the Terminal row; `exit` + Enter stays on the menu; in a
  race `` ` `` (and its action) changes nothing: 10 more race steps, no terminal; back on the menu it is closed.
- **End to end** (`scenario=terminal`, 1280 x 720, 34 checks: 69 s with `gfx=low`, 478 s with `gfx=high`): from a new career, `` ` `` opens it with the input focused;
  typed key events run help, money 25000 (header and save file at once), points 200, a typo, a bad number,
  status; the typed letters and Enters never reached the menu; Up / Down and Tab; `` ` `` closes and reopens it with
  nothing typed; the money buys the Kestrel on the car picker; Settings fits 1280 x 720 without scrolling and shows
  the Terminal row; its Open button (clicked) opens the terminal over Settings, where buy dune is $3,000 short,
  money 3000 and buy dune buy it; Esc back to Settings, `` ` `` opens and closes it there; the pad opens it from the row
  (A) and closes it (B); exit + Enter doesn't drive; Drive with the Dune: `` ` `` in the race does nothing (the race steps
  on). Screenshots: the terminal over the menu (`docs/screenshots/terminal.png`), Settings with the Terminal row,
  the terminal over Settings.
- **Fit** (real frames under xvfb): the Settings content is 668 px in a 720 px window at 1280 x 720 (it was 748 with
  the old spacing: Settings now uses its compact spacing up to 760 px high and a tighter one up to 640), 596 in 600 at
  1024 x 600, 748 in 768 at 1366 x 768; the terminal's panel is 558 px at 1280 x 720 and 474 at 1024 x 600 (its log
  is half the window's height, 140-460 px); the Controls screen, with its Terminal row and tip, is 700 px in 720 at
  1280 x 720 (a longer first wording was 735 and scrolled).

## How v6.6.0 (more forgiving corners) was verified

- **Which corners** (`tools/corners.gd --sweep` on v6.5.0's tracks and medal file: every corner under 45 m, driven by
  the medal autopilot with all 50 settings of the sweep and all six cars, 300 runs a track): the hairpins were hit on
  65-96 % of laps (Technical Trial's 92-93 %, 17 steps of wall contact a lap each; Canyon Run's 96 %, 20 steps;
  Mountain Pass's 65-66 %), Hairpin Valley's 16 m switchbacks on 87-100 % and its snowy ridge corner on 99 % (29.5
  steps, 2.5 hits a lap, the worst corner of all). The author runs' lowest speed in the hairpins was down to 1-2 km/h
  (Technical Trial, Grand Marathon: the autopilot stops against the wall).
- **Design** (`tools/gen_tracks.gd`, all design rules pass; `tools/corners.gd` measures the tightest radius over ±2
  samples, so a 24 m turn reads 23.8 m):

  | Track | Corner | Radius | Road | Length |
  | --- | --- | --- | --- | --- |
  | Hairpin Valley | 6 switchback corners / 2 hairpins / ridge corner | 16.0 → 21.8-22.0 / 16.9 → 23.8 / 39.4 → 38.6 m (banked 12°) | 13 → 15 m | 2,417 → 2,435 m a lap |
  | Technical Trial | 2 hairpins | 15.0 → 23.8 m | 14 → 16 m | 2,591 → 2,699 m a lap |
  | Grand Marathon | hairpin / the two rights | 15.9 → 23.8 / 19.8 → 23.9 m | 15 → 17 m | 7,468 → 7,491 m |
  | Mountain Pass | 3 hairpins up / 3 down | 17.9 → 23.8 / 19.0 → 24.8 m | 13 → 15 m | 4,783 → 4,925 m |
  | Canyon Run | hairpin / its two rights / turnaround | 13.0 → 23.7 / 20.0 → 25.8 / 21.9 → 27.8 m | 10 → 13 m (turnaround 10 → 12 m) | 2,853 → 2,896 m a lap |

  Hairpin Valley's ridge corner was first made 55 m: the sweep then showed 63 steps of wall contact a lap there
  instead of 29.5 (a faster arrival, the same slide on the snow, all hits on the outer wall). Variants measured with
  the Racer, Thunder and Vortex over the 50 settings (steps / hits a lap in that corner): v6.5 40 m 40.9 / 3.26, 55 m
  86.9 / 6.01, 55 m banked 8° 24.6 / 2.21, 40 m on 15 m 24.6 / 2.19, 40 m banked 8° 7.3 / 1.04, **40 m banked 12°
  5.4 / 0.85** (kept). Banking the snowy switchback pair 10° only took 18.7 to 13.4 there and was not kept.
- **After** (the same sweep on the new tracks and medal file; wall-contact steps per lap, the share of laps that hit,
  the lowest speed averaged over the runs):

  | Corner | Steps a lap | Laps hit | Lowest speed |
  | --- | --- | --- | --- |
  | Hairpin Valley switchbacks (asphalt) | 10.3-15.1 → 6.1-9.6 | 87-88 % → 77-80 % | 23-27 → 34-40 km/h |
  | Hairpin Valley switchbacks (snow) | 8.9-11.8 → 7.9-9.8 | 99-100 % → 98-99 % | 11-13 → 17-19 km/h |
  | Hairpin Valley ridge corner (snow) | 29.5 → 4.6 | 99 % → 71 % | 43 → 61 km/h |
  | Hairpin Valley hairpins | 17.2-17.3 → 11.6-11.9 | 93-94 % → 90-91 % | 17 → 27 km/h |
  | Technical Trial hairpins | 16.8-17.4 → 10.8-11.2 | 92-93 % → 88-89 % | 14 → 27 km/h |
  | Grand Marathon hairpin / rights | 13.3 → 8.5 / 8.4-9.9 → 6.2-8.5 | 91 → 87 % / 80-82 → 76-77 % | 17 → 28 / 33 → 38-40 km/h |
  | Mountain Pass hairpins | 9.0-9.7 → 6.8-7.6 | 65-66 % → 59 % | 48-51 → 60-63 km/h |
  | Canyon Run hairpin / its rights | 20.3 → 11.2 / 10.8-11.5 → 6.7-7.3 | 96 → 91 % / 78-79 → 68-70 % | 13 → 30 / 45-46 → 57-59 km/h |
  | Canyon Run turnaround (dirt) | 5.8-6.0 → 4.8-5.1 | 85 % → 79-80 % | 40 → 48-49 km/h |

  The whole track, steps of wall contact a lap over the sweep: Hairpin Valley 140.0 → 82.2, Technical Trial 104.2 →
  92.4, Grand Marathon 146.6 → 137.7, Mountain Pass 147.9 → 133.0, Canyon Run 159.1 → 139.2; the corners left alone
  read the same before and after (within 0.5 a lap). The author runs alone (one setting each, the fastest) are a
  noisier measure: their wall contact a lap (mean of six cars) went 82.7 → 33.6 on Hairpin Valley, 52.6 → 38.8 on
  Technical Trial, 86.7 → 79.8 on Grand Marathon and 110.3 → 88.3 on Mountain Pass, but 46.3 → 97.9 on Canyon Run,
  where the fastest settings are now more aggressive ones that lean on the S-bends and canyon walls left alone (in
  the reworked corners themselves they hit about as before). Scratch numbers, per corner and car: `tools/corners.gd
  --tracks=... --max-r=45 [--sweep]`, with `--tracks-json=` / `--medals=` pointing at v6.5's files for the before.
- **The other ten tracks are bit for bit v6.5.0**: their `data/tracks.json` entries, medal entries and opponents are
  identical (`tests/test_sim.gd` hashes each track's `tools/gen_tracks.gd` text and its medal entry against v6.5's,
  `V65_KEPT`), and so are their signatures.
- **Signatures and saves**: all five reworked tracks changed their sample count and length, so their signatures
  changed (`V65_SIGS` → `SIGS`; Hairpin Valley `1209:2417|snow480-812` → `1218:2435|snow492-815`). A test loads a
  v6.5 save (file version 4) holding a Hairpin Valley record, best score and ghost with the old signature, a Rookie
  Oval record and a career that was paid bronze, silver, gold and the Rookie there: the three Hairpin Valley entries
  move to the archive, Rookie Oval's stays, loading pays nothing, the paid list is kept, a slower time than the
  archived one is a new best, claiming gold and the Rookie again pays $0, author and the Amateur pay just those two,
  and the file on disk is version 4 with the archive.
- **Medal times** (`tools/medals.gd --update --tracks=<the five> --jobs=3`, 976 s, then Hairpin Valley again after
  its ridge corner, 236 s; the other 60 entries untouched): author times move by -10.65 s (Drifter, Hairpin Valley)
  to +5.22 s (Racer, Technical Trial, 108 m longer a lap); see the README for the table.
- **AI opponents** (`tools/opponents.gd --train --tracks=<the five>`: 30 networks, FleetSim on 3 threads, 38-124 s each;
  every one beat its gold time at generation 80; flat out 0.85 (Vortex, Hairpin Valley: it rides the walls) to 1.01
  (Kestrel, Grand Marathon) × the author time. Levels (330 s): Rookie 1.587-1.619, Amateur 1.387-1.414, Pro
  1.237-1.265, Expert 1.120-1.143, Elite 0.989-1.015 × the author time. `--check` re-ran all 450 stored races
  (474 s) and every time was reproduced to the millisecond.
- **Browser parity kept**: `Tracks.build_web(id)` reads the browser's own track data (`web/src/tracks/trackData.js`),
  so the web comparisons in `tests/test_sim.gd` and `tests/test_ai.gd` and the parity tools drive the five tracks as
  the browser has them (the v6.5 layouts, all asphalt); the test checks that `build_web` gives exactly the v6.5
  layout for them and `build_asphalt` for the other ten.
- **Tests**: the headless suite, 642 checks, all pass (`tests/run_tests.gd -- sim ui world game ai`, 328 s). New:
  "the reworked corners (v6.6)" (for each of the five, measured on the built track: the tightest corner and the
  tightest hairpin, a turn of 150° or more under 40 m, at least 21.5 / 23.5 m on Hairpin Valley and 23.5 / 23.5 m on
  the others, the hairpin road at least 15 / 16 / 17 / 15 / 13 m, all wider and rounder than the browser's layout, as
  many hairpins as before, the same surface stretches within 5 % of their length) and the v6.5 save above;
  rewritten: "the tracks: design rules and versions" (the ten kept tracks' text and medal hashes, the five's new
  signatures and medal entries, `build_web`). The web comparisons now run on `Tracks.build_web` and still match the
  browser to the millisecond on all 12. End to end, `scenario=races` (Rookie Oval, Hairpin Valley, Seaside Stunts,
  Mountain Pass, Canyon Run, Summit Rush, every car: through the menu to the author time, record, ghost, replay): 648
  checks pass (989 s); `scenario=surfaces` (it drives Hairpin Valley's snow) 13 and `scenario=menu` (the 15
  tiles at 1280 x 720 without scrolling) 28 pass.
- **Screenshots** (software rendering, the same free camera before and after: v6.5.0 built from `git archive` of
  commit ccf2f97): Technical Trial's first hairpin (in the README), Mountain Pass's first hairpin up and Hairpin
  Valley's second switchback corner; top-down overlays of all five layouts.

## How v6.5.0 (money, points and AI opponents) was verified

- **Reward table and rules** (`tests/test_sim.gd` "money and points"): nine rewards, each harder medal or AI level
  pays more money and points, every track pays more than the one before (gold: $800 / 40 pts on Rookie Oval, $1,920 /
  96 on Summit Rush); a gold plus a Pro win on track 1 pays bronze, silver, gold, Rookie, Amateur and Pro ($2,900,
  105 pts); paid once per track, car and reward (the same run again pays $0 and lists what was paid before; another
  car or track pays on its own; read back from the file); the shop ($9,000 can't buy the $10,000 Kestrel and takes
  nothing; $10,000 can; owned and unknown cars refused; `give_car`; money and points never below 0).
- **Save migration**: a version 3 file with a Racer gold and a Kestrel bronze on Rookie Oval (plus records that must
  not pay: no medal, an older track version, other physics, an unknown car or track) gets $1,900 and 80 pts once,
  owns only the Racer (its picked Vortex stays picked, locked), a one-time welcome note, and is version 4 on disk; a
  second load pays nothing; version 2 and version 1 files the same way (a v6.2 Ramp Rally record is archived, so not
  paid); four kinds of junk in the career section read as a new career, a hand-edited one is cleaned.
- **Prices** (`Economy.career()`, a test): a player who wins gold and beats the Expert everywhere with the Racer
  has $4,000 / $8,400 / $13,200 after one / two / three tracks (the $10,000 Kestrel after three), $92,400 after 14 and
  $102,000 after 15, against $94,000 for all five cars; silver and the Pro everywhere buy the Kestrel after five
  tracks ($12,600) and make $53,550 in all; author and the Elite everywhere make $173,400; bronze and the Rookie
  everywhere $12,750 (one car).
- **The opponents' networks** (`tools/opponents.gd --train`, FleetSim, 3 threads, 4,119 s for the 90): every one beat
  the gold medal at its first check (generation 80, 25-87 s each); flat out their races take 0.83 (Vortex, Hairpin
  Valley: it rides the walls on the snow) to 1.04 (Drifter, Night Highway) × the author time.
- **The levels** (`tools/opponents.gd`, 848 s on 3 threads): each level's race against the author time, over the 90
  tracks and cars: Rookie 1.581-1.618, Amateur 1.384-1.416, Pro 1.235-1.265, Expert 1.121-1.143, Elite 0.988-1.037
  (the network flat out on 39, capped on 51). Each level is at least 1.082 × the next one's time; every Elite is at
  most 0.974 × the gold time; every Rookie at least 1.050 × the bronze time. `tools/opponents.gd --check` re-ran all
  450 stored races (491 s) and every time reproduced to the millisecond. `tests/test_ai.gd` checks the ordering and
  bounds on all 90 and re-runs 11 races (all five Racer levels on Rookie Oval and one level of every car elsewhere).
  The first calibration stored caps made by `snappedf`, which do not survive the JSON file (25.900000000000002 reads
  back as 25.9) and changed one of the 11 re-run races by 0.55 s: caps are k / 100.0 now and everything was
  recalibrated.
- **A beginner can beat the Rookie**: the medal autopilot cornering at 10 m/s² (about 1 g; the medal sweep uses
  14-40) without nitro beats the Rookie on all 90 tracks and cars (its median race is 1.17 × the
  author time; the closest is the Vortex on Banked Speedway, 0.981 × the Rookie's time). No human was measured.
- **In the game** (`tests/test_game.gd` "the app: money, points ..."): a new save: $0, Racer only; a locked car's
  Drive with $0 says how much is missing; with $12,500 BUY asks, Cancel buys nothing, yes buys it ($2,500 left) and
  Drive then drives it; Race the Rookie AI on Seaside Stunts with the author run pays bronze to author and the Rookie
  ($6,300, 326 pts), and the Rookie's car, raced on by the play mode after the finish, ends on its stored time
  1:50.200 to the millisecond; a slower run loses to the Elite (its stored 1:08.100) and is paid nothing new; a
  version 3 save is paid with a message, once. `tests/test_ui.gd`: the header, locked cards and prices, BUY / LOCKED,
  the opponent chips and their status line, the payout block (and "nothing new" / "no medal and no win") at 1280 x 720
  and 800 x 600.
- **End to end** (`economy` scenario, `gfx=high`): from a new career, click the Elite chip, Race the Elite AI on
  Rookie Oval (the author autopilot starting a second late: the AI's car leads, then loses; 2:03.067, gold) and the
  Expert on Seaside Stunts (author time): $16,520 and 698 pts on the menu; the Vortex says $13,480 is missing; the
  Kestrel is bought with Enter, Enter and driven. The other scenarios start by owning every car and picking My AI.

## How v6.4.0 (three new tracks) was verified

- **Design** (`tools/gen_tracks.gd`, turtle programs after Seaside Stunts; the design-rule report):

  | Track | Type | Length | Min. radius | Heights | Jumps | Banking | Checkpoints | Surfaces |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | 13 Forest Rally (★★★, autumn) | 3 laps | 2.54 km a lap | 43.4 m | 2.0-7.9 m | 2 (3.9, 5.5 m) | ≤ 12° | 5 (gaps 422-428 m) | dirt 88 % |
  | 14 Northern Lights (★★★★, arctic) | 3 laps | 2.83 km a lap | 57.7 m | 4.0-10.0 m | 1 (4.8 m) | ≤ 24° | 6 (394-414 m) | snow 79 % |
  | 15 Summit Rush (★★★★★, highland) | sprint | 4.38 km | 39.2 m | 1.5-18.0 m | 2 (4.4, 5.0 m) | ≤ 16° | 10 (356-440 m) | dirt 30 %, snow 21 % |

  The old tracks' tightest corners are 13-19 m; Summit Rush's two "hairpins" (the report's word for 150° turns) are
  40 m switchbacks. `tests/test_sim.gd` "the tracks of v6.4" runs the design rules on all 15 designs (and that
  `data/tracks.json` is what they make), checks the menu order, difficulty, surfaces, race type and own themes.
- **The 12 old tracks are untouched**: their `tracks.json` text hashes to v6.3's whole file, their signatures are
  pinned (`SIGS`), their 72 medal entries hash as before (`V63_MEDALS_SHA`), the web game's test-autopilot times
  still match to the millisecond on all 12, and the medal sweep (`--update --tracks=forest-rally,northern-lights,
  summit-rush --jobs=3`, 588 s) only added entries.
- **Medal times** (author; gold / silver / bronze = 1.06 / 1.2 / 1.5 × as everywhere):

  | Track | Racer | Kestrel | Thunder | Drifter | Dune | Vortex |
  | --- | --- | --- | --- | --- | --- | --- |
  | Forest Rally | 3:23.333 | 3:18.617 | 3:38.783 | 3:15.850 | 3:03.350 | 3:34.967 |
  | Northern Lights | 3:08.283 | 3:06.617 | 3:21.617 | 3:01.700 | 3:02.750 | 3:25.667 |
  | Summit Rush | 1:47.417 | 1:46.933 | 1:53.850 | 1:47.550 | 1:42.067 | 1:49.950 |

  The Dune is quickest on Forest Rally and Summit Rush (it keeps the most grip on dirt and snow) and the Drifter on
  Northern Lights (1.05 s ahead of the Dune: it holds the long slides); the Thunder and Vortex are the slowest on all
  three. The
  author runs' wall steps: Forest Rally 0-764 (Thunder 685, Vortex 764), Northern Lights 76-1,801 (see Known
  limitations), Summit Rush 54-484. Every car finishes all three with the test autopilot (the existing test, now on
  15 tracks); the e2e `races` scenario drives Summit Rush with all six cars through the menu and finishes on the
  author time.
- **Walls still cost time** (test): one Racer lap, medal autopilot against never braking: Forest Rally 1:11.567
  against 1:12.867, Northern Lights 1:09.250 against 1:09.683, Summit Rush 1:50.967 against 1:56.283 (the best of
  the sweep's 18-40 m/s² settings for these three).
- **AI** (`tools/headless_train.gd`, FleetSim, 80 Racer networks, seed 1, 3 threads): on each new track alone the
  first finish comes in generation 0 with walls ride and with walls crash (crash, by generation 4: Forest Rally
  1:39.950 a lap, Northern Lights 1:37.867, Summit Rush 2:38.100; Mountain Pass for comparison: first finish in
  generation 5). All three together, walls ride, 60 generations (118 s): 1:07.150 / 1:03.733 a lap and 1:45.750.
  `tests/test_ai.gd` checks the crash run's first finish (generation 0 on each, 10 at most).
- **Menu**: `ui/main_menu.gd` makes rows as full as it can (at most six a row from 1200 px, four from 760, three
  below; 15 tiles: three rows of five), with 40 px maps and tighter tiles when three rows meet a short window
  (≤ 800 px) 1200 px or wider. `tests/test_ui.gd` "menu track grid" lays it out at 8 window sizes (1920x1080 to
  640x720): 15 tiles inside the window and apart, every tile and car card on screen from 1280 x 720 up; the menu
  keys and pad tests now cover tracks 13-15 (= then →; down through three rows). The e2e `menu` scenario checks
  with real frames that 1280 x 720 does not scroll. Below about 480 px wide the menu's content is wider than the
  window, as it was with 12 tracks.
- **Looks** (screenshots through software rendering; `tests/test_world.gd`): the arctic sky's northern lights (only
  that theme has them), Forest Rally's woods (737 trees and rocks within 50 m of the road against Rookie Oval's 278),
  Summit Rush's snowy land beside the snowy road (none beside the asphalt start) with the snowy pines only there.
  Frame cost at high (chase camera): Forest Rally 1.57 M primitives and 153 draw calls, against Lighthouse Bay 1.41 M
  / 96 and Canyon Run 1.12 M / 135. The snow spray got its own blue-grey colour and bigger puffs: seen on Summit
  Rush's snow behind a sliding Dune, where before it was invisible.

## How v6.3.0 (road surfaces) was verified

- **Design**: one table, `sim/surfaces.gd` `DEFS` (asphalt, dirt, packed snow): CarSpec-independent physics columns
  (`grip` default share, `roll` × rolling resistance, `stiffness` × tyre cornering stiffness, `esc` share of the
  stability control) and look columns. Each car's share is a `CarSpec` field (`dirt_grip`, new `snow_grip`;
  `surface_grip` holds all of them in table order). A track definition's `"surfaces"` is a list of
  `[id, from, to]` in fractional control-point indices (from the turtle's `.surface()`); `TrackBuilder` makes a
  surface per sample and blend weights box-filtered over ±`Surfaces.BLEND` samples (about 10 m). `sim/car.gd`
  reads the weights at the front and rear axle (`_surface_mix`), scales each axle's grip, stiffness and rolling
  resistance and the ESC moment, and skips all of it when both axles are on pure asphalt (`_env_loose`), so asphalt
  runs the old code path. FleetSim does the same (`native/src/car_sim.cpp`, "trackrush-native 3").
- **Asphalt unchanged**: medal-autopilot runs (nitro on, 2,400 steps) with all six cars on all 12 tracks hashed every
  50 steps: the 48 runs on the eight all-asphalt tracks are identical to v6.2's (only the four surface tracks
  differ). The browser parity scripts, run on the all-asphalt versions (`Tracks.build_asphalt`), give exactly the
  v6.0-6.2 results: car lockstep 39,906 of 46,200 steps bit-identical, races and points 71 of 72 runs, ghosts 12
  of 12, collision 1 number in 66,216 by 1 ulp, and the AI report (`check_ai.gd`) identical line for line to the one
  from the v6.2.0 checkout (0 of 683,352 inputs and 0 of 75,928 controls different).
- **FleetSim on dirt and snow**: `FleetSim.debug_drive` drives one car with a control tape; `tests/test_ai.gd`
  compares every step (position, yaw, velocity, speed, yaw rate, progress, slip) with `sim/car.gd` for all six cars
  from several starts on Ramp Rally, Hairpin Valley and Mountain Pass: bit-identical (about 23,000 steps on loose
  ground). The network's 18 inputs are unchanged (`SENSOR_VERSION` 2).
- **What the surfaces do** (`tools/car_stats.gd --surface=`; README "Road surfaces"): e.g. 100-0 km/h for the Racer
  30.7 / 34.0 / 43.0 m on asphalt / dirt / snow, the Dune 31.7 / 31.2 / 33.8, the Vortex 28.8 / 42.4 / 55.2; a 30 m
  circle on dirt 1.63 g for the Dune against 0.89 g for the Vortex (both about 1.7 g on asphalt). `tests/test_sim.gd`
  "road surfaces" checks the table, the four tracks and their blend, that the Racer on Ramp Rally drives bit for bit
  as on the all-asphalt version until its front axle reaches the dirt (9.9 s), the change onto dirt at 90 km/h (the
  front grip share goes from 1 to 0.70 over 10.4 m, at most 0.012 a step), braking and cornering per car.
- **Tuning**: with the first shares (Drifter 0.9 on dirt, Vortex 0.6) a sweep made the Drifter the quickest car on
  Ramp Rally (2:58.4 against the Dune's 3:00.1); the Drifter went to 0.74 / 0.6 and the Vortex to 0.55 / 0.42, so the
  Dune is the dirt and snow car: quickest of all on Ramp Rally and Hairpin Valley, second on Canyon Run, and it loses
  the least time on every changed track (0.8-11.1 s, the Vortex 8.8-36.6 s).
- **Medal times**: `tools/medals.gd --update --tracks=hairpin-valley,ramp-rally,mountain-pass,canyon-run --jobs=3`
  (1,023 s); the other 48 entries of `data/medals.json` are untouched. The medal and test autopilots take the car's
  spec and scale their planned corner speed and braking by its grip share on each sample (only on tracks with
  surfaces). Author times before (all asphalt) and after:

  | Track | Racer | Kestrel | Thunder | Drifter | Dune | Vortex |
  | --- | --- | --- | --- | --- | --- | --- |
  | Hairpin Valley | 3:46.583 → 4:07.233 | 3:44.050 → 4:02.267 | 3:48.433 → 4:18.500 | 3:46.833 → 4:06.783 | 3:47.233 → 3:58.333 | 3:31.383 → 4:07.933 |
  | Ramp Rally | 2:52.417 → 3:05.633 | 2:55.183 → 3:04.500 | 2:53.517 → 3:12.917 | 2:52.083 → 3:03.983 | 2:58.367 → 3:00.133 | 2:36.750 → 3:05.700 |
  | Mountain Pass | 1:47.683 → 1:53.267 | 1:48.250 → 1:52.333 | 1:49.150 → 1:56.517 | 1:48.500 → 1:53.267 | 1:51.083 → 1:52.683 | 1:40.433 → 1:49.233 |
  | Canyon Run | 4:15.450 → 4:24.067 | 4:11.933 → 4:19.883 | 4:25.167 → 4:31.817 | 4:12.150 → 4:21.400 | 4:17.733 → 4:18.500 | 4:02.100 → 4:16.333 |

- **Walls still cost time**: one Racer lap with the medal autopilot against the same autopilot never braking:
  Hairpin Valley 1:24.817 against 1:25.367, Ramp Rally 1:07.267 / 1:09.833, Mountain Pass 1:54.667 / 1:56.350,
  Canyon Run 1:29.933 / 1:37.183 (a test). On Hairpin Valley's snow the gap is small (0.55 s a lap, 4.6 s on the
  asphalt version): see Known limitations.
- **AI on dirt and snow** (`tools/headless_train.gd`, FleetSim, 80 cars): Ramp Rally (47 % dirt) with the Racer,
  walls crash: first finish in generation 1, best lap 1:21.283 by generation 7; walls ride: a finish in generation 0,
  1:10.033 by generation 6. Hairpin Valley (snow) with the Dune, walls crash: first finish in generation 23 (2:19.417).
- **Track versions** (`SaveData.VERSION` 3): records and scores get `sig` (`Tracks.signature()`: "count:length", plus
  "|dirt168-730,..." for a track with surfaces); version 2 files are tagged with the v6.2 signatures
  (`Tracks.LEGACY_SIGS`) on load; any entry (records, scores, ghosts) whose signature is not the track's current one
  moves to `archive[section][track][car][sig]` (`SaveData.get_archived`). The AI's best times carry `sig` too and the
  menu ignores stale ones (`AiLink._current_times`). Tests: a version 2 save's records, scores and ghosts on Ramp
  Rally move to the archive (by old signature) while Rookie Oval's stay; a slower run on the new Ramp Rally is a new
  best; a version 3 entry with a signature that no longer exists is archived, entries of unknown tracks are left alone.
- **Looks** (`tests/test_world.gd` "road surfaces", 7 checks; e2e `surfaces`, 13 checks): the road of a surface track
  is one mesh with a `ShaderMaterial` (`road_surface.gdshader`: vertex colour G / B = dirt / snow weight, a ragged
  border from noise, the asphalt texture elsewhere), all-asphalt tracks keep their `StandardMaterial3D`; no lane
  lines or kerbs where the road is loose; barrier vertices along dirt get dusty feet, along snow white tops; dust and
  snow pools (`CarEffects.Spray`, one MultiMesh each, made the first time a car touches loose ground) scale with the
  quality (`spark_share` 1 / 0.65 / 0.3); tyre marks carry the surface weights (`skid.gdshader` mixes the colours);
  `ChaseCamera.ground_rumble` (0 on asphalt, off with `reduce_motion`). Screenshots (software rendering only): a Dune
  throwing dust on Ramp Rally's dirt, the asphalt / dirt border ahead, a Racer sliding on Hairpin Valley's snow, the
  menu's surface line.

## How v6.2.0 (AI training with every car) was verified

- **Sensors** (`ai/sensors.gd`): the speed input and the corner-speed cap now use the car's own `CarSpec.max_speed`
  instead of the Racer's 77 m/s for every car. The Racer's is 77, so its inputs are the same bits as before and
  `SENSOR_VERSION` stays 2: `tools/parity/check_ai.gd` against the browser (`ai_runs.mjs` with the browser's
  network) still finds 0 of 683,352 inputs and 0 of 75,928 controls different, and its whole report (the free runs
  included) is identical to v6.1.0's; old Racer networks load and drive as before. Why: with 77 for every car the
  Vortex's speed input reaches 1.16 at its top speed (89.3 m/s) and its corner margins go negative on every
  straight above 277 km/h (the network reads "brake" at full speed), while the Dune's never passes 0.80. `CORNER_GRIP` (14.5 m/s²) stays shared: the cars' grip is within 13 % of the Racer's, so a
  corner speed moves by 6 % at most, under 0.05 of an input's range.
- **FleetSim** (`native/`, version "trackrush-native 2"): `set_spec` already took the whole spec; the sensors now read
  its `max_speed` and `set_rules` no longer takes `speed_scale`. `get_spec()` returns the spec as set: the test
  compares all 89 fields with every car's `CarSpec`. Each of the five new cars runs a lockstep test against the
  GDScript trainer (Kestrel on Hairpin Valley, Thunder on Banked Speedway, Drifter on Ramp Rally, Vortex on
  Seaside Stunts with walls crash, the Dune on Rookie Oval with walls ride): every car's state, inputs, fitness,
  reasons, best times and history identical. That found one old difference (GDScript keeps a `{lap: null, finish:
  null}` best-times entry once any car passes a gate, as the browser does; FleetSim only on a lap or finish, which
  no Racer test had hit): FleetSim now reports `get_any_gate()` and the trainer merges it.
- **Training with every car** (`tools/headless_train.gd --car <id>`, FleetSim, 4 threads, Rookie Oval, walls crash,
  40 cars, 20 generations, seed 1; best fitness of generation 0 and 19, first finish, best lap, speed):

  | Car | Gen 0 → 19 best | First finish | Best lap | × real time |
  | --- | --- | --- | --- | --- |
  | Racer | 336 → 1672 | gen 3 | 0:45.417 | 738× |
  | Kestrel | 340 → 1671 | gen 2 | 0:45.433 | 703× |
  | Thunder | 333 → 1644 | gen 5 | 0:48.250 | 800× |
  | Drifter | 340 → 1651 | gen 2 | 0:47.517 | 969× |
  | Dune | 335 → 1655 | gen 1 | 0:47.100 | 811× |
  | Vortex | 338 → 1725 | gen 6 | 0:40.833 | 815× |

  `tests/test_ai.gd` repeats a shorter run (12 generations, seed 4) for the five other cars: the average fitness
  rises by 330-480 and every car finishes. Each network driving each other car on the same track (the network
  alone, no mutation): 14 of the 30 pairs finish the lap, mostly slower than that car's own network; the rest
  crash out early (e.g. the Racer's network in the Thunder and the Vortex).
- **Save file** (`SaveData.VERSION` 2): `networks: {car: {"best": file}}`; a version 1 file's `network` moves to
  `networks.racer.best` on load (tests: migration, per-car round trip, junk, an old key next to a newer slot).
- **Game and screens**: `tests/test_game.gd` (the menu's AI block per car, the "no network" message, loading a Racer
  file into the Dune with its note, Watch the AI and the AI ghost driving the Dune, the Racer's network untouched);
  `tests/test_ai.gd` "training screen: cars" (the tiles, a Thunder session autosaving into the Thunder's slot, the
  badges, Watch / Race best with the session's car, switching car with and without asking, Save it then switch,
  a Racer file loaded into a Thunder session with its note); the new end-to-end scenario `cars` clicks through it
  all in the real game (train the Dune or Vortex at Max until it autosaves, Watch best, switch car, back on the
  menu Watch the AI and Race the AI ghost with it).

## How v6.1.0 (two more cars, detailed models) was verified

- **Physics**: the Racer still drives two autopilot minutes within 3.1e-11 of the browser game (`tests/test_sim.gd`);
  all six cars finish all 12 tracks with the test autopilot without touching a wall; the stats in `sim/cars.gd` are
  what `tools/car_stats.gd --check` measures; wall shots, NaN and lane-keeping checks run for every car.
- **Medal times**: a full `tools/medals.gd --jobs=3` sweep (2,029 s) for six cars; the 48 old entries in
  `data/medals.json` came out identical, 24 are new. The Vortex is the fastest car on all 12 tracks, the Dune the
  slowest.
- **Models** (`tests/test_world.gd`, 126 checks): one skinned mesh per car with its bones; wheels spin and steer, the
  steering wheel turns with the front wheels and the hands stay on it (within 2 mm) with the elbows joined; the
  head looks into the turn; the body rolls out of a left turn and the driver leans; braking dives the nose and
  lights the brake lights (and tilts the Vortex's flap); the wheels droop in the air and the body sinks and settles
  after a landing; the fist pump rises above the helmet and ends; headlights: 2 spotlights at High, 1 at Medium, a
  road decal at Low, none in daylight or on ghosts; Low models have under 0.6 × the triangles.
- **Draw cost** (`tests/visual/car_cost.gd`, one car in an empty world): the Racer at High went from 53 draw calls
  (19 + 34 shadow) and 10,592 visible triangles to 4 calls (2 + 2) and 17,180; at Low from 36 calls to 3 and
  6,772 visible triangles. The six cars: 3-4 calls and 15,900-19,000 visible triangles at High / Medium, 2-3 calls
  and 6,800-7,500 at Low. The 80-car AI fleet is unchanged (5 / 4 / 3 calls; 128,000 visible triangles).
- **Menu**: the car picker at 1280x720, 1920x1080, 1366x768, 1024x600, 900x700 and 700x900 (`tests/test_ui.gd`):
  six cards inside the window's width and apart; at 1280 and wider three a row, all on screen without scrolling.
- **Screenshots** (software rendering only): the six cars on a start grid, close-ups mid-corner, night at each
  quality, the menu; see README for the tools (`tests/visual/car_studio.gd`, `car_corner.gd`, `world_cars.gd`).

## Conventions

- **Coordinates** as in the browser game: x/z is the ground plane, y is up, forward = (sin yaw, 0, cos yaw),
  positive yaw change = left turn, positive steer = left. Godot's `rotation.y = yaw` maps a model's local +Z to that
  forward, exactly like Three.js, so models face +Z.
- **Fixed 60 Hz physics** everywhere, stepped by the modes with an accumulator (not `_physics_process`); the cars are
  drawn between the last two steps. The AI is trained and replayed at the same step, and ghosts are recorded and
  replayed on the race clock (physics steps since GO). Same inputs, same result.
- **`sim/` is the reference.** It is plain `RefCounted` / static GDScript with no nodes and no rendering, so tools,
  tests and threads can use it. It uses `float` (64-bit) and `PackedFloat64Array`, never `Vector2` / `Vector3`
  (32-bit), so its numbers match the browser's doubles; 32-bit floats only where the JS stores them (the network,
  sensor inputs, the built track arrays). Keep every tuning constant identical to the JS unless a feature changes it
  on purpose.
- **FleetSim mirrors the GDScript bit for bit**: `native/src/car_sim.cpp` = `sim/car.gd` + `sim/collision.gd`,
  `native/src/fleet_sim.cpp` = `ai/sensors.gd` + `ai/network.gd` + the rules in `ai/trainer.gd` and `sim/race.gd`.
  A change to one is a change to both, then rebuild the four libraries (`native/README.md`; fused multiply-adds
  stay off) and run `tests/test_ai.gd`, which compares them every step.
- **`JsMath`** (`sim/js_math.gd`): `JsMath.same(a, b)` compares JSON values like JS `===` (Godot's `==` raises an
  error on String against int); `JsMath.round` / `roundi` / `hypot2` / `to_fixed` reproduce V8's results.
- **Car-to-car contacts only in Race the field** (v6.13.0): `sim/car_contact.gd` is called by `sim/field_race.gd`
  alone. Drive, Race the AI, ghosts, training, FleetSim, the medal sweep and the opponents' calibration never touch
  it, so they stay bit for bit; keep it that way (or give FleetSim the same contacts first).
- **Static types everywhere** (typed GDScript is much faster, and `:=` on an untyped value is a parse error here).
  Tabs, snake_case, PascalCase classes; `class_name` only for types other folders need. After adding a
  `class_name`, run `godot --headless --path . --import` once before running scripts.
- **Data, not code**, where the next features will grow: the cars (`sim/cars.gd` `CARS`), medals (`sim/medals.gd`
  `ORDER` / `FACTORS`, stored with the times in `data/medals.json`; after changing a factor run
  `tools/medals.gd -- --factors`, no sweep; `WEB_FACTORS` are the browser's, for `--js`), the settings (`ui/pages/settings_page.gd`
  `PARTS`: toggle, choice, slider and action rows), the terminal's commands (`game/terminal.gd` `COMMANDS`:
  name, usage, help, the method that runs it, the words Tab offers, `wipes` for commands that ask for `confirm`), the tracks (`data/tracks.json`), the themes (`world/themes.gd`),
  the road surfaces (`sim/surfaces.gd` `DEFS`: physics and look columns; FleetSim gets the physics columns from
  `Trainer.track_data`, the road shader has colour slots for table entries 1 and 2; v6.4.0 added the optional look
  column `spray`, the colour of what the tyres throw up; v6.10.0 the physics columns `brake`, `abs` and `wall`, which
  `Trainer.track_data` passes to FleetSim as `surf_brake` / `surf_abs` / `surf_wall`, and the look column `grime` in
  place of `rumble`), the rewards (`sim/economy.gd` `REWARDS`, `TRACK_STEP`), the
  car prices (`price` in `sim/cars.gd`; 0 = owned from the start), the AI levels (`sim/opponents.gd` `LEVELS`:
  id, name, pace, blurb; a new level also needs an `ai-<id>` reward and a `tools/opponents.gd` run) and the car
  upgrades (`sim/upgrades.gd` `PARTS`, `LEVEL_SHARE`, `FREE_CAR_BASE`; `MEASURED` is pasted from `tools/upgrades.gd`).
- **Road surfaces** are marked in the track designs (`tools/gen_tracks.gd`, turtle `.surface("dirt")` ...
  `.surface("asphalt")`; the design rules want stretches of 60 m or more and the start grid on asphalt). A track
  without them has no `"surfaces"` key and an empty `BuiltTrack.surf_w`, and every surface branch in `sim/car.gd`,
  the autopilots and FleetSim is skipped for it: keep it that way, so asphalt tracks stay bit-identical.
  `Tracks.build_asphalt(id)` is a track with its surfaces stripped. `Tracks.build_web(id)` (v6.6.0) is the track as
  the browser game has it: read from `web/src/tracks/trackData.js` when the layout differs from ours (the five tracks
  v6.6.0 reworked), `build_asphalt` otherwise; the parity tools (`tools/parity/`), `tests/test_ai.gd`'s sensor check
  and the web checks in `tests/test_sim.gd` use it, so they still compare like with like.
- **Track signatures**: `BuiltTrack.signature()` is "count:length" (the layout) plus "|dirt168-730,..." when the track
  has surfaces; `Tracks.signature(id)` caches it. Records, best scores and ghosts store it as `sig`; an entry whose
  `sig` is not the track's current one is archived when the save is loaded (`SaveData._archive_stale`).
  `Tracks.LEGACY_SIGS` holds the v6.2 signatures for untagged (version 2) entries: never change it. Changing a track
  (layout or surfaces) therefore retires its old records by itself; re-run `tools/medals.gd --update --tracks=<id>`.
  The layout part is the sample count and the length, so a change that keeps both (only a road width, a banking or
  a height) keeps the signature and the old records stay valid: v6.6.0's reworks all changed the length, and
  `tests/test_sim.gd` checks that each reworked track's signature differs from its v6.5 one (`V65_SIGS`). If you
  ever widen a road without changing its length, make the signature change some other way first.
- **Tracks are appended, never edited in passing** (v6.4.0): menu order is `data/tracks.json` order, the first 12
  are the browser's (as layouts: v6.6.0 reworked five of them on purpose, see its section), and `tests/test_sim.gd`
  pins every track's signature (`SIGS`), the text of the ten tracks v6.6.0 left alone (a SHA-256 of
  `tools/gen_tracks.gd`'s output for each) and their medal entries (`V65_KEPT`), what the reworked corners must be
  (`V66_REWORKED`) and their old signatures (`V65_SIGS`), and runs the design rules on all of them. A new track: its
  turtle program after the last one in `tools/gen_tracks.gd`, its theme's name in `THEMES` there, `tools/medals.gd
  --update --tracks=<id> --jobs=3`, then add its signature to `SIGS`.
- **Themes are data** (`world/themes.gd`; a theme lists every field, see its header). v6.4.0 added optional keys:
  `woods` ({count, spacing, peak, near, open}: a forest close to the road; without it the scenery is placed exactly
  as before), `sky.aurora` (+ `auroraColor`, `auroraEdge`: the northern lights, `world/shaders/sky.gdshader`) and
  `ground.roadSnow` ([full, gone] m: white land beside snowy road, `world/track_terrain.gd` `snow_at()`). Scenery
  species (`world/track_scenery.gd` `SPECIES`) can reuse another's shape in another colour (`build`, `leaf`) and grow
  only on or only off that snowy land (`onSnow`); new shapes: `birch`, `rockSnow`. A theme without the new keys
  draws as before.
- **Car models are made in code and are only looks**: nothing in `sim/` reads them. `world/car_shapes.gd` holds each
  car's shape as data (body sections, wheel places, wing, cockpit, suit and glove colours; the paint comes from
  `look` in `sim/cars.gd`), `world/car_build.gd` turns a shape into one skinned mesh per car and detail level
  (`CarKit` triangles tagged with a bone and a material kind, cached), and `world/car_model.gd` poses its 17 bones
  every frame from the car state (body, 4 uprights, 4 spinning wheels, steering wheel, driver torso / head / arms,
  rear flap). One opaque and one glass surface: 2-4 draw calls a car whatever the detail. To add a car: an entry in
  `sim/cars.gd` (spec, look, description; `tools/car_stats.gd`, `tools/medals.gd`), a shape in `car_shapes.gd`, then
  look at it with `tests/visual/car_studio.gd`.
- **Version tags** decide what old saved data still counts: `Car.PHYSICS_VERSION` (3: best times, ghosts, medals;
  unchanged by the surfaces, which only change tracks that have them), `ScoreState.SCORE_RULES` (1: best scores,
  medals), `Sensors.SENSOR_VERSION` (4 since v7.5.0: the braking margin; 3 since v6.15.0: the nitro tank input and the nitro
  output; older files, `Sensors.OLDER`, are widened with zero weights on load, `Trainer.parse_network_file`), `SaveData.VERSION` (3: track signatures on records and
  scores, the archive; `_migrate` upgrades versions 1 and 2; 4 (v6.5.0): the `career` section, started once from the
  medals held when it is missing; 5 (v6.11.0): `career.upgrades`, empty for older files), ghost format 3, the track signatures above, FleetSim's
  `version()` ("trackrush-native 8": v7.5.0's 20th input and walls that cost points; 7: v6.37.0's `brake_dive`; 5: v6.15.0's
  nitro for the AI (19 inputs, 3 outputs, the refill rule, `rules.nitro`); 4: v6.10.0's brakes, anti-lock limit and wall friction on loose ground; 3: road
  surfaces; 2 scaled the sensors by the spec's `max_speed`). Bump the right one when old data should stop counting; re-run `tools/medals.gd` after any
  change to the physics, a car, the points, a track or its laps, and `tools/car_stats.gd` after changing a car.
- **AI networks belong to a car.** `SaveData.load_network(car, slot)` / `save_network(data, car, slot)` keep one
  network per car and slot (`"best"`, the one the player trains; more slots per car can sit beside it, e.g. shipped
  AI opponents for item 5). A car's slot is the network that *drives* that car; the file's `"car"` field is the car it
  was *trained* with (`Trainer.network_car()`: none or unknown = the Racer, so browser files and old ones are Racer
  networks). They differ only after loading another car's file, which the game allows with a note. A network seeded
  from another car's starts a new history (generation 0, no fitness carried). A training session (`TrainMode.session`)
  has one car; another car is a new session.
- **The career goes through `SaveData`** (v6.5.0): `get_money` / `get_points`, `add_money(n)` / `add_points(n)`
  (never below 0), `owned_cars` / `owns_car` / `give_car(id)` / `purchase_car(id, price)`, `paid_rewards(track, car)`
  / `pay_rewards(...)`; `Economy` builds the payouts, the prices and `buy()` on top. The terminal (v6.7.0) calls
  `add_money`, `add_points`, `give_car`, `Economy.buy` and the new `unlock_tracks(on)` / `tracks_unlocked()` (the
  `career.tracks_unlocked` flag: true or absent, so the file stays version 4 and older games keep it) and
  `reset_career()` ($0, 0 points, the starting cars, nothing paid, the flag off; records, ghosts, scores, networks and
  settings stay); each writes the file, and the screen's `changed` signal redraws the menu. The paid list is per
  track id and car, not per track signature, on purpose (see Known limitations).
- **Upgrades change a spec, never the physics** (v6.11.0): an upgrade is a set of `CarSpec` changes made by
  `Upgrades.changes(car, levels)`; `Upgrades.spec(car, levels)` is the only way to get an upgraded car (cached; the stock
  spec object itself at level 0). Anything that should drive the player's car takes the spec from there
  (`Upgrades.player_spec(car)` reads the save file); anything that must stay comparable (medal times, the AI opponents,
  their stored races, the medal sweep, `tools/car_stats.gd`) keeps `Cars.spec`. A new part is a `PARTS` entry and a
  branch in `changes()`; if it touches a key FleetSim reads, nothing else is needed (the spec goes over as data); if it
  needs a new `CarSpec` field, add it to `KEYS` and either to FleetSim or to `Trainer.spec_data`'s erase list (since
  v6.15.0 FleetSim reads `nitroRefill`). Run `tools/upgrades.gd` and paste its `MEASURED` lines after changing a car
  or a step.
- **The terminal** (v6.7.0): `ui/terminal_screen.gd` is only the console (it takes any object with `run(line)` and
  `complete(line)`; the app gives it `game/terminal.gd`), so ui/ doesn't depend on game/. A command method gets the
  arguments (lower case) and an `Out` (`add(kind, text)`, `row(label, value)`, `confirm(what)`, `changed`, `close`,
  `clear`); line kinds are ok / info / gain / loss / error / warn / row, coloured by the screen (gains green, losses
  red, errors and warnings in the accent). It opens on every page of the menu
  (`MainMenu.handle_keys`), never in a race. While it is open the menu hands every key to it and drops the rest; when it
  closes itself (`exit`) the keys of that frame are dropped too (`_terminal_was_open`), so the Enter that
  ran `exit` doesn't drive.
- **AI opponents are data made by a tool**: `data/opponents/<car>.json` holds, per track, the network (the web
  game's file format), the track signature it was trained on, and each level's `{cap, time, walls}` (cap in m/s, null =
  none; walls, since v7.5.0 on tracks with walls: seconds against one in that race). `Opponents.entry()` refuses an entry whose `physics` or `sig` no longer match, so a changed track or physics
  shows "No ... AI here" until `tools/opponents.gd --train --retrain --tracks=<id>` and a levels run. The race an
  opponent drives (`ai/opponent_race.gd`) is the play mode's AI ghost loop step for step (drive, step, race update,
  stuck after 3 s: respawn standing); change one, change both, and `tools/opponents.gd --check` must say every stored
  time is reproduced. Caps are stored as k / 100.0 so they read back as the same double (`snappedf` does not).
- **The interface is built in code** from the tokens in `ui/ui_style.gd` (colours, the `T_` text sizes, a 4 px spacing
  grid, one slant) and the parts in `ui/kit/`; red / green only for losses / gains, yellow only for what is picked or the
  next step (see [The UI redesign](#the-ui-redesign-v700-on)).
- **Locked tracks** (v6.8.0): `Unlocks.is_open(id)` is the one question (unknown ids, such as test roads, are open);
  the interface asks `UiData.track_open(i)` / `track_lock(i)`, whose in-memory store (tests, previews) has
  `career.tracks_open = null`, meaning every track open: set a list to test locked tiles. Only a finish opens a track
  (`Unlocks.claim` in `PlayMode._on_finish`); nothing derives it from the best times after the one-time upgrade.
  End-to-end scenarios other than `economy`, `terminal` and `unlock` start with `SaveData.unlock_tracks(true)`.
- **Medals are never stored with a best time** (v6.9.0 relies on it): records hold the time, and the medal is
  `Medals.medal_for(medal_times, time)` when shown, so a new factor re-rates every save at once. What must not move
  when a medal gets harder is stored on its own: the tracks a medal opened (`career.tracks_open`) and the rewards
  paid (`career.paid`). Text that relates something to the medal times (the AI levels' `blurb`) is checked against
  the measured times by `tests/test_ai.gd`.
- **Sound** (v6.12.0): everything plays through `GameApp.audio` (`GameAudio`) on one of four buses (Master with the
  limiter; Music, SFX, Engine into it); never make a stray `AudioStreamPlayer`, add a name to `audio/sound_bank.gd`
  (file, level, pitch spread, shortest gap, voices) and call `play()` / `play_3d()` / `play_after()`. A new car gets
  an `EngineVoice.ENGINES` entry (data; calibrate its `gain` with `tools/engine_preview.gd` to about -17 dBFS at
  two thirds of the redline on load). `ui/` stays free of `audio/`: interface sounds go through `UiSound.play(name)`.
  The files are generated: change `tools/gen_sounds.py`, run it (`python3 tools/gen_sounds.py`, numpy and ffmpeg),
  then reimport (`godot --headless --import`); the effects' `.import` files set QOA and the loops' loop mode, keep
  them. Sounds of a test or e2e scenario are read from `GameAudio.history` / `sounds_since()`, never by timing.
  An `AudioStreamGenerator`'s ring buffer is the next power of two above `buffer_length × mix_rate` (8,191 frames
  for 0.25 s at 24 kHz, not 6,000): count what is queued from the free space of the empty ring, as `CarAudio`
  does, or the engine runs 90 ms late (the first Movie Maker run of v6.12.0 found it: 8 frames of lag, now 4).
- **Recording what the game sounds like**: headless Godot has no audio output, so listen through Movie Maker
  (`--write-movie out.avi`, lockstep: 60 frames of picture and 800 audio samples each, whatever the machine's speed).
  It ignores `--resolution`: run a copy of the project with an `override.cfg` that sets
  `display/window/size/window_width_override` / `height_override` (640 x 360 keeps the AVI small). Add
  `--audio-driver Dummy` to runs under xvfb, or Godot prints two ALSA errors when no sound card is found.
- **Godot files in git**: commit the `.uid` files next to scripts and shaders and the `.import` files of assets
  (Godot 4.4+ needs them for stable references); never `.godot/` or `build/`.
- **Running Godot while others work**: the editor and `--import` write `.godot/` and `.import` files, so when several
  agents or people work in one checkout, run Godot on a copy (copy the tracked files to a run folder, keep its own
  `.godot`). Always put a time limit around headless runs (`timeout 1500 godot --headless ...`): a script error during
  start-up leaves Godot running instead of exiting.
- Exports are made from a fresh import (delete `.godot` first): a stale cache once gave a "main.tscn: invalid UID"
  warning in the exported game.
- Run the headless suite before committing; run the end-to-end scenarios after changing the game shell, modes,
  input or interface.

## Known limitations

- **Championships (v6.14.0)**:
  - Esc during a cup race goes back to the standings without counting it, so a race can be retried until it goes
    well (the field race already allows R). Leaving after your finish freezes the AI still racing in their running
    order then, so they never overtake you after your finish (the field race does the same at the finish).
  - The grid behind you on a sprint is compressed into the run-up before the start (Summit Rush and the other sprints
    have 18 samples there): the last cars start closer together than 10 m. Tested on every track for every slot (on
    asphalt, 1 m spare, 2 m apart, no turns over 20°); not looked at on every track in 3D.
  - Drivers keep their pace slot for the whole cup (the slowest of the five stays the slowest); the standings mostly
    follow the paces, so the cup is about beating the fastest driver.
  - Nobody has played a whole cup with a real graphics card or a gamepad in hand; the e2e run drives it with the
    autopilot.

- **Race the field (v6.13.0)**:
  - The AI drive their shipped opponent networks with a speed cap; the rule-based traffic layer only eases off
    behind a car close ahead and nudges the steering to the freer side. They don't plan overtakes or defend, so
    they rub and bump a lot (60-75 new touches a race between AI cars, about 9 of them faster than 3 m/s) and
    finish in the order of their paces in about 83 % of pairs.
  - A driver's pace is a speed cap interpolated between its car's measured levels; where the Elite level has no cap
    (the network flat out) the cap is a power-law estimate, and some cars (the Vortex on Summit Rush) run faster
    than their slot's pace, so the grid's slowest-to-fastest order is approximate.
  - The grid is ahead of the usual start spot (you start on it, the AI 10-50 m further on), not behind the line, so
    your time counts for medals; the AI's times are from their own grid slots.
  - Contacts are capsule against capsule on the ground plane only (no roll, no pitch, no damage); a car squeezed
    against a wall by another can be pushed into the wall for a step (the wall pushes it back).
  - No terminal command for it (the terminal has no reference to the app; it would need a signal chain). (v6.14.0's
    `cup` command only reads and writes the trophy cabinet in the save file.)
  - The other drivers' names, paces and cars are data (`sim/field.gd` `DRIVERS`, `PACE`); there is no per-driver
    personality (aggression, mistakes).
  - Nobody has played it with a real graphics card or a gamepad in hand; the e2e run drives it with the autopilot.

- **Sound and music (v6.12.0)**:
  - **No person has listened to it.** Every sound is synthesized and was checked by measurement only (levels, peaks,
    the engine's pitch against the sim's rpm, cue timing, spectrograms; see
    [How v6.12.0 was verified](#how-v6120-sound-and-music-was-verified)). Whether the engines sound like engines,
    whether the music is any good and whether the mix is balanced by ear is still to be judged; the levels are
    settings and `SoundBank` / `ENGINES` data, quick to change.
  - The menu music ("Pit Lane") is darker than the race tracks (its 2-6 kHz band 6-11 dB lower) and is the
    quietest of the four (RMS -17.0 dBFS in the file against -15.5 for each race track).
  - There is no pause screen, so only the finish panel ducks the music; Esc leaves a race at once.
  - The engine is rendered 50-120 ms ahead on the main thread: below about 8 frames a second (a software renderer,
    a very slow machine) the generator runs dry and the engine stutters. The real-time e2e run under xvfb and
    llvmpipe (about 3.5 frames a second) does, which is why its engine-pitch and blow-off checks only run under
    Movie Maker or at 30 frames a second or more.
  - The shortest gap between two plays of a sound is in wall-clock milliseconds (`Time.get_ticks_msec`), not game
    time; a Movie Maker run whose frames take longer than the gap can therefore play a sound in two frames that a
    real-time run would skip.
  - Quitting while sounds play (an e2e harness quitting at once) can print "ObjectDB instances leaked at exit": the
    `AudioServer` frees a stopped playback only on its next mix. The game stops everything (music, effects, every
    car) on the window's close request; the e2e harness calls `GameAudio.shutdown()` and waits 3 frames; a silenced
    `CarAudio` stays silent (the race's next frames started its loops again, so `scenario=perf`, which quits
    mid-race, printed "6 ObjectDB instances leaked" until that was fixed); `tests/test_world.gd` runs its sound
    tests before the long ones.
  - Engine sounds don't change with upgrades (an engine 3 sounds like stock).
- **Car upgrades (v6.11.0)**:
  - **Medals and AI wins get easier with upgrades, on purpose** (the owner's default): a fully upgraded car beats the
    stock author time with the same driving (the medal autopilot's runs: 4-8 % faster on four tracks), and the
    best-time lists mix stock and upgraded runs (a record keeps its levels as `up`, but nothing shows them yet: the
    menu's record line, the finish panel and the HUD don't say a run was upgraded; the Records page's rows do, in their
    tooltip).
  - **The tyre level makes a keyboard driver weave a little more**: the Racer with tyres 3, holding a lane at 120 km/h
    by tapping the keys with a 20 m look-ahead, yaws 5.05° (stock 4.89°; v6.10's fishtail test calls 5° a fishtail)
    while sliding only 2°. The upgraded check compares with the stock car (no slide; at most 0.5° more slip or weave);
    every other car, and every car on jumps and braking in a curve, is unchanged or calmer.
  - **The grip bar jumps further than the others**: it maps 1.3-1.9 g onto the bar, so tyres 3 (+12 % grip) move the
    Racer's from 0.55 to 0.86, while engine 3 (+14 % to 200 km/h) moves acceleration less. The bars use the fixed
    scales of v6.1 on purpose (the same bar means the same grip on every car).
  - **No loose grip mark on two models**: the Drifter has its own mud flaps and the Dune has open wheels, so neither
    shows loose grip on the model (the chips and bars do).
  - **The AI opponents drive their own level 3 car** (v6.25.0; stock before), whatever the player bought; the player's own network is trained on the upgraded
    car if the car was upgraded when training started (a session keeps the spec it started with; upgrading during a
    session takes effect in the next one).
  - The nitro part is 10 % a level (the brief said about 3-5 %): at that size it is worth 0-0.8 % of a race at level
    3, the least of the four (the medal autopilot burns it at full throttle whenever the wheel is near straight; a
    player who saves it for the long straights may get a little more).
  - **The medal autopilot is tuned on stock cars**: in `tools/upgrades.gd --laps` its fastest upgraded run is sometimes
    messier than the stock one (the Drifter on Rookie Oval 103 steps against a wall against 39, its largest sideslip
    on Hairpin Valley 38° against 25°; the e2e author run with the Racer 9 wall contacts against none) and sometimes
    cleaner (the Racer on Ramp Rally 0 against 279). The stability tests (jumps, curve braking, lane keeping) drive
    fixed inputs and pass; a human driver was not tried.
- **Dirt and snow polish (v6.10.0)**:
  - **Northern Lights still rewards riding the walls with some cars.** With the Racer the medal autopilot's lap beats
    never braking by only 0.13 s there (v6.9.0: 0.43 s; the other six surface tracks 1.9-9.4 s). With the Vortex and
    the Thunder, never braking was already faster in v6.9.0 (by 1.12 s and 0.17 s a lap) and is more so now (2.43 s
    and 0.83 s), and on Mountain Pass with the Vortex (1.88 → 2.40 s): its banked snow bowls hold a car that rides the
    outside wall, and the slidier snow walls (× 0.45) lose it less speed. Lower `wall` for snow towards 0.6-0.7 (then
    `tools/medals.gd --update` and the opponents) if the owner finds it exploitable.
  - **On dirt some cars now brake about as well as on asphalt**: the Racer 29.8 m from 100 km/h (asphalt 30.7), the
    Kestrel 27.3 (27.7), the Drifter 30.0 (33.1), the Dune 27.4 (31.7): the asked-for 10-20 % gain plus the dirt's
    rolling drag. Snow is still longer than asphalt for every car but the Dune. One number per surface (`brake`).
  - **The Dune's author times** came out slower on Canyon Run (+1.78 s), Forest Rally (+2.00 s), Summit Rush (+0.67 s)
    and Ramp Rally (+0.03 s), although it brakes better: its fastest autopilot setting changed; the other cars are
    0.1-9.3 s faster. Records set before stay (`Car.PHYSICS_VERSION` not bumped) and are judged against the new times.
  - **The screen overlay was only seen with software rendering**, at 1280 x 720 (cost on a real graphics card not
    measured: one full-screen pass for the film and frost, only while either is above zero, and up to 52 small quads).
    It also shows in Watch the AI (the camera follows the AI car there). It is a lens effect, not tied to the 3D view,
    so it does not react to the camera turning.
  - **Pictures of dirt and snow**: all of them were taken again in v7.1.0, except `border_new.png` (v6.10.0's).
  - **Snow on white snow is hard to see**: the flecks are shaded blue-grey on their lower right and melt into drops
    with dark rims so they show, and the frost is a blue-grey haze with white grains; over the sky and trees they read
    best.

- **Never run on Windows, on a real graphics card or with a real gamepad.** Everything was run on Linux with
  software rendering (llvmpipe) and simulated input. The Windows `.exe` and `.dll` were built and packed but not
  started. Frame rates measured here mean nothing; the draw-call counts above are the best guide. Gamepad input was
  tested through Godot input events only.
- **Maths library drift**: Godot uses the system's maths library (glibc on Linux, Microsoft's on Windows), the
  browser V8's own; `sin`, `cos`, `exp`, `pow` differ in the last bit for about 10 % of inputs. Runs are
  deterministic on one machine, but long free runs with wall contact diverge after tens of seconds between
  browser and Godot, and could differ by milliseconds between Windows and Linux. Ghosts store positions, so they
  are unaffected; medal times were computed on Linux.
- **The AI opponents' times were measured on Linux.** An opponent's race is deterministic on one machine and the
  win is judged against the race it actually drives, so it is fair everywhere; but on Windows (another maths library)
  a capped network can drive a slightly different line, and its finish can differ from the time the menu shows by a
  few milliseconds or, after a wall contact, more.
- **The reworked corners (v6.6.0) were judged with the medal autopilot, not with players**: it plans its corner
  speed from a fixed grip, so on snow and in the slowest hairpins it still slides into a wall on most laps (Hairpin
  Valley's snowy switchbacks on 98-99 % of laps, the hairpins on 87-91 %), only less often and for less time. Its
  fastest setting per car (the author run) can also lean on walls more than before, as on Canyon Run (46 → 98 steps of
  contact a lap, in corners that were not changed). Nobody drove the new layouts by hand.
- **Rewards are paid per track id, not per track version, on purpose** (v6.6.0): the five reworked tracks moved
  their records, scores and ghosts to the archive (new signatures) and have new medal times and AI opponents, but
  medals and AI wins already paid on them stay paid and are not paid again, so reworking a track can't be farmed
  for money (and nothing is taken back). Beating the new times pays only what that track and car never paid
  (`tests/test_sim.gd` "career", a v6.5 save). The menu shows no medal on a reworked track until a new time is set.
  To pay again per version, key `paid` by signature in `SaveData` (and migrate the existing lists).
- **The AI opponents are a single network per track and car held to a lower top speed**, not different drivers: the
  slow levels take every corner at the same capped speed (the Rookie is very steady), they never use nitro (v6.15.0:
  nobody does in a race against them; their networks were trained without it and have zero nitro weights). Since v7.5.0
  they brake for their corners instead of leaning on the walls. Since v6.25.0 they drive their car with
  every part at level 3, and Elite is the network flat out where that is no faster than 0.9 × the author time, else
  held to about that, so beating the Elite takes upgrades or a run well under the author time. The opponents' cars don't collide
  with yours and don't react to it.
- **The Rookie may be hard for a brand-new player**: it takes 1.4 × the author time since v6.25.0 (1.6 × before),
  just slower than bronze (1.3 ×), and it doesn't crash or make mistakes.
- **The faster bronze (v6.9.0) is harder for a new player**: a new career needs a bronze on Rookie Oval (2:39 with
  the Racer, the author time + 30 %) before anything else opens. The e2e `unlock` scenario's deliberately slow
  autopilot (corner grip 13 m/s², 50 m/s at most) makes 2:32.900; v6.8.0's (11 m/s², 40 m/s) made 2:49.750, which
  is no medal now. No person has tried it. The AI levels were left as they are: beating the Amateur no longer
  means a bronze (it is 1.39-1.41 × the author time), and beating the Rookie and the Amateur pays without any medal.
- **Old saves and the new bronze** (v6.9.0): medals are worked out from best times, so a best time between the new
  and the old bronze shows no medal and the HUD aims at the new bronze; tracks it opened stay open and rewards it
  paid stay paid (a new bronze pays nothing again: `career.paid` has it). Two one-time upgrades judge against
  today's medals, so they are less generous with an old 1.5 × bronze: a save from v6.7.0 or older (no
  `tracks_open` yet) opens the track after one only for a time under today's bronze (the track itself opens anyway:
  it has a best time), and a save from before v6.5.0 is paid once only for the medals its times hold today.
- **Technical Trial, Racer** (the browser's layout, the game's until v6.5.0): the medal autopilot's best run grinds
  a wall for 281 steps, and a last-bit difference turns into a different finish: 3:45.083 here against 3:44.033 in
  the browser, so gold / silver / bronze were 3:59 / 4:31 / 5:38 (browser 3:58 / 4:29 / 5:37). Lockstep from the JS
  states reproduces every step, so it is not a port bug. All other 47 track-and-car medal sets were identical. Since
  v6.6.0 five tracks have layouts of their own, so their medal times no longer compare with the browser's at all.
- **Terrain noise differs**: the terrain uses Godot's FastNoiseLite, statistically like the browser's noise but the
  hills are in different places. The road, walls and scenery rules are the same.
- **Track building is slower** (0.8-1.7 s against 0.16-0.45 s in the browser); the menu builds on a worker thread so
  the orbit never stops, and a race waits for its track.
- **GDScript physics is about 40× slower than the browser's JS**: fine for playing, but `tools/medals.gd` takes about
  35 minutes for six cars on 3 cores (`--jobs=3`; it only writes `data/medals.json` after a full sweep; `--update
  --tracks=...` sweeps some tracks and keeps the rest, 17 minutes for four) and
  `tools/car_stats.gd` about a minute (52 s for six cars on 4 threads).
- **Car models and headlights were only ever seen through software rendering** (llvmpipe): the headlight
  brightness (high: two spotlights a car, medium: one, low: a glowing pool on the road), the panel lines and the
  driver's colours were tuned on screenshots from it. The low-quality headlight pool looks blocky up close.
- **The Vortex is the fastest car on the eight all-asphalt tracks, Mountain Pass and Canyon Run, and the Dune the
  slowest on asphalt** by the medal autopilot; on Ramp Rally and Hairpin Valley the Dune is the fastest and the
  Vortex fifth. The balance comes from the medal autopilot, which follows the centre line and slows for the grip
  share it is told; people may find dirt and snow easier or harder than that.
- **On snow the walls are nearly as good a brake as the brakes** for the simple autopilot: on Hairpin Valley a
  never-braking autopilot is only 0.55 s a lap slower than the best clean-ish one (4.6 s on the asphalt version),
  because the brakes lose grip on snow and the wall model does not. Walls still cost time on every track (a test), and
  the score punishes them; a wall-friction factor per surface would be the fix if players abuse it.
- **The AI does not see the surface**: its inputs are the rays, speed, slip, yaw, aims, corners and (v6.15.0) the
  nitro tank, nothing about the ground by name; since v7.5.0 the braking margin (`SENSOR_VERSION` 4) counts the car's grip
  on the road there and ahead, so a network that uses it brakes earlier for a bend on snow. How the car slides there a
  network learns on the tracks it trains on.
- **The rally stages (v6.23.0)**: on Frozen Lake the Vortex's author run leans on the snow banks for 24 % of the
  run and the Drifter's for 9 % (the Vortex keeps 33 % of its grip on ice; the autopilot plans with 72 % of that
  and still runs wide), and on Dune Sea the Thunder's and the Vortex's author runs touch the walls for about 16 %.
  Their medal times there are easier than the other cars'. Until v6.24.0 the Dune was the quickest car on all four
  stages by 2-8 %; the Quadra now wins the gravel and the ice stage, the Dune the sand (by 0.1 s) and the mud stage.
  The new textures and sceneries were only ever seen through software rendering.
- **Surfaces were only seen through software rendering** (llvmpipe): the dirt and snow colours, the border noise,
  the dust and spray density were tuned on its screenshots. The snow spray (v6.4.0: blue-grey `spray` colour in the
  surface table, bigger and denser puffs) shows on the white road there; on a real screen it may need another look.
- **The terminal (v6.7.0) is a cheat on purpose**: money, points and cars it gives are the same as earned ones (no
  mark, no log), and nothing stops a player from using it. Its typing was only tested with simulated key events
  (Godot `InputEventKey`s with their characters): no real keyboard, no IME, no Windows. `` ` `` is the key under Esc by
  position (`physical_keycode` `KEY_QUOTELEFT`), whatever it types on the layout: on a German keyboard that is ^,
  which Windows may treat as a dead key (the terminal still opens and closes, the input ignores the key). A backquote
  typed with another key (German Shift+´) goes into the input as a character and does not close it.
- **Unlocking tracks (v6.8.0)**: the upgrade of an older save is generous on purpose: every track with any best time
  stays open (every track was open before), even without a medal on the track before it, and archived times count
  against today's bronze, not the bronze of their day (simpler; the old medal times are not kept). Records of other
  physics versions count too. A `reset career` after `unlock tracks` can leave gaps (a track opened by a medal while
  the flag was on stays open, the ones before it lock again). The NEW mark lives only in memory (a restart drops
  it). A bronze is judged with the medal the payout uses (`Medals.medal_for` against `medals.json`), so a run with
  no medal times (none for that track and car) opens nothing. A save written by v6.8.0 and then by an older game keeps
  `tracks_open` (older games don't touch unknown career keys), but medals won in the older game open nothing until a
  finish in v6.8.0 or later. Not done (not asked): unlocking cars or AI levels by progress, a message when a newer
  medal table would have opened a track.
- Archived records, scores and ghosts (save file `"archive"`) are kept but nothing in the game shows them yet
  (`SaveData.get_archived` reads them).
- `web/docs/tracks-overview.svg` shows the layouts only, not the surfaces, and only the first 12 tracks.
- **Northern Lights (v6.4.0) can be driven flat out**: its banked snow bowls let a never-braking Racer lap in
  1:09.683, only 0.43 s slower than the best medal-autopilot lap (1:09.250 at 40 m/s² of planned grip; 1:13.483 at
  the usual 18-22, which the bowls' banking beats). Sliding scrubs about as much speed as braking would; the walls are
  touched (133 steps) but cost little. The heavy cars' medal runs there touch a wall in about 15 % of their steps
  (Thunder 1,801 of 12,097, Vortex 1,786 of 12,340; aLat 40), against at most 409 on the older tracks; at 20 m/s²
  the Thunder touches 183 steps and is 23 s slower. A test keeps "walls cost time" true with the best of the sweep's
  settings for the v6.4 tracks. Tighter, less banked bowls (tried: banks 12-14°) did not change it much.
- **The new tracks are easy for the AI to learn**: 80 random Racer networks (FleetSim, seed 1) finish each of them in
  generation 0, even with walls crash (Mountain Pass: generation 5), because the roads are 14-16 m wide with no
  corner under a 39 m radius.
- The northern lights are only in the visible sky, not in the sky's radiance cubemap (it would rebake every frame
  as they drift), so they don't light the snow.
- A ghost car on High and Medium now costs about 16,500 triangles (was about 10,600) because it is the full model
  in the ghost material (on Low about 6,700); it is 2 draw calls instead of 38.
- **The Linux training library needs glibc 2.38** (Ubuntu 24.04 or newer); on older Linux the game falls back to
  GDScript training. The Windows DLL needs only `KERNEL32.dll` and `msvcrt.dll`.
- The AI's nitro refills by a simpler rule than the player's (`Sensors.NitroRefill`: the clean-checkpoint combo and
  the clean lap of `sim/score.gd`, no drift, jump or air points, which would need the score's whole state in
  FleetSim); a player who drifts refills faster. Its speed input is scaled by each car's `CarSpec.max_speed`, a round figure near the
  measured top speed (the Dune's 61 m/s against 61.8 measured, so its speed input can reach 1.01; the Vortex's 91
  against 89.3). Changing a car's `max_speed` changes what its networks see: treat it like a sensor change.
- Networks trained with `tools/headless_train.gd --car` before v6.2.0 have no `"car"` field and read as Racer
  networks; load them with that car picked on the menu (they then drive it, with a note), or add `"car": "<id>"`
  to the file.
- A network loaded from a file trained with another car drives the picked car as it is; the game says so but does
  not stop it, and it usually drives worse than the car's own network (see the v6.2.0 verification).
- There is no "reduce motion" option (the browser followed the system setting): the camera shake on wall hits and
  the nitro kick are always on (`ChaseCamera.reduce_motion` exists, nothing sets it).
- Browser saves (localStorage) can't be carried over. Browser network files load here (widened to 20 inputs and 3
  outputs); files saved since v6.15.0 don't load in the frozen browser version (it calls them version 1 networks).
- No track overview map is generated (`web/docs/tracks-overview.svg` still shows the same tracks).
- The file dialogs for networks are the system's native ones and were only exercised through code, not clicked.
- `TrackBuilder.get_gates()` caches gates for unusual lap counts lazily and is not thread-safe for those (the game
  only uses each track's own lap count, which is built up front).
- From the browser version, still true: medal times come from a simple centre-line autopilot (a good driver can beat
  author); car balance, nitro and points were tuned with autopilots, not people; tracks can't cross themselves (no
  bridges). See web/HANDOFF.md for the full list. (The AI that used walls as brakes is gone since v7.5.0; the medal
  autopilot, a simple centre-line driver, still brushes them on the snow and in the tightest corners.)

## Training controls (v7.6.0)

Asked on 2026-12-27 (thread "Add more AI training controls", a /grill-me interview): give the player more control over the
AI's training, the choice of what to my judgement. What the owner picked, card by card:

- A **driving style** (Safe / Balanced / Fast) on Basics and the raw **scoring** numbers on a Scoring part.
- All four **breeding** numbers: how far a change goes (`mutation_size`, 0.5), the best kept (`elite_share`, 5 %), new random
  cars (`fresh_share`, 3 %), two parents mixed (`crossover`, 70 %).
- All **six cut-off rules** as their own settings (not one "patience"): `stall_time`, `backwards`, `min_pace`, `gate_slack`,
  `time_slack`, `finish_cutoff` (`finish_slack` and `ref_speed` stay fixed).
- **Stopping by itself** (`stop_after` rounds, `stop_stale` rounds without a new best; both off) and **cooling** (`cooling`:
  ×0.85 after a new best, ×1.3 every 5 rounds without one, between ¼ and 2× the player's share), off by default. On a stop: pause
  and keep the best.
- **Variety** (`variety`, off): start up to 1.5 m aside and 0.06 rad turned, distance sensors up to 4 % off.
- Breeding is changed **live** (a Tune panel, T, from the next round on, a mark on the chart); scoring, rules and variety only
  before it starts. Only the player's own AI: the opponents and their networks are untouched.
- Everything **saved in the AI's file**, and a **Back to usual** button.
- Sliders with exact values for the new numbers; four parts **Basics / Advanced / Scoring / Rules**; one version.

How it is built:

- `ai/trainer.gd`: the settings are keys of `DEFAULT_TRAINING`; `RANGES` (least, most, step) clamps them, `STYLES` holds the three
  styles, `SCORING` / `RULE_KEYS` / `EVOLUTION` group them. The six rules live in the instance's `rules` (the const `RULES` is the
  usual set). `set_evolution(d)` (any thread, under a mutex) is applied in `end_generation` before breeding; that round's history
  entry gets `changed` ({key: [old, new]}), `rate` (the share used) and, when it stops, `stop`. `step_many` returns at the start of
  the round after a stop (`stop_reason`); the caller clears it to go on. `task()` / `saved_task(meta)`: a saved score counts as the
  best so far only with the same scoring, rules and variety. File keys are the names in camelCase (`file_key`);
  `saved_settings(meta)` reads them back (AiLink.status_of hands them to the page as `settings`).
- Variety's noise is `Trainer.noise(seed, car, step, k)`, an integer hash that native/ computes bit for bit the same, seeded by
  `generation * 256 + track_pos`; each Agent counts its `steps`.
- `native/`: `Rules` has the scoring, the cone cost and variety; `car_init` takes a shift and a turn; version
  "trackrush-native 9" (`Trainer.NATIVE_VERSION`; an older library is not used: training falls back to GDScript). All four
  libraries rebuilt.
- `ai/genetic.gd`: `mutation_size`, `elite_share`, `fresh_share`, `crossover` (the usual values give the same random sequence
  as before).
- `ui/kit/num_slider.gd` (UiNumSlider): a captioned slider with a mark at the usual value; at an end one more press moves on.
- `ui/pages/train_page.gd`: `USUAL`, `STYLES`, `SLIDERS` repeat the trainer's (the page shows without the AI scripts too;
  test_ai checks they agree). The parts sit in a ScrollContainer as high as there is room above the tracks; up and down go row
  by row through it (`_rows`), "More below" under it. BACK TO USUAL stands beside START TRAINING.
- `ui/pages/train_run_page.gd`: the Tune panel (`TUNE`, signal `tuned`), over the cars' part, above the bar; the chart's `side`
  line (how much changes) and `marks` (`ui/kit/chart.gd`). `modes/train_mode.gd`: `carry_on(form)` (the kept session goes on with
  another breeding: `goes_on` no longer compares it), `_on_tuned`, the stop (`session.stopped`, pause, `_save_rest`).

### How v7.6.0 was checked

- Headless: `menu`, `ai`, `game`, `ui`, `race_ui`, `world` all pass (`sim` not run here: it touches none of this; CI runs it). New in
  `test_ai.gd`: the page's tables against the trainer's, the clamps, breeding with other numbers, both simulations step for step
  with every scoring and rule changed and variety on (Rookie Oval, and Pine Ridge with cones), the noise, cooling, changes between
  rounds, stopping by itself, the file and its score, and the training screen's Tune panel and stop at Max. In `test_menu.gd`:
  the four parts, styles, sliders, Back to usual, the settings an AI comes with, and every stop reached with the arrows.
- The real game (`tests/e2e/game_e2e.gd`, llvmpipe): `training`, `menu` and `cars` pass.
- `tests/visual/ui_preview.gd`: the four parts and the Tune panel (`training-tune`) at 1280x720, no layout problems.
- Not checked: Windows, a real graphics card, a real gamepad; how well an AI learns with odd settings (no long training runs).

## Round 11: presets, garage parts, a braking AI (v7.3.0 on)

Asked on 2026-12-26 ("1,4,7" to a list of ideas): (1) finish the leftovers: the presets, and the newer upgrade parts on the
garage's car; (4) a smarter AI with "A car that hits a wall: Drives on": it leans on the walls where it should brake, a
penalty for touching them in training should change that; (7) housekeeping: a licence, and the old Windows zips out of the
project folder. One push to `main` for each, a check-in about the weekly usage limit between them.

1. **Housekeeping (done)**: `LICENSE` (MIT, Copyright (c) 2026 SchiggyCodealt). The project folder keeps only the newest
   Windows zip; any other version can be built again from its commit with `tools/release.sh`.
2. **Presets (v7.3.0, done)**: below.
3. **The newer parts on the garage's car (v7.4.0, done)**: below.
4. **An AI that brakes (v7.5.0, done)**: below.

### An AI that brakes (v7.5.0)

What was wrong: with "A car that hits a wall: Drives on" a wall cost the AI only the speed it took, and a wall slows a car
faster than its tyres can. Measured over the 108 shipped drivers on the 12 tracks with walls, flat out: 2.05 s against a
wall and 5.1 touches for every minute of racing, hardly any braking. Two changes, both needed:

- **Walls cost points** (`ai/trainer.gd`): `DEFAULT_TRAINING.wall_second` 4.0 and `wall_hit` 0.2, in seconds of the finish
  bonus: each second against a wall counts like 4 s, each m/s of speed a wall takes like 0.2 s (`Trainer.wall_seconds`,
  `Agent.wall_speed` = the sum of `car.wall_impact`), never below a score of 0; nothing with walls "crash" or behind cones.
  Counting touches worked less well: it punishes a brush like a crash. A saved network says what walls cost it
  (`settings.wallSecond`, `wallHit`; `Trainer.saved_wall_cost`: 0 in files from before); its score only counts as one to beat
  when that is the same (`same_task`), else the next round sets a new one.
- **The braking margin** (`ai/sensors.gd`, input 19, `SENSOR_VERSION` 4): (plan - speed) / 10 m/s, -1..1. The penalty alone made
  drivers slow or left them on the walls: the three corner margins see 200 m, and read -1 for every bend that is 20 m/s
  too fast, a gentle one like a hairpin. `Sensors.speed_plan(track, spec)` is one speed a sample: every bend's from its
  curvature with the car's grip, downforce, the banking, crests and dips (and the 2.2 g the physics loads a tyre with at
  most), 130 m/s where nothing limits it, then lowered backwards from every bend with what the brakes, the air and the
  slope give (90 % of the grip). `Autopilot.road_shares` gives the grip on dirt and snow to it and to the medal autopilot. It
  costs 4-16 ms, once per track and car (kept in the spec's meta by the track's object id); `AiLink.driver(net, cap, track,
  spec)` does it before a race starts. A car that steers at the middle of the road and works its pedals by this margin
  alone laps Monaco, Spielberg and Silverstone at about the author time (`tests/test_ai.gd` `_braking_margin`).
- **Older networks** are widened with zeros (`Sensors.OLDER`: 18-12-2 and 19-12-3), and drive bit for bit as before, so the 99
  opponents on the 11 tracks without walls and the players' own networks are what they were. Training wakes the new input
  up.
- **FleetSim** ("trackrush-native 8") does both; `Trainer.track_data(track, laps, spec)` hands it the plan. The same as GDScript bit
  for bit (the lockstep tests; they count the scores that walls reduced). `Trainer`'s option `speed_caps` holds a run to a
  speed on both paths (`Sensors.govern`, the governor of the opponents' levels); only the opponents' training uses it.

**Training opponents since** (`tools/opponents.gd --tune`; do this for a new track or car after `--train`):
- `crowd()`: a run starts from the networks of all nine cars on that track and mutated copies of them (its own twice). What one
  car's network has learned about a corner helps the others; it beat starting from its own network and from nothing.
- `RUN_LAPS` 2: on a circuit raced over several laps a run is two laps. With one, the first corner is only ever reached from
  a standing start, and every flying lap ended in the wall there.
- `cost_of()`: the race that is kept is the one with the best time plus what its walls cost.
- `--share=k/n` with `--threads=1`: n processes side by side (a car's file is read again before each write, `store()`); `--pass=N`
  goes on where a stopped pass was; `--from=<folder>`: a copy of `data/opponents` made before the pass, where the other cars'
  networks are read from, so the order makes no difference.
- `--walls-cost=N`: walls count N times as much in that run. For Le Mans: after three passes eight of the nine cars still hit
  the outside wall of the Mulsanne corner (from 270-300 km/h down to 80, the hardest braking of all), the one hit of their
  race. A network that brakes a little late is quicker in every other corner, and those that braked in time lost 1-7 s
  elsewhere at first, more than the hit cost. Two passes with 4 made all nine clean.
- **The slower levels train too** (`SLOW_LEVELS`): a level below Elite is the same network held to a speed cap, and one that had
  only ever driven flat out leaned on the inside wall when the cap took the speed it had learned to steer for: up to 31 s in
  a race on the two ovals and Lighthouse Bay. Now each car of a tuning run drives a track with walls three times: flat out,
  at the Pro's cap and at the Rookie's (`slow_caps()` estimates them from the flat-out race), and the race that is kept also
  answers for the walls of all four slower levels' races (`trial()`, `slow_cost`). 40-60 generations made the worst four clean
  at every level, 0.2-2.5 s slower flat out. A file says so run by run (`trainedOn` three times the track, `settings.speedCaps`).
  `--flat-out` leaves these runs out: a third of the work, enough for the first passes.
- What was run for v7.5.0: `--pass=1` (60 generations) and `--pass=2` (80) on the 12 tracks, a third for the Quadra, the Vortex and
  the Racer on Monaco, two on Le Mans with `--walls-cost=4` (all of these flat out only), then `--tune-gens=80 --patience=40`
  with the slower levels' caps for the 57 pairs that touched a wall for more than 0.15 s at some level, and once more with
  `--walls-cost=2` for the Apex on Lighthouse Bay: about six hours in all, four processes on four cores.
- The levels then keep off the walls too: a speed cap at which the car touches one is moved up to 2 % when it doesn't there,
  and each level's seconds against a wall are stored (`walls`) and tested. About 18 s a track and car on one core, more for
  one that touches walls (up to 12 more races a level). `--missing` sets only those a tuning run cleared.

What came of it, over all 108 track and car pairs with walls (seconds against a wall in all their races, races without a touch):

| Level | v7.4.0 | v7.5.0 |
| --- | --- | --- |
| Rookie | 379 s, 18 of 108 clean | 0.8 s, 101 of 108 clean |
| Amateur | 391 s, 16 | 0.7 s, 102 |
| Pro | 519 s, 12 | 1.4 s, 102 |
| Expert | 621 s, 7 | 4.0 s, 98 |
| Elite | 632 s, 15 | 1.4 s, 104 |

At most 0.6 s in one race (it was 31 s). Elite is as quick as before: 0.889-0.969 × the author time, 0.920 on average (0.917
before, 1.44 s of every minute on a wall). 91 of the 108 drive flat out; the other 17 are faster than 0.9 × and held to it.
`WALLS_MOST`, `WALLS_CLEAN` and `WALLS_SHARE` in `tests/test_ai.gd` keep it so.

**Grid races.** All cars drive the same clean line now, so two side by side leaned on each other instead of on a wall: in
eight grid races 514 s of cars touching (96 s in v7.4.0), up to 27 s on end. `FieldRace.traffic()` therefore pushes a car away from
one alongside the harder the closer it is, on tracks with walls: `SIDE_PUSH` 0.9 of the steering when they touch, nothing
at `LANE_GAP + SIDE_ZONE` (1.2 m) of air, less with under `SIDE_ROOM` 3 m to the wall on the other side (without that,
slow grids pushed each other into it: 30 s against walls in three Rookie races, 11 s with it). Twenty races (ten tracks, Pro and
Elite), all six cars together:

| | v7.4.0 | New drivers, old push | v7.5.0 |
| --- | --- | --- | --- |
| Against walls | 654 s, 1,860 touches | 33 s | 46 s, 250 touches |
| Contacts between cars | 1,403 | 2,307 | 692 |
| Steps closing at over 3 m/s | 470 | not counted | 151 |
| Touching, longest on end | 247 s, 10 s | not counted | 59 s, 3 s |

Behind cones the push stays what it was (`SIDE_STEER` 0.12): with 0.9 a car on snow or gravel spins, and on Hairpin Valley's
Elite grid one was put back 120 times at a spot it could not start from. Those grids are the same as in v7.4.0 bit for bit.
On Ramp Rally's Pro grid one of the six cars gives up there, in v7.4.0 too.

### How v7.5.0 was checked

- Headless: every test file (1,415 checks). New in `test_ai.gd`: the braking margin, what walls cost, older networks widened, a
  run held to a speed on both simulations, and the opponents' walls. `tools/opponents.gd -- --check` drove all 1,035 stored
  races again and got the same times.
- 55 whole grid races on eleven tracks with walls at all five levels: all 330 cars finish, none had to be put back; ten on tracks
  with cones, the same as in v7.4.0 to the last number.
- The real game (`tests/e2e/game_e2e.gd`, llvmpipe): all 20 scenarios (`races` on Rookie Oval and Monaco, `cup` its first two
  races, `surfaces` without the rally stages). Everything passes but two loudness checks in each half of `audio`, as before.
- `game` found a crash that nothing else had: Watch the AI asked for its car's speed plan before it had a car.
- The exported game (the zip's own files, on Linux), played with keys alone: Watch the AI, a duel, a grid race and the start of an
  AI's training.
- Not checked: Windows, a real graphics card, a real gamepad (as before).

### The upgrades' pieces (v7.4.0)

- **`world/car_parts.gd`** has what every upgrade looks like (the first five moved there from `car_build.gd`). `piece(id, part,
  levels, rig, detail)` makes one part's piece, cached; `build` puts a car's pieces together (`CarBuild.upgrades` calls it); the
  mesh is cached in `CarModel.upgrade_meshes` (the last 24). Same material and bones as the car, so brakes spin and steer,
  springs move with the body, the Vortex's extra plane tilts with its active wing. Each level adds or grows something: a rib
  on the blower, a fin on the skirts, a piston on the caliper, a gas bottle on the springs from level 3, a second pair of
  nitro bottles from level 4.
- **`PLACES`** says where each car carries them, in metres in the car's own frame. They were measured on the finished bodies
  (the engine, the sills, the deck and the wing sit elsewhere on every car); a new car needs a row of its own, and a changed
  body a look at its row.
- **Colours**: each part keeps its own on every car (purple springs until v8.1.0, red calipers, blue bottles, yellow tyre rings); the
  skirts, the blower's scoop and the wing's end plates take the car's paint or accent. Bare metal uses the kit's half-metal
  finish (`ALLOY`): full `METAL` mirrors its surroundings, and those are black in the garage.
- **What is drawn**: the levels a `CarModel` is given: in the garage all you bought, on the car page and in a race with the
  wing the set-up picked. Ghosts and the AI drivers of a grid race have none.
- **Cost**: at most 11,356 triangles for a car with everything (4,974 on low detail), 16-26 ms to build all of them, 8-13 ms
  for one level more, once each.

### How v7.4.0 was checked

- Headless: every test file (1,395 checks). New in `test_world.gd`, `_car_parts`: on all nine cars every level of every part
  adds surface, the pieces together are the sum of the parts, none is inside out or lower than 4.5 cm over the road, every
  separate piece touches its car, and the triangles stay in their budget.
- The real game (`tests/e2e/game_e2e.gd`, llvmpipe): all 20 scenarios run (`races` with three track and car pairs, `cup` its
  first two races, `surfaces` without the rally stages); `garage` buys a level and finds it on the car on the stand. Everything
  passes but the loudness checks of `audio`, which listens in real time: on this slow machine the sound has gaps (2-3 of 33-34
  checks). v7.2.0 fails the same ones the same day, and no sound code changed.
- Looked at: all nine cars from every side in the garage's studio, each part at levels 1, 3 and 5, and in daylight while
  braking, steering, turning and in the air.
- The exported game (the zip's own files, on Linux), played with keys alone: levels of three parts bought in the garage, each on
  the car at once, and a race with them.
- Not checked: Windows, a real graphics card, a real gamepad (as before).

### Presets (v7.3.0)

- **The store** (`sim/save.gd`): `career.presets {car: [{name, wing?, compound?} or null, up to 3]}`, beside `career.setups` and
  made of the same `SETUP_KEYS`, so a new kind of setting is in both at once. `get_presets(car)` always gives `PRESETS` places,
  `{}` for an empty one; `set_preset`, `drop_preset`; `preset_name` cleans a name (one line, 16 letters, "Preset 2" for none).
  `put_setup(car, track, setup)` sets a track's whole set-up in one write (loading a preset). A hand-edited file is cleaned in
  `_repair_career`, a new career has none. `UiData` has the same functions for tests without a save file. A preset keeps the
  wing as a setting, so 5 stays "all the car has" and grows with it.
- **The car page** (`ui/pages/car_page.gd`): `presets_c` (`UiSlots`, `ui/kit/slots.gd`: a row of places that are buttons; the
  arrows move the white ring without pressing) and `save_btn` (P, X). `preset_in_use` compares what the car really uses (tyres,
  and the wing capped at the levels bought); that one is yellow and the button says EDIT PRESET. 1 to 3 press the places.
- **The window** (`ui/preset_screen.gd`, a `UiBand` like the messages and the trial; `MainMenu.presets`): the name (`UiField`,
  `ui/kit/field.gd`: a line to type in; letters always go there, also while the ring is on something else), names to pick from
  (`PresetScreen.names`, all a gamepad needs), the place, the buttons. A name can be as long as its button shows
  (`UiSlots.fits`).
- **Also**: Enter after a mouse click on a button is the yellow button's again, as its key says (`UiPage.press_at`); before, it
  pressed the button that was clicked.

### How v7.3.0 was checked

- Headless: every test file (1,391 checks). New: `_presets` in `test_sim.gd` (the store) and in `test_menu.gd` (the page and the
  window with keys, mouse and pad), the window in the six window shapes of `_fit`.
- The real game (`tests/e2e/game_e2e.gd`, llvmpipe): 19 of the 20 scenarios pass in full, `garage` with four new checks (a preset
  saved, loaded with its key on another track and with a click, driven with). `races` on Rookie Oval with the Racer only, `cup` its
  first two races, `surfaces` without the rally stages. In `audio race1=none` two of 33 checks of the real-time
  listening failed (gaps in the sound, the machine was too slow that day); v7.2.0 fails the same two there, so they aren't new.
- The exported game (the zip's own files, on Linux), played with keys alone: a preset saved under a typed name, loaded, raced.
- Not checked: Windows, a real graphics card, a real gamepad (as before).

## The UI redesign (v7.0.0 on)

Asked on 2026-12-21: "I want you to redesign the entire ui from the ground up to male it more intuitive and usable. Feel
free to take inspiration from other racing games. Keep the design language consistent". Five drawings went to the owner
first (the project folder's `ui-redesign/`). Three releases: the menus (v7.0.0, done); the race display, a pause menu on
Esc in every race and the results (v7.1.0, done); an AI's training, its settings split into basic and advanced (v7.2.0, done).

### The rules every screen follows

- **One frame.** The bar on top (`UiTopBar`: tabs, money, points, gear) and the bar at the bottom (`UiPromptBar`: the keys
  that work now, each clickable) never move; one page shows between them. `MainMenu.stack` is the way back.
- **One yellow button** (`UiSlab` "main") per page: the next step, on Enter / Space / A from anywhere on the page unless
  the highlight is on another button. Yellow means "picked" or "next step", nothing else; the white ring is where the keys
  are, shown only while keys or a pad are used.
- **The same moves everywhere** (`UiPage`): `stops` are what the arrows go to; a stop gets the direction first (`nav`),
  then the nearest stop that way is next (`PadNav`). Enter: `accept()` of the stop or the page's `go_on()`. Esc: `go_back()`.
  Tabs Q / E or LB / RB; C or Y the car; U, T, R, O, H and `` ` `` jump straight to a page. A held arrow goes on moving, to
  the end of a list and no further; one that was down before the page opened means nothing until it was let go
  (`ui/held_arrows.gd`; stick and d-pad: `MenuInput.hold_back`).
- **Words**: say what a button does with its object ("Go to Hairpin Valley", "Buy $10,550", "Need $1,200 more"); numbers
  with their unit; no text under 14 px (`UiStyle.T_TINY`). Questions that can't be undone light Cancel first.
- **Layout** for 1280 x 720 interface pixels and up; `UiRoot` scales it with the window ("Interface size" only makes it
  smaller). `tests/test_menu.gd` checks that nothing overlaps or leaves the page in six window shapes.

### The files (v7.0.0)

- `ui/main_menu.gd`: the frame, the pages, the global keys, the signals to `game/app.gd`. `covers_world` stops the 3D view
  behind the pages that cover it.
- `ui/kit/`: `page` (the base of a page), `top_bar`, `prompt_bar`, `slab` (button), `tile` / `tiles` (photo strip), `cards`,
  `choice` / `grid_choice` / `slider`, `tower` (a table to read), `pick_list` (a table to pick from), `bars`, `stamp`, `band`
  (messages, the trial), `photos` (`assets/photos/`, made by `tools/photos.gd`).
- `ui/pages/`: `track_page` -> `race_page` -> `car_page`; `garage_page`, `cup_page`, `records_page`, `ai_page`, `settings_page`;
  `track_strip` and `car_strip` are shared; `car_photos` takes the picture of a painted or upgraded car on the fly.
- `modes/menu_drive.gd`: the picked car driven round the picked track by the shipped AI behind the track page.
- `game/message_screen.gd`, `ui/trial_screen.gd`, `ui/terminal_screen.gd`: on the same parts.
- The old look and its sizes (`UiStyle.FS_*`) are gone since v7.2.0: nothing uses them any more.

### Also in v7.0.0

- **Ghosts of runs that hit a cone** (a fault since v6.27.0): the penalty was in the time but not in the ghost's steps, so
  `unpack_ghost` refused it. `pack_ghost` now keeps the penalty (`pen`, seconds); a ghost saved without it on a track with
  open edges is accepted when the difference is a whole number of `Cones.PENALTY` (`sim/replay.gd` `_time_fits`).
- The menu held an arrow key's repeat across a frame that hung; it now counts at most 0.05 s a frame.

### How v7.0.0 was checked

- Headless: `tests/run_tests.gd`, every file: sim, ui, menu (new: 200 checks of every page with keys, mouse and pad),
  world, game, ai.
- The real game (`tests/e2e/game_e2e.gd`, llvmpipe): all 19 scenarios, now played through the new pages. `races` ran on
  Rookie Oval and Mountain Pass with the Racer and the Sarthe only (the other pairs were not run for this release).
- Not checked: Windows, a real graphics card, a real gamepad (as before). At 80 % interface size some 1 px divider lines
  in the settings vanish.

### The race screens (v7.1.0)

- **The display** (`ui/race/race_hud.gd`, fed plain data by the modes: the keys are in its header): six blocks at the edges,
  the road free in the middle. Top left the standings (`timing_tower`, grid races only) or just the lap; top centre the clock
  (`race_clock`: the time, under it a split for 2.2 s or the gaps to the cars around you, notes); top right what to aim for
  (`race_goals`: the next medal, your best, the score and what you have just earned); bottom left the map (`race_minimap`: it
  turns to fill its box, the sectors' times under it); bottom right gear, speed, revs and nitro (`race_speed`); at the start a
  card with the track, the kind of race, the car and the keys (`start_card`; 4 s after GO it goes, a restart doesn't show it).
- **The pages over a race** (`ui/race/race_menu.gd`, `UiRoot.race`): the pause (`pause_page`), the settings from there (the
  menu's own page with `in_race`: without the terminal and the reset) and the results (`results_page`), in the menu's frame with
  the same keys. What is chosen comes back as `action(id)` to the mode (`PlayMode._on_action`). While one is open the display
  fades out (`RaceHud.cover`), the race stands still (`PlayMode.set_paused`: no steps, engines off, music down).
- **Esc pauses every race** (it left at once before, except in endurance races). Leaving is a row of that page; its words come
  from the mode (`_leave_words`, `_restart_hint`: what leaving or starting again costs). R still starts again at once.
- **The results** come 1.0 s after the line (grid races 1.8 s, with the podium), Enter or Esc brings them at once. The yellow
  button is the next step (`PlayMode.result_buttons`, `_went_well`): the next track when you hold a medal here (a duel: when you
  won it, a grid race: from a place on the podium), else Retry; in a cup the only button is Standings, whose yellow button is
  the next race. "Next track" opens the car page of the next track with the same kind of race (`GameApp.go_next_track`). The sentences are `ResultsPage.sentences(state)`, a static
  function the tests read. The tables (Earned, Score, Laps or Sectors, Result, Standings) turn with Tab / RB.
- **Gaps** (`FieldRace.board`): every row's gap is measured to the leader (`gap(leader, i)`), no longer worked out from the
  gaps to you: two of those measured at different points of the track could come out in the wrong order (P2 +1.20, P3 +0.89).
  A car that finishes laps short in an endurance race has `down`, shown as "+2 laps".
- **Words**: a reward is now called "Pro grid: 2nd" (it was "Pro field"), as the menus say it. The ids are the same (`field-`).

### How v7.1.0 was checked

- Headless: `tests/run_tests.gd`, every file, now with `race_ui` (new, 103 checks: the display's blocks and words, the
  pause and the results with keys, mouse and pad, nothing overlapping or cut off at six window sizes).
- The real game (`tests/e2e/game_e2e.gd`, llvmpipe): all 19 scenarios through the new screens; `races` with all nine cars on
  its six tracks (54 races). `leave_race()`, `results_up()`, `results_text()` and `_pauses()` there are the ways in.
- `tests/visual/ui_preview.gd` takes every state of the display, the pause and the results (`--screens=drive,pause,results`)
  and counts what doesn't fit ("LAYOUT PROBLEMS: 0").
- Not checked: Windows, a real graphics card, a real gamepad (as before).

### An AI's training (v7.2.0)

- **The way**: the AI lab (which car) -> `ui/pages/train_page.gd` (how it trains next) -> `modes/train_mode.gd` with
  `ui/pages/train_run_page.gd` over the 3D view. Esc goes back the same way. The old `ui/train_dashboard.gd` did all three
  at once; it and its parts (`car_chip`, `check_toggle`, `pad_ring`, `train_fitness_chart`) are deleted.
- **`TrainPage`**: every setting starts as this car's AI trained last (`AiLink.status_of` hands on `laps`, `population`,
  `mutation` from the file), or as `USUAL` for a car without one. `picks` is static and keeps what was changed until that AI has
  learned more. Basics: start with, a car that hits a wall. Advanced (Tab): cars, laps, how much changes, brain cells
  (only for beginners: an AI keeps the brain it has, which is what the greyed-out row shows). `form()` is what the app gets.
- **`GameApp.start_training(form)`**: goes on with the session from before when `TrainMode.goes_on(form)` (same car, tracks and
  settings), else asks before beginners replace an AI, then `TrainMode.begin(form, network)`. The session is static in
  `train_mode.gd`, so it waits while you watch, race or are in the menu; its car is fixed. `_on_train_done` leads back to
  the AI lab.
- **`TrainRunPage`** stands in the frame of the pages over a race (`RaceMenu.open_page` / `drop_page`), so the key bar, the
  settings and the pad work the same. It is fed plain data by the mode and answers with `chosen(id)`. At Max
  (`TrainMode.resting`) nothing of the 3D view is drawn: the track's photo stands there with "127× faster than real time".
  Enter is deaf for 0.6 s (`GUARD`): it was the key that started the training.
- **New in the kit**: `chart.gd` (lines over rounds, the mouse reads any round), `tick_tiles.gd` (photos to tick);
  `UiChoice.leads_on` (at a row's end one more press goes on to what stands beside it), `UiSlab.key_rests` and
  `UiPage.enter_goes_on()` / `enter_prompt()` (the yellow button's Enter fades while Enter would press another button).
- **A file asks**: `GameApp.replace_network(path)` (the file dialog) asks before a file takes the place of an AI the car has;
  `load_network_file(path)` does it without asking (its "Replace" button, a car without an AI, the tests).

Faults found and repaired on the way:

- Pausing with ↑ still down, which was the accelerator, ran the highlight round the pause list, and after the finish off the
  next step (since v7.1.0). Found by playing the exported game with a key really held; the tests had only pressed keys.
- The AI drivers' level on the race page couldn't be reached with arrows or pad in a grid race on a circuit (since v7.0.0):
  the laps row kept the arrows. `tests/test_menu.gd` `_reach` now walks every page with the arrows alone and wants to have been
  on every stop.
- A click on a car in training missed it: the camera's frustum is off-axis there and `Camera3D.project_ray_normal`
  ignores that. `AIFleet.pick()` makes its ray from `get_camera_projection()`.
- From above, big tracks lay in the haze: `World.haze` is off while the camera looks from there, and it sees further.
- A training that goes on takes the AI's best times along (`Trainer._take_times`), not only its score: only when the score
  counts too (same car, tracks, laps and wall rule), and only for tracks that haven't changed since.

### How v7.2.0 was checked

- Headless: `tests/run_tests.gd`, every file (1,364 checks). New: `_train`, `_reach` and `_held` in `test_menu.gd`, the run page in
  the layout test of `test_race_ui.gd` (nothing overlaps or is cut off in six window shapes) and keys held since the race
  (`_held_keys`), the click on a car, the haze and the best times in `test_ai.gd`, the question before a file in `test_game.gd`.
- The real game (`tests/e2e/game_e2e.gd`, llvmpipe): all 20 scenarios, `training` new (18 checks with mouse, keys and pad), also
  at 1829 x 1029. `races` ran on Rookie Oval and Seaside Stunts with the Racer only, `cup` its first two races, `surfaces`
  without the rally stages. After the last repairs (haze, best times, held keys) all of them ran again but `perf`, and the
  unit tests but `sim`. `upgrades` and the second half of `audio` (`race1=none`) need the computer to themselves: `upgrades`
  runs out of time beside other games, the sound check listens in real time.
- The exported game (the zip's own files, on Linux), played with keys alone: menu, AI lab, a training at every speed, a race, the pause.
- Not checked: Windows, a real graphics card, a real gamepad (as before).

## Round 10: the race page and the garage (v6.42.0 on)

Asked on 2026-12-01, two messages: (1) "add another menu so the race type is decided after clicking on the selected
map ... a separate race type window similar to the car choosing window"; (2) "a separate upgrade / customization window
for the cars so you don't have to squish and resize every time you have a new upgrade, add the upgrades which require
different things to be levelled. Also add the car model which rotates and shows your current configuration". One push
each, a check-in about the weekly usage limit between them.

### Item 1: the race page (v6.42.0, done)

- `ui/race_screen.gd` `RaceScreen` (extends `ui/dialog_screen.gd`), added by `MainMenu._build_go` right after the
  scroll, so the car page and the other dialogs draw over it. Its controls are the menu's own (`_drive_btn`,
  `_ghost_check`, `_ghost_btn`, `_field_btn`, `_watch_btn`, the AI driver caption, `_opp_row`, `_ai_status`): MainMenu
  still builds, refreshes and wires them; `add_card` / `add_ai` only reparent them, so every older code path (and test
  that reads `menu.get("_ghost_btn")`) still works.
- Opening: `MainMenu.open_races()` (a click on the selected tile, `activated`, Enter, pad A on a tile, the side
  panel's `_race_btn`). `show_race_page(false)` and `show_menu(false)` close it. A refused start on a locked track
  closes it (`ask_car`).
- Keys (`RaceScreen.handle_keys`, forwarded by MainMenu after the car page): 1-4 `choose(k)`, arrows / WASD / pad
  move with `PadNav.nearest_control` over `_nav()` (buttons, the ghost option, the AI levels), Enter / Space / A press,
  Esc / Backspace / B close. The highlight starts on TIME TRIAL, so Enter, Enter, Enter is still a time trial.
- Tests: test_ui (`_menu_keys`, `_menu_pad`, the locked track, the chips' fit measured on the page's panel), test_game
  (nitro note, locked Enter), e2e `race_page` (clicks, cards, fit in 1280 x 720, keys, Esc chain, Enter chain) and
  the e2e helpers: `key(KEY_ENTER)` on the menu presses Enter again on the race page, and `click()` opens the page
  first for a control on it (`through_races`).
- Also in 6.42.0: a locked tile too narrow for its difficulty bars and its note ("Bronze on 02", six tiles a row
  at 1280 x 720) drops the bars, so the two no longer overlap (`ui/track_tile.gd`).

### Item 2: the garage (v6.43.0, done)

- `ui/garage_screen.gd` `GarageScreen(car_page)`: added by MainMenu right after the car page (before the trial
  screen, which must draw over it; the message box is above everything). It reparents the car page's `part_chips`
  (one row each: `KeyCap`, chip 236 px, a line) and `look_btns`; CarScreen still builds, refreshes and wires them
  (they wait in its hidden `_store` until the garage takes them). `GarageScreen.refresh()` runs with
  `MainMenu.refresh()` while it is open.
- `ui/car_stand.gd` `CarStand`: SubViewportContainer (stretch) + SubViewport (`own_world_3d`, MSAA 4x, update when
  visible): a sky for reflections, three directional lights, a floor disc that fades out (the underglow decal and the
  contact shadow land on it), the model centred on the body box, turning at 0.4 rad/s, a drag turns it. `show_car()`
  rebuilds only when the car, levels or looks changed. The model is CarModel as in a race, with a piece for every upgrade
  (`world/car_parts.gd`; the six later parts since v7.4.0).
- Keys (`GarageScreen.handle_keys`, forwarded by MainMenu before the car page): the part keys, P / V / G, C / Shift+C
  and LB / RB, arrows / pad over the chips and looks (`PadNav`), Enter / A, Esc / B. The car page keeps its part and
  look keys (shortcuts) and adds U; its pad list has the Garage button instead of the chips and looks.
- Pad rings draw above their siblings (z 10), so a covered page hides its own: `RaceScreen.cover()` while the car page
  is over it, `CarScreen.clear_highlight()` / `restore_highlight()` around the garage.
- Tests: test_ui `_garage_ui` (keys, pad, stand, lines, C, Esc), the car page sizes (the garage at six window sizes),
  `_upgrades` (chips one a row in the garage, the lines), test_game unchanged; e2e `garage` (new), `upgrades` and
  `looks` go through the garage (`click()` opens it for a control on it).

## Round 9: eight upgrade ideas (v6.36.0 on)

Asked on 2026-11-20: the owner answered "all of them" to a list of eight upgrade ideas offered in the project chat:
1) brakes, 5 levels of shorter stops; 2) a gearbox tune, short gears for acceleration or long for top speed, set per
track; 3) suspension: steadier landings, less bouncing on dirt, and a fully upgraded Drifter that no longer spins on a
crooked landing; 4) a downforce wing: more grip in fast corners, lower top speed (a trade-off against the aero tune);
5) tyre compounds: soft, medium, hard or rally, soft wearing out in endurance races; 6) a bigger nitro tank and faster
refill; 7) cosmetics: paint, liveries, underglow, no speed effect; 8) tuning presets: a saved setup per track and car.

The defaults the owner was told (in that order, one push each, a check-in about their weekly usage limit between
items; AI cars and medal times stay stock):

1. **Brakes (v6.36.0, done)**: five levels, +8 % brake force each, bought (no trial).
2. **Gearbox (skipped)**: a free setting per car and track, Short 2 to Long 2 (the final drive). Built and measured,
   but it moved lap times by under 1 % (the close six-speed boxes keep every engine near its peak power), so the owner
   chose "Skip, do suspension". The work is kept on the branch `wip-6.37.0` (commit bcf2b33): its per-car, per-track
   setups in the save file (`career.setups {car: {track: {gear}}}`) may serve the wing and the tyres.
3. **Suspension (v6.37.0, done)**: five levels; less speed lost on hard landings; the maxed Drifter's landing spin
   fixed (there is no bounce on dirt to cut: the bumps are drawn only).
4. **Wing (v6.38.0, done)**: five levels of downforce with a little drag; can be turned down per track.
5. **Tyres (v6.39.0, done)**: Soft, Medium, Hard or Rally per track; Soft grips most and wears in long races.
6. **Nitro (v6.40.0, done)**: the Nitro part already is a bigger tank with a faster refill, so instead a five-level
   nitro tune opened at Nitro 5 for a stronger push, fitted with the arrow trial.
7. **Cosmetics (v6.41.0, done)**: paint, five liveries, underglow; looks only.
8. **Presets (v7.3.0, done)**: up to three named setups per car (wing, tyres), loaded on any track. The owner tapped "Stop
   here" on 2026-11-21 before it was started and asked for it again on 2026-12-26: see
   [Round 11](#round-11-presets-garage-parts-a-braking-ai-v730-on).

### Item 1: the brakes (v6.36.0, done)

- **The part.** `sim/upgrades.gd` `PARTS[7]`: id `brakes`, short "B", `step 0.08`, `cost 0.8`, `max 5`, `extra true`
  (left out of `code()`/`text()` at 0), no `needs`, no `trial`. New optional key `share`: the five levels' price
  shares in place of `TRIAL_SHARE` ([0.15, 0.3, 0.55, 0.85, 1.25]; the Racer's levels $1,450 to $12,000). `changes()`
  scales `brakeForce` by 1 + 0.08 × level, nothing else (the bias stays). `Upgrades.five_level_text()` names the
  five-level parts for the terminal ("the supercharger, the aero tune and the brakes").
- **Measured.** `tools/upgrades.gd` measures the brakes part from 100 and 200 km/h (`CarStats.brake_from(spec, kmh)`,
  new; `brake100` calls it; `brake200` has a tolerance of 0.6 m): `MEASURED.<car>.brakes` = five
  `{brake100, brake200}`; `stats()` scales `brake100` by the measured share. Most cars stop 15-17 % shorter from
  100 km/h at level 5; the Apex's brakes already lock its tyres at 100 km/h (no gain there, 8 % from 200, where its
  downforce helps), the Sarthe's after level 2 (4 % from 100, 15 % from 200). The tests know the Apex exception.
- **Stability.** With every part at its top (brakes 5 included) the jumps test (`_jumps`) saw the Drifter spin after
  6 of 52 landings (all with the steer held through the flight) and the Dune once (Dune Sea, steer held, full brakes
  on the sand after landing; no spin without the brakes): both are passed as `slides` there, so the test stays strict
  without the steer held and names every spin. Item 3 (suspension) should make these landings steadier.
- **Elsewhere.** `Opponents.UPGRADES` has a 0 for the brakes (8 ints). The car page shows eight chips (two rows of
  four at 1280 x 720; keys 1-8). The terminal: `upgrade <car> brakes <0-5>`, `buy <car> brakes` buys a level (no
  trial). Tests: `_brakes()` in tests/test_sim.gd, the parts' checks, the UI's eight chips, the terminal, e2e (66
  clicks).

### Item 3: the suspension (v6.37.0, done)

- **The part.** `sim/upgrades.gd` `PARTS[8]`: id `suspension`, short "U", chip "Susp", `step 0.06`, `cost 0.75`,
  `max 5`, `extra true`, the brakes' `share` list (the Racer's levels $1,350 to $11,250), no `needs`, no `trial`.
  `changes()`: `brakeDive` × (1 - 0.06 × level), `hardLanding` × (1 + 0.1 × level), `landingLoss` × (1 - 0.1 × level)
  (`SUSP_LANDING`).
- **The physics.** New CarSpec field `brake_dive` (JS `brakeDive`, 1 for every stock car): in `sim/car.gd` the
  longitudinal weight transfer uses `cg_height × brake_dive` while `_ax < 0` (slowing) and `cg_height` otherwise, so
  stock cars are bit for bit as before. Ported to `native/src` (`Spec.brake_dive`, the spec field list, `car_step`)
  and all four libraries in `bin/` rebuilt ("trackrush-native 7"; scons; godot-cpp's libraries were already built). First tried: a lower
  `cg_height` (the same landing fix), but it also cut the rear tyres' load under power: the rear-driven cars launched
  up to 7 % slower and the Drifter lost 17 % on Hairpin Valley's snow.
- **Measured.** Landing spins with every other part at its top, steer held through the flight: the Drifter 6, 5, 4,
  3, 2, 0 at suspension 0-5, the Dune 1 then 0; every other car 0. `MEASURED.<car>.suspension` = five `{brake100}`
  (`tools/upgrades.gd`); `stats()` scales `brake100` by it (on top of the brakes'). 100-0 km/h at level 5: 5-7 %
  shorter for the Kestrel, the Drifter, the Dune and the Quadra, about nothing for the Vortex, the Apex and the
  Thunder (their fronts already do the braking). The acceleration and top speed don't change. The medal autopilot's
  laps (`--quick --sets=U5`, five tracks) are within about 1 % on most tracks either way (a little less front grip
  on the brakes); the Drifter on Hairpin Valley (snow) is the outlier (see the README).
- **Elsewhere.** `Opponents.UPGRADES` 9 ints (stock suspension). The car page's nine chips (keys 1-9). The terminal:
  `upgrade <car> suspension <0-5>` (aliases springs, susp, shocks, dampers ...), `buy <car> suspension`. Tests:
  `_suspension()` in tests/test_sim.gd (stops, landing speed, buying), the jumps test with every part at its top is
  strict again (no `slides`), the parts' checks, the UI's nine chips, the terminal, FleetSim with the suspension
  (test_ai), e2e (71 clicks).

### Item 4: the wing (v6.38.0, done)

- **The part.** `sim/upgrades.gd` `PARTS[9]`: id `wing`, short "D" (W is the weight), `step 0.05`, `cost 0.9`,
  `max 5`, `extra true`, the brakes' `share` list (the Racer's levels $1,600 to $13,500), no `needs`, no `trial`;
  aliases wings, downforce, spoiler, df. `changes()`: `downforce` + gain × mass × g / v² with v = 180 km/h
  (`WING_KMH`), so a level presses down 5 % of the weight at 180 km/h, 30 % of that on the front axle (`WING_FRONT`:
  `aeroFront` becomes the weighted mix with the car's own split), and `drag` × (1 + 0.02 × level) (`WING_DRAG`), on top
  of the aero tune's drag cut. No native change: downforce, aeroFront and drag are existing CarSpec fields. With the
  car's own split the keyboard lane-keeping test failed: the fully upgraded Thunder weaved 5.7° against 4.2° stock at
  speed; with the rear bias 4.4°, and every car's sideslip is lower than without the wing.
- **Per-track setup.** The first car setup in the save file: `career.setups {car: {track: {wing}}}`, kept only where
  it isn't the default (`SaveData.SETUP_KEYS {wing: [0, 5, 5]}`: lowest, highest, default; 5 = all the car has, so a
  level bought later is used). `SaveData.get_setup(car, track)` / `set_setup(car, track, key, value)` (owned cars,
  free, writes the file); `_repair_career` cleans hand-edited entries; a reset career drops them. Apply with
  `Upgrades.with_setup(levels, setup)` (caps `levels[9]`) or `Upgrades.race_levels(car, track)`. `PlayMode` races with
  `race_levels` (the player's car, and My AI's when `level == ""`); training keeps the whole wing; records and ghosts
  store the levels raced. The tyre compounds (item 5) and the presets (item 8) should extend `SETUP_KEYS` rather than
  add a second store. (The skipped gearbox's setups on `wip-6.37.0` were not merged.)
- **The car page.** `CarScreen.track_id` (the menu sets it from `MainMenu.race_track(kind, args)`: the picked track,
  a cup's first track or its next one; "" hides the row): the Wing row (← Less, "3 of 3" / "Off" / "None", More →, and
  a note with grip at speed and top speed with and without it, from `Upgrades.stats`), `step_wing`, F / Shift+F, the
  pad reaches the two buttons, `setup_picked` → `UiData.set_setup`. Ten chips: one row wide, two rows of five at
  1280 x 720, rows of four or three when narrower (`_on_layout`); keys 1-9 and 0 (`PART_KEYS`, `_part_keys_text`).
- **Measured.** `MEASURED.<car>.wing` = five `{top, accel100, accel200, brake100, grip, gripFast}` (`tools/upgrades.gd`
  measures `D1`-`D5`); `stats()` applies them as shares. Level 5: gripFast +5 to +12 %, top speed -1.5 to -5 %, 0-200
  km/h up to 11 % slower (the Dune). The Apex's gripFast doesn't rise: its 120 m skidpad run is steering-limited at
  2.42 g and the rear-biased wing adds understeer (-4 %); the tests allow it. Laps (`--quick --sets=D5`, five tracks):
  Rookie Oval -1.5 to -4.3 % (the Apex +0.7 %), Technical Trial -1.3 to -2.7 %, Silverstone -0.9 to -2.2 %, Monaco -1
  to -1.6 %, Banked Speedway +0.3 to +3.1 % (the Thunder -1.5 %): the per-track setting matters. (With the car's own
  split the gains were about half as big again, but the Thunder weaved.)
- **Elsewhere.** `Opponents.UPGRADES` 10 ints (no wing). The terminal: `upgrade <car> wing <0-5>`, `buy <car> wing`.
  Tests: `_wing()` in tests/test_sim.gd (measured gains, setups in the save file, buying), `start_play` with a setup in
  tests/test_game.gd, the Wing row in tests/test_ui.gd, the parts' checks, the UI's ten chips, the terminal, e2e (76
  clicks).

### Item 7: the looks (v6.41.0, done)

- **The lists.** `sim/looks.gd` (`Looks`): `PAINTS` (14: Factory, then 13 colours), `LIVERIES` (6: Factory, Stripes,
  Two-tone, Sash, Chequer, Fade), `GLOWS` (8: Off, then 7 colours). The save keeps indices, so only append to them
  (`Looks.KEYS` holds the ranges and must follow the lists; test_sim checks it). `Looks.trim(paint)`: the colour the
  stripes and the sash use, near-black on a light paint (linear luminance over 0.4: yellow, lime, teal, silver, white), white on a dark one; the card uses it too.
- **The save.** `career.looks {car: {paint?, livery?, glow?}}`, owned cars only, factory values dropped (no `looks`
  key at all when every car is factory); cleaned on load like the setups; `SaveData.get_looks(car)` (all 0 for a car
  not owned), `set_look(car, key, value)` (clamped; false for a car not owned or an unknown key); UiData mirrors both
  for its fixture store. A career reset drops them with the rest of the career.
- **On the car.** `CarModel` opts `looks` (play_mode passes `SaveData.get_looks` for the player's car and for the
  player's own network's car; not for an opponent level's car, the ghosts or the field's AI cars). The paint replaces
  `_paint` unless the caller gave a `color`. The car shader paints the livery over the PAINT kind only, in the body's
  own box (`CarBuild.body_box(id)`: the `paint` parts of the profile, z and y in metres, cached), so it fits every car:
  stripes on |x| 0.07-0.21 m above 12 % of the height (the top, the nose and the tail: the sides lie further out); two-tone the lower 42 % in the accent; a sash band
  (accent, trim inside); a chequer band of 0.14 m squares at 20-44 % of the height; a fade to the accent towards the
  tail. The underglow: a Decal (its own falloff texture as albedo, 0.35 mix, and as emission, since a decal's emission
  isn't masked by the albedo's alpha) and an OmniLight3D at 0.22 m, both with the car's layer culled, no shadow.
- **On the card.** `CarCard.set_looks(paint or null, livery)`; `UiWidgets.silhouette(..., livery)` clips
  `UiWidgets.livery_shapes()` (side-view polygons) to each paint part. The underglow shows only in 3D.
- **Car page.** A Looks group in `setup_row` (beside the wing and the tyres, which hide when `track_id` is ""; the
  looks stay): three ChipButtons with a swatch icon for the paint and the glow; a click the next, a right click
  (gui_input) the one before; P / V / G, Shift back (`LOOK_KEYS`); `look_picked(key, value)`, which MainMenu saves with
  `UiData.set_look`. Off for a car not owned. At 1280 x 720 it fits on the same line as the wing and the tyres.
- **Tests.** `_looks()` in tests/test_sim.gd (the lists, the save, a hand-edited file), `_car_looks()` in
  tests/test_world.gd (the shader parameters, the trim, the underglow, none on a ghost), the race's car in
  tests/test_game.gd, the Looks row and its keys in tests/test_ui.gd, e2e `looks` (the car page, the keys, a click and a
  right click, the race's car on Night Highway; its shots are docs/screenshots/looks.png and looks-race.png).

### Item 6: the nitro tune (v6.40.0, done)

- **The part.** `PARTS[10]`, id `nitrotune`, short `X`, chip "Nitro+", `needs = ["nitro", 5]`, `trial = true`,
  `extra = true`, step 0.12, cost 0.6 with `TRIAL_SHARE` (nitro levels 6-10: the Racer $7,900 to $20,150). `changes()`:
  `nitroForce` and `nitroPower` × (1 + 0.12 × level); the tank (`nitroTime`), the refill and `nitroTop` (where the
  push fades out) as they were. FleetSim already reads the nitro fields from the spec: nothing native changed. No
  MEASURED rows: the car card's nitro bar comes from the spec (power × time / mass).
- **Why +12 % and not +8 %.** At +8 % a level (+40 %) the medal autopilot's laps moved 0-1 % (Rookie Oval, Technical
  Trial, Ramp Rally, Silverstone). At +12 % (+60 %): 0-200 km/h with nitro from a full tank 8-25 % quicker
  (the Kestrel and the Dune most), laps 0.6-1 % quicker on Rookie Oval and 0.1-1.3 % on Silverstone (with every other
  part at its top 0.3-0.6 % / 0.1-0.4 %). The nitro burns a few seconds a lap, so a lap can't move much.
- **Not done.** Raising `nitroTop` with the tune (cube root of the push) was tried: it only lifts the Vortex, the
  Apex and the Sarthe (the others hit the rev limiter first), by up to 34 km/h, so it was left out.
- **Car page.** The eleventh chip: `PART_KEYS[10]` is Minus / NumpadSubtract (the hint reads "1-9, 0, -"); the chips
  stand 11, or 6 + 5, or rows of 4 (at 1280 x 720) or 3.
- **Tests.** `_nitro_tune()` in tests/test_sim.gd (the spec, 0-200 km/h with nitro at every level, the tank as long,
  buying with the trial's miss), the terminal in tests/test_game.gd, the eleventh chip in tests/test_ui.gd, e2e
  upgrades (81 clicks, 16 trials).

### Item 5: the tyre compounds (v6.39.0, done)

- **The compounds.** `sim/tyres.gd` `Tyres.DEFS` (index = the save's `compound`): Soft (asphalt × 1.05, loose × 1,
  wears from 10 km by 0.25 % a km to 88 %), Medium (stock: `Tyres.fit` returns the spec itself; from 60 km, 0.1 % a km,
  to 94 %), Hard (× 0.97 everywhere, never wears), Rally (asphalt × 0.92, loose × 1.1, wears as Medium). Not a bought
  part and not in the upgrade levels: a setup, free.
- **Grip.** `Tyres.fit(spec, i)`: `mu` × asphalt, then the spec's `surface_grip` shares (every surface but asphalt)
  set to the input's × loose / asphalt after the spec is derived. That way a share can pass 1, which
  `Surfaces.car_grips` caps for gravel (scale 1.06): with the dirt-grip field rescaled instead, Rally tyres lost 8 % on
  gravel for the Dune and other high-dirt-grip cars. A spec made from a fitted one with `CarSpec.make` derives the
  shares again (tools/upgrades.gd `_tyred` copies them for its worn sets). FleetSim takes `surface_grip` from the spec,
  so nothing native changed (and training never fits tyres).
- **Wear.** `Car.fit_tyres(compound)`: `tyre_compound` (-1, no wear, by default), `tyre_km` (speed × dt each step),
  `tyre_grip = Tyres.wear(compound, km)`, which multiplies both axles' tyre capacity in `_planar_step` only when it
  isn't 1, so an unworn car is bit for bit as before (test_sim checks 600 steps). `PlayMode` fits the player's
  compound (`compound`) and the AI ghost's (`ai_compound`: Medium for an opponent level, your setup for My AI) on every
  restart; `FieldRace` fits Medium on every AI car. HUD: `state.tyres {name, grip}` once `tyre_grip < 1`
  (`PlayMode._tyre_state`), drawn above the nitro gauge.
- **Car page.** The setup row is an `HFlowContainer` (the wing group and the tyre group wrap in a narrow window) with
  the note (`wing_note`) on its own line under it: the wing's effect and the compound's `what`. `tyre_btns`,
  `pick_compound(i)`, T / Shift+T; `setup_picked("compound", i)`. `UiData.get_setup` / `set_setup` (the store path)
  handle every key of `SaveData.SETUP_KEYS` (`{wing: [0, 5, 5], compound: [0, 3, 1]}`).
- **Measured.** `tools/upgrades.gd` lap sets `soft`, `hard`, `rally` (new tyres) and `softW`, `medW` (at their floor).
  Asphalt (Rookie Oval, Technical Trial, Silverstone): Soft -0.7 to -3.2 %, Hard (× 0.97) +0.6 to +2.2 %, Rally +2.5 to +4.9 %, worn
  Soft +2.2 to +4.8 %, worn Medium +1.6 to +3.9 %. Rally on loose tracks, most cars: Forest Rally -2 to -7 %, Pine Ridge -3.5 to -6 %, Northern Lights -1 to -8.4 %,
  Frozen Lake -4 to -6 %; Ramp Rally and Hairpin Valley (mostly asphalt) mixed. The medal autopilot is noisy on snow and gravel with
  less grip (single cars +15 to +25 %), so those runs are not quoted.
- **Not done.** Records, ghosts and top-10 entries keep the levels but not the compound.
- **Tests.** `_tyres()` in tests/test_sim.gd (the compounds' grip, the wear table, the physics with and without wear,
  the save file), the field's and the player's tyres in tests/test_game.gd, the Tyres row in tests/test_ui.gd.

## Round 8: supercharger and aero tune (v6.34.0 on)

Asked on 2026-11-20: "ater upgrading to engine level 5 add a supercharging option in which you need to complete a
buttonmasch minigame in similar to ghost of thusima bamboo strikes, if you miss you only get half of your money back, it
should get progressivley harder , but the upgrades should also be significant, only add 5 levels for superchargers / add
the same for the wheight reduction but add instead of a supercharger add an aearo tune which lowers the drag cooeficient
making the cars drive faster on top speed, the rest should stay same as previously mentioned".

The order and the defaults (the owner was told): 6.34.0 the supercharger, pushed; a check-in about the owner's weekly
usage limit (they want work stopped at 80 %); then 6.35.0 the aero tune.

1. **The supercharger (v6.34.0, done)**: opens at engine 5; five levels, +6 % power each on top of the engine; priced
   exactly like engine levels 6-10; each level fitted through the trial; a miss fits nothing and pays half back.
2. **The aero tune (v6.35.0, done)**: opens at weight 5; five levels, -6 % drag each and a longer top gear; priced like
   weight levels 6-10; the same trial and half-back rule. The owner was asked about their usage limit between the two
   (they want work stopped at 80 % of their weekly limit) and tapped "Go ahead".

### Item 1: the supercharger (v6.34.0, done)

- **The part.** `sim/upgrades.gd` `PARTS[5]`: id `supercharger` (`super` is a GDScript keyword, so it can't be a
  dictionary key or a property name; "super" is an alias for the terminal), chip name "Super" for narrow chips, short
  "S", `step 0.06`, `cost 1.25`, `max 5`, `needs ["engine", 5]`, `trial true`, `extra true` (left out of `code()` and
  `text()` at level 0, so older records read as before). New helpers: `max_level(part)`, `needs(part)`,
  `is_open(part, levels)`, `has_trial(part)`. `clean()` clamps each part to its own top and pads older five-part saves
  with 0. `gain()` for a five-level part is `step × level` (no tapering). `changes()`: torque × (1 + engine) ×
  (1 + supercharger). `price()` uses `TRIAL_SHARE` [1.1, 1.45, 1.85, 2.3, 2.8] (engine levels 6-10). The AI opponents'
  `Opponents.UPGRADES` gets a 0 for it. FleetSim reads the torque from the spec numbers: no native change.
- **Measured.** `tools/upgrades.gd` has a fifth element per measured part (the base levels: the supercharger is
  measured on engine 5) and writes `MEASURED.<car>.supercharger` (top, 0-100, 0-200 per level); `Upgrades.stats()` scales
  the measured row by the car's engine (the ratio over `engine[4]`). From engine 5, S5 takes 14-25 % off 0-200 km/h
  (the Apex 9 %, tyre-bound); top speed only where the gearing leaves room (Vortex 351 → 384, Sarthe 363 → 377).
- **The trial.** `sim/tune_trial.gd` `TuneTrial` (no screen; tests play it): READY_TIME 1.2 s (presses ignored), then
  `LEVELS` 4-8 arrows at 0.9-0.45 s each (the row's limit ~3.6-3.75 s at every level, so the pace is what climbs);
  never three alike in a row; a wrong arrow, the clock or quit is a miss (`why`). `ui/trial_screen.gd` `TrialScreen`
  (a `dialog_screen`): skewed plates, a time bar, four clickable arrow buttons, "Give up" for the close button;
  `step(dt)` from `_process`; `finished(won)` once, after RESULT_TIME 1.6 s (Enter / Space / A skip it). A click
  beside the panel does nothing while it runs. `MainMenu.trial` routes the keys before the car page.
- **The buy flow.** `GameApp.offer_upgrade` refuses a shut part ("opens once the engine is at level 5 (now N)"), asks
  first for a trial part ("Pay $X and fit it"), then `start_trial`; nothing is paid until `trial_done`, which calls
  `UiData.buy_upgrade(car, part, won)` → `Economy.buy_upgrade` → `SaveData.purchase_upgrade(..., fitted)`: a miss takes
  `price - price / 2` and keeps the level. The terminal's `buy` refuses the supercharger (points at the car page);
  `upgrade <car> super N` sets it free on engine 5+, and an engine set below 5 takes it off.
- **The car page.** Six chips: one row while each keeps `CHIP_MIN_W`, else two rows of three (1280 x 720 has two rows);
  the pad moves between the rows. A shut chip shows "Engine 5" greyed where the price goes (`PartChip.needs_text`),
  still pressable so the app can say why.
- **Tests.** `test_sim` `_supercharger` (the rules, rows, play, torque, measured rows, stats, buying: needs, miss, fit,
  levels 2-5, max, prices), `test_ui` `_trial_ui` (the screen: keys, d-pad, click, wrong, time, Esc, the result, the
  layout at 1280 x 720 and 700 x 900) and six-chip checks, `test_game` `_app_trial` (shut, ask, miss, win) and terminal
  checks, `test_ai` a supercharged spec through FleetSim, the e2e `upgrades` scenario (all 56 clicks, six trials played
  with the keys, the first missed on purpose).

### Item 2: the aero tune (v6.35.0, done)

- **The part.** `PARTS[6]`: id `aero`, name "Aero tune", chip "Aero", short "A", `step 0.06`, `cost 1.1` (the weight's:
  levels 1-5 cost what weight levels 6-10 do), `max 5`, `needs ["weight", 5]`, `trial`, `extra`; `over` (also on the
  supercharger) is what the app's question measures the effect against. `changes()`: `drag × (1 - a)` and the last gear
  × `(1 - a)^(1/3)`, where `a` is 0.06 × level. Why the gear: top speed was rev-limited in top gear on most cars, so less
  drag alone added a few km/h; v ∝ drag^(-1/3) where power meets drag, so the gear grows by the same factor. The
  upshift into top gear still lands well above the downshift rpm on every car (checked by hand). `max_speed` (the AI
  input scale) stays. FleetSim takes drag and gears from the spec numbers: no native change.
- **Measured.** `tools/upgrades.gd --parts=aero` (MEASURED_PARTS row with base levels weight 5): top speed +11-13 % at
  aero 5 on every car (Racer 278 → 312 km/h), 0-200 km/h 2-15 % quicker. Every part at its top, measured with
  `CarStats.run`: Racer 297 → 335 km/h, Vortex 392 → 440, Sarthe 377 → 425. `stats()` now scales any part with
  `needs` by its measured row over the base part's row at the needed level (one loop for both trial parts,
  `TRIAL_KEYS`).
- **Car page.** Seven chips: one row while they fit, else two rows (4 + 3), else three (3 + 3 + 1, under ~900 px).
- **Stability.** The sim tests' keyboard lane keeping and curve braking now run with every part at its top
  (`Upgrades.clean([10, ...])`: the supercharger and the aero tune at 5), and the jumps both at all 10 (as before) and at
  the top. At the top the Drifter spins after 7 of its 50 test landings (6 with the steer held through the flight; it
  was 3 with the supercharger alone in 6.34.0, 2 with the aero tune alone): `_jumps(ids, lv, slides)` counts the
  Drifter apart and allows at most 1 spin without the steer held. Physics changes would need the native FleetSim
  changed too (it must stay bit for bit), so this is documented in the README as the Drifter's character.
- **Tests.** `test_sim` `_aero_tune` (spec, measured rows, stats, buying), the parts and per-level checks with `aero`,
  `test_ui` seven chips, `test_game` the aero chip shut at weight 4 and terminal checks, the e2e `upgrades` scenario
  (61 clicks, eleven trials).

## Round 7: money, nitro, top-10 lists, Le Mans (v6.30.0 on)

Asked on 2026-11-17: "for every ms under hte author medal reward 1 dollar / add lemans and make you able to race 10
cars for either 10,20,30 or 40 laps / also for every 100 points you get reward 1 dollar / for every fastest lap or
sector add some points based on a list so you could have the 10 fastest sectors / add back nitro on the races
against the single ai on the track".

The order (the owner was told; each is pushed when done) and the defaults chosen:

1. **Money for the author margin and the score (v6.30.0, done)**: see below.
2. **Nitro back in Race the AI (v6.31.0, done)**: yours only; the AI's levels were measured without nitro and the shipped
   networks have no nitro output. Field races and cups stay without.
3. **Top-10 lists (v6.32.0, done)**: the ten fastest laps and the ten fastest of each sector per track; a time that makes a
   list earns career points by its place, 25-18-15-12-10-8-6-4-2-1.
4. **Le Mans and endurance races (v6.33.0, done)**: the full Circuit de la Sarthe (13.6 km) and endurance races, 10 cars,
   10, 20, 30 or 40 laps, on any circuit; pause, no save in the middle of a race.

### Item 4: Le Mans and endurance races (v6.33.0, done)

- **The track.** `tools/gen_tracks.gd`: a `_circuit` "le-mans" (track 23, after Spielberg, difficulty 3, 14 m, one lap,
  theme `sarthe`). Not traced: bacinger/f1-circuits has no Le Mans and the network policy here refuses OpenStreetMap
  and Overpass (403), so it is laid out from the real corners and their lengths (pit straight, Dunlop, the bridge
  chicane, the esses, Tertre Rouge, Mulsanne with two chicanes and the kink, Mulsanne corner, the road back,
  Indianapolis, Arnage, the Porsche curves, the Ford chicanes). The solver closes it with the pit straight (a ~ 996 m)
  and the road back (b ~ 2033 m); the lap is 13,627 m (real 13,626). Tuning tip: the turtle's turns have clothoid
  run-ins (`lt = clamp(0.8 r, 8, 50)`), so a plain arc model misses the closure by hundreds of metres on a track this
  long; the prototype in Python had to model them. The generator's "grand-marathon must be the longest" rule is now
  "the longest sprint". Signature `6813:13627`.
- `world/themes.gd` `sarthe`: a June evening (sun elevation 17°, golden light, `woods` along the road, farmland),
  `headlights` 0.25; `audio/sound_bank.gd` gives it the overdrive race music.
- Medal times: `tools/medals.gd --update --tracks=le-mans` (9 cars, 6 minutes): author 3:23.483 (Sarthe) to 4:24.967
  (Dune). AI opponents: `tools/opponents.gd --train`, `--tune`, then the levels, for le-mans only (`--tracks=le-mans
  --threads=4`; 11, 16 and 1 minutes): the tuned (stock car) laps are 0.883 (Apex) to 0.935 (Kestrel) × author; the
  levels land Rookie 1.40-1.41, Amateur 1.25-1.26, Pro 1.10-1.11, Expert 0.994-1.005 and Elite 0.890-0.935 × author,
  all inside the test_ai bounds (only the Apex's Elite is held, @77.9). Track scale 1 + 0.1 x 22 = 3.2: gold + Expert everywhere now earns $193,200 (still short of every car,
  $210,000).
- **Endurance races.** `ui/car_screen.gd`: a race length row (`laps_choice`, `race_laps`, `laps_btns`, `laps_note`,
  `set_laps`, L, the pad reaches the chips as part of the parts list), shown for `race_field` on a circuit, back to
  Normal on every `ask_car`; `ui/main_menu.gd` sets it and rewrites the event line; `GameApp.play_field(level, laps)`
  makes a lineup of `Field.ENDURANCE_AI` (9) and passes `laps` to `FieldMode`.
- `sim/field.gd`: `lineup(track, level, car, n)`, `pace(k, n)` (PACE for five, the same 1.04-1.00 spread for nine),
  `_drivers(seed, n)` (the same shuffle: the first five are the usual race's). `sim/race.gd`: `flag` (the next lap
  line is the finish; reset clears it). `sim/field_race.gd`: the AI's races get the player's laps; `endurance` turns on
  the flag rule (`_flag`: when any car finishes, every other race gets `flag`; `finish_wait` = 90 s + 1.5 x the
  winner's average lap); `_ahead` sorts by laps first (a car still racing with as many laps as a flagged finisher is
  ahead of it; a DNF stays last); `results()` adds `laps` and `down`.
- `modes/play_mode.gd`: `race_laps` (-1 the track's), `counts_for_records()` (false in an endurance race: `_on_finish`
  skips the record, medal line, ghost, unlock and best score but pays and fills the top 10s), `paused` (the HUD reads
  PAUSED). `modes/field_mode.gd`: `endurance` (laps), `rec = null`, the HUD line "ENDURANCE · 20 LAPS · PRO FIELD",
  key hints, `set_paused` / `_endurance_keys` (Esc or R pauses; paused: Enter goes on, R restarts, Esc leaves; the
  engines go quiet and the music ducks), the payout `Economy.claim(..., endu_laps)`, `field.laps` for the panel.
- `sim/economy.gd`: `ENDU_PLACES` (9th-1st), ids `endu-<laps>-<level>-<place>`, kind `endurance`, scale = track x
  level x laps / the track's laps; `endu_ids`, labels "20-lap endurance (Pro): 1st". `ui/finish_panel.gd`: "+1 lap" for
  `down`, "of 10 · Pro field · 20 laps".
- Not done: cups stay six cars and the track's laps; Le Mans is in no cup; no fuel, tyres or pit stops.
- Tests: `test_sim.gd` (Le Mans data, `_endurance`: the nine-driver lineup, the flag on a `RaceState`, a whole 2-lap
  endurance race with nine autopilots and a slow player who is lapped, the standings by laps, the pay), `test_game.gd`
  `_app_endurance` (the car page's row, START, ten cars, pause / go on / restart, a finish by hand: the pay, nothing
  saved), `test_ui.gd` (23 tiles, the race length row at every window size, "Circuit · 1 lap" on the track panel),
  e2e `endurance` (10 checks, 10 laps of Rookie Oval at Pro in 17 minutes; shots `endurance_*.png`, two of them in
  `docs/screenshots/endurance-*.png`), e2e `shots track=le-mans gfx=high train=0 at=95` (the picture was replaced in v8.4.0)
  and the e2e `menu` / `unlock` counts. `docs/screenshots/menu.png` is still the 22-tile shot of v6.28 (the README says so).

### Item 1: money for the author margin and the score (v6.30.0, done)

- `sim/economy.gd`: `payout()` / `claim()` take `under` (ms under the author time, `Economy.under_ms(author, time)`,
  to the millisecond the HUD shows, as `Medals.medal_for` compares) and `score` (the run's style score). The margin
  pays `UNDER_MONEY` ($1) per ms not paid before: the best margin paid is kept in the run's paid list as `under-<ms>`
  (`SaveData.pay_rewards` keeps one per track and car), so a later, bigger margin pays the difference and a smaller
  one nothing. The score pays `score_money()` = score / 100 (rounded down) every run, item id `score`, never kept.
  Neither uses the track's scale. No career points for either.
- `modes/play_mode.gd` (Drive, Race the AI) and `modes/field_mode.gd` (field races, cups) pass both; the finish panel
  lists them as items of kind `under` / `score` without a points figure.
- `Economy.career()` (the price balance) leaves both out, so the prices test and the README's career numbers stand;
  the e2e run on Rookie Oval (3 laps, gold) scored 31,730 points: $317.
- Tests: `test_sim.gd` (margins, rounding, the paid margin kept, the score every run), `test_game.gd` and the e2e
  `economy` scenario expect the score's money (and the margin) in the payout.

### Item 2: nitro back in Race the AI (v6.31.0, done)

- `modes/play_mode.gd`: `nitro_on` is true for every run it sets up (Drive, Race the AI at any level or My AI, the
  training screen's Race best, Watch the AI); `modes/field_mode.gd` still turns it off for the field and the cups.
  So against a single AI you start with a full tank, the gauge shows, the key hints name nitro and the style points
  refill it, as in Drive. The AI ghost keeps `nitro = 0.0` and `refill = false` (v6.15): the opponents' levels
  (speed caps) were measured without nitro and the shipped networks have no nitro output, so `OpponentRace` and the
  test bounds stand.
- The texts that said "no nitro in AI races" now name the field: the HUD's `NITRO_OFF_TEXT` "No nitro in field
  races", the finish panel's note the same, the menu note `NITRO_NOTE` "No nitro in the field" (and its tooltip).
- Tests: `test_game.gd` `_app_nitro` (Race my AI and the Rookie AI: your tank full, the AI's empty; 12 s holding
  nitro, you burn and the AI never does; the gauge and the key hint; score refill; a field race still without, with
  its HUD text), the e2e `modes` scenario (the gauge visible and the AI tank empty, shot `race_ai_nitro.png`).

### Item 3: top-10 lists of laps and sectors (v6.32.0, done)

- `sim/top_lists.gd` (pure): `SIZE` 10, `POINTS` 25-18-15-12-10-8-6-4-2-1, `merge(list, times, car, up, date)` (a run's
  times go in fastest first; an equal time goes below the one listed; returns the new list and the places taken),
  `record_laps(splits, laps, gates_per_lap)` (the laps in a saved best run's splits).
- `sim/save.gd`: section `tops` {track: {sig, physics, laps: [{time, car, up, date}], sectors: [[...] x 3]}}.
  `get_tops(track)` validates like the sector records (physics, track signature, known cars). A save from before v6.32
  gets its lists once, on loading (`_seed_all_tops`, flag `tops_seeded`; paying nothing), from every car's best run
  (its splits) and the sector records: at load, not lazily, because the finish saves the run's record before its
  laps go in, and a lazy seed would count a first run's laps twice. `submit_tops(track,
  car, laps, sector_laps, up)` merges a run (laps: `race.lap_times`; sectors: `Sectors.Clock.times`, so every lap's
  sectors), pays the places into career points and rewrites the `sectors` record section from the lists' first
  places, all in one write. `submit_sectors` / `get_sectors` stay (the HUD's records, the old tests).
- `modes/play_mode.gd`: `_save_sectors()` now calls `submit_tops` (at the finish, a restart or leaving; the player's
  runs only, so the field and cups too) and returns its result; the finish adds one payout item per list made (kind
  `top`, id `top-laps` / `top-s1`..., points only; `_tops_payout`); a restart shows a HUD note when the run left
  points behind.
- `ui/records_screen.gd` (title "Records"): the shown track's four lists at the top (`focus_track`, `show_track(i)`,
  left / right, A / D, LB / RB, Previous / Next buttons, a click on a table row), the points legend, then the table
  with a Fastest lap column. `top_lines` for tests. `ui/finish_panel.gd` hides the "+$0" of `top` items.
  `UiData.top_lists(track)` (store fallback `tops`).
- Tests: `test_sim.gd` `_top_lists` (merge, ties, cut at ten, seeding, places and points, records follow, read back,
  reset), `test_game.gd` (the Rookie AI run's top items and points), `test_ui.gd` (the screen), e2e `economy`
  (`_extras` adds the top items) and `shots` (the records open on the run's track with its lists; `records_*.png`).

## Round 6: cones, three circuits, a Le Mans car (v6.27.0 on)

Asked on 2026-11-14: "in all maps which include offroad and bad terrain remove the barriers and add cones or road
indicator which can be knocked over so you could go off course, it should come with a small penalty. / add the f1
monaco gp and silverstone and the redbull ring to the game / add a lemans style car like the porsche 919, if you can
use premade models which you can find online"; and 12 minutes later: "also remove the physical checkpoint blocks
remove the cp counter and move the minimap to the top left and move the leaderboar to the top right above the times
and medals" (folded into item 1).

The order (the owner was told; each is pushed when done) and the defaults chosen:

1. **Cones and the HUD (v6.27.0, done)**: see below.
2. **Monaco, Silverstone and the Red Bull Ring (v6.28.0, done)**: see below; the Red Bull Ring is called Spielberg.
3. **A Le Mans prototype (v6.29.0, done)**: see below; modelled in code like the other cars (`world/car_shapes.gd`;
   no downloaded models, their licences are unclear), named the Sarthe, with no Porsche badges.

### Item 3: the Sarthe, a Le Mans prototype (v6.29.0, done)

A ninth car, id `sarthe`, $50,000 (the dearest), black with lime: a closed-cockpit endurance prototype in the style of
the hybrid Le Mans cars, named after the region of the 24-hour race. Its own name and no badges of a real make.
- `sim/cars.gd` `DEFS`: 950 kg, a hybrid with 30 % of the drive to the front axle (`driveFront = 0.3`), mu 1.6,
  downforce 2.6 (second to the Apex), drag 0.47, a revvy engine to 9,000 rpm (590 N m peak) with six gears, a 6 s
  boost (3,800 N, 120 kW), dirtGrip 0.5 / snowGrip 0.38 (slick tyres). Measured: 0-100 2.50 s, 0-200 5.82 s (the
  quickest), top 335.9 km/h (the highest), 100-0 23.7 m (second to the Apex), 1.86 g / 2.34 g on the 30 m / 120 m
  circles, drift held 0.93 s. On dirt / snow: 100-0 37.8 / 48.1 m, 0.86 / 0.65 g.
- How it was balanced: a first version (more torque, launchRpm 5,000, drag 0.46, downforce 2.2) did 0-100 in 2.10 s
  and 0-200 in 5.07 s, far ahead of everything; the shipped one is the quickest to 200 and at top speed but
  launches like the others and brakes behind the Apex.
- Author times (`tools/medals.gd -- --tracks=<all 22> --cars=sarthe --update --jobs=4`, 11 minutes): the quickest car
  on eight tracks (Rookie Oval, Banked Speedway, Grand Marathon, Night Highway, Seaside Stunts, Monaco, Silverstone,
  Spielberg) by 1.0-2.7 %, second to the Apex on Technical Trial, Coastal GP (1.0 %) and Lighthouse Bay (6.0 %) and to
  the Dune on Canyon Run (0.3 %), sixth to ninth where the road is loose (last on Northern Lights, 31 % behind the
  Quadra). Winners now: Sarthe 8, Quadra 6, Dune 4, Apex 3, Vortex 1. The README's car texts for the Vortex, the Apex
  and the Quadra were brought up to date with that.
- The model (`world/car_shapes.gd` `"sarthe"`): its own low-nose `tub`, a narrow glass bubble, painted lofts for the
  roof and a shark fin, a carbon wing with a flap on swan necks, lime end plates, splitter, canards, diffuser, arch
  louvres, a lime sill band and nose stripe, LED strip lamps (`lights = "strip"`), number 24, ten-spoke dark rims.
  `tests/visual/world_preview.gd` has a `cam=front` (three-quarter view) to look at a car's nose.
- The sound (`audio/engine_voice.gd` `"sarthe"`): a turbo V4 with uneven firing intervals, an electric whine that
  rises with the revs, little crackle; gain 1.45 to match the others' loudness (`tools/engine_preview.gd`).
- Upgrades: `Upgrades.MEASURED.sarthe` (`tools/upgrades.gd -- --cars=sarthe`); every level of everything for it costs
  $2,702,700; levels 1-3 of the four older parts for the nine cars $519,700 ($678,400 with the weight).
- A driver: Mila Achterberg (ACH) in a Sarthe (`sim/field.gd`), the eleventh.
- The car page (`ui/car_screen.gd`): nine cards three to a row (four to a row only for 7-8 cars), two in a narrow window.
- Money: every car together costs $210,000, more than a gold + Expert career's $180,400 (the prices test says so).
- Tests: car lists and counts, the car page's columns and keyboard and pad moves with three columns (`test_ui.gd`),
  prices, upgrade totals, the turbo cars and the Sarthe's engine (`test_world.gd`), nine rows and the shop
  (`test_game.gd`), nine car chips (`test_ai.gd`).
- AI opponents (`data/opponents/sarthe.json`, `tools/opponents.gd --cars=sarthe`): trained (16 minutes; all 22 beat gold
  at the first check), tuned in the level 3 car (34 minutes; Elite flat out 0.82-0.95 × author), levels (22 minutes).
  Two tracks needed more: on Hairpin Valley the Expert came out 5.5 % fast (retrained with `--gens=240`, tuned, levels:
  all within 2 %); on Northern Lights the Sarthe's slick tyres on snow make the network take the corners wide through
  the run-off, and slowed by a speed cap between about 34 and 80 m/s it ran into the run-off slower and crawled there
  at 7 m/s (the gravel trap's drag beats its traction on snow), taking 400-550 s against 187 s flat out. Of networks
  trained to 100, 140, 180, 240 and 300 generations (`--retrain --gens=N`, each tuned, then raced at caps from 24 to
  75 m/s with a scratch script) only the generation 100 one gives every level: it is shipped, every level within 2 %.
  Frozen Lake's Expert is 3.4 % off, so `sarthe/frozen-lake` joined `V627_LOOSE` in `tests/test_ai.gd`.
- Checked: the headless suite (sim 178, ui 269, world, game and ai 185, all passing; the weight part's braking check
  allows the Sarthe the Apex's bound, since its brakes are near the tyres' limit and level 10 stops only 6 % shorter);
  e2e `menu` (40), `economy` (22, the car page with nine cards, `docs/screenshots/car-page.png`) and
  `races tracks=seaside-stunts,rookie-oval,monaco cars=sarthe` (54).
- The car cards draw a near-black body a little lighter (`ui/widgets.gd` `silhouette`), or the Sarthe vanished into
  the card; the 3D model keeps its black.
- Not done: the web version does not have it; a player who runs wide on snow in it crawls through the run-off too
  (the respawn key gets out faster).

### Item 2: Monaco, Silverstone and Spielberg (v6.28.0, done)

What changed:
- **The layouts** (`tools/gen_tracks.gd`, after Monsoon Trail): turtle programs like every other track, fitted to
  the centre lines of [bacinger/f1-circuits](https://github.com/bacinger/f1-circuits) (`mc-1929`, `gb-1948`,
  `at-1969`; MIT, © 2019-2025 Tomislav Bacinger: the notice is in `data/CREDITS.md`, the README's licence section and
  `docs/windows-readme.txt`, which goes into the zip). How: the GeoJSON lon/lat projected to metres (x east, z south,
  so the start heading is the real one and north is up on the minimap), resampled at 1 m, smoothed (Gaussian, 8 m),
  the heading profile split by Douglas-Peucker (4-7°) into straights and turns, small bends merged, and the straight
  lengths and radii fitted by Gauss-Newton (arc-length then nearest-point distance) with the angles fixed to whole
  degrees summing to -360. The scripts are not in the repo (Python with numpy); redoing it means repeating that, or
  editing the turtle programs by hand like any other track. Deviation from the real line after `close_loop`:
  Monaco 8.6 m mean (27 m worst, the pit straight, made straight for the 80 m start rule, and the swimming pool),
  Silverstone 7.1 (22), Spielberg 3.3 (9). Lengths 3348 / 5846 / 4283 m (real 3337 / 5891 / 4318).
- **Rules met as they are**: Monaco 12 m wide with the Grand Hotel hairpin at r 10.5 (R - hw = 4.5, the rule is 4) and
  2.4 m to spare between the walls of separate parts (clearance +1.7); heights scaled into 0-18 m (Monaco 2-17,
  Silverstone 2-6, Spielberg 3-18). All asphalt, so walls (`open_edges` false).
- **Two laps** (`laps` in a design's meta, default 3; `_realise` wrote 3 for every circuit before): real laps take
  the medal autopilot about 1:40 (Monaco), 2:13 (Silverstone) and 1:35 (Spielberg).
- **Themes** (`world/themes.gd`): `riviera` (sea to the side the coast planner picks, south-east here; warm grey
  paved ground, no grass tufts, palms; and the new `town` extra), `parkland` (flat, broadleaf copses, big clouds),
  `styria` (green hills, spruce woods, snow on the far peaks). Music: neon, overdrive, dust (`audio/sound_bank.gd`).
- **The town** (`world/track_scenery.gd` `plan_town`, drawn in `add_set_pieces`; `TrackCtx.town`): up to `max`
  boxes on both sides of the road, square to it, `near`-`far` m beyond the edge (more of them close), not on the road
  (edge distance at nine points), in the sea, on a pad or mostly inside another; trees keep 3 m clear of them
  (`_in_town` on a 60 m spatial hash). One MultiMesh with a facade colour per house; `world/shaders/town.gdshader`
  draws the windows, shutters, shop fronts and roofs in metres on each face. Thinned by the quality level like the
  rest of the scenery.
- **Order and unlocks**: tracks 20-22 in the order asked (Monaco, Silverstone, Spielberg), each opened by a bronze on
  the one before; an old save gets them by the usual catch-up (`tracks_known`). **Cups**: the seventh, the Grand Prix
  Cup (Silverstone, Spielberg, Monaco), opens with track 22 (`sim/cups.gd`). To fit seven cups in 720 px the cup
  rows' vertical padding went from 8 to 4 px and the intro text is two lines (`ui/cup_screen.gd`); 35 trophies.
- **Medals** (`tools/medals.gd -- --tracks=monaco,silverstone,spielberg --update`, 11 min on 4 threads): Racer author
  3:20.017 / 4:25.533 / 3:11.667; the Apex fastest (3:04.5 / 3:48.6 / 2:52.6), the Dune slowest.
- **The AI**: the 24 networks trained (`--train`, 21 min; flat out 0.85-0.94 × author already), tuned in the level 3
  car (`--tune`, 41 min; 0.845-0.932 × author), then the levels (3 min): every level within 2 % of its target, the
  Elite capped at about 0.9 × author on most pairs, so no pair needed `V627_LOOSE`. Monaco's 10.5 m hairpin is fine.
- **Money**: the three pay the most (track 22: +210 %), so gold + Expert everywhere now earns $180,400 per car and
  buys the Apex too after 21 tracks (it could not before); the prices test and the README say so.
- Not done: Monaco's tunnel has no roof (the bend is there, open to the sky); no pit lanes; the circuits' famous
  corner names are only in comments.

### Item 1: cones, run-off and the HUD moves (v6.27.0, done)

What changed:
- **Open edges** (`sim/built_track.gd` `open_edges`, `side_y`, `runoff`, `verge`; `sim/track_builder.gd`
  `_build_edges`): every track with loose surfaces (`has_surfaces()`) unless its definition says `"edges": "walls"`.
  The signature is the same as before, so records, ghosts, medals and networks saved on these tracks stay valid
  (a deliberate choice: the roads are the same; a wall-riding record may now be hard to beat). Beside the road a
  run-off up to `TrackBuilder.RUNOFF` (10 m) a side, cut short where another road is near (raycast), its ground
  sloping from the road edge down to `side_y` (`Collision.off_slope`), then flat; `locate_near` gives that ground
  and fades the bank. The sprint ends keep their walls; at the run-off's far end `Car._walls` holds the car softly.
- **The run-off is a gravel trap** (`sim/car.gd` `VERGE_*`, mirrored in `native/src/car_sim.cpp`): the verge surface
  blends in across 1 m at the edge; grip × 0.5; rolling resistance 30 × roll_resist (about 0.4 g) from 8 m/s up and in
  proportion below (never under the surface's own). Tried first: × 0.9 grip / × 1.6 roll and × 0.6 / × 3: the medal
  autopilot and the trained AI cut corners across the run-off and won (the AI drove 83 % of Frozen Lake off the road).
  A flat 0.4 g with no easing left a car stuck on the ice run-off (0.1 m/s after 10 s of full throttle).
- **Cones** (`sim/cones.gd`, pure logic; `world/track_mesh.gd` draws them as a MultiMesh and throws knocked ones):
  0.45 m beyond each edge, 12 m apart on straights, down to 5 m in tight bends; a car's capsule knocks one; each costs
  `Cones.PENALTY` (0.5 s) through `RaceState.penalize` (the clock, splits and finish all carry it) and spoils the
  score combo (`ScoreState.cones`, no points lost). Every play mode keeps one set per race shared by all cars
  (`modes/play_mode.gd` `_cone_hits`, `modes/field_mode.gd` `_field_cones`, `sim/field_race.gd`), the AI ghost has
  its own; the medal autopilot (`Autopilot.drive_race`) and `ai/opponent_race.gd` knock them too.
- **Medals** (`tools/medals.gd`): the sweep now picks the fastest run on the clock (cone penalties included; it picked
  by steps before), and records `run.cones` on open tracks. Re-measured for the 11 tracks.
- **The AI** (`ai/trainer.gd` `OFF_LINE`, `native/src/fleet_sim.cpp`): in training a car pays one cone penalty each
  time it goes out over the cone line; the 88 networks of the 11 tracks were trained again
  (`tools/opponents.gd --train --retrain`, 47 min), the 64 whose Elite came out slower than 0.92 × author trained on
  (`--tune`), the 8 slowest again with `--tune-gens=480 --patience=200` (Thunder / Ramp Rally and Racer / Hairpin Valley
  retrained with `--gens=240` / `300` first), then the levels (48 min). Elite median 0.93 × author (0.90 before, with
  the walls); 6 pairs still run flat out at 1.003-1.052 × author, and 12 pairs in all keep looser bounds in
  `tests/test_ai.gd` (`V627_LOOSE`). A slowed network can now run wide and knock cones where it never does flat out,
  so a capped race is far from what the flat-out speeds predict: the level search (`make_levels`) now also halves the
  gap between the caps either side of the target, and prefers a race slower than the level above
  (`_better`). Some networks finish only at a few caps (the Apex on Summit Rush: most caps end stuck in the run-off);
  the stored caps are the ones that finish.
- **HUD** (`ui/race_hud.gd`): the CP counter is gone; the minimap sits top left under the lap plate, the timing tower
  top right above place / best / medal. **Gates**: only the start and finish gates are built (`world/track_mesh.gd`);
  the checkpoints still count. Lamp posts, chevrons and banners are not placed on open edges
  (`world/track_scenery.gd`); the grandstand stands back beyond the run-off (`world/track_ctx.gd`); the chase camera
  follows the ground out there (`world/chase_camera.gd`).
- Tests: `tests/test_sim.gd` `_open_edges` (which tracks, the run-off ground, cones, the penalty and score); the wall
  checks run on the same tracks with `"edges": "walls"` (`walled()`); `tests/test_world.gd` (gates, run-off and cone
  meshes), `tests/test_ui.gd` (tower top right, minimap top left), `tests/test_ai.gd` (FleetSim parity on walled and
  open runs); e2e scenario `cones` (`tests/e2e/game_e2e.gd` `cones_run`).

## Round 5: nine items (v6.18.0 on)

Asked on 2026-11-12: "Make the AIs in the races more competitive and better / make the car selection after the race
you've chosen starts not before and make it possible to change cars within a championship / make on more car / make 4
more maps in a rally stage style with new textures / make it possible to change the wheight of a car in the upgrades
aka lighter / make it possible to actually reset everything to zero including medals and map unlocks / redesign the ui
to be more streamlined and fix the leaderboard in more of a style of the f1 games / add a minimap with sectors make me
able to look up the fastest sector on each map with what car which upgrades and what times".

The order they are built in (the owner was told; each is pushed when done), and the defaults chosen where the request
left it open:

1. **Reset (v6.18.0, done)**: see below.
2. **Menu flow (v6.19.0, done)**: pick the track and the race type first, then the car on a page of its own (with its
   upgrades); in a cup that page comes up before every race, so the car can change between races. See below.
3. **Leaderboard (v6.20.0, done)**: an F1-style timing tower on the left of the HUD (position, colour bar,
   three-letter code, gap) and F1-style results and standings tables. See below.
4. **Weight (v6.21.0, done)**: a fifth upgrade part that makes the car lighter, ten levels like the others. See below.
5. **A seventh car (v6.22.0, done)**: the Apex, an open-wheel formula car (the most grip, the best brakes, poor on
   loose ground). See below.
6. **Four rally stages (v6.23.0, done)**: point-to-point, on new surfaces (gravel, sand, ice, mud) with their own
   textures and sceneries, and a Rally Cup. See below.
7. **A rally car (v6.24.0, done)** (added by the owner on 2026-11-13: "also add a rally car modelled after the audi
   quattro later"): the Quadra, a boxy 1980s Group B coupe in that style (all-wheel drive, a five-cylinder turbo),
   with a name of its own and no Audi badges. See below.
8. **The AI (v6.25.0, done)**: every level a step faster, the AI's cars upgraded, the networks trained further, the
   field closer together, a field driver in the Apex and one in the Quadra. See below.
9. **A minimap with sectors (v6.26.0, done)**: three coloured sectors and the cars as dots in a race; a records page
   with the best time of each sector on each track, with the car and the upgrades it was set with. See below.

### Item 1: the Reset button (v6.18.0, done)

The owner asked for a reset "to zero including medals and map unlocks" again, two days after v6.17.0's `reset
everything`. The command was checked once more on a save with medals, `unlock all`, cars and upgrades: it clears all
of it, also after the file is read again (as a restart). The likely trouble: `reset everything` on its own only says
what it would do, and the hint to type it again with `confirm` is easy to miss. So:
- `ui/settings_screen.gd`: a **Reset all progress** row (an `action` row, key `reset`, the last row, in Career).
  `MainMenu.reset_requested` passes it on; `GameApp.ask_reset_everything()` asks twice with `MessageScreen.ask` (the
  first Yes opens "Really reset everything?", so a double Enter can't wipe), then `reset_everything()` calls
  `SaveData.reset_everything()`, `_after_wipe()` and shows where the backup is and how to undo it.
- `game/terminal.gd`: `Out.confirm()` now says "Nothing has changed yet. Type yes to do it (or <line> confirm)" and
  sets `asked`; `run()` keeps that line as `_pending`: the next line `yes` / `y` runs it with `confirm`, `no` / `n`
  drops it with a note, any other line drops it and runs as usual.
- Tests: `tests/test_game.gd` (the row asks, Esc leaves everything, the first Yes asks again, the second wipes, the
  message, the file read again; the terminal's yes / no / a command in between), `tests/test_ui.gd` (the row).
- A helper for the releases: `tools/release.sh <version>` builds the Windows zip from a clean copy
  (`docs/windows-readme.txt` is the zip's README.txt).

### Item 2: the car page and the tidier menu (v6.19.0, done)

"make the car selection after the race you've chosen starts not before and make it possible to change cars within a
championship" and the menu half of "redesign the ui to be more streamlined".
- `ui/car_screen.gd` (`CarScreen`, a dialog like Settings; `MainMenu.car_page`): the car cards, the picked car's part
  chips and description (all moved out of `ui/main_menu.gd`), the money, START (BUY / LOCKED for a car that is not
  yours) and a line saying what is about to start (`event_text`). Keys: arrows / WASD, C / Shift+C, 1-9 buy a part,
  Enter starts, Esc back; the pad has its own highlight (cards, parts, START).
- `ui/main_menu.gd`: Home is "1 Track" and "2 Race". `ask_car(kind, args)` keeps what was chosen (`pending`: `drive`,
  `race_ghost`, `race_field`, `cup_start` with cup and level, `cup_next`) and opens the page; the page's `start`
  emits that signal (`_start_pending`). On a locked track the signal goes out at once (the app says what opens it).
  Before `cup_next` the page shows the cup's car. The primary button reads TIME TRIAL (the mode is still `drive` /
  "Drive" in the code, the HUD and older text). Watch AI, Train AI, Load AI…, Save AI… are small buttons under a rule
  and start directly. Race the AI / Race the field are no longer off for a car you don't own (the car comes later).
  `refresh()` also redraws the car page. The tiles' maps take the height the car picker used (`_layout`).
- `game/app.gd`: `ui.menu.cup_start` -> `start_cup`, `ui.menu.cup_next` -> `cup_next_race()`: the car picked now
  becomes `cup.car` (saved with the run); a car you don't own is offered for sale and nothing starts. The AI drivers
  and the standings don't depend on your car; the field's pace follows the new car as in any field race.
- `ui/cup_screen.gd`: START CUP no longer needs an owned car picked; its text says you pick the car before each race.
- Tests: `tests/test_ui.gd` (the page's keys, pad, sizes, shop states), `tests/test_game.gd` (the shop on the page, a
  cup's car page, the car change before race 3 and its refusal for a car that isn't yours). In `tests/e2e/game_e2e.gd`
  `auto_start` presses START for the scenarios written before the page; the menu, economy, terminal and upgrades
  scenarios turn it off where they use the page. Shots: `menu_home`, `menu_car_page`.
- Found on the way: `tests/test_ui.gd`'s Settings checks stopped at the Reset row since v6.18.0 (a script error on
  the plain button's missing label), and the e2e unlock scenario still expected save version 4. Both fixed.
- Not done: no separate "AI lab" page (the four AI tools stayed on Home as small buttons), and the README still says
  "Drive" for the time trial in its older sections.

### Item 3: the F1-style leaderboard (v6.20.0, done)

"fix the leaderboard in more of a style of the f1 games".
- `ui/timing_tower.gd` (`TimingTower`, a hand-drawn Control; `RaceHud._tower`, in the left column under the lap plate):
  a head line (the lap, or the checkpoint in a sprint) and one row per car in race order: the place in a box (yours
  in the accent, on a lighter row), the car's colour, the three-letter code and the **gap to the leader** ("Leader",
  `gap_text`: +1.23, +12.3 from ten seconds, OUT). `show_board(FieldRace.board(me), head)` every frame;
  `leader_gaps` turns the board's gaps (they are against you) into gaps to the first row. Rows slide to their new
  places (`advance(dt)`, `SLIDE`), a car that gained / lost a place shows a green / red arrow for `ARROW_TIME`, a
  chequered square marks a finished car. `tower.lines` is the text for tests ("1 BRA Leader", "2 YOU +0.85").
  It replaces the HUD's old standings list (`_board`, `_field_row`); the top-right plate keeps P3/6 and Ahead / Behind
  (gaps to you, `RaceHud.field_gap`). Hidden in a narrow window and where the finish panel would cover it.
- `ui/result_row.gd` (`ResultRow`): one strip of a results table (place box, colour bar, then the cells the table
  gives; `cell()` makes a Label cell of a fixed width or one that takes the room left; `head()` the column heads;
  `bar_color` lightens a near-black car colour so it shows). Used by `FinishPanel._field` (driver, car, time, gap to
  the winner: "Winner" / +x.xxx, "racing…", "OUT") and by `ui/cup_table.gd` (now a VBox of ResultRows: P1 / P2 per
  race run, a win in green, a dot for a race to come, the points; `show_rows(..., medals = true)` gives the top
  three's boxes their medal colours: the trophy moment).
- Tests: `tests/test_ui.gd` `_field_ui` (the tower's place, rows, gaps, a pass with the slide and the arrows, the
  results rows) and `_cup_ui` (the table's rows); `tests/test_game.gd` and the e2e cup scenario count
  `CupTable.rows`. Shots: `field_battle`, `field_podium`, `cup_standings`, `cup_trophy`.
- Not done: the tower shows every car (six); with a bigger field it would need a window around you. Time trial and
  Race the AI have no tower (one car, or one ghost).

### Item 9: the minimap with sectors and the sector records (v6.26.0, done)

"Add a minimap with sectors make me able to look up the fastest sector on each map with what car which upgrades and
what times". What changed:
- **Sectors** (`sim/sectors.gd`, pure logic): a lap in thirds by distance (`Sectors.marks`: a circuit from sample 0,
  the line; a sprint from `start_idx` to `finish_idx`). `Sectors.Clock` ends a sector when `car.prog` passes its mark,
  the same rule as RaceState's gates, so a lap's three add up to its lap time exactly (tested on a real race). The
  first sector of a race starts at GO. A respawn behind a mark just makes the sector longer.
- **Play modes** (`modes/play_mode.gd`: `_new_sectors`, `_sector_step`, `_save_sectors`, `_minimap_state`; the field
  adds its cars in `field_mode.gd` `_map_cars`): every race times its sectors; a human driver's run best per sector is
  submitted once, at the finish, a restart or leaving (`sectors_saved`); Watch AI submits nothing. The finish panel
  names new records. A sector is "best" (green) when faster than the track's record and the run's best so far.
- **The minimap** (`ui/race_minimap.gd`, pinned by `ui/race_hud.gd` above the nitro gauge): drawn by hand from the
  track's centre line (turned when taller than wide, as the menu tiles), sector colours by state (now yellow, best
  green, done white, next grey; a sprint's run-off dim), the start (and finish) bar, the cars as dots. Hidden on the
  narrow / tiny HUD and under a panel. `state.minimap` absent or empty: hidden (the training screen, tests).
- **Records** (`sim/save.gd`): `sectors: {track: {sig, physics, best: [{time, car, up, date} or null] x 3}}`, any
  car, checked against the track signature and physics version like best times; `reset_everything` clears them.
- **The screen** (`ui/records_screen.gd`, a dialog like Controls): a row per track (map with the sector marks from
  `UiData.track_map(i).marks`, S1-S3 with car and upgrade code, ideal lap). The menu's Records button sits beside Cups
  (the header had no room at 640 px; the "No nitro vs AI" note moved to the AI driver line to make room), key R; `UiData.sector_records` reads SaveData or the store.
- Tests: `tests/test_sim.gd` `_sectors` (marks, the clock, a real race adding up, the records, reset),
  `tests/test_ui.gd` `_sectors_ui` (the HUD minimap and the screen); the e2e shots scenario opens the records after
  its run (`records_<size>`).
- Not done: no per-car sector records (the ask was the fastest by any car); the field's AI cars set none.

### Item 8: faster, closer AI opponents (v6.25.0, done)

"Make the AIs in the races more competitive and better". What changed:
- **Every level a step faster** (`sim/opponents.gd` `LEVELS`, pace × the stock car's author time): Rookie 1.4 (was
  1.6), Amateur 1.25 (1.4), Pro 1.1 (1.25), Expert 1.0 (1.13), Elite 0.9 (1.0): Elite drives flat out where that is no
  faster than 0.9 × the author time and is held to about that where it is (53 of 152 pairs). The blurbs moved one
  medal band up and stay true everywhere (the test checks them): Rookie slower than bronze, Amateur between silver and
  bronze, Pro between gold and silver, Expert within 1.2 % of the author time, Elite 0.889-0.968 × the author time.
  Measured against v6.24's stored times every level is 9-14 % faster (Elite 4-12 %).
- **The AI's car** (`Opponents.UPGRADES` = every part at level 3, `Opponents.spec(car)`): every AI opponent, field
  driver and cup driver drives it (`ai/opponent_race.gd`, `modes/play_mode.gd` `ai_levels`, `sim/field_race.gd`,
  `tools/field.gd`). The nitro part does nothing (no nitro in races against the AI). The opponents' files say which
  upgrades they were measured with (`"upgrades"`); `Opponents.entry` ignores a file made for others. The medal times
  stay the stock cars'. The car page's tooltips say the AI keep their level 3 car.
- **Longer training** (`tools/opponents.gd --tune`): every stored network (all had stopped at generation 80, the first
  check that beat gold) is the seed of a new run in the AI's car (80 cars, the same seed as `--train`, its stored
  fitness dropped as it was scored in the stock car); every 20 generations the best network drives a whole race and
  the fastest race is kept; a run stops after 80 generations with no race 0.3 % faster, or 240 generations. Median
  gain over the stock network in the upgraded car 2.4 %, up to 13 % (4 of 152 kept the old network); the runs ended
  around generation 180 (at most 320); 2 h 29 min for all 152 on 4 threads, the levels about 25 minutes more.
- **A closer field** (`sim/field.gd` `PACE`): 1.04, 1.03, 1.02, 1.01 and 1.0 × the level's time with your car (it
  was 1.08 to 1.0).
- **Two more drivers** (`Field.DRIVERS`, ten now): Ines Duarte (DUA, the Apex, teal) and Otto Lind (LIN, the Quadra,
  red). The roster's size changes the shuffle, so every track's and cup's field is drawn anew.
- Not done: the networks still see only the walls, not other cars (the field's traffic layer is unchanged), and with
  walls ride they still lean on walls in tight corners; a sixth level was not added (the five levels, their rewards and
  the cup trophies stay as they were).
- Tests: `test_ai.gd` checks the new blurbs against the medals on all 152 pairs, the Elite between 0.88 × and the
  author time, and the AI's car; `test_game.gd` and `test_ui.gd` the AI ghost's car and the upgrade texts.
- Checked: the headless suite (1,109 checks: sim 159, the others 950; 13 stored races re-run to the millisecond, three
  whole field races); e2e `field gfx=high` (10: an Elite field on Rookie Oval with Ines Duarte's Apex leading, the
  field within 2.3 s after a lap and a half, every AI finished), `cup` (16), `modes` (30) and `economy` (22: its
  author-pace autopilot without nitro, 2:04.450 on Rookie Oval, no longer beats the Elite (1:54.450) or the Expert
  (2:01.433), so it races the Pro AI there, and the Expert on Seaside Stunts in a Racer the scenario sets to level 3,
  where it makes the author time).

### Item 7: the Quadra rally car (v6.24.0, done)

"also add a rally car modelled after the audi quattro later". An eighth car, id `quadra`, $26,000, white with yellow
bands: a boxy 1980s rally coupe in the style of the Group B cars. Its own name, no badges of a real make.
- `sim/cars.gd` `DEFS`: 1,090 kg, all-wheel drive with half the drive to each axle (`driveFront = 0.5`), mu 1.53, a
  five-cylinder turbo (545 N m at 5,000 rpm, little below 2,500: the lag) with six short gears, drag 0.98 (boxy, big
  wing), dirtGrip 0.84 / snowGrip 0.82 (snow: the most of all; dirt: second to the Dune's 0.97), soft landings like
  the Drifter's. Measured: 0-100 2.47 s (only the Kestrel is quicker), 0-200 8.93 s, top 244.9 km/h (power-limited;
  sixth gear would run to 262), 100-0 31.2 m, 1.62 g / 1.52 g on the 30 m / 120 m circles, drift held 0.65 s (all-wheel
  drive pulls it straight). On dirt / snow: 100-0 27.6 / 27.3 m, 1.33 / 1.30 g.
- How it was balanced: a first version (mu 1.57, dirtGrip 0.9, 10 % more torque) beat the Dune on every loose track by
  3-5 % and the Racer on Technical Trial; the stage times follow the engine more than the grip (the Dune has far
  more grip on dirt, 1.63 g against 1.33 g, and far less power). The shipped one leaves the Dune ahead where the
  ground is softest and the corners tightest.
- Author times (`data/medals.json`, `tools/medals.gd -- --tracks=<all 19> --cars=quadra --update`): the quickest car
  on six tracks (Hairpin Valley, Ramp Rally, Northern Lights, Summit Rush, Pine Ridge, Frozen Lake, by 1.4-7.9 %),
  second to the Dune on Forest Rally (0.5 %), Dune Sea (0.1 s) and Monsoon Trail (3.0 %), third on Mountain Pass and
  Seaside Stunts, sixth or seventh on the other eight (0.8 % behind the Racer on Technical Trial, 2.5 s behind it on
  Rookie Oval). Winners now: Apex 9, Quadra 6, Dune 3, Vortex 1.
- The model (`world/car_shapes.gd` `"quadra"`): its own slab-sided `tub` (superellipse exponent 9) with
  `fenders = false`; the box wheel arches, sills, door bands, wing, air dam, bumpers and rally lamps are box parts;
  dark boxes behind the wheels read as wheel houses. A new `lights` style, `"square"` (two rectangular lamps a side
  in a black grille, rectangular tail lamps and a reflector band; `world/car_model.gd` `_lamp_points` has its lamp
  position). Its own mud flaps (`mudflaps = true`), white six-spoke wheels.
- The sound (`audio/engine_voice.gd` `"quadra"`): five cylinders, even firing with uneven pulse sizes (the warble),
  the loudest turbo whistle and the most crackle; gain set with `tools/engine_preview.gd` (-17.2 dBFS in the test).
- Upgrades: `Upgrades.MEASURED.quadra` (`tools/upgrades.gd -- --cars=quadra`). From engine level 7 the top speed
  stops rising (261.7 km/h: the rev limiter in sixth). Every level of everything for it costs $1,405,500.
- AI opponents (`data/opponents/quadra.json`): 19 networks, all beat gold at the first check (generation 80), five
  levels each within the tolerance; training took 17 minutes, the levels 2.
- Money: the six cars up to the Vortex cost $120,000 now, which a gold + Expert career with one car reaches after 17
  tracks; the Apex on top ($160,000 in all) is past that career's $144,400 (the test and the README say so).
- `tools/car_stats.gd` has `--cars=a,b` (measure only those).
- Tests: the car lists and counts (`test_sim.gd`, `test_ui.gd`, `test_game.gd`), the surface table (the Quadra the
  best on snow), the loose-ground brakes (the Quadra the shortest on snow, the Dune next), the prices, the upgrade
  totals, its mud flaps and its engine (`test_world.gd`).
- Checked: the headless suite (1,108 checks: sim 159, the others 949); e2e `menu` (37), `economy` (22, the car page
  with eight cards) and `races tracks=pine-ridge,frozen-lake,rookie-oval cars=quadra` (54: the game's own race ends on
  the author time).
- Not done, on purpose: no field driver had it (item 8, v6.25.0, gave one the Quadra and one the Apex); the web
  version does not have it.

### Item 6: four rally stages (v6.23.0, done)

"make 4 more maps in a rally stage style with new textures". Tracks 16-19, point-to-point sprints after Summit Rush,
each on a road surface of its own, with a generated texture, a scenery and no street lamps; a sixth cup runs them.

| # | Stage | Length | Width | Surfaces (share of the road) | Scenery | Features |
| --- | --- | --- | --- | --- | --- | --- |
| 16 | Pine Ridge (`pine-ridge`, ★★★) | 3.35 km | 12 m | gravel 85 % | `pinewood` | flowing bends, crests, two jumps |
| 17 | Dune Sea (`dune-sea`, ★★★★) | 3.92 km | 13 m | sand 68 %, gravel 19 % (a dry lake bed) | `dunes` | long slides, a flat-out lake bed, one jump |
| 18 | Frozen Lake (`frozen-lake`, ★★★★) | 3.21 km | 14 m | ice 54 %, packed snow 31 % | `frozen` | long flat bends on ice, one jump off the bank |
| 19 | Monsoon Trail (`monsoon-trail`, ★★★★★) | 3.21 km | 11 m | mud 67 %, gravel 18 % (the climb) | `jungle` | two hairpins, a drop off the ridge |

- **The surface table** (`sim/surfaces.gd` `DEFS`): entries 3-6 are gravel, sand, ice and mud, after asphalt, dirt and
  packed snow (tracks store the index: add new ones at the end). New keys, all optional: `scale` (the car's grip is
  its `car_grip` share, dirt or snow, times this, at most 1: gravel 1.06, sand 0.84, mud 0.8 of the dirt share; ice
  0.78 of the snow share), `plan` (not physics: the share of the grip the autopilot plans corner speeds with; ice
  0.72), `tex`, `look`, `style`, `slot` (the look, below), `throw` ("clumps" or "puffs": what the tyres throw up;
  from `dust` without it) and `spray` (its colour). Drag (`roll`): gravel 2.4, sand 4.4, ice 1.2, mud 4.0. Brakes:
  1.2, 1.34, 1.12, 1.2. Walls: 0.6, 0.75, 2.0 (snow banks that grab), 0.75. A surface with zero weight changes nothing:
  the 15 older tracks drive bit for bit as before (their medal times and AI opponents are untouched, the tests pin
  them). FleetSim takes the table as data (`surf_n` and the columns), so the new surfaces needed no change there.
- **The look: two slots a track.** The road shader still blends asphalt and two other surfaces, but which two is
  now the track's choice: `Surfaces.slots(track)` gives each used surface its own `slot` when free, else the other
  (dirt 1 and snow 2 on every older track, so they look as before). `world/track_mesh.gd` writes the two slots'
  weights into the road's vertices and passes each slot's colour, roughness, relief, look (`kind_n`: 0 earth, 1 snow,
  2 ice), four `style_n` numbers (earth: wetness, ruts, tint, sheen) and detail texture to
  `world/shaders/road_surface.gdshader`, which was rewritten around one `look()` function. Where two slots meet
  with no asphalt near (sand to gravel on Dune Sea) no asphalt shows through. `tools/gen_tracks.gd` refuses a track
  with more than two surfaces besides asphalt.
- **Textures** (`world/textures.gd` `Tex.surface(kind)`): gravel, sand, mud and ice are generated at 512 px (R
  luminance, G hue or the ice's cracks, B sheen or the ice's snow patches, A height); "loose" is the old dirt and snow
  texture. The dust, the spray, the tyre marks (`SkidMarks.set_slots`) and the screen dirt take their colour from the
  track's own surfaces (`world/car_model.gd` `_surface_colours`).
- **Sceneries** (`world/themes.gd`): `pinewood`, `dunes`, `frozen`, `jungle`, with new species in
  `world/track_scenery.gd` (`pineTall`, `birchGreen`, `palmOasis`, `palmJungle`, `treeJungle`, `fern`) and a new theme
  key `posts: false` (no street lamps). Music: Overdrive, Dust Devil, Neon Rush, Dust Devil (`audio/sound_bank.gd`).
  The surface noise follows `dust` (gravel, sand and mud crunch like dirt, ice like snow).
- **Medal times** (`tools/medals.gd -- --tracks=<the four> --update --jobs=4`, 6 minutes): the Dune is the quickest
  car on all four (Pine Ridge 1:18.133, Dune Sea 1:27.050, Frozen Lake 1:37.650, Monsoon Trail 1:30.533), the Apex
  the slowest (1:27.217, 1:43.183, 2:07.933, 1:58.233). On the ice five of the seven author runs touch the banks for
  under 5 % of the run; the Vortex leans on them for 24 %, the Drifter for 9 % (see Known limitations).
- **The Rally Cup** (`sim/cups.gd`, id `rally`, the sixth cup): the four stages, so four races (the code never
  assumed three; the texts did: `ui/cup_screen.gd`, `ui/cup_cabinet.gd`). It pays 2.25 × the Rookie Cup (an Elite win
  $28,360 and 743 points). The cabinet has 30 trophies (6 cups × 5 levels).
- **Old saves** (`sim/unlocks.gd` `catch_up`, `sim/save.gd`): the save keeps `career.tracks_known`; when it is not
  the number of tracks, every track after an open track with a bronze-or-better best time is opened. So a player
  who had finished the 15 tracks finds Pine Ridge open instead of having to win a bronze on Summit Rush again.
- **Money**: gold + Expert on every track with one car now earns $144,400 (was $102,000): the five cars up to the
  Vortex after 15 tracks as before, and the Apex too after all 19. The rally car (item 7) will want a price.
- **AI opponents**: 28 networks (7 cars × 4 stages, 80 generations each, 40-90 s a network) and their five levels,
  all within 1.2 % of their targets. The networks beat the author time by 1-9 % (they use the banks), so most Elites
  are capped. `tools/opponents.gd`'s level search now also tries the caps around its best guess when it is still
  off: a race's time does not always fall as the cap rises (the Apex on Dune Sea: 2:07.5 at 33 m/s, 2:20.1 at 34,
  2:02.4 at 34.5), and the search hopped over the cap that fits.
- **A physics fault fixed** (`sim/car.gd` `_planar_step`, `native/src/car_sim.cpp`; FleetSim is now
  "trackrush-native 6", all four libraries rebuilt): braking on loose ground uses a friction ellipse (v6.10) whose
  `fx / (brake grip × front grip)` was 0 / 0 when the front axle carried no load: over a crest sharp enough that
  the road falls away (`_env_gn` 0) while the car still counts as on the ground and was accelerating a moment
  before. The whole car state became not-a-number (in the game: a car that vanishes; in FleetSim: a crash of the
  training, which is how it was found, on Pine Ridge's second jump with the Kestrel, generation 12). The ellipse is
  now skipped when the front grip is zero; nothing else changes (every stored medal run and opponent time is the
  same). The fault was there since v6.10.0 on every dirt and snow track.
- **A hidden test error fixed**: since v6.22.0 `tests/test_sim.gd` `_surfaces` threw a script error (the Apex has
  no v6.9 braking number) that ended the function without failing a check, so the checks after it in that function
  did not run and `CarStats.surface` stayed on dirt for the rest of the file. Fixed; CI now also fails on any "SCRIPT ERROR" in the
  test output (`.github/workflows/test.yml`). When running the tests by hand, grep the log for it.
- **Dune Sea's jump**: the first layout put a 60 m right-hander 44 m after the landing of a 190 km/h jump; the
  jump test (a steer key held through the flight) spun the Drifter there. There is now an 80 m straight in the sand
  after the landing.
- UI: 19 tiles sit in four rows of five and still fit 1280 x 720 without scrolling (the lowest tile ends at 702 px);
  the cup picker has six rows.
- Tests: `test_sim.gd` `_rally_stages` (the table and every car's grip, the stages and their slots, the medal runs,
  the save catch-up, braking with an unloaded front axle) and the counts everywhere (19 tracks, six cups, 30
  trophies, the reward and price checks); `test_ui.gd`, `test_game.gd`, `test_ai.gd` (the native version); e2e
  `menu` (four rows), `surfaces` (now also the four stages with the Racer; 1,100 headless checks in all: sim 159, the others 941), `races`, `cup cup=rally`, `unlock`,
  `economy`, `field`.
- Not done, on purpose: the AI opponents on the stages are trained like all the others (they ride the banks; item 8
  retrains everything); no field driver is tuned for the stages; the new surfaces have no sound of their own.

### Item 5: a seventh car, the Apex (v6.22.0, done)

"make on more car". An open-wheel formula car, id `apex`, $40,000, white with red wings.
- `sim/cars.gd` `DEFS`: 780 kg, rear-wheel drive, mu 1.74, downforce 2.3, a V10 revving to 11,500, six close
  gears, 15.5 kN of brakes, dirtGrip 0.45 / snowGrip 0.34 (the least of all), a 3.5 s nitro tank. Measured: 0-100
  2.58 s, 0-200 6.32 s, top 283.9 km/h, 100-0 20.7 m, 2.05 g / 2.42 g on the 30 m / 120 m circles.
- Author times (`data/medals.json`, `tools/medals.gd -- --tracks=<all 15> --cars=apex --update`): the quickest car
  on nine tracks (every all-asphalt track but Banked Speedway, where the Vortex's top speed wins, plus Mountain Pass
  and Canyon Run) by 1.3-14.3 %, sixth on Ramp Rally and last on Hairpin Valley, Forest Rally, Northern Lights and
  Summit Rush by 10-23 %. That margin on asphalt is meant (the dearest car), and it is what the wings do.
- Its nitro adds only 0.12 s to 200 km/h from a standstill (the rear tyres are at their limit there, and the push
  goes through the tyres); from 150 km/h three seconds of it add 20 km/h, as for the Racer.
- The model (`world/car_shapes.gd` `"apex"`): new optional shape keys, all backwards compatible. `tub`: the car's
  own tub stations instead of the racer's (the Apex is laid out in metres, no stretch); `floorZ`: a plain floor
  between two z instead of the full-length one (and no generic diffuser fins); `arms` [front, rear]: where the
  wishbones meet the body; `pushrod`: a push rod instead of the buggy's coil-over (`car_build.gd` `_wheel`);
  `lights: "nose"`: one lamp in the nose tip, red strips on the rear wing's end plates (`light_geometries`,
  `car_model.gd` `_lamp_points`). Look at a car with `tests/visual/car_studio.gd -- cars=apex view=front34`.
- The engine (`audio/engine_voice.gd` `"apex"`): a V10, the brightest voice, gain 0.77 (level within 1.5 dB of
  the others at 6000 rpm and at the redline, `tools/engine_preview.gd`).
- AI opponents (`data/opponents/apex.json`): 15 networks, 80 generations each, all five levels on every track
  within 1.6 % of their targets. The networks beat the author time by up to 18 % on the loose tracks (they ride the
  walls where the autopilot's rear-wheel-drive Apex crawls), so the Elite there is capped to the author time.
- Upgrades: `Upgrades.MEASURED.apex` (`tools/upgrades.gd -- --cars=apex`); every level of everything $2,162,000.
  The weight part helps the Apex less than the others (level 10: 10 % quicker to 200 km/h, 2 % shorter stop): it
  is tyre-limited off the line and under braking. Every level of every part of every car is now $7,892,000.
- **The skidpad test changed** (`tools/car_stats.gd` `skidpad`): its speed ramp could not show more than about
  2.0 g on the 120 m circle (the ramp to a target above 48 m/s ended inside the averaging window). Runs for targets
  above 48 m/s are now longer (they end 2.8 s after the ramp, as the 48 m/s run does) and the search goes up to
  sqrt(40 R). Below 48 m/s nothing changed: the six older cars' stock stats are the same to the last digit
  (`tools/car_stats.gd` printed them). The rows that had been capped were measured again: the Vortex's tyres 4-10
  (2.02 -> 2.08 ... 2.29 g) and the Thunder's tyres 8-10 (1.90 -> 1.94 g). The Apex's 2.42 g there does not rise
  with tyres: it is engine-limited at 192 km/h (the test's throttle control allows 80 %).
- UI: seven cards sit four to a row on the car page (it already did that above six) and on the training form of
  that time. With seven cars, down from the Drifter (top right) picks the Apex.
- Money: the five cars up to the Vortex still cost $94,000 against $102,000 for a gold + Expert career; the Apex
  is $40,000 on top (cups and Race the field pay it). The rally stages (item 6) will lengthen the career.
- Tests: `test_sim.gd` (seven cars, the Apex has the least grip on dirt and snow, its nitro and weight thresholds,
  the medal hash of the kept tracks without the Apex, prices), `test_ui.gd` (seven cards, four a row, pad and key
  navigation), `test_game.gd` (terminal: 7 of 7, completion of `upgrade a`), `test_ai.gd` (seven tiles),
  `test_world.gd` (no mud flaps for the Apex, a V10); e2e `menu`, `cars`, `economy`, `field`.
- Not done: no field driver has the Apex yet (`sim/field.gd` `DRIVERS`): changing the roster changes every field
  race, so it waits for item 8 (the AI), which retrains everything anyway. With the Apex on an asphalt track the
  other cars can't reach its pace, so the field swaps to Apexes in the drivers' colours (the existing rule).

### Item 4: the weight upgrade (v6.21.0, done)

"make it possible to change the wheight of a car in the upgrades aka lighter".
- `sim/upgrades.gd`: `PARTS` has a fifth entry, `weight` (short W, step 0.03, cost 1.1, aliases lighter / light /
  mass / diet / wheight). `changes()` scales `mass` and `inertia` by 1 - 3 % a step (level 10: -19.5 %) and nothing
  else; the physics does the rest (the same torque, brake force, nitro force and downforce on less mass). The yaw
  inertia goes with the mass so the turn-in stays what it was. New parts go at the END of `PARTS`: the index is the
  save file's (`career.upgrades[car]`, records' and ghosts' `up`) and the key's (1-5). `clean()` pads a list of four
  from before 6.21 with a stock weight, so no save migration was needed (`SaveData.VERSION` stays 5).
- `MEASURED` has `weight` rows per car (`{top, accel100, accel200, brake100, grip, gripFast}` for levels 1-10);
  `stats()` sets the mass and scales those numbers by the weight's measured share on top of the engine's and tyres'
  (the combination itself is not measured). `tools/upgrades.gd`: `MEASURED_PARTS`, `--parts=weight` (measure some
  parts, print the others as stored), `--sets=` for `--laps`. Measured for the Racer at W10: 1,250 -> 1,006 kg,
  0-200 km/h 9.78 -> 7.98 s, 100-0 km/h 30.7 -> 26.9 m, grip and top speed within 1 %.
- UI: `ui/car_screen.gd` puts the chips in `parts_grid` (one row; three a row when a chip would be under
  `CHIP_MIN_W`); the hint and the keys follow `part_chips.size()` (1-5). `ui/car_card.gd` shows the upgraded mass
  (`set_upgrades(..., mass)`), green when lighter. `world/car_build.gd` `upgrades()`: a carbon disc over every wheel's
  hub, bigger with the level.
- Prices: every level of every part of every car is now $5,730,000 ($4,389,200 before); the Racer at 7 everywhere
  $256,500, its levels 8-10 $391,900.
- Tests: `tests/test_sim.gd` `_upgrades` (the part's numbers, only mass and inertia change, the measured levels,
  prices, a four-level save list, an upgraded run with W6; the stability tests run with everything at 10 including the
  weight), `test_ui.gd` (five chips at every window size, the Weight tooltip, the card's 1.01 t), `test_game.gd`,
  `test_world.gd` (the wheel covers), e2e `upgrades` (50 clicks buy everything).
- Not done: the AI opponents and medal times stay stock as before (item 7 puts the top AI level in an upgraded car).
  A seventh car (item 5) needs its own `MEASURED` rows: `tools/upgrades.gd -- --cars=<id>`.

## Round 4: AI nitro, upgrades to level 10, reset everything (v6.15.0-v6.17.0)

Asked on 2026-11-10: "make the trained ais be able to use nitro / take out the nitro from races vs the ai / add 7
upgrades to all the cars so the max level is 10 / add a command so i can reset everything to baseline even the
medals". Built in three steps, each pushed when done.

### Item A: the AI uses nitro, no nitro in races against the AI (v6.15.0, done)

How it is built:
- `ai/sensors.gd`: `INPUT_COUNT` 19 (input 18 = `car.nitro`, the tank 0..1), `OUTPUT_COUNT` 3 (output 2 = nitro: the
  mean of the straight and the mirrored answer, as the throttle; above 0 it is `controls.nitro`, that much),
  `SENSOR_VERSION` 3. `Sensors.NitroRefill` is the AI's tank refill: `sim/score.gd`'s clean checkpoint (500 × the
  combo x1..x5, the lap line counts, the finish doesn't) and clean lap (2,000) points / 16,000 a tank ×
  `spec.nitro_refill`, a wall contact (`car.hit_wall`) spoiling the checkpoint, the combo and the lap. `AIDriver`
  runs it (`refill`, on by default) when it gets the race; `Trainer` runs one per agent (GDScript path).
- `native/` (FleetSim, "trackrush-native 5"): the same input, output and refill (`refill_gate`, per gate passed in a
  step, after the gates), `Spec.nitro_refill` (`"nitroRefill"`), `Rules.nitro` (false: empty tanks, no refills),
  view states 37 floats (+ tank, boost). Bit for bit with GDScript (the lockstep parity tests on every track and car
  now check that the nitro is used and refilled).
- `ai/network.gd` `grown(n_in, n_out)` widens a network with zero weights; `Trainer.parse_network_file` widens files
  with 18 inputs and 2 outputs (sensor version 2 or none: the browser's, v6.0-6.14) and returns the file's own meta;
  `network_file()` writes sensor version 3. A widened network's steering and throttle are bit for bit what they were
  and its nitro output is exactly 0 (never fires). `ai/genetic.gd` `silent_outputs`: new random networks start with
  the nitro output's weights and bias at 0 (random drivers burning nitro into the walls stopped the v6.4 "80 random
  drivers finish" test); mutation evolves them from there.
- No nitro in races against AI cars: `PlayMode.nitro_on` (false with the AI ghost: Race the AI at any level and My
  AI; `FieldMode` sets it false for Race the field and cups) empties the player's tank, keeps the nitro key out of the
  controls, turns the score's refill off and hides the gauge; the HUD's `_nitro_off` label ("No nitro in AI races")
  takes its place, the finish panel says it, and the menu's 3 Drive heading row says "No nitro vs AI" (v6.16.0: shorter, so
  it fits beside the Cups button at 1280 x 720; the tooltip says the rest). The AI ghost and
  the field's AI cars run with empty tanks and `refill` off (`sim/field_race.gd`, `ai/opponent_race.gd`), so the
  shipped opponents' stored races are unchanged. Medals, records and unlocks from those races count as before
  (measured on the medal autopilot without nitro: Rookie Oval 2:04.083 instead of 2:01.867, still gold; Seaside
  Stunts 1:09.767 instead of 1:08.233, gold).
- `tools/opponents.gd` trains with `nitro = false` (the opponents race without it); `tools/headless_train.gd
  --no-nitro` does the same.

Choices made where the owner gave none: the AI's refill follows the clean-driving part of the player's points only;
watching the AI (Watch the AI, Watch best) and the AI's best lap use nitro, every race with AI cars in it doesn't
(also My AI's ghost); the shipped opponents were left as they are (see the check below).
**Measured** (`tools/headless_train.gd`, 80 cars, seed 1, 150 generations, then a 3-lap race as Watch the AI drives
it, with and without a tank): Rookie Oval 13 burns, 9.2 % of the race, 86 % of the burning with the road straight
25-60 m ahead (57 % of the race), at 153 km/h on average (race 190: out of the corners), 1.19 tanks refilled, race
2:02.817 with nitro and 2:04.533 with an empty tank; Night Highway 21 burns, 5.5 %, 93 % straight, 3:12.483 against
3:14.217. The same seed trained without nitro: best lap 43.150 against 42.383 (Night Highway 1:07.500 against
1:05.550); generation 0 is the same in both (the nitro output starts silent). `tools/opponents.gd --check`: all 450
stored opponent races reproduce with the widened networks (534 s), so the opponents were left alone. A network
trained with `--no-nitro` reads a full tank in Watch the AI, which it never saw (its tank input's weights drifted
unused): the Rookie Oval one drove 2:17.083 with a full tank against 2:02.800 empty (the opponents always race empty).

### Item B: upgrades to level 10 (v6.16.0, done)

How it is built:
- `sim/upgrades.gd`: `MAX_LEVEL` 10; `LEVEL_GAIN` (what a part adds at level k in steps over stock: 1, 2, 3 exactly
  as before, then 3.8, 4.5, 5.1, 5.6, 6.0, 6.3, 6.5: each level less than the one before); `gain()` reads it, so
  levels 1-3 are bit for bit the v6.11-6.15 specs (a test compares every field). `LEVEL_SHARE` 0.1, 0.2, 0.35 (as
  before), 0.55, 0.8, 1.1, 1.45, 1.85, 2.3, 2.8 (each rise 0.05 bigger than the last). `MEASURED` holds levels 1-10
  of the engine and the tyres per car (`tools/upgrades.gd`, now 25 specs a car, 1,759 s on 4 threads; levels 1-3
  came out identical to the old table). `clean()` clamps to 0..10, so saves holding 0-3 read the same and need no
  migration (the save file stays version 5; an older game reading a level above 3 clamps it to 3).
- `ui/part_chip.gd`: more than five levels draw ten narrower pips (3.5 px, 1.5 px apart; levels 8-10 a lighter
  green), prices from $100,000 shortened ("$105k"; the tooltip has the full price), a name that doesn't fit is cut to
  its first word ("Loose") before an ellipsis. Fits 1280 x 720 with the dearest price (`ui_preview` `menu-upgrades`).
- `world/car_build.gd`: levels 4-10 grow the same parts in small steps (exhaust tips +3 % a level instead of +10 %,
  tyre rings +3 mm, a fourth nitro band at 4, thicker bands from 5 to a sleeve at 10); level 10's parts sit within
  3.5 cm of level 3's (a test; the exhaust tips stick out 0.5 cm further a level instead of 3).
- The terminal's texts say 0 to 10 (`upgrade`), the menu's caption tooltip ten levels; nothing else needed a change
  (the picker, the app's buy flow, `Economy.buy_upgrade`, records and ghosts all read `MAX_LEVEL` or `clean()`).

Choices made where the owner gave none: the seven new levels add 0.8 to 0.2 of a step (level 10 = 6.5 steps: engine
+32.5 % torque, tyres +26 % grip, nitro +65 % tank and refill, loose grip +32.5 %); prices rise so that the Racer at
level 7 everywhere costs about one author-and-Elite career with it and levels 8-10 another 1.7 such careers; the
medal times, AI opponents and their stored races stay stock as before.
**Measured** (`tools/upgrades.gd --quick`: the medal autopilot's best of 10 settings, 4 tracks × 6 cars, 1,227 s):
everything at level 10 is 8.4-14.8 % quicker than stock and 4.4-8.2 % quicker than everything at 3 (the Racer on
Rookie Oval 2:11.417 → 2:03.133 → 1:54.950, on Ramp Rally 3:09.200 → 2:53.933 → 2:41.983); one part at 10: engine
1.0-4.5 %, tyres 1.9-11.2 %, nitro 0-1.4 %, loose grip 0 on asphalt and up to 6.2 % on dirt and snow. Stability: no
best run spins (largest body slip 38° at level 3, 71° at level 10: the Drifter on Ramp Rally, a 1.75 s slide on dirt
at about 105 km/h on lap 2, no wall, with the autopilot's setting of 26 m/s², which won its sweep; level 3's best run, at
22 m/s², never passes 40°); the stability tests run at level 10 (`tests/test_sim.gd`: jumps,
holding a lane, braking in a curve on asphalt, dirt and snow, every car; in the keyboard lane test a car at 10
  weaves up to 0.7° more than stock (the Drifter 5.0° against 4.3°: the tyres answer the keys more sharply) while it
  slides less, so that test allows 1° above level 3 instead of 0.5°). Stats at 10 (the Racer): 0-200 km/h 9.78 →
7.22 s, top speed 277.7 → 297.2 km/h (the top speed stops at engine level 7 on most cars: the gears run out), grip
1.68 / 1.58 → 2.13 / 1.83 g, tank 5.0 → 8.25 s, dirt grip 1.15 → 1.52 g; a level-10 car drifts less readily (the
Racer holds a keyboard drift 0.67 s against 0.83). Prices: every level of every part of every car $4,389,200 (levels
1-3 $248,200 as before); the Racer $196,500 for levels 1-7 and $300,200 for 8-10, against $102,000 for a gold +
Expert career with one car and $173,400 for author + Elite.

### Item C: `reset everything` (v6.17.0, done)

How it is built:
- `sim/save.gd` `reset_everything()`: under the save's lock it first writes the whole save as it is to
  `backup_path()` (next to the save: `trackrush_save.backup.json`); an older backup there is renamed with its file
  date (`trackrush_save.backup-2026-11-10-16-27-56.json`, `-2` and on if that is taken), so a second reset never
  overwrites the first one's backup. If the rename or the write fails it returns `ok = false` and changes nothing.
  Then it builds a new save as a fresh install does (`_start_career`, `_repair_career`, `Unlocks.from_records` on no
  records: only Rookie Oval open) with empty records, ghosts, scores, networks and archive, keeps the settings minus
  the picked car and opponent, and writes it. Returns `{ok, backup, kept}` (global paths).
- `game/terminal.gd`: `reset everything` is the second word of `reset` (Tab completes `career` / `everything`); it
  asks first like `reset career` (`reset everything confirm`), says what goes and what stays, prints the backup's path
  (and the older backup's new name) and how to undo it, and emits `wiped`.
- `game/app.gd` `_after_wipe()` (on `wiped`): drops what the app held from the old save: the networks cache, the
  network on the menu, the cup in progress, Train mode's kept session; picks Rookie Oval. The menu redraws from the
  terminal's `changed` as for every other command.

Choices made where the owner gave none: the settings stay as they are except the picked car (back to the Racer, the
only car owned) and the AI opponent (back to the default); the network files **Save best network** wrote to
`networks/` stay (they are the player's own files, like an exported network, and the reset message doesn't promise
them gone); an older backup is kept, not overwritten; no backup, no reset. Undo is by hand (close the game, rename the
backup to `trackrush_save.json`): the README says so, the terminal too.

## Round 3, item 2: Championships (v6.14.0)

The owner's pick: "Championships: cups of 3-4 tracks raced back to back against AI, with a points table, trophies and
a big payout." **Done in v6.14.0.** Built on Race the field: every cup race is a `FieldRace` in `modes/field_mode.gd`.

How it is built:
- `sim/cups.gd` (`Cups`, data): `CUPS` (five cups of three tracks, easiest first: Rookie, Asphalt, Technical, Dirt and
  Snow, Grand Finale; mean track difficulty 2.0, 2.7, 3.7, 4.0, 4.7; together all 15 tracks), `POINTS` (10, 8, 6, 5, 4,
  3; a DNF 0), `is_open()` (every track open: `Unlocks.is_open`), `table(entrants, races)` (points, then the best
  finishing place, then the places from the latest race back, then the entrant order) and `grid_order()` (the
  standings, leader on pole; before race 1 the field's own order with you last).
- `sim/cup_run.gd` (`CupRun`): a cup in progress (cup, level, car, the five drivers, each race's {id: {place, dnf}}),
  `field(track)` (the AI lineup in grid order, each driver keeping its pace slot from `Field.cup_drivers`, and your grid
  slot), `add(rows)` (validated), `to_dict()` / `from_dict()` (validated: a damaged run is dropped).
- `sim/field.gd`: `cup_drivers(cup, level)` (five drivers for the whole cup, the same seeded shuffle as a field's
  lineup), and `grid(t, n, anchor)`: the player's slot (`anchor`) is always on `start_idx`, so a cup race is as long as
  Drive and counts for medals and records; cars ahead of you in the standings are ahead as before, cars behind you go
  behind the start line (circuits: their race starts at lap -1, so crossing the line doesn't count a lap; sprints:
  compressed into the run-up, at least 3 samples from the start of the road). `sim/field_race.gd` takes `player_slot`.
- `sim/economy.gd`: `CUP_PLACES` (4th to 1st: $300-2,000, 5-60 points) × `FIELD_LEVELS` × `cup_scale` (1 + 0.25 × the
  cup's index); ids `cup-<cup>-<level>-<place>` (read from the end: cup ids may hold a dash) in a new `career.cups.paid`
  list; a place pays the places below it, once per cup and level (not per car). A Pro Rookie Cup win pays $6,300 and 166
  points; an Elite Grand Finale win $25,200 and 660.
- `sim/save.gd`: `career.cups` = {paid, trophies: {cup: {level: best place}}, run (the cup in progress)}; version 5
  kept (absent = empty); `finish_cup()` pays and records the place in one write and drops the run; `reset_career`
  keeps the trophies, clears the cup payouts and the run.
- `game/app.gd`: `start_cup()` (refuses a locked cup naming its locked tracks, an unowned car, no AI), `cup_race()`,
  `cup_result()` (the run saved after every race; the last one pays), `cup_standings()`, `end_cup()`, `ask_quit_cup()`.
- `modes/field_mode.gd`: in a cup, R only before the finish; Enter after it records the race (the AI still racing
  classified in their running order then) and shows the standings; Esc before the finish goes back without counting;
  after the last race the trophy moment: the podium with the top three of the final standings (`world/trophy.gd`:
  a cup from primitive meshes, gold, silver, bronze; `world/podium.gd` `put_trophy()`), the finish panel's
  `cup_final` state (final standings, the cup's pay).
- UI: `ui/cup_screen.gd` (the picker: cups with tracks, difficulty and a trophy place per level, the level chips, what
  a win pays, START CUP; the standings: `ui/cup_table.gd`, RACE n, Quit cup), `ui/cup_cabinet.gd` (the menu's **Cups**
  button on the 3 Drive heading row: a trophy per cup plus five level pips, a tooltip listing them; **T** opens it),
  `ui/finish_panel.gd` (`keys` override, `field.cup` line, `cup_final`), `ui/ui_data.gd` (`cup_list`, `cup_pays`,
  `cup_view`, `cup_trophies`). The terminal's `cup` lists the cabinet and sets a place without pay; `status` counts
  the trophies.

Choices made where the owner gave none: five cups of three tracks (the owner said 3-4: three keeps a cup about 8-12
minutes and covers the 15 tracks exactly); points 10-8-6-5-4-3; ties by best place then the latest race; a cup race
pays as a field race and counts for medals, records and unlocks as Drive does; the cup's pay is per cup and level, not
per car; 5th and 6th pay nothing; Quit cup pays nothing for the cup (the races keep their pay); Esc mid-race doesn't
count the race (it can be raced again, so a bad start can be retried); a cup in progress survives closing the game;
the cabinet shows the place at the highest level with a trophy; `reset career` keeps the trophies.
**Open**: see Known limitations.

## Round 3: Race the field (v6.13.0)

Item 1 of round 3. The owner's pick: "Full race against an AI field: five solid AI cars on a starting grid instead of
one see-through rival, with positions on the HUD, a podium, and pay by finishing place." **Done in v6.13.0.**

How it is built:
- `sim/car_contact.gd` (`CarContact`): car against car as two capsules on the ground plane (the car's core segment
  and radius from its spec): pushed apart along the normal by the overlap, shared by mass, at most 0.5 m a car a step;
  an impulse with restitution 0.2 and friction 0.25 on the closing speed, a small yaw kick (clamped to ±1.5 rad/s), a
  speed scrub of up to 6 %; skipped when their heights differ by more than 1.2 m. Each pair is resolved in a canonical
  order, so it is symmetric and deterministic bit for bit. Only `FieldRace` calls it: Drive, Race the AI, the ghosts,
  training, FleetSim and the medal times are untouched (no native change, no medal or opponent re-run).
- `sim/field.gd` (`Field`): the roster (`DRIVERS`: eight named drivers with a car and colour), `lineup()` (five of
  them shuffled by a seeded FNV hash of track and level, pole first; slot k aims at `PACE[k]` × the level's time with
  the player's car: 1.08 to 1.0; a car that can't reach it even at Elite is swapped for the player's car; the speed cap
  from `cap_for()`, log-interpolated between the car's measured levels), `grid()` (the player on `start_idx` in the
  right lane, the AI ahead 10 m apart alternating sides, ±3 m or 40 % of the half width).
- `sim/field_race.gd` (`FieldRace`): steps every car (the AI's controls from their drivers plus `traffic()`: brake
  when closing on a car ahead within 1.6 s, steer towards the freer side), resolves contacts, updates each race,
  respawns an AI stuck (`PlayMode.is_stuck`) or facing the wrong way for 2.5 s (a ghost, not solid, for 1 s after),
  counts contacts, marks every 5 samples for gaps, and gives `standings()`, `position()`, `gap()`, `board()` (the HUD)
  and `results()` (the finish panel). An AI still racing 90 s after the player's finish is out (DNF).
- `modes/field_mode.gd` (extends `play_mode.gd`, which gained small hooks: `_place_start`, `_race_step`,
  `_render_others`, `_grime_ahead`, `_hud_extra`, `_render_hud`, `_finish_payout`, `uses_pb`): the five AI models and
  positional engines (only the 3 nearest heard: `CarAudio.set_active`), contact sounds, the finish (the panel docked
  right, the AI finished in the background within 6 ms of script time a frame), the podium (`world/podium.gd`) 1.8 s
  after the finish with its own camera.
- `sim/economy.gd`: `FIELD_PLACES` (5th to 1st: $60-450, 1-15 points) × `FIELD_LEVELS` (0.6 to 3.0) × the track's
  scale; ids `field-<level>-<place>` in the existing paid list (no save version change); paid like medals (the places
  below too, once each).
- The menu: a **Race the field** button beside Train the AI (off with My AI or no AI; its tooltip says what a win
  pays); `GameApp.play_field()` refuses locked tracks, unowned cars and My AI.

Choices made where the owner gave none: the field's pace is the picked level's time with your car (the last AI on
the grid is that level's AI opponent), the others 2-8 % slower; you start last on the usual start spot so the run
counts for medals, records and unlocks; the best-run ghost does not race along; a place pays the places below it
once, as medals do (a Pro win on Rookie Oval $1,520, an Elite win $3,000 there); the podium is a simple 3D podium on
the start straight with a slow camera swing, the finish panel docked on the right; the AI still racing when you
finish are fast-forwarded out of sight while the podium shows; 3 AI engine voices at once; no terminal command.
**Open**: see Known limitations (no real overtaking AI, approximate pace order, rubbing counts, no terminal command).

## Round 2: the owner's three new items

Asked on 2026-11-04, to be built one at a time in this order, each pushed to GitHub when done. Kept from round 1:
tracks a player opened stay open (`career.tracks_open`), rewards already paid stay paid, medal times come from
`tools/medals.gd` with bronze 1.3 × the author time, the AI opponents ship in `data/opponents` (`tools/opponents.gd`
trains, calibrates and `--check`s them), everything runs locally.

1. **Dirt and snow polish.** **Done in v6.10.0** (see the status above and
   [How v6.10.0 was verified](#how-v6100-dirt-and-snow-polish-was-verified)). Choices made where the owner gave none:
   the overlay keeps an oval around the middle of the screen clear and can be switched off in Settings (on by
   default); the physics blend between surfaces stays about 10 m while the look spreads over about ±20 m; braking on
   loose ground is 12-15 % shorter; walls along dirt and snow keep 55 % and 45 % of their friction.
   **Open**: the Known limitations above (Northern Lights and wall riding with the Vortex and Thunder, dirt braking
   close to asphalt, never seen on a real graphics card).
2. **Car upgrades.** **Done in v6.11.0** (see the status above and
   [How v6.11.0 was verified](#how-v6110-car-upgrades-was-verified)). The owner's pick: "Car upgrades: engine, tyres,
   nitro tank and dirt/snow grip, three levels each, so money is still useful once all six cars are bought." Choices
   made where the owner gave none: parts bought one level at a time and in order, on the car picker (asking first);
   engine +5 % torque, tyres +4 % asphalt grip, loose grip +5 % dirt and snow share a level, nitro +10 % tank and
   refill a level (more than the others: smaller did next to nothing); prices from the car's price ($12,000 for the
   Racer) × 10 / 20 / 35 % × the part's weight; medal times and AI opponents stay stock; the player's own AI drives and
   trains the upgraded car; the career reset makes every car stock; a cheap mark per part on the model.
   **Open**: the Known limitations above (records don't show their levels, the keyboard weave with tyres 3, no
   loose grip mark on the Drifter and Dune).
3. **Sound and music.** **Done in v6.12.0** (see the status above and
   [How v6.12.0 was verified](#how-v6120-sound-and-music-was-verified)). The owner's pick: "Sound and music: engine
   sound that follows the revs, tyre squeal, gravel and snow crunch, wall hits, nitro, music and volume sliders."
   Choices made where the owner gave none: the engines are synthesized live from the sim (no recorded loops, so the
   pitch is exactly the revs through every gear change), one character per car; the AI car you race is heard
   positionally and quieter, the best-run ghost is silent; electronic music, one menu track and three race tracks
   chosen by theme, quieter in a race and ducked under the finish panel; every file generated by
   `tools/gen_sounds.py` (no downloads: the free sound sites were unreachable from here, and self-made needs no
   licence); volumes Master 100 %, Music 70 %, Effects 80 %, Engines 80 % by default, muted in the background (on);
   Settings in two columns from 1100 px so the Audio rows fit 1280 x 720.
   **Open**: the Known limitations above (nobody has listened to it, the darker menu music, no pause ducking,
   Settings scroll at 1024 x 600).

## Next: the owner's nine features

The owner asked for these after the port, in this order. **All nine are done (v6.1.0-v6.9.0)**; what is left open
across them is at the end of this section ([All nine done](#all-nine-done-what-is-left-open)). For anything new,
confirm it with the owner first. Anything that touches the physics: keep `sim/` and `native/` in step, and re-run the
medal times.

1. **Two more cars with detailed models (spinning wheels, a moving driver).** **Done in v6.1.0.** The Dune (buggy:
   all-wheel drive, forgiving grip and gentle slides, soft landings, 222 km/h, the most `dirtGrip` for item 3) and
   the Vortex (hypercar: the most power, 321 km/h, light and twitchy, the smallest nitro tank, 3 s) are in
   `sim/cars.gd` with stats and medal times for all 12 tracks; the Racer is unchanged bit for bit. All six cars got
   new models (see Conventions): grooved tyres, spoked rims and brake discs that spin and steer with their calipers,
   wishbones (and coil-over springs on the Dune) that follow the wheels, a body that rolls, dives and squats
   with the sim's own g coefficients and sinks on landings, head and brake lights (real headlights at night and
   dusk, theme key `headlights`), panel lines, vents, mirrors, wings, exhausts and race numbers; a driver whose hands
   turn the steering wheel (two-bone arm IK), whose head looks into corners, whose body leans with the g, rocks on
   braking and bumps on landings, and who pumps a fist after the finish (`CarModel.celebrate()`). The menu picker
   shows three cards a row (two on narrow windows); the silhouettes come from `CarModel.profile`. Left for later
   items: buying cars and **starting with only the Racer** (item 5), the AI driving other cars (item 2, done in
   v6.2.0), dirt reading `dirtGrip` (item 3, done in v6.3.0).
2. **AI training with different vehicles.** **Done in v6.2.0.** The training screen's form and run view have a Car
   row of six tiles ("gen N" marks a car with a saved network; since v7.2.0 the AI lab picks the car); the session trains that car on
   both paths (FleetSim gets the spec as data), and picking another car while training starts a new session, asking
   first when the best network is not saved yet. The sensors scale speed by the car's own top speed (Racer
   unchanged, `SENSOR_VERSION` 2). Every car has its own network in the save file (`SaveData.VERSION` 2) and network
   files name their car (`"car"`). The menu's AI block, Watch the AI and Race the AI ghost use the picked car's
   network and say so when there is none. `tools/headless_train.gd --car` trains any car with FleetSim. No
   pre-trained networks are shipped.
3. **Terrain such as dirt.** **Done in v6.3.0.** Three surfaces as data (`sim/surfaces.gd`): asphalt, dirt (each
   car's `dirt_grip` share of its grip, 3 × rolling resistance, softer tyres that slide sooner, 60 % stability
   control) and packed snow (`snow_grip`, the lowest grip, 2.2 × rolling resistance). Per axle and blended over
   about 10 m in `sim/car.gd` and FleetSim (bit for bit). Dirt on Ramp Rally (a rally stage over the jumps), Canyon
   Run (the gravel turnaround) and Mountain Pass (the valley road), packed snow on Hairpin Valley (over the ridge)
   and Mountain Pass (the summit); the other eight tracks are unchanged bit for bit. Dirt and snow road shader,
   no lines or kerbs on loose road, dusty / snowy barriers, dust and snow spray (pooled, scaled by quality), tyre
   marks in the surface's colour, a camera rumble, the surfaces on the menu's track panel. The Dune keeps 97 % of its
   grip on dirt and 72 % on snow and is the quickest car on Ramp Rally and Hairpin Valley; the Vortex keeps 55 % /
   42 %. New medal times for the four tracks; records, scores and ghosts are tagged with the track's signature and
   old ones archived (`SaveData.VERSION` 3). Drifts on dirt score as usual.
4. **Three new maps.** **Done in v6.4.0.** Tracks 13-15 after Seaside Stunts in `tools/gen_tracks.gd`, harder from
   one to the next: Forest Rally (★★★, 2.54 km circuit, 88 % dirt, two jumps, theme autumn), Northern Lights (★★★★,
   2.83 km circuit, 79 % packed snow in bowls banked 20-24°, a jump, theme arctic with the northern lights) and Summit
   Rush (★★★★★, 4.38 km sprint: asphalt, a dirt forest climb with two wide switchbacks, snow on the 18 m summit, a
   jump, dirt on the way down; theme highland, snow on the land beside the snowy road). No corner under a 39 m radius
   (the old hairpins are 13-19 m). Medal times for all six cars (`tools/medals.gd --update --tracks=...`, 588 s); the
   other 72 entries untouched. The menu's grid makes full rows (three rows of five at 15 tracks) and shortens the
   maps a little when three rows meet a short window, so 1280 x 720 shows everything without scrolling; keys 1-9,
   0, -, = still reach the first 12, the rest by arrows, mouse or pad (the tile's tooltip names the key when it has
   one). The snow spray is blue-grey (`spray` in `sim/surfaces.gd`) and bigger, so it shows on the white road.
5. **Money and points from beating medal times and AIs (more for more skilled AIs).** **Done in v6.5.0.** Money
   buys cars (a new player owns the Racer; Kestrel $10,000, Drifter $14,000, Dune $18,000, Thunder $22,000, Vortex
   $30,000, bought on the car picker: locked cards show a padlock and the price, Drive becomes BUY and asks first);
   career points are a total separate from the style score. Rewards (`sim/economy.gd` `REWARDS`): medals $300 / $500 /
   $800 / $1,200 and 10 / 20 / 40 / 80 points, beating the Rookie / Amateur / Pro / Expert / Elite AI $200 / $400 /
   $700 / $1,100 / $1,600 and 5 / 10 / 20 / 40 / 80 points, × (1 + 0.1 × track index); each paid once per track, car
   and medal or AI level, a medal paying the medals below it and a win the levels below it. AI opponents: one network
   per track and car (90, trained with FleetSim, `tools/opponents.gd --train`, in `data/opponents/`), five levels by
   speed cap (1.6 / 1.4 / 1.25 / 1.13 / 1.0 × the author time); the menu's AI block picks the opponent (or My AI);
   Race the AI is the AI ghost path; the finish panel lists the payout; the menu's header shows the money and points.
   `SaveData.VERSION` 4 with a `career` section; older saves are paid once for their medals (a message says how
   much) and own only the Racer. Not done (not asked): selling cars, prices per track, an AI that reacts to the
   player.
6. **Rework the tight corners on the old maps** (make them more forgiving). **Done in v6.6.0.** The corners chosen
   from a sweep of the medal autopilot (all 50 settings, six cars, `tools/corners.gd --sweep`) were the tightest
   ones, which it hit on 65-100 % of laps (most on 85 % or more): every hairpin (Canyon Run 13 m, Technical Trial
   15 m, Grand Marathon 16 m, Hairpin Valley 17 m and its 16 m switchbacks, Mountain Pass 18-19 m), the corners next to
   them on Grand Marathon and Canyon Run, Canyon Run's gravel turnaround and Hairpin Valley's snowy left off the
   ridge (the worst single corner: 2.5 wall hits a lap). All hairpins are now 24-25 m (switchbacks 22 m) on a road
   2-3 m wider; the straights next to them are shorter by as much as the turns grew (a 90° turn of radius r moves
   the road 1.4244 r forward and sideways, a hairpin 2.053 r sideways), so start, shape and surface stretches stay.
   Hairpin Valley's ridge corner kept its 40 m and got 15 m of road and 12° of banking instead: at 55 m the
   autopilot only arrived faster and slid further into the outer wall on the snow (twice the contact). Left alone on
   purpose: Technical Trial's 10 m chicane, Canyon Run's narrow canyons and S-bends (their character; the autopilot
   hits them about half the laps, as before), and the other ten tracks, whose tightest corners are 28 m or more.
   Medal times (`tools/medals.gd --update`), AI opponents (`tools/opponents.gd --train` and the levels) and
   signatures are new for the five; see "How v6.6.0 was verified". Not done: the bronze ratio (item 9).
7. **A terminal in Settings** for adding points, money and so on. **Done in v6.7.0.** Settings' Career section has a
   Terminal row (Open; the pad's A), and `` ` `` (the key under Esc) opens it on the menu and on Settings, never in a race
   (the Controls screen says so). A console in the game's style: log, input with a blinking caret, Up / Down history,
   Tab completion, Esc / `` ` `` / the pad's B to close; typing needs a keyboard. Commands (one table, `game/terminal.gd`):
   `help [command]`, `money <n>` / `money set <n>`, `points <n>` / `points set <n>`, `car <name> | all`, `buy <car>`,
   `unlock all | cars | tracks`, `status`, `reset career` (then `reset career confirm`), `clear`, `exit`; each prints
   what it did and the new value, saves through `SaveData` / `Economy.buy` and redraws the menu. Choices made for the
   owner: `buy` and `reset career` were added (buying with the terminal's money; a fresh start), amounts take commas
   and are capped at 1,000,000,000 a command, only `reset career` asks for `confirm` (setting money or points lower is
   an explicit command, not a wipe), `reset career` keeps best times, ghosts, networks and settings.
8. **Unlock the next map after bronze.** **Done in v6.8.0.** The next track unlocks after a bronze (or better) on the
   previous one, with any car; track 1 is always open; "previous" is the menu order. `sim/unlocks.gd` has the rule;
   the finish claims the next track (`Unlocks.claim`) and the save file keeps opened tracks for good in
   `career.tracks_open` (version 4 kept), so they are **sticky**: a faster bronze (item 9) or a changed track never
   locks one again. Choices made for the owner: an older save opens, once, every track it has a best time on (current
   or archived, any car) and the track after every bronze or better, archived times judged against today's bronze
   (the simpler rule); locked tracks can't be driven or raced against the AI (Drive, Race the AI and the training
   screen's Race best say what opens them), Watch the AI and Train the AI work everywhere (the panel says so); locked
   tiles have a padlock and "Bronze on 02", and the keys, pad and mouse still pick them; the finish panel says "Ramp
   Rally unlocked" and the new tile is NEW once; `unlock all` / `unlock tracks` open everything; `reset career` turns
   that flag off but keeps the tracks medals opened (including those won while the flag was on); the terminal's
   `status` row counts the open tracks and names the next one's requirement.
9. **Faster bronze.** **Done in v6.9.0.** Bronze is **1.3 × the author time (was 1.5 ×)**, still rounded up to a whole
   second (`Medals.FACTORS.bronze`). `tools/medals.gd` names the factors from `Medals.FACTORS` in medals.json's method
   line and has a new `--factors` mode that works gold, silver and bronze out again from the stored author times (no
   sweep: about a second); it rewrote the 90 bronze times and nothing else. `--js` (the browser comparison) compares
   only the medals whose factor is still the browser's (`Medals.WEB_FACTORS`): author, gold and silver, and says that
   bronze is left out. Choices made for the owner: medals stay worked out from best times, so old records re-rate
   themselves at once; tracks a bronze opened stay open and paid rewards stay paid (a v6.8.0 player whose 3:03 on
   Rookie Oval was bronze keeps Hairpin Valley and the $300, but has no medal there until a 2:39, which pays nothing
   new); the AI levels were not recalibrated (their measured times are where they were), only the Amateur's and the
   Pro's menu texts, which the new bronze made wrong or loose ("a little slower than bronze", "between silver and
   bronze pace"). The e2e `unlock` scenario's slow autopilot now takes 2:32.900 (13 m/s² corners, 50 m/s), and the
   `surfaces` snow-spray check counts the most puffs over 12 frames against a threshold scaled by the graphics
   quality (it was a coin flip with `gfx=low`).

### All nine done: what is left open

Every feature the owner listed after the port is built (v6.1.0-v6.9.0). Nothing is half done, but these are open
across them (details in [Known limitations](#known-limitations)):

- **Never seen on the owner's kind of machine.** Everything ran on Linux with software rendering (llvmpipe) and
  simulated input. The Windows `.exe` / `.dll` are built and zipped but were never started on Windows; no real graphics
  card (frame rates, the car models, headlights, dirt and snow shaders, the dust and spray), no real gamepad (the pad
  paths are tested with simulated events), no real keyboard layout for the terminal's `` ` `` key (a dead key on some
  Windows layouts), and the AI opponents' stored times were measured with Linux's maths library (Windows may differ
  by milliseconds; a win is judged against the race actually driven, so it stays fair).
- **No human play-testing.** The difficulty of every feature was judged with autopilots: the reworked corners (v6.6.0),
  the AI levels (v6.5.0; the Rookie may still be hard on long tracks), the prices and rewards (v6.5.0), Northern
  Lights' flat-out bowls (v6.4.0) and now the faster bronze, which a new career needs on Rookie Oval before anything
  else opens (v6.8.0 + v6.9.0). The owner should play the first tracks of a new career and say whether 1.3 × feels
  right; the factor is one number plus `tools/medals.gd -- --factors`.
- **Deliberate simplifications** the owner may want to revisit: one AI network per track and car, slowed down for the
  lower levels (they drive the same line, just slower); the AI does not see the road surface; rewards are paid per
  track id, not per track version; the terminal is a cheat with no limits; unlocks are generous when upgrading old
  saves; the NEW mark on a just-opened track lives only in memory.
- **Small known issues**: the menu's side column is 28 px wider while a track with a long surface line is picked;
  seven README screenshots show an older bronze in the HUD (and five of them the dirt and snow before v6.10.0); Technical Trial with the Racer differs from the browser
  by 1 s (a last-bit difference in a wall-grinding run); terrain noise differs from the browser's.
- **Waiting for the owner**: if wanted, a release on GitHub with the Windows zip (built locally, not in git).
