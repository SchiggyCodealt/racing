class_name RaceHud
extends Control
## race_hud.gd (v7.1.0): the race display: what you see while you drive, over the 3D view. It never takes
## input. Six blocks at the edges, in the look of every page (ui/ui_style.gd), and the road in the middle:
##   top left       your place, the lap (a sprint: how far to go) and the standings  (ui/race/timing_tower.gd)
##   top centre     the race time, under it the split or the gaps, and notes         (ui/race/race_clock.gd)
##   top right      the next medal, your best, the score and the points won          (ui/race/race_goals.gd)
##   bottom left    the map with the sectors and the cars                            (ui/race/race_minimap.gd)
##   bottom right   gear, speed, revs, nitro                                         (ui/race/race_speed.gd)
##   bottom centre  at the first start: the track, the car and the keys              (ui/race/start_card.gd)
## Watch the AI has its network on the left, live. The pause menu and the results are pages of their own
## (ui/race/race_menu.gd); the display fades out under them (cover).
##
## The race modes drive it with plain data, no game logic in here:
##   show_hud(on)            show / hide (and clear what the last race left)
##   show_start(info)        the start card: {number, text, keys}; hide_start()
##   set_minimap(track)      once per race
##   update(state, dt)       every frame; state:
##       time, penalty (s of it for being off the road), off (it is counting now), lap, laps, sprint, to_go (m, a sprint), finished, speed (m/s), gear, rpm, spec {idle_rpm,
##       redline, upshift_rpm}, nitro (0..1 or null: none), nitro_off (nobody has nitro in this race),
##       boosting, score {total, mult, live} or null (no score), best (s or null), medal {medal, time, all?}
##       or null, long (an endurance race: {last, best} laps in s or null), tyres {name, grip} or null,
##       field (FieldRace.board) or none, vs {name, gap (s: + the AI is ahead)} or none (a duel),
##       note (text), minimap (RaceMinimap.show_state) or none
##   countdown(text)         "3" ... "GO!", "" off
##   split(label, time, delta), score_pops(events)
##   blink()                 the picture is cut (the car is put back on the road): from black, a short fade
##   new_race()              the race starts (again): the last one's points, places and splits are forgotten
##   show_watch(on, title) / watch_net(net)
##   cover(on)               a page is open over it: fade out (off: back)

const COUNT_SIZE := 170
const BLINK := 0.45       # s, the fade after a cut (blink())

var tower: TimingTower
var clock: RaceClock
var goals: RaceGoals
var minimap: RaceMinimap
var speedo: RaceSpeed
var start_card: StartCard
var watch_panel: PanelContainer
var network_view: NetworkView
var covered := false
var _watch_title: Label
var _countdown: Label
var _count_anim := 0.0
var _black: ColorRect
var _blink := 0.0
var _minimap_on := false
var _watch_on := false
# the score as it was, for its flash and a lost combo
var _total := 0
var _mult := 1
var _scored := false
var _flash := 0.0
var _flash_tone := UiStyle.GOOD
var _lost := false
var _fade: Tween = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_black = ColorRect.new()
	_black.color = UiStyle.BG_0
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.visible = false
	add_child(_black) # (behind the blocks)
	const X := UiStyle.HUD_X
	const Y := UiStyle.HUD_Y
	tower = TimingTower.new()
	UiStyle.place(tower, [0, 0, 0, 0], [X, Y, X + TimingTower.WIDTH, Y])
	add_child(tower)
	clock = RaceClock.new()
	UiStyle.place(clock, [0.5, 0, 0.5, 0], [-220, Y, 220, Y])
	add_child(clock)
	goals = RaceGoals.new()
	UiStyle.place(goals, [1, 0, 1, 0], [-X - RaceGoals.WIDTH, Y, -X, Y])
	add_child(goals)
	minimap = RaceMinimap.new()
	UiStyle.place(minimap, [0, 1, 0, 1], [X, -Y - RaceMinimap.CELL_Y - RaceMinimap.CELL_H, X + RaceMinimap.WIDTH, -Y])
	minimap.visible = false
	add_child(minimap)
	speedo = RaceSpeed.new()
	UiStyle.place(speedo, [1, 1, 1, 1], [-X - RaceSpeed.WIDTH, -Y - RaceSpeed.TALL, -X, -Y])
	add_child(speedo)
	start_card = StartCard.new()
	UiStyle.place(start_card, [0, 1, 1, 1], [X + RaceMinimap.WIDTH + 12, -Y - 120, -X - RaceSpeed.WIDTH - 12, -Y])
	add_child(start_card)
	# the AI's network (Watch the AI)
	watch_panel = UiStyle.panel(UiStyle.box(UiStyle.PANEL, false, [14, 12, 14, 12]))
	UiStyle.place(watch_panel, [0, 0, 0, 0], [X, Y + TimingTower.HEAD_H + 12, X + 450, Y + TimingTower.HEAD_H + 12 + 424])
	var wcol := UiStyle.vbox(6)
	_watch_title = UiStyle.label("", "display", UiStyle.T_SMALL, UiStyle.TEXT_2, 0.08, true)
	wcol.add_child(_watch_title)
	network_view = NetworkView.new()
	network_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wcol.add_child(network_view)
	watch_panel.add_child(wcol)
	watch_panel.visible = false
	add_child(watch_panel)
	# the countdown
	_countdown = UiStyle.label("", "display_bold", COUNT_SIZE, UiStyle.TEXT, 0.0, false, false, false, COUNT_SIZE)
	UiStyle.add_shadow(_countdown, Color(0, 0, 0, 0.35), 4, 18)
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.place(_countdown, [0.5, 0.36, 0.5, 0.36], [-300, -COUNT_SIZE * 0.5, 300, COUNT_SIZE * 0.5])
	_countdown.visible = false
	add_child(_countdown)


# ================================================================= the race

func show_hud(on: bool) -> void:
	visible = on
	# clear anything left over from the previous race
	cover(false, true)
	countdown("")
	new_race()
	start_card.hide_now()
	_minimap_on = false
	minimap.visible = false


func show_start(info: Dictionary) -> void:
	start_card.show_card(info)


func hide_start() -> void:
	start_card.hide_now()


func set_minimap(t: BuiltTrack) -> void:
	minimap.set_track(t)


func update(s: Dictionary, dt: float) -> void:
	var finished := bool(s.get("finished", false))
	var time := float(s.get("time", 0.0))
	clock.show_time(time)
	clock.show_penalty(float(s.get("penalty", 0.0)), bool(s.get("off", false)))
	if _blink > 0.0:
		_blink = maxf(0.0, _blink - dt)
		_black.visible = _blink > 0.0
		_black.color.a = smoothstep(0.0, 1.0, _blink / BLINK)
	# the lap, or how far a sprint still goes
	if finished:
		tower.show_lap("FINISHED", "")
	elif bool(s.get("sprint", false)):
		var m := maxf(0.0, float(s.get("to_go", 0.0)))
		tower.show_lap("TO GO", "%.1f" % (m / 1000.0) if m >= 1000.0 else str(roundi(m / 10.0) * 10), " km" if m >= 1000.0 else " m")
	else:
		tower.show_lap("LAP", str(int(s.get("lap", 1))), "/%d" % int(s.get("laps", 1)))
	# the standings and the gaps
	var f: Variant = s.get("field")
	var board: Dictionary = f if f is Dictionary else {}
	tower.show_board(board)
	tower.advance(dt)
	var gaps: Array = []
	if not finished:
		for side: Array in [["ahead", true], ["behind", false]]:
			var d: Dictionary = board.get(side[0], {})
			if not d.is_empty():
				gaps.append({"up": side[1], "name": String(d.code), "gap": snappedf(float(d.gap), 0.01)})
		var vs: Variant = s.get("vs")
		if vs is Dictionary and not (vs as Dictionary).is_empty():
			gaps.append({"up": float(vs.gap) > 0.0, "name": String(vs.name), "gap": snappedf(absf(float(vs.gap)), 0.01)})
	clock.show_gaps(gaps)
	clock.show_note(String(s.get("note", "")))
	clock.advance(dt)
	# what you drive for
	var sc: Variant = s.get("score")
	_read_score(sc, dt)
	goals.show_rows(goal_rows(s))
	goals.show_live((sc as Dictionary).get("live") if sc is Dictionary else null)
	goals.advance(dt)
	# the map
	var mm: Variant = s.get("minimap")
	_minimap_on = mm is Dictionary and not (mm as Dictionary).is_empty()
	if _minimap_on:
		minimap.show_state(mm)
	minimap.visible = _minimap_on
	# the car
	speedo.show_speed(roundi(float(s.get("speed", 0.0)) * 3.6))
	speedo.show_revs(s.get("gear"), s.get("rpm"), s.get("spec", {}))
	speedo.show_no_nitro(bool(s.get("nitro_off", false)))
	speedo.show_nitro(s.get("nitro"), bool(s.get("boosting", false)))
	start_card.advance(dt)
	if _count_anim > 0.0:
		_count_anim = maxf(0.0, _count_anim - dt)
		var e := 1.0 - pow(_count_anim / 0.4, 3.0)
		_countdown.pivot_offset = _countdown.size * 0.5
		_countdown.scale = Vector2.ONE * lerpf(1.6, 1.0, e)
		_countdown.modulate.a = e


## The table at the top right for state `s` (rows of UiTower.draw_row).
func goal_rows(s: Dictionary) -> Array:
	var rows: Array = []
	var time := float(s.get("time", 0.0))
	var long: Variant = s.get("long")
	if long is Dictionary:
		rows.append({"text": "Last lap", "value": "—" if long.get("last") == null else UiFormat.time(long.last)})
		rows.append({"text": "Best lap", "value": "—" if long.get("best") == null else UiFormat.time(long.best)})
	else:
		var m: Variant = s.get("medal")
		if m is Dictionary and not (m as Dictionary).is_empty():
			var over := roundi(time * 1000.0) > roundi(float(m.time) * 1000.0) # (to the ms, as shown)
			var won: bool = bool(m.get("all", false)) or (bool(s.get("finished", false)) and not over)
			var r := {"text": UiStyle.MEDAL_NAMES[m.medal], "dot": m.medal, "value": UiFormat.time(m.time)}
			if won:
				r.tick = true
			elif over:
				r.merge({"off": true, "dim": true, "strike": true})
			r.on = not over and not bool(m.get("all", false))
			rows.append(r)
		if bool(s.get("has_best", true)):
			rows.append({"text": "Best", "value": "—" if s.get("best") == null else UiFormat.time(s.best)}) # (a dash until there is one)
	var ty: Variant = s.get("tyres")
	if ty is Dictionary:
		var pct := floori(float(ty.grip) * 100.0)
		var r := {"text": "%s tyres" % ty.name, "value": "%d %%" % pct}
		if pct < 95:
			r.tone = UiStyle.BAD
		rows.append(r)
	if s.get("score") is Dictionary:
		var r := {"text": "Score", "value": UiFormat.points(int(s.score.get("total", 0)))}
		var mult := int(s.score.get("mult", 1))
		if mult > 1:
			r.chip = {"text": "x%d" % mult, "back": UiStyle.TEXT, "ink": UiStyle.BG_0}
		elif _lost:
			r.chip = {"text": "x1", "back": UiStyle.BAD, "ink": UiStyle.BG_0}
		if _flash > 0.0:
			r.tone = _flash_tone
		rows.append(r)
	return rows


## The score's total flashes green or red when it changes; the combo's block turns red when it was lost.
func _read_score(sc: Variant, dt: float) -> void:
	_flash = maxf(0.0, _flash - dt)
	if not (sc is Dictionary):
		_scored = false
		return
	var total := int(sc.get("total", 0))
	var mult := int(sc.get("mult", 1))
	if _scored:
		if total != _total:
			_flash = 0.45
			_flash_tone = UiStyle.GOOD if total > _total else UiStyle.BAD
		if mult < _mult and mult <= 1:
			_lost = true
		elif mult > 1:
			_lost = false
	_scored = true
	_total = total
	_mult = mult


func score_pops(events: Array) -> void:
	goals.add_pops(events)


## The car stands somewhere else at once: black, then a short fade back (BLINK s).
func blink() -> void:
	_blink = BLINK
	_black.color.a = 1.0
	_black.visible = true


## A race starts (again): the last one's points, places and splits are forgotten.
func new_race() -> void:
	_blink = 0.0
	_black.visible = false
	goals.clear_score()
	_scored = false
	_lost = false
	_flash = 0.0
	tower.clear()
	clock.clear()


## The 3-2-1-GO countdown ("" hides it); each new text pops in.
func countdown(text: String) -> void:
	if text == "":
		if _countdown.visible:
			_countdown.visible = false
			_countdown.text = ""
			start_card.go() # (a long frame can miss the GO)
		return
	if _countdown.text != text:
		_countdown.text = text
		_countdown.add_theme_color_override("font_color", UiStyle.ACCENT if text == "GO!" else UiStyle.TEXT)
		_count_anim = 0.4
		if text == "GO!":
			start_card.go()
	_countdown.visible = true


## What the countdown shows now ("" nothing).
var countdown_text: String:
	get:
		return _countdown.text if _countdown.visible else ""


func split(label: String, time: float, delta: Variant) -> void:
	clock.split(label, time, delta)


## A page is open over the display (true): it fades out; false: it comes back.
func cover(on: bool, at_once: bool = false) -> void:
	if on == covered and not at_once:
		return
	covered = on
	if _fade != null:
		_fade.kill()
		_fade = null
	var a := 0.0 if on else 1.0
	if at_once or not is_inside_tree():
		modulate.a = a
		return
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", a, 0.15)


# ================================================================= the AI view

func show_watch(on: bool, title: String = "") -> void:
	_watch_on = on
	watch_panel.visible = on
	_watch_title.text = title


## Draw the AI's network (see NetworkView.draw_net).
func watch_net(net: Dictionary) -> void:
	network_view.draw_net(net)
