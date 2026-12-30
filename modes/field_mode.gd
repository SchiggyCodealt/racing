extends "res://modes/play_mode.gd"
## field_mode.gd (v6.13.0): a grid race: you against five AI drivers on a starting grid, with solid
## cars, positions, a podium and pay by finishing place.
## ------------------------------------------------------------------
## The play mode (modes/play_mode.gd) with a field (sim/field_race.gd) instead of one see-through car:
## the AI drivers of sim/field.gd's lineup for the track and the AI level, each the shipped AI
## opponent network of its car with its own speed cap, in its own colours, solid (sim/car_contact.gd).
## You start last on the grid, on the usual start spot, so the run counts as in a time trial: the record,
## its ghost, the medal and the track it opens (the best-run ghost doesn't race along here).
##
## Every step after GO the whole field steps (FieldRace.step: your controls, the AI's, the contacts,
## the races); the race display shows your place (P3), the standings with the gaps, and the gaps to the
## cars ahead and behind. Mud and snow reach your screen from any car close ahead. The five AI engines
## are heard from where they are, but only the VOICES nearest at once (the others are paused: the
## synthesis costs script time).
##
## At your finish your place is known (whoever is still racing is behind you). PODIUM_AT s later (or at once
## on Enter) the podium on the start straight comes into the picture (world/podium.gd: the top three, with a
## slow camera move) and over it the results: your place, the order with the gaps as they come in, and the
## pay (the medal as in a time trial, plus the place rewards of sim/economy.gd for this AI level, each place
## once per track and car). The AI still racing finish within a few frames (FAST_USEC of extra steps a frame,
## hidden).
##
## opts (setup): {track, field: the level id, lineup: Field.lineup(...), nets: one network per AI
## driver (AiLink.clone_net), car (default the picked car), return_to}.
##
## v6.14.0, a race of a championship (opts.cup: the CupRun, sim/cup_run.gd; opts.player_slot: your grid
## slot by the standings, still on the usual start spot; return_to: the standings): the same race, but it can
## only be started again before the finish; the results' button takes them to the cup (the
## cars still racing are classified in the order they are running) and goes to the standings. After the
## last race comes the trophy moment instead: the cup's top three
## on the podium with their trophies (world/trophy.gd: gold, silver, bronze), and the results show
## the final standings and the pay of the race and the cup (GameApp.cup_result); then the cups, or the menu.

## v6.33.0, an endurance race (opts.laps: 10, 20, 30 or 40 on a circuit; lineup: Field.ENDURANCE_AI
## drivers, ten cars with you): the same race over that many laps, with the chequered flag rule of
## sim/field_race.gd (when the leader finishes, every other car finishes at the line, a lapped car a lap
## or more short). It doesn't count for records, medals, the ghost or unlocks (PlayMode.counts_for_records):
## the finish pays the endurance place (Economy, kind "endurance") and the score's money, and the laps and
## sectors go in the top 10s. R pauses it with Restart lit instead of starting it again at once: ten laps are
## too many to lose to one key. Nothing is saved mid-race.

const FAST_USEC := 6000       # script time a frame may spend finishing the AI's races after yours (µs)
const PODIUM_AT := 1.8        # s after your finish: the podium and the results
const VOICES := 3             # AI engines heard at once
const VOICE_SWAP := 10.0      # m: a farther car's engine takes over only when it is this much nearer
const BUMP_MIN := 1.5         # m/s: the slowest contact heard

## The field level (an AI level id) and its AI drivers.
var field_level := ""
var lineup: Array = []
var nets: Array = []
var field: FieldRace = null
var ai_models: Array[CarModel] = []
var ai_audio: Array[CarAudio] = []
var podium: Podium = null
var podium_on := false
## The race display's last standings (tests).
var board: Dictionary = {}
## Script time of the AI cars' sound (µs, summed) and frames (the e2e perf check).
var voice_usec := 0
var voice_frames := 0
var _ai_prev: Array = []
var _since_finish := -1.0
var _voiced: Array = []
## (v6.14) A cup race: the cup in progress, your grid slot (-1: last), whether this race's results are in
## the cup, the trophy moment, and the cup's end ({final, place, table, payout} from GameApp.cup_result).
var cup: CupRun = null
var player_slot := -1
var cup_done := false
var trophy_on := false
var cup_end: Dictionary = {}
## (v6.33) An endurance race's laps (0: a usual grid race).
var endurance := 0


func setup(p_app: GameApp, opts: Dictionary) -> void:
	var o := opts.duplicate()
	o.erase("level")
	o.erase("ghost")
	o.driver = "human"
	super.setup(p_app, o)
	name = "FieldMode"
	field_level = str(opts.get("field", "")) if Opponents.rank(str(opts.get("field", ""))) >= 0 else "pro"
	lineup = opts.get("lineup", [])
	nets = opts.get("nets", [])
	uses_pb = false
	nitro_on = false # (v6.15: no nitro in a grid race; FieldRace empties every tank)
	cup = opts.get("cup") if opts.get("cup") is CupRun else null
	player_slot = int(opts.get("player_slot", -1))
	var laps := int(opts.get("laps", 0))
	endurance = laps if Field.ENDURANCE_LAPS.has(laps) and track.closed and cup == null else 0
	if endurance > 0:
		race_laps = endurance
		rec = null # (no ghost is saved from it: no need to record the run)


func _enter_field() -> void:
	for k in lineup.size():
		var e: Dictionary = lineup[k]
		var m := CarModel.new(String(e.car), {"color": Color(String(e.color)), "rival": true})
		m.name = "FieldCar%d" % k
		app.world.add_child(m)
		ai_models.append(m)
		var a := CarAudio.new(app.audio, String(e.car), {"positional": true, "level": 0.5})
		m.add_child(a)
		ai_audio.append(a)
		_ai_prev.append({})
	super.enter()


func exit() -> void:
	for a: CarAudio in ai_audio:
		if is_instance_valid(a):
			a.silence()
	for n: Node in ai_models:
		if is_instance_valid(n):
			n.queue_free()
	if podium != null and is_instance_valid(podium):
		podium.queue_free()
	super.exit()


## "Mountain Pass · Pro grid · Drifter", "... · Pro grid, 20 laps · ...", "Rookie Cup, race 2 of 4 · ...".
func race_text() -> String:
	if cup != null:
		return "%s, race %d of %d · %s" % [Cups.name_of(cup.cup), cup.races_done() + (0 if cup_done else 1), cup.race_count(), super()]
	return super()


func _kind_text() -> String:
	return "%s grid%s" % [Opponents.level_name(field_level), ", %d laps" % endurance if endurance > 0 else ""]


func enter() -> void:
	_enter_field()


## The pause (v6.33: endurance races): the AI's engines go quiet too.
func set_paused(on: bool) -> void:
	if on == paused:
		return
	super(on)
	if on:
		for a: CarAudio in ai_audio:
			a.set_active(false)
	else:
		_voiced = []


## A cup race that is over counts: it can't be driven again.
func _can_restart() -> bool:
	return cup == null or phase != "finished"


func _restart_hint() -> String:
	return restart_words(race.lap_times.size() if endurance > 0 and phase == "race" else 0)


static func restart_words(laps_done: int) -> String:
	if laps_done <= 0:
		return "The race starts again from the grid."
	return "The race starts again from the grid: you lose the %s you have done." % ("lap" if laps_done == 1 else "%d laps" % laps_done)


func _leave_words() -> Array:
	if cup != null:
		return ["Quit to the standings", "The cup waits for you there. This race starts over the next time."]
	return ["Quit to the menu", "This race doesn't count."]


func _facts() -> Array:
	var rows := super()
	if field != null and phase == "race":
		rows.insert(1, {"text": "Place", "value": "%s of %d" % [Field.place_name(field.position(field.player_index)), field.racers.size()]})
	return rows


## The field's drivers and every car on its grid slot (your car on the last one).
func _place_start() -> void:
	var drivers: Array = []
	for k in lineup.size():
		drivers.append(AiLink.driver(nets[k], float(lineup[k].cap), track, Opponents.spec(str(lineup[k].car))))
	field = FieldRace.new(track, lineup, drivers, car, race, {"id": Cups.PLAYER, "name": "You", "code": "YOU",
		"color": Color(str(car_def.get("look", {}).get("color", "#d7263d")))}, player_slot)
	field.endurance = endurance > 0
	_since_finish = -1.0
	board = {}
	_voiced = []
	_podium_off()
	for k in ai_models.size():
		ai_models[k].reset_effects()
		ai_models[k].visible = true
		_ai_prev[k] = {}
		ai_audio[k].reset()


func respawn(standing: bool = false) -> void:
	super.respawn(standing)
	field.respawned(field.player_index)


func _race_step(dt: float) -> void:
	race_step += 1
	var c: Car.Controls = roll_out(car, track, _coast) if phase == "finished" else _drive(dt)
	_stuck_outside(c, dt)
	var events := field.step(dt, c)
	_field_cones()
	for r in field.racers:
		_beside(r.car)
	if car.put_back:
		_was_put_back()
	if phase == "race":
		if score != null:
			_add_score_events(score.update(car, race, dt))
		if rec != null:
			rec.add(race_step, car, race.finished)
		_sector_step() # (v6.26)
		for ev: Dictionary in events:
			_on_gate(ev)
	_bumps()
	# an AI car put back on the road this step is drawn there at once
	for k in lineup.size():
		if field.racers[k].respawn_step == field.steps or field.racers[k].car.put_back:
			_store_pose(_ai_prev[k], field.racers[k].car)
			ai_models[k].reset_effects()


## (v6.27) The cones the field knocked over this step: thrown aside, the player's with a soft knock.
func _field_cones() -> void:
	if field.knocked.is_empty():
		return
	var tn: Object = app.world.track_node
	var mine := false
	for kv: Vector2i in field.knocked:
		var c: Car = field.racers[kv.y].car
		if tn != null:
			tn.call("knock_cone", kv.x, c.vx, c.vz)
		if kv.y == field.player_index:
			mine = true
	if mine:
		_cone_sound()


## The contacts of this step, heard where they happened.
func _bumps() -> void:
	for h: CarContact.Hit in field.hits:
		if h.speed >= BUMP_MIN:
			app.audio.play_at("hit_medium" if h.speed > 6.0 else "hit_light", Vector3(h.x, car.y + 0.5, h.z))


func update(dt: float) -> void:
	if endurance > 0 and phase != "finished" and not app.ui.race.busy and app.input.consume(["restart"]):
		pause("restart")
		app.input.clear_pressed()
	super(dt)
	if app.mode != self or phase != "finished" or field == null or trophy_on:
		return
	_since_finish += minf(dt, 0.1)
	if not podium_on and (_since_finish >= PODIUM_AT or app.ui.race.page() != null):
		if _last_cup_race():
			_trophy_on()
			return
		_podium_on()
	if podium_on:
		# the AI still racing finish, a few steps a frame, out of sight
		var t0 := Time.get_ticks_usec()
		var coast := Car.Controls.new()
		while not field.all_done() and Time.get_ticks_usec() - t0 < FAST_USEC:
			field.step(STEP, roll_out(car, track, coast))
		_fill_podium()
	if not finish_state.is_empty():
		_refresh_results()


## The podium brings the results with it.
func _results_wait() -> float:
	return PODIUM_AT


func _save_prev() -> void:
	super._save_prev()
	if field == null:
		return
	for k in lineup.size():
		_store_pose(_ai_prev[k], field.racers[k].car)


func _render_others(dt: float, alpha: float, _at: Vector3, cam: Vector3) -> void:
	if field == null:
		return
	if podium_on:
		return
	for k in lineup.size():
		var m := ai_models[k]
		m.update(field.racers[k].car, _ai_prev[k] if not (_ai_prev[k] as Dictionary).is_empty() else null, alpha, dt, track)
	_voices(dt, cam)


## The AI engines: only the VOICES nearest the camera are heard (a farther car takes over a voice
## only when it is VOICE_SWAP m nearer than the one it replaces).
func _voices(dt: float, cam: Vector3) -> void:
	var n := lineup.size()
	var dist: Array = []
	for k in n:
		var c: Car = field.racers[k].car
		dist.append(Vector3(c.x, c.y, c.z).distance_to(cam))
	var keep: Array = _voiced.filter(func(k: int) -> bool: return k < n)
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool: return float(dist[a]) < float(dist[b]))
	for k: int in order:
		if keep.has(k):
			continue
		if keep.size() < VOICES:
			keep.append(k)
			continue
		var worst := -1
		for v: int in keep:
			if worst < 0 or float(dist[v]) > float(dist[worst]):
				worst = v
		if float(dist[k]) + VOICE_SWAP < float(dist[worst]):
			keep.erase(worst)
			keep.append(k)
	_voiced = keep
	var t0 := Time.get_ticks_usec()
	for k in n:
		var a := ai_audio[k]
		a.set_active(keep.has(k))
		if a.active:
			a.update(field.racers[k].car, track, dt)
	voice_usec += Time.get_ticks_usec() - t0
	voice_frames += 1


func _grime_ahead(seen: CarEffects.Pose) -> Vector2:
	var out := Vector2.ZERO
	if podium_on:
		return out
	for m in ai_models:
		var a := ScreenGrime.ahead_of(seen, m.pose, track)
		out = Vector2(maxf(out.x, a.x), maxf(out.y, a.y))
	return out


## (v6.26) The minimap's cars: yours and the field's, in their colours.
func _map_cars() -> Array:
	var out: Array = super._map_cars()
	if field == null:
		return out
	for k in lineup.size():
		var c: Car = field.racers[k].car
		out.append({"x": c.x, "z": c.z, "color": Color(str(lineup[k].get("color", "#cccccc")))})
	return out


func _hud_extra(s: Dictionary) -> void:
	if field == null:
		return
	board = field.board(field.player_index)
	s.field = board


func render(dt: float, alpha: float) -> void:
	if podium_on:
		podium.update(dt)
		_render_hud(dt)
		return
	super.render(dt, alpha)


# ---------------------------------------------------------------- the finish

func _finish_payout(t: float, s: Dictionary) -> Dictionary:
	var place := field.position(field.player_index)
	if endurance > 0:
		# (v6.33) the endurance place and the score's money; no medal (its times are for the track's laps)
		var e := Economy.claim(track.id, car_def.id, "", "", field_level, place, 0, score.total if score != null else 0, endurance)
		e.medal = ""
		e.level = ""
		e.won = place == 1
		e.field = field_level
		e.place = place
		s.podium = true
		s.field = _field_state(place)
		return e
	var medal := Medals.medal_for(medals, t)
	var under := Economy.under_ms(float(medals.get("author", 0.0)), t)
	var p := Economy.claim(track.id, car_def.id, medal, "", field_level, place, under, score.total if score != null else 0)
	p.medal = medal
	p.level = ""
	p.won = place == 1
	p.field = field_level
	p.place = place
	s.podium = true
	s.field = _field_state(place)
	return p


func result_buttons(s: Dictionary) -> Array:
	if cup != null:
		return [{"id": "standings", "text": "Standings", "codes": ["Enter", "PadA"], "also": ["Escape", "PadB", "PadStart"]}]
	return super(s)


## On to the next track from the podium.
func _went_well(s: Dictionary) -> bool:
	return int(s.field.place) <= 3


func _on_action(id: String) -> void:
	match id:
		"standings": cup_continue()
		"cups": app.end_cup()
		"next": app.go_next_track("race_field")
		"menu" when trophy_on: app.end_cup(true)
		_: super(id)


func _field_state(place: int) -> Dictionary:
	var f := {"place": place, "of": field.racers.size(), "level": Opponents.level_name(field_level), "rows": field.results()}
	if endurance > 0:
		f.laps = endurance
	if cup != null:
		f.cup = {"name": Cups.name_of(cup.cup), "race": cup.races_done() + (0 if cup_done else 1), "of": cup.race_count(), "points": Cups.points_for(place)}
	return f


# ---------------------------------------------------------------- a cup race (v6.14.0)

## True in the last race of a cup (before its result is in, or after).
func _last_cup_race() -> bool:
	return cup != null and (cup.races_done() == cup.race_count() - 1 or (cup_done and cup.finished()))


## On from a cup race you have finished: its results go into the cup (once); then the standings, or after
## the last race the trophy moment (and from there the cups).
func cup_continue() -> void:
	if trophy_on:
		app.end_cup()
		return
	if _last_cup_race():
		_trophy_on()
		return
	_cup_record()
	app.cup_standings()


## This race's results into the cup (GameApp.cup_result), once: the order now (the cars still racing by
## where they are).
func _cup_record() -> void:
	if cup_done or cup == null:
		return
	cup_done = true
	cup_end = app.cup_result(field.results())


## The trophy moment after the last race: the cup's top three on the podium with their trophies, the
## final standings, and the pay of the race and the cup together.
func _trophy_on() -> void:
	if trophy_on:
		return
	_cup_record()
	_podium_on(true)
	trophy_on = true
	var table: Array = cup_end.get("table", cup.table())
	for k in mini(3, table.size()):
		var id := String(table[k].id)
		var i := field.player_index if id == Cups.PLAYER else _racer_of(id)
		if i < 0:
			continue
		var m: CarModel = model if i == field.player_index else ai_models[i]
		podium.put(k + 1, m, "%s · %d" % [field.name_of(i), int(table[k].points)])
		podium.put_trophy(k + 1)
		m.celebrate()
	var place := int(cup_end.get("place", cup.place()))
	var rows: Array = []
	for r: Dictionary in table:
		rows.append(_cup_row(r))
	var s := {"number": str(Cups.index_of(cup.cup) + 1), "text": "%s · %s drivers · %s" % [Cups.name_of(cup.cup), Opponents.level_name(field_level), car_def.name],
		"cup_final": {"name": Cups.name_of(cup.cup), "place": place, "of": table.size(), "level": Opponents.level_name(field_level),
			"trophy": Cups.trophy(place), "rows": rows, "races": _race_names()},
		"podium": true, "field": finish_state.get("field", {}), "payout": _both_payouts(finish_state.get("payout", {}), cup_end.get("payout", {})),
		"buttons": [{"id": "cups", "text": "Cups", "codes": ["Enter", "PadA"]}, {"id": "menu", "text": "Menu", "codes": ["Escape", "PadB"], "also": ["PadStart"]}]}
	finish_state = s
	app.ui.race.open_results(s)
	app.audio.play_after("medal" if place <= 3 else "best", 0.3)


## (v7.1) The last race's pay and the cup's as one: {items, money, points, money_total, points_total, repeat}.
static func _both_payouts(race_pay: Dictionary, cup_pay: Dictionary) -> Dictionary:
	if cup_pay.is_empty():
		return race_pay
	var out := cup_pay.duplicate()
	if race_pay.is_empty():
		return out
	out.items = (race_pay.get("items", []) as Array) + (cup_pay.get("items", []) as Array)
	out.money = int(race_pay.get("money", 0)) + int(cup_pay.get("money", 0))
	out.points = int(race_pay.get("points", 0)) + int(cup_pay.get("points", 0))
	return out


## The racer index of driver `id` in this race (-1 none).
func _racer_of(id: String) -> int:
	for k in lineup.size():
		if String(lineup[k].get("id", "")) == id:
			return k
	return -1


## A standings row for the panel: {pos, name, color, places, points, me, dnf}.
func _cup_row(r: Dictionary) -> Dictionary:
	var id := String(r.id)
	var i := field.player_index if id == Cups.PLAYER else _racer_of(id)
	var d := Field.driver(id)
	return {"pos": int(r.pos), "name": "You" if id == Cups.PLAYER else String(d.get("name", id)),
		"color": field.color_of(i) if i >= 0 else Color(String(d.get("color", "#ffffff"))), "places": Array(r.places), "points": int(r.points), "me": id == Cups.PLAYER}


func _race_names() -> Array:
	var out: Array = []
	for tid: String in Cups.tracks_of(cup.cup):
		out.append(String(Tracks.def(tid).get("name", tid)))
	return out


## The order on the results as the AI finish (written again only when a time comes in).
func _refresh_results() -> void:
	if trophy_on:
		return
	var f: Dictionary = finish_state.get("field", {})
	if f.is_empty():
		return
	var done := 0
	for r: Dictionary in field.results():
		if is_finite(float(r.time)) or bool(r.dnf):
			done += 1
	var had := 0
	for r: Dictionary in f.get("rows", []):
		if is_finite(float(r.time)) or bool(r.dnf):
			had += 1
	if done != had:
		finish_state.field = _field_state(int(f.place))
		app.ui.race.update_results(finish_state)


## The podium on the start straight (the grid's stretch); the race's cars out of sight, the top three
## put on it as their places are known (_fill_podium; (v6.14) `cup`: the trophy moment fills it instead).
func _podium_on(for_cup: bool = false) -> void:
	if podium == null:
		var i := track.start_idx + roundi(2.0 * Field.SLOT_GAP / track.seg_len)
		podium = Podium.new(track, track.wrap(i) if track.closed else mini(i, track.count - 2))
		app.world.add_child(podium)
	podium.visible = true
	podium.clear()
	podium_on = true
	for m in ai_models:
		m.visible = false
	model.visible = false
	if not for_cup:
		_fill_podium()
	for a: CarAudio in ai_audio:
		a.set_active(false)
	if car_audio != null:
		car_audio.set_active(false)
	if grime != null:
		grime.clear()
	podium.camera.make_current()


## Put each car whose podium place is final (it finished, and so did everyone ahead of it) on its block.
func _fill_podium() -> void:
	var order := field.standings()
	for k in mini(3, order.size()):
		var i: int = order[k]
		var r: FieldRace.Racer = field.racers[i]
		if not r.race.finished:
			return
		if podium.has(k + 1):
			continue
		var m: CarModel = model if r.player else ai_models[i]
		podium.put(k + 1, m, field.name_of(i))
		m.celebrate()


func _podium_off() -> void:
	if not podium_on:
		return
	podium_on = false
	trophy_on = false
	if podium != null:
		podium.visible = false
	model.visible = true
	for m in ai_models:
		m.visible = true
	if car_audio != null:
		car_audio.set_active(true)
	camera.make_current()
