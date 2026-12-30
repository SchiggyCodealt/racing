extends RefCounted
## ui_fixture.gd
## ------------------------------------------------------------------
## Fixture data for the interface previews and tests: a save file, and the states the race modes hand to
## the race display, the pause page and the results (Night Highway with the Racer), with the cases that
## need the most room (long names, 12-minute times, seven-digit points, everything at once).


## The save data of the approved menu shot: best times on six tracks (medals follow), a best
## score and a ghost on Night Highway, a trained AI network.
static func save_data_v5() -> void:
	UiData.reset()
	UiData.store.records = {
		"rookie-oval|racer": {"time": 143.6}, "hairpin-valley|racer": {"time": 239.95}, "ramp-rally|racer": {"time": 189.45},
		"night-highway|racer": {"time": 215.05}, "lighthouse-bay|racer": {"time": 182.167}, "seaside-stunts|racer": {"time": 75.583},
	}
	UiData.store.scores = {"night-highway|racer": 66000}
	UiData.store.ghosts = {"night-highway|racer": true}
	UiData.store.settings = {"car": "racer", "ghost": true}
	UiData.store.network = {"generation": 60, "fitness": 1417, "sizes": [20, 16, 8, 3],
		"trained_on": ["rookie-oval", "hairpin-valley", "mountain-pass"], "walls": "crash", "best_times": {}}


## Stress save data: 12-minute times, a ten-million score, an AI best lap and a long AI status.
static func save_data_stress() -> void:
	save_data_v5()
	for i in UiData.track_count():
		UiData.store.records["%s|racer" % UiData.track_id(i)] = {"time": 754.321 + i}
	UiData.store.scores["night-highway|racer"] = 9876543
	UiData.store.network.best_times = {"night-highway": {"lap": 612.345, "finish": 1834.5}}
	UiData.store.network.trained_on = ["rookie-oval", "hairpin-valley", "ramp-rally", "banked-speedway", "technical-trial",
		"grand-marathon", "coastal-gp", "mountain-pass", "canyon-run", "night-highway", "lighthouse-bay", "seaside-stunts"]
	UiData.store.network.sizes = [20, 32, 32, 16, 8, 3]
	UiData.store.network.generation = 12345


## The rev limits of a car (the fixture's car data).
static func spec(car: String = "racer") -> Dictionary:
	return UiData.car_info(car).rev


## The race display (ui/race/race_hud.gd) in lap 1 of 3: nitro burning, a x5 combo, the gold time to beat.
static func hud_drive() -> Dictionary:
	return {
		"time": 57.533, "lap": 1, "laps": 3, "sprint": false, "speed": 154.2 / 3.6,
		"gear": 4, "rpm": 7600.0, "spec": spec(), "nitro": 0.62, "boosting": true,
		"score": {"total": 10000, "mult": 5, "live": null}, "best": 215.05,
		"medal": {"medal": "gold", "time": 208.0}, "finished": false,
	}


## The six drivers of a grid race as the race hands them over (FieldRace.board / results).
const DRIVERS := [["Ada Brandt", "BRA", "Kestrel", "#eef0f2"], ["Rico Vance", "VAN", "Thunder", "#2b2e36"], ["You", "YOU", "Racer", "#d7263d"],
	["Juno Park", "PAR", "Drifter", "#d63af9"], ["Sol Reyes", "REY", "Dune", "#c8a96a"], ["Mila Achterberg", "ACH", "Le Mans Prototype", "#6f4cff"],
	["Otto Lind", "LIN", "Quadra", "#c1121f"], ["Ines Duarte", "DUA", "Apex", "#00a6a6"], ["Lena Fox", "FOX", "Drifter", "#d2691e"], ["Nils Haugen", "HAU", "Kestrel", "#1d4ed8"]]


## The race display in a grid race of `n` cars, you third.
static func hud_grid(n: int = 6) -> Dictionary:
	var gaps := [0.0, 2.56, 3.41, 4.65, 15.91, 17.41, 18.51, 23.41, 34.81, 0.0]
	var rows: Array = []
	for k in n:
		rows.append({"i": k, "code": DRIVERS[k][1], "name": DRIVERS[k][0], "color": Color(String(DRIVERS[k][3])), "gap": gaps[k], "me": k == 2, "finished": false, "dnf": k == n - 1})
	var s := hud_drive()
	s.merge({"nitro": null, "nitro_off": true, "boosting": false,
		"field": {"pos": 3, "of": n, "rows": rows, "ahead": {"code": "VAN", "gap": 0.85}, "behind": {"code": "PAR", "gap": 1.24}}}, true)
	return s


## The race display with everything it can show at once at its widest: a twelve-minute time, ten cars,
## seven-digit points, worn tyres, four popups and a long note.
static func hud_stress() -> Dictionary:
	var s := hud_grid(10)
	s.merge({"time": 754.321, "lap": 38, "laps": 40, "speed": 388.0 / 3.6, "gear": -1, "rpm": 7900.0,
		"long": {"last": 754.321, "best": 721.999}, "tyres": {"name": "Medium", "grip": 0.81},
		"score": {"total": 9876543, "mult": 5, "live": {"kind": "wall", "time": 0.6, "points": -1350}},
		"note": "Top 10: 3 laps, 9 sector times, +151 points"}, true)
	return s


## The minimap's part of a state (sim/sectors.gd): the first sector done, a new record; the second being driven.
static func map_state(tr: BuiltTrack) -> Dictionary:
	return {"sector": 1, "cells": [{"time": 24.512, "state": "best"}, {"state": "now"}, {"state": "next"}], "records": [24.512, 20.0, null],
		"cars": [{"x": tr.px[0], "z": tr.pz[0], "me": true}, {"x": tr.px[50], "z": tr.pz[50], "color": Color.RED}]}


# ---------------------------------------------------------------- the pause and the results (ui/race/)

## The buttons of a race's results, the first one yellow.
static func buttons(ids: Array = ["next", "retry", "garage", "menu"]) -> Array:
	const ALL := {"next": ["Next track", ["KeyN", "PadX"]], "retry": ["Retry", ["KeyR", "PadBack"]], "garage": ["Garage", ["KeyU", "PadY"]],
		"menu": ["Menu", ["Escape", "PadB"]], "standings": ["Standings", ["Escape", "PadB"]], "cups": ["Cups", []], "race": ["Race it", ["KeyN", "PadX"]]}
	var out: Array = []
	for id: String in ids:
		var d := {"id": id, "text": ALL[id][0], "codes": ALL[id][1]}
		if out.is_empty():
			d.also = d.codes
			d.codes = ["Enter", "PadA"]
		out.append(d)
	return out


static func pause() -> Dictionary:
	return {"number": "10", "text": "Night Highway · Against the Pro AI · Racer", "rows": [
			{"id": "resume", "text": "Resume", "codes": ["Escape", "PadB"], "hint": "Go on where you stopped."},
			{"id": "restart", "text": "Restart", "codes": ["KeyR", "PadBack"], "hint": "The race starts again from the grid: you lose the 14 laps you have done."},
			{"id": "respawn", "text": "Last checkpoint", "codes": [], "hint": "Back on the road at the last checkpoint, the clock runs on."},
			{"id": "settings", "text": "Settings", "codes": ["KeyO"], "hint": "Picture, sound, keys. A change counts at once."},
			{"id": "menu", "text": "Quit to the menu", "codes": [], "hint": "This run doesn't count."}],
		"facts": [{"head": true, "text": "This race"}, {"text": "Place", "value": "3rd of 6"}, {"text": "Lap", "value": "1 of 3"}, {"text": "Time", "value": "0:57.533"},
			{"text": "Your best", "value": "3:35.050"}, {"text": "Gold medal", "dot": "gold", "value": "3:28.000"}]}


## A time trial: silver, 6.917 s off the best, a 40,940 score.
static func results() -> Dictionary:
	return {
		"number": "10", "text": "Night Highway · Time trial · Racer", "buttons": buttons(), "time": 221.967, "ai": false, "car": "Racer",
		"medal": {"got": "silver", "new": false}, "best": {"car": "Racer", "time": 215.05}, "next": {"medal": "gold", "time": 208.0},
		"score": {"total": 40940, "new_best": false, "prev": 66000, "nitro_earned": 2.5, "nitro_lost": 0.0,
			"rows": [
				{"label": "Clean checkpoints", "note": "22 of 24 · best x5", "points": 40000},
				{"label": "Clean laps", "note": "1 of 3", "points": 2000},
				{"label": "Walls", "note": "1 contact", "points": -560},
				{"label": "Respawns", "note": "1", "points": -500},
			]},
		"laps": [75.817, 73.117, 73.033], "sectors": [PackedFloat64Array([26.1, 25.017, 24.7]), PackedFloat64Array([24.5, 24.617, 24.0]), PackedFloat64Array([24.4, 24.6, 24.033])],
		"sector_records": [], "payout": {"items": [], "money": 0, "points": 0, "money_total": 100, "points_total": 5, "repeat": ["bronze", "silver"], "medal": "silver", "level": "", "won": false},
	}


## A duel won against the Pro AI with a new best and a new medal (track 10, rewards x1.9; its bronze paid
## before), every kind of points, money for the time under the author's and places in the top 10s; and the
## next track opened.
static func results_won() -> Dictionary:
	var s := results()
	s.merge({"text": "Night Highway · Against the Pro AI · Racer", "time": 207.433, "duel": {"won": true, "name": "the Pro AI", "by": 12.567},
		"medal": {"got": "gold", "new": true}, "record": {"prev": 215.05}, "next": {"medal": "author", "time": 195.45},
		"unlocked": {"id": "lighthouse-bay", "name": "Lighthouse Bay", "number": "11", "medal": "bronze", "from": "Night Highway"},
		"sector_records": [0, 2],
		"score": {"total": 73120, "new_best": true, "prev": 66000, "nitro_earned": 1.0, "nitro_lost": 0.6,
			"rows": [
				{"label": "Clean checkpoints", "note": "24 of 24 · best x5", "points": 52500},
				{"label": "Drifts", "note": "6 · best 1,240", "points": 4310},
				{"label": "Air", "note": "2 · longest 1.6 s", "points": 1550},
				{"label": "Close calls", "note": "3", "points": 750},
				{"label": "Clean laps", "note": "3 of 3", "points": 6000},
				{"label": "Clean run", "note": "", "points": 5000},
				{"label": "Walls", "note": "2 contacts", "points": -490},
				{"label": "Respawns", "note": "0", "points": 0},
			]},
		"laps": [70.317, 68.6, 68.516]}, true)
	s.erase("best")
	var pay: Dictionary = Economy.payout("night-highway", "gold", "pro", PackedStringArray(["bronze"]), "", 0, 4321, 73120)
	(pay.items as Array).append({"id": "top-laps", "kind": "top", "money": 0, "points": 43, "places": [1, 4], "label": "Top 10 laps: 1st, 4th"})
	(pay.items as Array).append({"id": "top-s1", "kind": "top", "money": 0, "points": 18, "places": [2], "label": "Top 10 S1: 2nd"})
	pay.points = int(pay.points) + 61
	pay.merge({"money_total": 24350, "points_total": 862, "medal": "gold", "level": "pro", "won": true}, true)
	s.payout = pay
	return s


## The order of a grid race of `n` cars, you in place `place`; the cars from place `out` on still race.
static func field_rows(n: int, place: int, out: int = 99) -> Array:
	var names: Array = DRIVERS.slice(0, n)
	var me: Array = names[2]
	names.remove_at(2)
	names.insert(place - 1, me)
	var res: Array = []
	for k in n:
		var tm: float = 150.2 + 1.25 * k + 0.31 * k * k if k + 1 < out else INF
		res.append({"place": k + 1, "i": k, "name": names[k][0], "code": names[k][1], "car": names[k][2], "color": Color(String(names[k][3])), "time": tm, "gap": tm - 150.2,
			"me": names[k][1] == "YOU", "dnf": k == n - 1 and out <= n})
	return res


## A grid race: second of six, the last ones still on the track (one of them out).
static func results_grid() -> Dictionary:
	var s := results()
	s.merge({"text": "Night Highway · Pro grid · Racer", "podium": true, "time": 151.45, "medal": {"got": "author", "new": true}, "record": {"prev": null}, "all_medals": true,
		"field": {"place": 2, "of": 6, "level": "Pro", "rows": field_rows(6, 2, 4)}}, true)
	for k: String in ["best", "next"]:
		s.erase(k)
	var pay: Dictionary = Economy.payout("night-highway", "author", "", PackedStringArray([]), "pro", 2, 0, 40940)
	pay.merge({"money_total": 24350, "points_total": 862, "medal": "author", "level": "", "won": false, "field": "pro"}, true)
	s.payout = pay
	return s


## A race of a cup with everything there is to say about it.
static func results_cup_race() -> Dictionary:
	var s := results_grid()
	s.merge({"text": "Dirt and Snow Cup, race 2 of 4 · Night Highway · Pro grid · Racer", "buttons": buttons(["standings"]), "penalty": 13.04, "sector_records": [0, 1, 2],
		"unlocked": {"name": "Lighthouse Bay"}, "ghost_note": "Its ghost could not be saved."}, true)
	s.field.cup = {"name": "Dirt and Snow Cup", "race": 2, "of": 4, "points": 8}
	s.field.rows[1].pen = 13.04
	s.field.rows[3].pen = 0.72
	return s


## Twenty laps against nine others.
static func results_endurance() -> Dictionary:
	var s := results_grid()
	s.merge({"text": "Le Mans · Elite grid, 20 laps · Le Mans Prototype", "time": 1754.321,
		"field": {"place": 9, "of": 10, "level": "Elite", "laps": 20, "rows": field_rows(10, 9)}}, true)
	for k: String in ["medal", "record", "all_medals"]:
		s.erase(k)
	(s.field.rows as Array)[7].down = 2
	s.laps = []
	s.sectors = []
	for k in 20:
		s.laps.append(75.0 + 0.7 * ((k * 7) % 20))
		s.sectors.append(PackedFloat64Array([25.0, 25.0, 25.0 + 0.7 * ((k * 7) % 20)]))
	return s


## The trophy moment after a cup's last race, you in place `place` of six.
static func results_trophy(place: int = 2) -> Dictionary:
	var s := results_grid()
	var rows: Array = []
	for r: Dictionary in field_rows(6, place):
		rows.append({"pos": r.place, "name": r.name, "color": r.color, "places": [r.place, r.place, (7 - int(r.place)), 0], "points": 40 - 6 * int(r.place), "me": r.me})
	return {"number": "4", "text": "Dirt and Snow Cup · Pro drivers · Racer", "podium": true, "buttons": buttons(["cups", "menu"]), "field": s.field, "payout": s.payout,
		"cup_final": {"name": "Dirt and Snow Cup", "place": place, "of": 6, "level": "Pro", "trophy": Cups.trophy(place), "rows": rows,
			"races": ["Canyon Run", "Forest Rally", "Northern Lights", "Summit Rush"]}}


## Twelve-minute times, seven-digit points and no medal, lost against an AI.
static func results_stress() -> Dictionary:
	var s := results_won()
	s.merge({"text": "Night Highway Extended Grand Prix Circuit · Against the Amateur AI · Le Mans Prototype", "time": 754.321, "car": "Le Mans Prototype", "duel": {"won": false, "name": "the Amateur AI", "by": 121.303},
		"medal": {"got": "", "bronze": 293.0}, "best": {"car": "Le Mans Prototype", "time": 721.999}, "next": {}, "penalty": 63.0, "sector_records": [0, 1, 2],
		"ghost_note": "Its ghost could not be saved.", "laps": [251.111, 250.005, 253.205]}, true)
	s.erase("record")
	s.score.merge({"total": 1234567, "new_best": false, "prev": 9876543, "nitro_earned": 12.4, "nitro_lost": 10.6}, true)
	s.score.rows[0].points = 1180000
	s.score.rows[0].note = "240 of 240 · best x5"
	return s


## The end of Watch the AI.
static func results_watch() -> Dictionary:
	var s := results()
	s.merge({"text": "Night Highway · Watching the Elite AI · Racer", "ai": true, "time": 219.4, "buttons": buttons(["race", "retry", "menu"])}, true)
	for k: String in ["score", "payout", "next"]:
		s.erase(k)
	return s


## An AI in training on its page: "first" (its first rounds on one track), "usual" (three tracks), "above" (the
## same from above), "most" (a five-digit generation on every track, with the longest names, words and numbers)
## and "max" (that at Max: no cars are drawn).
static func training(p: TrainRunPage, state: String) -> void:
	var first := state == "first"
	var most := state == "most" or state == "max"
	var ids := Tracks.ids()
	var on: Array = ids if most else (["monaco"] if first else ["night-highway", "lighthouse-bay", "seaside-stunts"])
	var at := ids.find(on[0])
	var locked := ""
	for id: String in ids:
		if most and Unlocks.previous(id) != "":
			var s := "%s is still locked: win %s or better on %s to race there." % [Tracks.def(id).name, Unlocks.MEDAL, Tracks.def(Unlocks.previous(id)).name]
			if s.length() > locked.length():
				locked = s
				at = ids.find(id)
	var words := PackedStringArray([UiData.track_info(at).name, "Le Mans Prototype" if most else "Racer"])
	if on.size() > 1:
		words.append("track %d of %d" % [on.find(ids[at]) + 1, on.size()])
	p.set_track(ids[at], UiFormat.track_number(at), " · ".join(words))
	var times: Array = []
	for i in on.size():
		times.append({"name": Tracks.def(on[i]).name, "time": null if first else (754.321 if most else 178.123) + i, "lap": 612.345 if most else null})
	var cars := 400 if most else 80
	p.set_round({"generation": 0 if first else (12344 if most else 60), "size": cars, "alive": 71 if first else (12 if most else 34), "sim_time": 12.4 if first else (754.321 if most else 48.2),
		"deaths": {"stalled": 9} if first else ({"finished": 101, "backwards": 143, "cut off": 144} if most else {"finished": 3, "stalled": 20, "backwards": 9, "wall": 14}),
		"wall_cars": 399 if most else 21, "best_fitness": null if first else (98765.4 if most else 1417.0)}, most, false, times)
	p.set_shown({"index": 399 if most else 11, "clicked": most, "alive": not most, "death_reason": "cut off", "speed": 412.0 / 3.6 if most else 154.2 / 3.6})
	p.draw_net(network())
	var history: Array = []
	for k in 0 if first else (300 if most else 60):
		var best := (98765.4 if most else 1417.0) * (1.0 - exp(-k / 14.0)) * (0.94 + 0.06 * sin(k * 1.7))
		history.append({"gen": k + (12044 if most else 0), "best": best, "avg": best * (0.42 + 0.1 * sin(k * 0.6))})
		if state == "tune": # (v7.6.0: changes that follow progress, tuned in round 31)
			history[-1].rate = 0.1 * pow(0.97, k) + (0.03 if k > 40 else 0.0)
			if k == 30:
				history[-1].changed = {"mutation_size": [0.5, 0.8]}
	p.set_history(history, state == "tune")
	p.tune_box.visible = state == "tune"
	p.set_tune({"mutation_rate": 0.1, "mutation_size": 0.8, "elite_share": 0.05, "fresh_share": 0.03, "crossover": 0.7, "stop_after": 0, "stop_stale": 40, "cooling": true})
	p.sync("max" if state == "max" else "1", false, "overview" if state == "above" else "chase")
	p.rest(state == "max", 1234, true)
	p.set_race(locked)
	p.set_note(locked if most else ("Most get stuck at first. Max gets them through the first rounds quickly." if first else "New best: 1,417. Saved."),
		UiStyle.BAD if most else (UiStyle.TEXT_2 if first else UiStyle.GOOD))
	p.set_dots(PackedVector2Array())
	if state == "above":
		_from_above(p, Tracks.build(ids[at]))


## The crowd on `tr` seen from above, as modes/train_mode.gd hands it over.
static func _from_above(p: TrainRunPage, tr: BuiltTrack) -> void:
	var view := p.view_rect(true)
	var box := Rect2(Vector2(tr.px[0], tr.pz[0]), Vector2.ZERO)
	for i in tr.count:
		box = box.expand(Vector2(tr.px[i], tr.pz[i]))
	var k := minf(view.size.x / box.size.x, view.size.y / box.size.y) * 0.85
	var spot := func(i: int) -> Vector2: return view.get_center() + (Vector2(tr.px[i], tr.pz[i]) - box.get_center()) * k
	var line := PackedVector2Array()
	for i in range(0, tr.count, 4):
		line.append(spot.call(i))
	p.dots.line = line
	var at := PackedVector2Array()
	var out := PackedByteArray()
	for i in 80:
		at.append(spot.call(int(tr.count * (0.03 + 0.4 * fposmod(i * 0.618, 1.0)))))
		out.append(1 if i % 80 >= 34 else 0)
	p.set_dots(at, out, 11)


## A network to draw in the Watch-AI panel: 20-16-8-3 with seeded weights and activations.
static func network() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var sizes := [20, 16, 8, 3]
	var weights: Array = []
	var acts: Array = []
	for l in sizes.size():
		var a := PackedFloat64Array()
		for i in sizes[l]:
			a.append(rng.randf_range(-1.0, 1.0))
		acts.append(a)
		if l < sizes.size() - 1:
			var w := PackedFloat64Array()
			for k in sizes[l] * sizes[l + 1]:
				w.append(rng.randfn(0.0, 0.9))
			weights.append(w)
	return {"sizes": sizes, "weights": weights, "acts": acts}


## Score events as score.js emits them.
static func pops() -> Array:
	return [
		{"kind": "checkpoints", "text": "Clean checkpoint", "points": 2500, "mult": 5},
		{"kind": "drift", "text": "Drift", "points": 820, "mult": 1},
		{"kind": "lap", "text": "Clean lap", "points": 2000, "mult": 1},
		{"kind": "wall", "text": "Wall", "points": -200, "mult": 1, "combo_lost": true},
	]


## A fake menu input: queue presses with press(); pad_active as given.
class FakeInput:
	extends RefCounted
	var pressed := {}
	var pad_active := false
	func press(code: String) -> void:
		pressed[code] = true
	func consume(codes: Array) -> bool:
		for c in codes:
			if pressed.has(c):
				pressed.erase(c)
				return true
		return false
	func nav_dir() -> String:
		for d in ["up", "down", "left", "right"]:
			if consume(["Nav" + d.capitalize()]):
				return d
		return ""
	func clear_pressed() -> void:
		pressed.clear()


# ---------------------------------------------------------------- what fits (tests/test_race_ui.gd, ui_preview.gd)

## "" when the visible ones of `list` are inside `room` and apart from each other, else what is wrong.
static func apart(room: Rect2, list: Array) -> String:
	var seen: Array = []
	for c: Control in list:
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0:
			continue
		var r := c.get_global_rect()
		if c is RaceClock: # (its box is as wide as a note may get)
			var w := clock_width(c)
			r = r.grow_individual((w - r.size.x) * 0.5, 0.0, (w - r.size.x) * 0.5, 0.0)
		if not room.grow(0.6).encloses(r):
			return "%s sticks out: %s of %s" % [c.get_class() if c.name == "" else str(c.name), r, room]
		for o: Array in seen:
			if (o[1] as Rect2).grow(-0.6).intersects(r.grow(-0.6)):
				return "%s over %s (%s, %s)" % [c.name, o[0], r, o[1]]
		seen.append([str(c.name), r])
	return ""


## How wide the race display's clock is with what it says now.
static func clock_width(c: RaceClock) -> float:
	return maxf(RaceClock.LEAST_W, UiStyle.text_width(c.lines[2], "text", 16) + 28.0 if c.lines[2] != "" else 0.0)


static func hud_fits(hud: RaceHud) -> String:
	return apart(Rect2(Vector2.ZERO, hud.size), [hud.tower, hud.clock, hud.goals, hud.minimap, hud.speedo, hud.start_card.get("_box"), hud.watch_panel])


static func pause_fits(p: PausePage, room: Rect2) -> String:
	return apart(room, [p.stamp, p.list, p.hint_l, p.facts, p.facts.get_parent().get_child(1)])


static func results_fit(p: ResultsPage, room: Rect2) -> String:
	var w := apart(room, [p.stamp, p.big, p.text_l, p.get("_right")] + p.buttons.values())
	if w == "" and big_width(p.big) > p.big.size.x:
		w = "the headline is %d wide, its room %d" % [roundi(big_width(p.big)), roundi(p.big.size.x)]
	if w == "" and p.text_l.get_content_height() + p.text_l.global_position.y > (p.buttons.values()[0] as Control).global_position.y:
		w = "the words reach the buttons"
	return w


static func training_fits(p: TrainRunPage, room: Rect2) -> String:
	var w := apart(room, [p.stamp, p.note_box, p.table, p.car_box, p.chart_box, p.bar])
	if w == "" and p.gen_l.global_position.x + UiStyle.text_width(p.gen_l.text.to_upper(), "display_bold", 72, 0.0, true) > p.car_box.global_position.x - 10.0:
		w = "the generation reaches the car's panel"
	if w == "" and p.car_box.size.x > TrainRunPage.RIGHT_W + 0.5:
		w = "the car's panel is %d wide: its line is too long" % roundi(p.car_box.size.x)
	if w == "" and p.bar.get_combined_minimum_size().x > room.size.x - 2.0 * UiStyle.EDGE:
		w = "the bar needs %d" % roundi(p.bar.get_combined_minimum_size().x)
	if w == "" and p.tune_box.visible:
		w = apart(room, [p.tune_box, p.table, p.car_box, p.chart_box, p.bar])
		if w == "" and not p.view_rect().grow(1.0).encloses(p.tune_box.get_global_rect()):
			w = "the Tune panel leaves the cars' part"
	if w == "" and p.view_rect().size.x < 440.0:
		w = "only %d are left for the cars" % roundi(p.view_rect().size.x)
	return w


## How wide what the results' headline draws is, from its left edge.
static func big_width(b: ResultsPage.Big) -> float:
	var fs := b.head_size()
	var one := UiStyle.text_width(b.head.to_upper(), "display_bold", fs) + (ResultsPage.Big.SIZE * 0.95 if b.trophy != "" else 0.0) + (18.0 + UiStyle.text_width(b.aside, "display", 26) if b.aside != "" else 0.0)
	var two := (UiStyle.text_width(b.time, "display_bold", 44, 0.0, true) + 26.0 if b.time != "" else 0.0) + (45.0 if b.medal != "" else 0.0) + \
		(UiStyle.text_width(b.words.to_upper(), "display_bold", 38) + 18.0 if b.words != "" else 0.0) + (UiStyle.text_width(b.tag.to_upper(), "display_bold", 18, 0.04) + 22.0 if b.tag != "" else 0.0)
	return maxf(one, two)
