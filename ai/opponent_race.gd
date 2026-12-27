class_name OpponentRace
extends RefCounted
## opponent_race.gd: one AI opponent's whole race, run without the game (v6.5.0).
## ------------------------------------------------------------------
## Exactly what the game does with the AI car next to you in Race the AI (modes/play_mode.gd,
## its AI ghost): the AI's car (v6.25: Opponents.spec, the car with the AI's upgrades), a standing start at GO, 60 Hz steps of the network driver (ai/sensors.gd
## AIDriver, with the level's speed cap), car.step, race.update; the opponent never collides with
## you and is never put out by a wall (v7.5.0: it learned to stay off them), and when it makes no
## progress for PlayMode.STUCK_TIME seconds it is put back at its last checkpoint, standing. On a track
## without barriers (v6.27) each cone it knocks over adds Cones.PENALTY s; its cones are its own (the
## game's AI ghost has its own set too, so its race stays the one measured here). No
## nitro (v6.15): an empty tank and no refills, as in every race against the AI (the shipped
## networks have no nitro anyway: their nitro output is widened in as 0, ai/sensors.gd).
## The opponent's race does not depend on yours, and the physics is deterministic, so its finish
## time is known before the race: tools/opponents.gd measures every level on every track with
## every car this way and stores the times in data/opponents/<car>.json (sim/opponents.gd), and
## tests/test_ai.gd re-runs some of them.
##
##   OpponentRace.run(net, track, car_id, cap = INF, max_time = MAX_TIME, trace = false)
##     -> {finished, time (INF when not finished), steps, respawns, wall_steps, wall_speed (m/s walls
##         took), top (m/s), cones, speeds (PackedFloat32Array, one per step, only with trace)}
## (`net` is driven as it is: give each thread its own copy, NeuralNetwork.clone().)

const PlayMode := preload("res://modes/play_mode.gd")
const STEP: float = 1.0 / 60.0
## A race that has not finished after this long (s) is given up.
const MAX_TIME: float = 1500.0


static func run(net: NeuralNetwork, track: BuiltTrack, car_id: String, cap: float = INF, max_time: float = MAX_TIME,
		trace: bool = false) -> Dictionary:
	var car := Car.new(track, track.start_idx, Opponents.spec(car_id))
	car.nitro = 0.0 # (v6.15: no nitro in races against the AI, as in the game)
	var race := RaceState.new(track)
	var driver := Sensors.AIDriver.new(net, cap)
	driver.refill = false
	var watch: Dictionary = PlayMode._new_watch(car, 0.0)
	var respawns: int = 0
	var wall_steps: int = 0
	var wall_speed: float = 0.0
	var top: float = 0.0
	var speeds := PackedFloat32Array()
	var limit: int = int(max_time / STEP)
	var steps: int = 0
	var cones: Cones = Cones.new(track) if track.open_edges else null
	while not race.finished and steps < limit:
		var c: Car.Controls = driver.drive(track, car, race)
		car.step(track, c, STEP)
		if cones != null:
			for k in cones.hit(car):
				race.penalize(Cones.PENALTY)
		race.update(car, STEP)
		steps += 1
		if car.hit_wall:
			wall_steps += 1
			wall_speed += car.wall_impact
		if car.speed > top:
			top = car.speed
		if trace:
			speeds.append(car.speed)
		if not race.finished and PlayMode.is_stuck(watch, car, race):
			PlayMode.respawn_car(car, race, track, false)
			watch = PlayMode._new_watch(car, race.time)
			respawns += 1
	var out: Dictionary = {finished = race.finished, time = race.finish_time, steps = steps, respawns = respawns,
		wall_steps = wall_steps, wall_speed = wall_speed, top = top, cones = race.penalties}
	if trace:
		out.speeds = speeds
	return out


## The finish time a speed cap of `cap` would give, estimated from an uncapped run's speed trace
## (`speeds`, one per step): every step covers its distance at min(speed, cap) instead. It
## ignores the time to get back up to speed, so it is a little optimistic; tools/opponents.gd
## starts its search for a level's cap from it.
static func estimate(speeds: PackedFloat32Array, cap: float) -> float:
	var t: float = 0.0
	for v: float in speeds:
		t += STEP * (v / cap if v > cap else 1.0)
	return t
