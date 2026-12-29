# Release 1 of the 3D redesign: all nine cars (from 29 Dec 2026)

The Racer (step 1's sample) is the measure: realistic, modelled by scripts, a real interior, printed details. The owner saw it on their PC,
likes it, and it runs smoothly at High there. Now the other eight cars get the same treatment, every car gets a cockpit and a bonnet view, and
every upgrade piece is restyled. Names, handling, prices and upgrades stay; `sim/`, `ai/`, `native/`, `data/` are not touched.

Read first: `tools/real/car/README.md` (how a car is made), then `racer_body.py`, `racer.py`, and what you need of `racer_ext.py`.

## Who does what

| Area | Branch, worktree | Owns |
| --- | --- | --- |
| Thunder, then Vortex | `r8/c1`, `/home/user/w/c1` | `tools/real/car/thunder*.py`, `vortex*.py`, their `.res` and atlas |
| Quadra, then Drifter | `r8/c2` | `quadra*.py`, `drifter*.py`, … |
| Kestrel, then Dune | `r8/c3` | `kestrel*.py`, `dune*.py`, … |
| Apex, then Sarthe | `r8/c4` | `apex*.py`, `sarthe*.py`, … |
| Cockpit and bonnet views | `r8/views` | `world/chase_camera.gd`, `world/car_model.gd`, new `world/car_views.gd`, `modes/*`, settings, controls, HUD hints, their tests |
| Upgrade pieces | `r8/parts` | `world/car_parts.gd`, `tools/real/car/upgrades*.py`, `assets/real/cars/upgrades*.res`, `CarBuild.upgrades`, their tests |

Shared library files (`lib surf pieces wheels cockpit driver rig bake atlas cabin .py`, `pack_car.gd`, `car_real.gd`, `car_real*.gdshader`): add functions or
optional parameters with today's behaviour as the default; never change what others get. Small, separate commits for those, named in the report.
Something only your car needs goes into your car's own files.

## A finished car

1. **Files**: `tools/real/car/<id>.py` (runs alone: `/opt/bpyenv/bin/python tools/real/car/<id>.py /tmp/car/<id>`), `<id>_body.py`, `<id>_ext.py`, `<id>_inside.py`;
   `ATLAS = {...}` in `<id>.py` (atlas.py STYLE: the number, the helmet, the tyres' name, a sign of its own in EXTRA). Then
   `pack_car.gd -- in=/tmp/car/<id> car=<id>`, `atlas.py assets/real/cars/car_atlas_<id>.png <id>`, `--import`. From then on the game uses it (`CarReal.has` looks for the file).
2. **Where things are**: the wheels exactly where the table below has them (radius and width too): the physics know them. Overall length, width and height
   within about 5 % of the old box; nothing wider than |x| = 1.12 (Dune: 1.18), nothing below y = 0.05 but the wheels. The exhausts may move a little; `NOZZLES` says where the flames start.
3. **The outside**: a body designed as one believable car of its type, with its own face, not a stretched Racer and **no copy of a real model, no real
   brand**. Surfaces like the Racer's (skins from a net, `trim` for openings and panel gaps, folded edges), real openings with something behind them
   (lamps with reflectors and lenses, intakes with mesh, vents), closed wheel houses, an underbody, tail with lights, tow loops, fillers, latches, mirrors, wipers, aerials: what the type has.
4. **The wheels**: tyre, rim design, disc and caliper of its own (the shape's `rim` and `caliper` colours below). `wheels.py` is made for the Racer's: add your rim as a function in your file.
5. **The inside**, seen from `rig["eye"]` at 70-80 degrees and through the windows: dash with working displays (`cockpit.pod`, the wheel's own display) or dials,
   wheel, seat(s), pedals, switches, door cards, lining, cage or roll bar, belts, floor. No hole to the road, no missing back sides in any direction a driver looks
   (ahead, 60 degrees to each side, down to the lap, up to the roof). The view ahead over the dash must be good for racing: the horizon in the middle of the picture, at least the lower third free of dash.
6. **The driver** (`driver.py`; clothes via `rg["look"]`, posture via `hip`, `lean`, `knee`, `ankle`): hands on the wheel, nothing through the seat, the roof or the wheel.
   Left-hand drive where the type has it (hip x about +0.30 to +0.38).
7. **Numbers for the game** (`bake.save`'s rig): `nozzles`, `lamps`, `open` (no roof), `stripe` (half width; 0 for none), `bonnet` (the bonnet camera: on the middle line, about 5-8 cm above the
   bonnet, at the windscreen's foot, the bonnet's front edge just in the picture), `mounts` (below). Extra: decals (at most 14), the side view, the AI fleet's thousand triangles, the box.
8. **Colours**: the body `PAINT` (the player picks it), details `ACCENT` (default colours below), stripes via `stripe`. The paint must look right in the car's own colour and in white, black and red; liveries 1-5 must sit well (`looks=7,3,0` in car_sheet).
9. **Budget**: at most 150,000 triangles after THIN; the `low` mesh and the levels of detail must still read as the car (look at `detail=0` and `rival=1` once).
10. **Checks**: `run_tests.gd -- world` passes for your car (except upgrade pieces that float or sink: `r8/parts` sees to those), no `ERROR` in the import.

### Mounts

Where the upgrades' pieces go, in metres in the car's frame, for `r8/parts` (which may move them): put them where a tuner really would on your body.
`blower` [y, z, size, pitch]: the foot of the supercharger on the middle line, above the engine (through the bonnet, or behind the cabin). `bottles` [[x, y, z, yaw, pitch], second pair]: nitro
bottles' middles (left; mirrored): on a rear deck, beside a seat, behind a cabin window. `skirt` [x, top y, rear z, front z]: the sill's lower edge. `wing` {at: [y, z] front edge of the plane at level 0, span,
chord, side: [x, foot y, rear z, front z] of the end plates, posts: [[x, foot y, z]] if it needs its own}. `coils` [[top x, y, z, bottom x, y, z] front, rear]: a coil-over **inside the wheel
house**, from the chassis to the upright. `exhaust`: free words about what the tips look like.

## The cars

Positions are (x, y, z): x left, y up, z forward. Paint / accent are the defaults.

| Car | Front wheels, radius / width | Rear wheels, radius / width | Box z, y | Driver's hip, head (old) | Number | Paint / accent | Rim, caliper |
| --- | --- | --- | --- | --- | --- | --- | --- |
| kestrel | (.784, .340, 1.276) .34 / .26 | (.784, .355, -1.221) .355 / .29 | -2.10..2.17, to .87 | (.21, .33, -.17) head 1.02 | 7 | #f2c14e / #2b2d42 | dark 0x24262b, red |
| thunder | (.886, .380, 1.537) .38 / .32 | (.886, .420, -1.448) .42 / .46 | -2.47..2.62, wing to 1.40 | (0, .19, -.56) → (.32, …) | 3 | #3a86ff / #0b0c10 | grey 0x5a5f69, yellow |
| drifter | (.834, .370, 1.305) .37 / .27 | (.834, .370, -1.250) .37 / .27 | -2.13..2.22, to 1.47 | (.29, .45, -.26) head 1.16 | 5 | #2ec4b6 / #ff9f1c | gold 0xd6a940, red |
| dune | (.973, .430, 1.218) .43 / .32 | (.973, .450, -1.221) .45 / .40 | -2.03..2.10, cage to 1.68 | (0, .60, -.28) head 1.30 | 9 | #8cc63f / #2b2e33 | dark 0x2a2c30, green |
| vortex | (.912, .360, 1.523) .36 / .30 | (.912, .400, -1.562) .40 / .42 | -2.66..2.59, wing to 1.16 | (0, .11, .06) head .72 | 6 | #ff6b1a / #111216 | black 0x1d1f23, yellow |
| apex | (.834, .340, 1.45) .34 / .33 | (.834, .350, -1.42) .35 / .44 | -2.36..2.70, to 1.10 | (0, .24, 0) head .84 | 4 | #f1f2f4 / #e2231a | black 0x1b1c20, red |
| quadra | (.843, .350, 1.276) .35 / .27 | (.843, .350, -1.221) .35 / .27 | -2.10..2.20, to 1.39 | (.29, .43, -.24) head 1.14 | 8 | #f1eee4 / #f2b705 | white 0xf2f2ee, dark |
| sarthe | (.912, .360, 1.595) .36 / .31 | (.912, .370, -1.619) .37 / .36 | -2.75..2.72, wing to 1.16 | (0, .16, -.11) head .78 | 24 | #24272e / #c6f432 | black 0x1b1c20, lime |

- **Kestrel**: a small open two-seater for the club racer (four cylinders in front): short overhangs, round soft wings, a low wrap-round screen, two seats, a roll hoop with a
  fairing behind each, a ducktail, two pipes in the middle. Light and friendly: oval lamps, a small mouth, clean flanks, bonnet pins.
- **Thunder**: a front-engined V8 grand tourer built for racing: very long bonnet with vents, cabin far back, wide hips over fat rear tyres, a deep splitter, a big rear wing on tall
  mounts, four round pipes, a stripped cabin with a cage, left-hand drive, side windows of plastic with a slider. Muscular, a wide low grille, narrow lamps.
- **Drifter**: a modern rally hatchback: tall cabin, short nose, box-flared arches, a roof scoop, a big two-storey wing on the tailgate, a lamp pod with four lamps on the bonnet, mud flaps,
  gold multi-spoke wheels with gravel tyres (small blocks, a thick sidewall), hydraulic handbrake, sequential lever, co-driver's empty seat, intercom, a spare wheel seen in the back.
- **Dune**: an open sand buggy of bent tubes (its frame is the car): thin painted panels on the nose, flanks and tail, a bucket seat, light bar on the roof, long wishbones with
  coil-overs in the open, big paddled or knobbly tyres, air-cooled engine with fan, pipes and a filter at the back, whip aerial with a flag, spare can strapped on. The driver sees through the cage.
- **Vortex**: a very low mid-engined hypercar: cab far forward, a teardrop glass cabin with the driver in the middle, a scoop on the roof running into a fin, deep side channels, the
  engine under a louvred glass cover, two high pipes in the middle of the tail, light strips front and rear, a huge diffuser, an active wing (bone FLAP: it tilts up as an air brake;
  keep its pivot, see `CarBuild` `flap`). The most exotic one.
- **Apex**: a single-seater of the present day: a slim nose, front wing of four elements with end plates, a halo, side pods undercut, an airbox over the driver's head, engine cover with a small fin, floor
  with fences, rear wing with a flap, exposed wishbones and push rods, slicks with a coloured band, wheel covers. The driver sees the halo's pillar, two mirrors, the tyres turning.
- **Quadra**: a square coupe of the early eighties for rallying: flat panels with small radii, box arches, upright glass, thick rear pillars, twin square lamps and four round rally lamps
  before the grille, a deep air dam, a wing on the boot lid, white wheels with gravel tyres, mud flaps, dials instead of a screen in a square dash, a plain round wheel. Panel gaps, rubber
  strips, bonnet pins, vents. Flat sides need crisp lines: use separate skins for body and greenhouse, close net columns at the edges.
- **Sarthe**: a closed Le Mans prototype: tall front wings with louvres, the nose sunk between them, a narrow bubble cabin, a shark fin to the wing on swan necks, light blades, wheel covers, a deep diffuser, side
  channels feeding the radiators, lit number panels on the flanks. Graphite with lime. A cramped cabin with a rectangular wheel, screens, a wiper.

## Working

- Godot: `/opt/godot/Godot_v4.7.2-stable_linux.x86_64`; Python: `/opt/bpyenv/bin/python` (from anywhere; the scripts import each other from their folder). No graphics card, four cores for six people:
  keep a command under a minute or two, build only the parts you are looking at (`build(parts=...)`, `preview.py` with 12-24 samples at 640x400, `only=`), pack and use `car_sheet.gd` for the real look.
- Closed cars: `cabin.py` has windows (glass, black edge, seal), the lining, cages, a dashboard sweep, wipers, the inside mirror; `/tmp/cab.py` shows them in use. A greenhouse
  can be a skin of its own that stands in an opening of the body's.
- Order: the body's shape first (clay picture from the side, 3/4, front: is it that type of car, are the proportions right?), then openings and outside, wheels, inside, driver, extras. Compare with
  the Racer's sheet: the same finish. Pack and commit a complete first car before starting the second one: the others need it.
- Look at pictures as one contact sheet (at most 1280 px wide), about 8-12 looks a car. Don't print long logs. Aim for at most 90 tool calls a car.
- Commit after every finished piece on your own branch (small commits, no pushes, nothing on main). A usage limit can cut you off: only commits survive.
  Trailer: `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`
- Stop only processes you started, by their id. Never `pkill`.
- The end: a report under 200 words a car: what is there, triangles, file size, what is weak, shared files touched, the commit, the paths of two pictures.
