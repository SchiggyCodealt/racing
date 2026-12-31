# native/: FleetSim, the fast AI training simulation

A small GDExtension (C++, [godot-cpp](https://github.com/godotengine/godot-cpp) tag
`godot-4.5-stable`) with one class, `FleetSim`. It steps a whole AI population in one call:
for every car the sensors, the neural network, the car physics (walls included) and the
training rules (stalled, backwards, too slow, cut off, time, walls "crash" / "ride", the
score and the best times), optionally on several threads. It is a line-by-line port of the
GDScript it replaces, with the same numbers bit for bit:

| C++ | GDScript |
| --- | --- |
| `src/car_sim.cpp` (`car_step`, `walls`, `raycast`, `car_place`, ...) | `sim/car.gd`, `sim/collision.gd`, `sim/land.gd` |
| `src/fleet_sim.cpp` (`sense`, `forward`, `drive`) | `ai/sensors.gd`, `ai/network.gd` |
| `src/fleet_sim.cpp` (`step_agent`, `score`, the gates) | `ai/trainer.gd` (`step`, `score`), `sim/race.gd` |

`ai/trainer.gd` uses it whenever it is loaded (`Trainer.native_available()`); without it
(no library for the platform, or one that fails to load) training runs in GDScript, much
slower, and the training screen says so. `tests/test_ai.gd` checks FleetSim against the
GDScript simulation (every car's state and inputs, fitness, reasons, best times) and that
1 and 4 threads give the same results.

Numbers are doubles everywhere the GDScript has floats, and 32-bit floats where the
GDScript (and the browser version) store them: the network's weights and activations, the
sensor inputs, a generation's summed scores. The build turns off fused multiply-adds
(`-ffp-contract=off`), which would round differently.

## Files

- `src/sim_types.h` the car spec, the track, the car state (the fields of `sim/car.gd`)
- `src/car_sim.h/.cpp` the car physics and wall collisions
- `src/fleet_sim.h/.cpp` the `FleetSim` class: the population, the sensors, the network, the rules, threads
- `src/register_types.cpp` the extension's entry point (`trackrush_library_init`)
- `SConstruct`, `build_profile.json` the build (the profile limits godot-cpp to `Object`, `RefCounted`, `OS`)
- `../trackrush.gdextension` names the libraries in `../bin/`

## Building

Needs Python 3 with SCons (4.x), a C++17 compiler, and godot-cpp:

```sh
cd native
git clone --depth 1 -b godot-4.5-stable https://github.com/godotengine/godot-cpp.git godot-cpp
# (or put it anywhere and set GODOT_CPP=/path/to/godot-cpp)
```

Linux (gcc or clang), from `native/`:

```sh
scons platform=linux target=template_debug     # -> ../bin/libtrackrush.linux.template_debug.x86_64.so
scons platform=linux target=template_release   # -> ../bin/libtrackrush.linux.template_release.x86_64.so
```

Windows, cross-compiled on Linux with MinGW-w64 (the posix-threads variant,
`x86_64-w64-mingw32-g++-posix`; Debian / Ubuntu package `g++-mingw-w64-x86-64-posix`):

```sh
scons platform=windows use_mingw=yes target=template_debug     # -> ../bin/libtrackrush.windows.template_debug.x86_64.dll
scons platform=windows use_mingw=yes target=template_release   # -> ../bin/libtrackrush.windows.template_release.x86_64.dll
```

The C++ runtime is linked statically (godot-cpp's `use_static_cpp`, on by default), so the
DLL needs only `KERNEL32.dll` and `msvcrt.dll`
(`x86_64-w64-mingw32-objdump -p <dll> | grep "DLL Name"`). On Windows with Visual Studio,
`scons platform=windows target=template_release` from a developer prompt builds the same DLL
with MSVC (`/fp:precise`; not tried for this release).

Add `-j4` to build on four cores. `out=<dir>` puts the library elsewhere (godot-cpp reports
`out` as an unknown variable: harmless). The editor and debug exports load the
`template_debug` library, release exports the `template_release` one; both are optimised
(godot-cpp's defaults: `-O2` for template_debug, `-O3` for template_release).

Built here with gcc 13.3 (Linux) and MinGW-w64 gcc 13 posix (Windows), godot-cpp
`godot-4.5-stable`, SCons 4.11; run in Godot 4.7.2.

## The class

```gdscript
var fs := ClassDB.instantiate("FleetSim")       # (by name: the game runs without the extension)
fs.set_spec(Trainer.spec_data(Cars.spec("dune"))) # the car every agent drives (any car of sim/cars.gd)
fs.set_rules(trainer.rules_data())               # RULES + walls_crash, laps
fs.set_track(Trainer.track_data(track, laps, spec)) # geometry, wall grid, gates, heading tables, that car's speed plan
fs.set_networks(sizes, population.all_params(), population.size())
fs.set_threads(4)
fs.begin_run()
while not fs.is_run_over():
    fs.step(600, 1.0 / 60.0)                     # returns the steps done (stops at the run's end)
fs.get_fitness(); fs.get_reasons(); fs.get_deaths(); fs.get_best_lap(); fs.get_best_finish()
fs.get_any_gate()                                # an agent passed a gate this run (the best-times entry)
fs.get_view_states()                             # every car's pose and effect fields (view_stride() each)
fs.get_inputs(k); fs.get_rays(k); fs.get_acts(k); fs.get_car_state(k)
fs.get_spec(); fs.version()                      # the spec as set (tests), "trackrush-native 11"
fs.debug_drive(start_idx, tape, 1.0 / 60.0, from) # one car driven by a control tape (tests): its states
```

The car is data: `set_spec` takes every field of `CarSpec` (`Trainer.spec_data`: the numbers,
the gears and the torque curve), so a car added to `sim/cars.gd` trains natively without a
change here. The sensors scale the speed input and the corner speeds by the spec's
`max_speed` (version 2; version 1 took one `speed_scale` for every car in `set_rules`), as
`ai/sensors.gd` does. `tests/test_ai.gd` compares `get_spec()` with every car's spec and
runs every car in lockstep against the GDScript simulation.

Road surfaces (version 3, v6.3.0): the spec carries the car's grip share on every surface
(`surfGrip`, from `CarSpec.surface_grip`), and `set_track` takes the track's blend weights
(`surf_w`, `surf_n` a sample, empty for an all-asphalt track) and the surface table's physics
columns (`surf_roll`, `surf_stiff`, `surf_esc` from `sim/surfaces.gd`), so a new surface needs
no change here. `car_step` mixes them per axle exactly as `sim/car.gd` does, and skips all of it
on asphalt (a track without surfaces runs the version 2 physics bit for bit). The network's
inputs are unchanged (the AI does not see the surface). `debug_drive(start_idx, tape, dt)`
drives one car from a sample of the track with a tape of controls (4 numbers a step: steer,
throttle, handbrake, nitro) and returns 14 numbers a step (x, y, z, yaw, vx, vz, speed, yaw
rate, progress, slip; version 10: lat, vy, put_backs, wall_hits), from a place of your own with
`from` = [x, z, yaw, vx, vz, idx]; `tests/test_ai.gd` compares that with `sim/car.gd` for every car on the
dirt and snow tracks, bit for bit.

Version 8 (v7.5.0): `set_rules`' `speed_cap` holds every car to a speed (m/s, none by default:
`Sensors.govern`, the AI opponents' levels). Walls cost points (`wall_second` and `wall_hit`, see
`Trainer.wall_seconds`; both 0 when walls end a run), so an agent keeps the speed walls took from it
(`wall_speed`); and the network has a 20th input, the braking margin, from `set_track`'s `speed_plan`
(`Sensors.speed_plan` of the trained car: one speed a sample; without one the input stays 0).

Version 10 (v8.2.0): the open land beside the road. `set_track` takes `runoff`, the barriers
(`fenced`, `fence_near` and their wall grid `fence_*`, laid out like `grid_*`) and the land (`land_*`: the
heights as one packed array, shared by all cars, never copied; the solids and their hash grid), as
`Trainer.track_data` hands them over; without them a track with open edges has flat ground and no barriers.
An agent has the race's clock for being off the road (`off_cost` a second, `RaceState`), and a new reason,
"off the road" (8): walls "crash" ends a run at a tree or at being put back too.

Version 11 (v8.4.0): the run-off of a real circuit. `set_track` takes `edge_*` (kerb widths, the two kinds of ground
beside them and where the first ends, 2 numbers a sample), `wall_at` and `wall_from` (how far beyond the road's edge the
barriers stand) and `kind_*` (the numbers of `TrackEdges.DEFS`): `Car._edge_mix` and what `Car._open_walls` and
`Car._beside_the_road` do on a track with `edges`. Without them nothing changes.

`ai/trainer.gd` does all of this; the game never calls FleetSim directly. Threads: the steps
of a call run in chunks of 60, each thread stepping every T-th car; the run's shared numbers
(first finish, best times, deaths) are merged after each chunk. The rules make that
invisible (a car is cut off at least 5 s after the first finish), so every thread count
gives the same results. Below 400 car steps per chunk it stays on one thread.
