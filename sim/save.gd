class_name SaveData
extends RefCounted
## save.gd: everything the game keeps between sessions, in one JSON file in user://
## (the web game's web/src/game/storage.js kept the same things in localStorage):
## best times + splits and the ghost of the best run per track and car, the best
## score per track and car, settings, and the trained AI network of every car.
## ------------------------------------------------------------------
## Bad, missing or foreign data is ignored, never fatal: an unreadable file is
## kept next to the save as "<file>.bad" and the game starts from defaults. Writes
## go to "<file>.tmp" first and then replace the file, so a crash mid-write can't
## leave half a save. When the file can't be written (disk full, read-only), what
## was saved is still kept for this session. Browser (localStorage) saves cannot
## be carried over.
##
##   SaveData.get_record(track_id, car_id)            -> {time, splits, date, up, pen} or {} (up, v6.11: the
##                                                    car's upgrade levels on that run, [0, 0, 0, 0, 0] stock;
##                                                    pen, v8.2: the seconds of it for being off the road)
##   SaveData.submit_record(track_id, car_id, time, splits[, up, pen]) -> true when it is a new best (unknown
##                                                    car: false; splits: Array or race.splits; up: the levels)
##   SaveData.load_ghost(track_id, car_id)            -> the saved ghost (Replay.pack_ghost) or null, unchecked
##   SaveData.save_ghost(track_id, car_id, ghost)     -> false when the file can't be written
##   SaveData.get_best_score(track_id, car_id)        -> {score, date} or {}
##   SaveData.submit_score(track_id, car_id, score)   -> true when it is a new best
##   SaveData.get_setting(name) / set_setting(name, value)   (SETTINGS: names, defaults and types)
##   SaveData.load_network(car_id) / save_network(data, car_id)   a car's trained AI network (the network
##                                                    file, a JSON-safe Dictionary; default the racer's)
##   SaveData.network_cars()                          -> the cars that have a trained network
##   SaveData.get_archived(section, track_id, car_id) -> {signature: entry} kept from older versions of a
##                                                    track (section: "records", "scores" or "ghosts")
##   SaveData.use_file(path)                          another file (tests); SaveData.path is the current one
## The career (v6.5.0; sim/economy.gd decides what is paid and what cars cost):
##   SaveData.get_money() / get_points()              -> the career's money and points (int, never below 0)
##   SaveData.add_money(n) / add_points(n)            -> the new total (n may be negative; the total stops at 0)
##   SaveData.owned_cars() -> the cars owned (picker order);  SaveData.owns_car(id) -> bool
##   SaveData.give_car(id)                            own car `id` without paying (true when it is new)
##   SaveData.purchase_car(id, price)                 -> "" (bought), "owned", "money" (not enough) or "unknown"
##   SaveData.paid_rewards(track_id, car_id)          -> the reward ids paid on a track with a car
##   SaveData.pay_rewards(track_id, car_id, ids, money, points)  mark them paid and add the money and points
##   SaveData.take_welcome()                          -> {money, points, medals} paid by the upgrade to
##                                                    version 4 for the medals already held, once ({} after)
## Car upgrades (v6.11.0; sim/upgrades.gd has the parts and prices, sim/economy.gd buy_upgrade):
##   SaveData.get_upgrades(car_id) -> PackedInt32Array [engine, tyres, nitro, loose, weight], each 0..10
##                                                    (all 0 for a car not owned, or never upgraded)
##   SaveData.purchase_upgrade(car_id, part, level, price) -> "" (bought), "locked" (car not owned),
##                                                    "order" (not the next level), "max", "money", "unknown"
##   SaveData.set_upgrades(car_id, levels)            set the levels without paying (the terminal); false
##                                                    for a car not owned
##   SaveData.get_setup(car_id, track_id) -> {wing, compound}   (v6.38) how much of its wing the car uses
##                                                    there, 0..5 (5: all it has, the default); Upgrades.with_setup
##                                                    applies it; (v6.39) its tyres, 0 soft, 1 medium (the
##                                                    default), 2 hard, 3 rally (Tyres.fit)
##   SaveData.set_setup(car_id, track_id, key, value) set it (free; false for a car not owned)
##   SaveData.put_setup(car_id, track_id, {wing, compound})   (v7.3) set several keys in one write
##   SaveData.get_presets(car_id) -> [{name, wing, compound} or {} × 3]   (v7.3) set-ups kept by name for the
##                                                    car, to load on any track
##   SaveData.set_preset(car_id, place, name, setup)  keep one at place 0..2 (free; false for a car not owned)
##   SaveData.drop_preset(car_id, place)              empty that place
##   SaveData.get_looks(car_id) -> {paint, livery, glow}   (v6.41) the car's cosmetics (sim/looks.gd; 0 = factory)
##   SaveData.set_look(car_id, key, value)  set one (free; false for a car not owned)
## The terminal (v6.7.0, game/terminal.gd) also uses:
##   SaveData.tracks_unlocked() -> bool                every track open whatever the medals (the terminal's
##                                                    `unlock all` / `unlock tracks`)
##   SaveData.unlock_tracks(on)                       set or clear that flag (true when it changed)
##   SaveData.reset_career()                          a new career: $0, 0 points, the starting cars, nothing
##                                                    paid, the tracks flag off; the tracks opened by medals
##                                                    stay open (records, ghosts, scores, networks and
##                                                    settings stay too)
##   SaveData.reset_everything() -> {ok, backup, kept} (v6.17.0, the terminal's `reset everything`) back to a
##                                                    fresh install, settings kept, after a backup of the file
##                                                    next to it (backup_path()); see the function
##   SaveData.backup_path() -> "<save file>.backup.json" (user:// path)
## Championships (v6.14.0; sim/cups.gd, sim/cup_run.gd, sim/economy.gd claim_cup):
##   SaveData.cup_paid() -> the cup reward ids paid (once per cup, level and place)
##   SaveData.finish_cup(cup, level, place, ids, money, points)  the end of a cup, in one write: the
##                                                    rewards paid, the trophy (the best place kept per
##                                                    cup and level), the cup in progress gone
##   SaveData.cup_trophies() -> {cup id: {level id: best place (1..6)}};  SaveData.cup_place(cup, level) -> 0 none
##   SaveData.set_cup_place(cup, level, place)        set (or with 0 clear) a place without paying (the terminal)
##   SaveData.clear_cup_trophies()                    every trophy gone (the terminal; rewards paid stay paid)
##   SaveData.get_cup_run() -> the cup in progress (CupRun.to_dict(), {} none); set_cup_run(d); clear_cup_run()
## Sector records (v6.26.0; sim/sectors.gd splits a lap into three):
##   SaveData.get_sectors(track_id) -> [entry, entry, entry]: the best time of each sector on the track, whatever
##                                                    the car: {time, car, up (its upgrade levels), date}, or {}
##                                                    for none (or one set under other physics or on another
##                                                    version of the track)
##   SaveData.submit_sectors(track_id, car_id, times, up) -> the sectors (0..2) whose record `times` (3 floats,
##                                                    INF: not driven) beat, written in one go
## Top-10 lists (v6.32.0; sim/top_lists.gd):
##   SaveData.get_tops(track_id) -> {laps: [entry] fastest first, sectors: [[entry] x 3]}, at most 10 each,
##                                                    any car (entries as the sector records'); a save from
##                                                    before v6.32 gets them once on loading, from the laps
##                                                    of each car's best run and the sector records
##   SaveData.submit_tops(track_id, car_id, laps, sector_laps, up) -> {laps, sectors (the places the run's
##                                                    times took), records (sectors it set the record in),
##                                                    points (paid into the career by place), points_total}
## Unlocking tracks (v6.8.0; sim/unlocks.gd has the rule):
##   SaveData.opened_tracks() -> the tracks opened by medals (track ids; the first track is always open)
##   SaveData.open_track(id)                          open track `id` for good (true when it was not yet)
##
## File layout: {version, records: {track: {car: {time, splits, date, physics, sig}}},
## ghosts: {track: {car: ghost}}, scores: {track: {car: {score, date, rules, physics, sig}}},
## settings: {...}, networks: {car: {slot: network file}}, sectors (v6.26): {track: {sig, physics, best: [{time, car, up,
## date} or null] × 3}}, tops (v6.32): {track: {sig, physics, laps: [{time, car, up, date}], sectors: [[...] × 3]}},
## tops_seeded (v6.32: true once the older best runs started the lists),
## archive: {records | scores | ghosts: {track: {car: {sig: entry}}}},
## career: {money, points, cars: [car ids owned], paid: {track: {car: [reward ids]}}, welcome?, tracks_unlocked?,
## tracks_open, upgrades: {car: [engine, tyres, nitro, loose, weight]}, cups?: {paid: [cup reward ids], trophies: {cup:
## {level: best place}}, run?: the cup in progress}, setups? (v6.38): {car: {track: {wing?, compound?}}},
## presets? (v7.3): {car: [{name, wing?, compound?} or null, up to 3]}, looks? (v6.41): {car: {paint?, livery?, glow?}}}}.
## (setups, v6.38.0: how much of its wing a car uses on a track, only where it isn't all of it; v6.39.0:
## its tyre compound, only where it isn't Medium; absent = every car's whole wing and Medium tyres
## everywhere; version 5 stays. A reset career drops them.)
## (presets, v7.3.0: set-ups a car keeps by name; the places keep their order, an empty one is null; absent =
## none; version 5 stays. A reset career drops them.)
## (looks, v6.41.0: a car's paint, livery and underglow (sim/looks.gd indices), only what isn't factory;
## absent = every car as it comes; version 5 stays. A reset career drops them.)
## (fresh and paid_before, v8.0: _start_fresh; version 5 stays.)
## (cups, v6.14.0: absent in older files = no trophies, nothing paid, no cup in progress; version 5 stays.
## A reset career keeps the trophies (like the records) but not the cup payouts or the cup in progress.)
## (tracks_unlocked, v6.7.0: true when the terminal opened every track; absent = false, so version 4
## stays: older games keep the key as it is. tracks_open, v6.8.0: the tracks medals opened, for good;
## version 4 stays too: a career without it (a save from v6.7.0 or older, when every track was
## open) gets it once from its best times (Unlocks.from_records: every track with a best time, and
## the track after every bronze or better, archived times included). Ids the game doesn't know are
## kept, for a newer version's tracks.) Records and ghosts made under
## another Car.PHYSICS_VERSION, and scores under other ScoreState.SCORE_RULES, are not read.
## Track versions: records, scores and ghosts carry the signature of the track they were made on
## (BuiltTrack.signature(): its layout and road surfaces). When a track changes (v6.3 put dirt and
## snow on four tracks), what was made on the old version stops counting: on loading, such
## entries move to "archive" (by section, track, car and old signature), so new runs are never
## compared with them and nothing is lost.
## Networks: one slot per car today, "best" (the network the player trains: autosaved by
## training, Save best network, Load network…); more slots per car can sit beside it later
## (AI opponents of several skill levels).
## Versions: 1 (v6.0-6.1) kept one network, {network: {...}}: it was the Racer's (the AI only
## drove the Racer), so loading a version 1 file moves it to networks.racer.best (_migrate).
## 2 (v6.2) had no track signatures on records and scores: they get the signature the track had
## then (Tracks.LEGACY_SIGS), so those of the tracks v6.3 changed move to the archive.
## 3 (v6.3-6.4) had no career: version 4 starts one with only the starting cars (price 0: the
## Racer) and pays, once, every medal the best times already hold (those that still count:
## current physics and track versions), as if each had just been won (_start_career; the sum
## is kept as career.welcome for the menu's message). Points and money start at 0 otherwise.
## 4 (v6.5-6.10) had no upgrades: version 5 (v6.11.0) adds career.upgrades, {} for an older file
## (every part of every car at level 0, the stock cars). Records may carry `up` (the levels of the
## run; absent: stock) and ghosts too (sim/replay.gd); older ones are stock runs. Levels are kept
## only for owned cars (a hand-edited file's others are dropped) and clamped to 0..10 (v6.16; 0..3 before). An older
## game that rewrites a version 5 file keeps the career as it is (it reads what it knows).
## Times are written with 17 significant digits; Godot's JSON reader may return a
## stored time one unit in the last place (~1e-14 s) off, which no screen shows.

const VERSION: int = 5
## The sections whose entries belong to one version of a track (moved to "archive" when it changes).
const TRACK_SECTIONS: PackedStringArray = ["records", "scores", "ghosts"]
## The network slot the player's training fills (see the header).
const BEST_SLOT: String = "best"
const DEFAULT_PATH: String = "user://trackrush_save.json"
## Settings, their defaults and (by the default's type) the type a stored value must have.
## car: the car picked on the menu (Cars.get_car() turns an unknown id into the racer);
## quality: the graphics quality ("auto" | "high" | "medium" | "low"); opponent (v6.5.0): the menu's
## AI opponent (an AI level id, sim/opponents.gd, or "mine": the player's own network); grime (v6.10):
## mud and snow on the screen on loose ground (world/screen_grime.gd); (v6.12) vol_master, vol_music,
## vol_sfx, vol_engine: the volumes 0..1 (audio/game_audio.gd), mute_unfocused: no sound while the
## window is in the background. Older files lack them and read the defaults (no migration needed).
const SETTINGS: Dictionary = {ghost = true, car = "racer", quality = "auto", opponent = "rookie", grime = true,
	vol_master = 1.0, vol_music = 0.7, vol_sfx = 0.8, vol_engine = 0.8, mute_unfocused = true}

static var path: String = DEFAULT_PATH
static var _data: Dictionary = {}
static var _loaded: bool = false
static var _mutex: Mutex = Mutex.new()


## Use another save file (tests, tools); it is read on next use.
static func use_file(p: String) -> void:
	_mutex.lock()
	path = p
	_loaded = false
	_data = {}
	_mutex.unlock()


static func _all() -> Dictionary:
	if not _loaded:
		_loaded = true
		_data = {}
		if FileAccess.file_exists(path):
			var text: String = FileAccess.get_file_as_string(path)
			var json := JSON.new()
			if json.parse(text) == OK and json.data is Dictionary:
				_data = json.data
			else:
				# keep what we couldn't read, then start over
				DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bad"))
		for k: String in ["records", "ghosts", "scores", "settings", "networks", "archive", "sectors", "tops"]:
			if not (_data.get(k) is Dictionary):
				_data[k] = {}
		# (version 3 and older have no career; a career is kept whatever the version says: an older
		# game that rewrote a version 4 file kept it)
		var new_career: bool = not (_data.get("career") is Dictionary)
		_migrate(_data)
		_archive_stale(_data)
		if new_career:
			_start_career(_data)
		_repair_career(_data)
		_start_fresh(_data)
		if not (_data.career.get("tracks_open") is Array):
			_data.career.tracks_open = Array(Unlocks.from_records(_data))
		# (v6.23) the game has more tracks than when this save last ran (four rally stages came after
		# the finale): a bronze already won on the track before a new one opens it, once
		var known: Variant = _data.career.get("tracks_known")
		if not (known is float or known is int) or int(known) != Tracks.ids().size():
			for id: String in Unlocks.catch_up(_data):
				(_data.career.tracks_open as Array).append(id)
			_data.career.tracks_known = Tracks.ids().size()
		# (v6.32) the top 10s start, once, from the best runs and sector records kept before them (here,
		# before any run of this session is saved: a run's own record must not seed its lists)
		if not bool(_data.get("tops_seeded", false)):
			_seed_all_tops()
			_data.tops_seeded = true
		_data.version = VERSION
	return _data


## Bring older layouts up to date (in memory; the next write stores them). Version 1's single
## network was the Racer's: it becomes networks.racer.best (unless that slot is already filled,
## e.g. by a newer version before an older one wrote the file again).
static func _migrate(d: Dictionary) -> void:
	# version 2 and older: records and scores were made on the tracks of v6.2
	var v: Variant = d.get("version")
	# version 4 and older (v6.10.0 and before): no upgrades, every car stock (a version 3 file gets
	# its career, and with it the empty list, from _start_career)
	if (not _is_num(v) or float(v) < 5.0) and d.get("career") is Dictionary and not (d.career.get("upgrades") is Dictionary):
		d.career.upgrades = {}
	if not _is_num(v) or float(v) < 3.0:
		for section: String in ["records", "scores"]:
			var sec: Dictionary = d[section]
			for track: Variant in sec:
				var legacy: String = Tracks.legacy_signature(str(track))
				if legacy == "" or not (sec[track] is Dictionary):
					continue
				for car: Variant in sec[track]:
					var e: Variant = sec[track][car]
					if e is Dictionary and not (e as Dictionary).has("sig"):
						e.sig = legacy
	var old: Variant = d.get("network")
	if d.has("network"):
		d.erase("network")
	if old is Dictionary:
		var nets: Dictionary = d.networks
		if not (nets.get(Cars.DEFAULT_CAR) is Dictionary):
			nets[Cars.DEFAULT_CAR] = {}
		if not ((nets[Cars.DEFAULT_CAR] as Dictionary).get(BEST_SLOT) is Dictionary):
			nets[Cars.DEFAULT_CAR][BEST_SLOT] = old


## Move every record, score and ghost made on another version of its track (another signature)
## to archive[section][track][car][old signature]. Tracks the game doesn't know are left alone.
static func _archive_stale(d: Dictionary) -> void:
	var arch: Dictionary = d.archive
	for section: String in TRACK_SECTIONS:
		var sec: Dictionary = d[section]
		for track: Variant in sec.keys():
			var cur: String = Tracks.signature(str(track))
			if cur == "" or not (sec[track] is Dictionary):
				continue
			var cars: Dictionary = sec[track]
			for car: Variant in cars.keys():
				var e: Variant = cars[car]
				var sig: Variant = (e as Dictionary).get("sig") if e is Dictionary else null
				if not (sig is String) or sig == cur:
					continue
				if not (arch.get(section) is Dictionary):
					arch[section] = {}
				if not (arch[section].get(track) is Dictionary):
					arch[section][track] = {}
				if not (arch[section][track].get(car) is Dictionary):
					arch[section][track][car] = {}
				arch[section][track][car][sig] = e
				cars.erase(car)


## (v8.0) A track built anew for the realistic look (Tracks.rebuilt) starts from nothing: its records are in the archive
## already (another signature), and its medals and wins pay again. career.fresh = {track: signature} says which are done;
## what was paid on the old road is kept in career.paid_before. Money, cars and open tracks stay. The file as it was before
## the first of these goes to a copy beside it (trackrush_save.before-8.json).
static func _start_fresh(d: Dictionary) -> void:
	var c: Dictionary = d.career
	var done: Dictionary = c.fresh if c.get("fresh") is Dictionary else {}
	for id: String in Tracks.ids():
		if not Tracks.rebuilt(id) or str(done.get(id, "")) == Tracks.signature(id):
			continue
		if c.paid.get(id) is Dictionary and not (c.paid[id] as Dictionary).is_empty():
			var copy := path.get_basename() + ".before-8." + path.get_extension()
			if FileAccess.file_exists(path) and not FileAccess.file_exists(copy):
				DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(copy))
			if not (c.get("paid_before") is Dictionary):
				c.paid_before = {}
			if not c.paid_before.has(id):
				c.paid_before[id] = c.paid[id]
			c.paid.erase(id)
		done[id] = Tracks.signature(id)
	c.fresh = done


## Version 4: a new career ({money, points, cars, paid}) with the starting cars, paid for the
## medals the current best times hold (records of the current physics and track versions, on the
## tracks and cars the game knows), as Economy.payout would pay them; the sum is remembered as
## career.welcome for the menu's one-time message ({money, points, medals}; nothing when 0).
static func _start_career(d: Dictionary) -> void:
	var c: Dictionary = {money = 0, points = 0, cars = Array(_starting_cars()), paid = {}, upgrades = {}}
	d.career = c
	var medals: int = 0
	var recs: Dictionary = d.records
	for track: Variant in recs:
		var tid: String = str(track)
		var t: BuiltTrack = Tracks.build(tid) if Tracks.index_of(tid) >= 0 else null
		if t == null or not (recs[track] is Dictionary):
			continue
		for car: Variant in recs[track]:
			var cid: String = str(car)
			var r: Variant = recs[track][car]
			if not Cars.has_car(cid) or not (r is Dictionary) or not JsMath.same(r.get("physics"), Car.PHYSICS_VERSION) or \
					not _same_track(r, tid) or not _is_num(r.get("time")):
				continue
			var medal: String = Medals.medal_for(Medals.medal_times(t, cid), float(r.time))
			if medal == "":
				continue
			var p: Dictionary = Economy.payout(tid, medal, "", PackedStringArray())
			var ids: Array = []
			for it: Dictionary in p.items:
				ids.append(String(it.id))
			if not (c.paid.get(tid) is Dictionary):
				c.paid[tid] = {}
			c.paid[tid][cid] = ids
			if not (c.get("fresh") is Dictionary):
				c.fresh = {}
			c.fresh[tid] = Tracks.signature(tid) # (won on the road as it is now: _start_fresh leaves it alone)
			c.money += int(p.money)
			c.points += int(p.points)
			medals += ids.size()
	if medals > 0:
		c.welcome = {money = c.money, points = c.points, medals = medals}


## The cars owned from the start: those that cost nothing (the Racer).
static func _starting_cars() -> PackedStringArray:
	var out: PackedStringArray = []
	for id: String in Cars.ids():
		if int(Cars.get_car(id).get("price", 0)) <= 0:
			out.append(id)
	return out


## Make the career section well-formed (a hand-edited or damaged file): money and points whole
## numbers of at least 0, the owned cars a list of known ids with the starting cars in it, the
## paid rewards lists of strings.
static func _repair_career(d: Dictionary) -> void:
	var c: Dictionary = d.career
	for k: String in ["money", "points"]:
		c[k] = maxi(0, int(c[k])) if _is_num(c.get(k)) else 0
	var cars: Array = []
	var had: Variant = c.get("cars")
	for id: String in Cars.ids():
		if _starting_cars().has(id) or (had is Array and (had as Array).has(id)):
			cars.append(id)
	c.cars = cars
	if not (c.get("paid") is Dictionary):
		c.paid = {}
	for track: Variant in c.paid.keys():
		if not (c.paid[track] is Dictionary):
			c.paid.erase(track)
			continue
		for car: Variant in c.paid[track].keys():
			var ids: Variant = c.paid[track][car]
			var clean: Array = []
			if ids is Array:
				for id: Variant in ids:
					if id is String and not clean.has(id):
						clean.append(id)
			c.paid[track][car] = clean
	if c.has("welcome") and not (c.welcome is Dictionary):
		c.erase("welcome")
	if c.has("tracks_unlocked") and not (c.tracks_unlocked is bool and c.tracks_unlocked):
		c.erase("tracks_unlocked") # (only true is kept: absent means off)
	if c.get("tracks_open") is Array:
		var open: Array = []
		for id: Variant in c.tracks_open:
			if id is String and id != "" and not open.has(id):
				open.append(id)
		c.tracks_open = open
	elif c.has("tracks_open"):
		c.erase("tracks_open") # (not a list: worked out again from the best times, see _all)
	# (v6.14) championships: the paid list of strings, the trophies {cup: {level: place 1..6}}, a run a Dictionary
	if c.has("cups"):
		var cu: Dictionary = c.cups if c.cups is Dictionary else {}
		var paid: Array = []
		if cu.get("paid") is Array:
			for id: Variant in cu.paid:
				if id is String and not paid.has(id):
					paid.append(id)
		var tro: Dictionary = {}
		if cu.get("trophies") is Dictionary:
			for cup: Variant in cu.trophies:
				if not (cu.trophies[cup] is Dictionary):
					continue
				var lv: Dictionary = {}
				for l: Variant in cu.trophies[cup]:
					var pl: Variant = cu.trophies[cup][l]
					if _is_num(pl) and int(pl) >= 1 and int(pl) <= 6:
						lv[str(l)] = int(pl)
				if not lv.is_empty():
					tro[str(cup)] = lv
		var fixed: Dictionary = {paid = paid, trophies = tro}
		if cu.get("run") is Dictionary:
			fixed.run = cu.run
		c.cups = fixed
	# (v6.11) upgrades: owned cars only, five levels 0..Upgrades.MAX_LEVEL each (four in files from before v6.21: the weight stock), all-stock entries dropped
	var up: Dictionary = {}
	if c.get("upgrades") is Dictionary:
		for car: Variant in c.upgrades:
			var lv: PackedInt32Array = Upgrades.clean(c.upgrades[car])
			if cars.has(str(car)) and not Upgrades.is_stock(lv):
				up[str(car)] = Array(lv)
	c.upgrades = up
	# (v6.38) setups: owned cars only, {track: {wing}} with the values in range; default entries dropped
	if c.has("setups"):
		var sets: Dictionary = {}
		if c.setups is Dictionary:
			for car: Variant in c.setups:
				if not cars.has(str(car)) or not (c.setups[car] is Dictionary):
					continue
				var per: Dictionary = {}
				for tr: Variant in c.setups[car]:
					var one: Dictionary = _setup_set(_clean_setup(c.setups[car][tr]))
					if not one.is_empty() and str(tr) != "":
						per[str(tr)] = one
				if not per.is_empty():
					sets[str(car)] = per
		if sets.is_empty():
			c.erase("setups")
		else:
			c.setups = sets
	# (v7.3) presets: owned cars only, PRESETS places each, named, the values in range; cars without one dropped
	if c.has("presets"):
		var kept: Dictionary = {}
		if c.presets is Dictionary:
			for car: Variant in c.presets:
				var list: Array = presets_json(clean_presets(c.presets[car]))
				if cars.has(str(car)) and not list.is_empty():
					kept[str(car)] = list
		if kept.is_empty():
			c.erase("presets")
		else:
			c.presets = kept
	# (v6.41) looks: owned cars only, values in range; factory entries dropped
	if c.has("looks"):
		var lk: Dictionary = {}
		if c.looks is Dictionary:
			for car: Variant in c.looks:
				if cars.has(str(car)):
					var one: Dictionary = _looks_set(_clean_looks(c.looks[car]))
					if not one.is_empty():
						lk[str(car)] = one
		if lk.is_empty():
			c.erase("looks")
		else:
			c.looks = lk


## Entries kept from older versions of a track: {signature: entry} (section: "records",
## "scores" or "ghosts"; {} when none).
static func get_archived(section: String, track_id: String, car_id: String) -> Dictionary:
	_mutex.lock()
	var out: Dictionary = {}
	var a: Variant = (_all().archive as Dictionary).get(section)
	if a is Dictionary and a.get(track_id) is Dictionary and a[track_id].get(car_id) is Dictionary:
		out = (a[track_id][car_id] as Dictionary).duplicate(true)
	_mutex.unlock()
	return out


## True when entry `e` was made on the current version of track `track_id` (tracks the game
## doesn't know: always).
static func _same_track(e: Dictionary, track_id: String) -> bool:
	var cur: String = Tracks.signature(track_id)
	return cur == "" or JsMath.same(e.get("sig"), cur)


static func _write() -> bool:
	var tmp: String = path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(_json_safe(_data), "", false, true))
	var ok: bool = f.get_error() == OK
	f.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) == OK


## A copy of `v` that JSON can hold: inf and nan become null (Godot would write them as
## "inf" / "nan" and make the whole file unreadable), packed arrays plain arrays.
static func _json_safe(v: Variant) -> Variant:
	if v is float:
		return v if is_finite(v) else null
	if v is Dictionary:
		var out: Dictionary = {}
		for k: Variant in v:
			out[str(k)] = _json_safe(v[k])
		return out
	if v is Array or v is PackedFloat64Array or v is PackedFloat32Array or v is PackedInt32Array or v is PackedInt64Array:
		var out: Array = []
		for x: Variant in v:
			out.append(_json_safe(x))
		return out
	return v


## data[section][a][b] when every level is a Dictionary, else null.
static func _entry(section: String, a: String, b: String) -> Variant:
	var s: Variant = _all()[section]
	if not (s is Dictionary) or not (s as Dictionary).has(a):
		return null
	var t: Variant = s[a]
	if not (t is Dictionary) or not (t as Dictionary).has(b):
		return null
	return t[b]


static func _set_entry(section: String, a: String, b: String, value: Variant) -> bool:
	var s: Dictionary = _all()[section]
	if not (s.get(a) is Dictionary):
		s[a] = {}
	s[a][b] = value
	return _write()


static func _is_num(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


# ---- best times -------------------------------------------------------------------

## {time, splits[], date} on a track with a car (default: the racer), or {} (also for a
## record set under other physics or on another version of the track). A split that isn't a
## number reads as null.
static func get_record(track_id: String, car_id: String = Cars.DEFAULT_CAR) -> Dictionary:
	_mutex.lock()
	var r: Variant = _entry("records", track_id, car_id)
	var out: Dictionary = {}
	if r is Dictionary and JsMath.same(r.get("physics"), Car.PHYSICS_VERSION) and _same_track(r, track_id) and \
			_is_num(r.get("time")) and float(r.time) > 0.0:
		var splits: Array = []
		if r.get("splits") is Array:
			for s: Variant in r.splits:
				splits.append(float(s) if _is_num(s) else null)
		out = {time = float(r.time), splits = splits, date = str(r.get("date", "")), up = Upgrades.clean(r.get("up")),
			pen = maxf(0.0, float(r.pen)) if _is_num(r.get("pen")) else 0.0}
	_mutex.unlock()
	return out


## Save a time on a track with a car if it beats the best. Returns true when it is a new record.
## `up` (v6.11): the car's upgrade levels on that run (kept when not stock).
## `pen` (v8.2): the seconds of it that being off the road added (kept when there were some).
static func submit_record(track_id: String, car_id: String, time: float, splits: Variant = [], up: Variant = null, pen: float = 0.0) -> bool:
	if not Cars.has_car(car_id) or not (time > 0.0) or not is_finite(time):
		return false
	var prev: Dictionary = get_record(track_id, car_id)
	if not prev.is_empty() and prev.time <= time:
		return false
	var e: Dictionary = {time = time, splits = _json_safe(splits) if splits is Array or splits is PackedFloat64Array else [],
		physics = Car.PHYSICS_VERSION, sig = Tracks.signature(track_id), date = _now()}
	var lv: PackedInt32Array = Upgrades.clean(up)
	if not Upgrades.is_stock(lv):
		e.up = Array(lv)
	if pen > 0.0 and is_finite(pen):
		e.pen = snappedf(pen, 0.001)
	_mutex.lock()
	_set_entry("records", track_id, car_id, e)
	_mutex.unlock()
	return true


# ---- sector records (v6.26.0) -------------------------------------------------------

## The best time of each of the track's three sectors, with any car: [{time, car, up, date} or {}] × 3.
static func get_sectors(track_id: String) -> Array[Dictionary]:
	_mutex.lock()
	var out: Array[Dictionary] = [{}, {}, {}]
	var e: Variant = (_all().sectors as Dictionary).get(track_id)
	if e is Dictionary and JsMath.same(e.get("physics"), Car.PHYSICS_VERSION) and _same_track(e, track_id) and e.get("best") is Array:
		var best: Array = e.best
		for k in mini(best.size(), Sectors.COUNT):
			var b: Variant = best[k]
			if b is Dictionary and _is_num(b.get("time")) and float(b.time) > 0.0 and Cars.has_car(str(b.get("car", ""))):
				out[k] = {time = float(b.time), car = str(b.car), up = Upgrades.clean(b.get("up")), date = str(b.get("date", ""))}
	_mutex.unlock()
	return out


## Keep the sector times of a run (`times`: 3 floats, INF or <= 0 for a sector not driven) that beat the
## track's records, with the car and its upgrade levels; one write. Returns the sectors (0..2) improved.
static func submit_sectors(track_id: String, car_id: String, times: Variant, up: Variant = null) -> PackedInt32Array:
	var better := PackedInt32Array()
	if not Cars.has_car(car_id) or Tracks.signature(track_id) == "" or not (times is Array or times is PackedFloat64Array):
		return better
	var cur: Array[Dictionary] = get_sectors(track_id)
	var best: Array = []
	for k in Sectors.COUNT:
		var c: Dictionary = cur[k]
		best.append({time = c.time, car = c.car, up = Array(c.up), date = c.date} if not c.is_empty() else null)
		var t: float = float(times[k]) if k < times.size() and _is_num(times[k]) else INF
		if t > 0.0 and is_finite(t) and (c.is_empty() or t < float(c.time)):
			best[k] = {time = t, car = car_id, up = Array(Upgrades.clean(up)), date = _now()}
			better.append(k)
	if better.is_empty():
		return better
	_mutex.lock()
	(_all().sectors as Dictionary)[track_id] = {sig = Tracks.signature(track_id), physics = Car.PHYSICS_VERSION, best = best}
	_write()
	_mutex.unlock()
	return better


# ---- top-10 lists (v6.32.0) ---------------------------------------------------------

## The track's ten fastest laps and ten fastest times through each sector, any car (sim/top_lists.gd):
## {laps: [{time, car, up, date}] fastest first, sectors: [[...], [...], [...]]}. (A save from before
## v6.32 got its lists once on loading, from what was kept before: _seed_all_tops.)
static func get_tops(track_id: String) -> Dictionary:
	_mutex.lock()
	var out: Dictionary = {laps = [], sectors = [[], [], []]}
	var e: Variant = (_all().tops as Dictionary).get(track_id)
	if e is Dictionary and JsMath.same(e.get("physics"), Car.PHYSICS_VERSION) and _same_track(e, track_id):
		out.laps = _top_list(e.get("laps"))
		var s: Variant = e.get("sectors")
		for k in Sectors.COUNT:
			out.sectors[k] = _top_list(s[k] if s is Array and k < (s as Array).size() else null)
	_mutex.unlock()
	return out


## A saved list read back: the entries with a time and a known car, fastest first, at most SIZE.
static func _top_list(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for b: Variant in v:
			if b is Dictionary and _is_num(b.get("time")) and float(b.time) > 0.0 and Cars.has_car(str(b.get("car", ""))):
				out.append({time = float(b.time), car = str(b.car), up = Upgrades.clean(b.get("up")), date = str(b.get("date", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.time) < float(b.time))
	if out.size() > TopLists.SIZE:
		out.resize(TopLists.SIZE)
	return out


## Every track's lists from a save made before v6.32 (on loading, once; nothing paid for them): the
## laps of each car's best run on it and its sector records.
static func _seed_all_tops() -> void:
	var ids: Dictionary = {}
	for section: String in ["records", "sectors"]:
		for id: Variant in (_data[section] as Dictionary):
			ids[str(id)] = true
	for id: String in ids:
		if Tracks.def(id).is_empty() or (_data.tops as Dictionary).has(id):
			continue
		var l: Dictionary = _seed_tops(id)
		var any: bool = not (l.laps as Array).is_empty()
		for k in Sectors.COUNT:
			any = any or not (l.sectors[k] as Array).is_empty()
		if any:
			(_data.tops as Dictionary)[id] = {sig = Tracks.signature(id), physics = Car.PHYSICS_VERSION, laps = _top_json(l.laps),
				sectors = [_top_json(l.sectors[0]), _top_json(l.sectors[1]), _top_json(l.sectors[2])]}


## The lists a track starts with: the laps of each car's best run, the sector records.
static func _seed_tops(track_id: String) -> Dictionary:
	var out: Dictionary = {laps = [], sectors = [[], [], []]}
	var t: BuiltTrack = Tracks.build(track_id)
	var recs: Variant = (_all().records as Dictionary).get(track_id)
	if t != null and recs is Dictionary:
		var laps: int = t.laps if t.closed else 1
		var per_lap: int = t.cp_samples.size() + 1
		var cars: Array = (recs as Dictionary).keys()
		cars.sort() # (the same order every time: equal laps keep it)
		for car: Variant in cars:
			if not Cars.has_car(str(car)):
				continue
			var r: Dictionary = get_record(track_id, str(car))
			if r.is_empty():
				continue
			var lt := TopLists.record_laps(r.splits, laps, per_lap)
			out.laps = TopLists.merge(out.laps, lt, str(car), r.up, str(r.date)).list
	var sec: Array[Dictionary] = get_sectors(track_id)
	for k in Sectors.COUNT:
		if not sec[k].is_empty():
			out.sectors[k] = [sec[k]]
	return out


## Put a run's times in the track's lists and pay their places (one write): `laps` its lap times,
## `sector_laps` its sector times lap by lap (Sectors.Clock.times), with car `car_id` and upgrade
## levels `up`. The sector records (get_sectors) follow the lists' first places. Returns {laps
## (PackedInt32Array: the places this run's laps took, best first), sectors ([PackedInt32Array] x 3),
## records (PackedInt32Array: the sectors whose record the run set, as submit_sectors), points (paid),
## points_total}; nothing for an unknown car or track.
static func submit_tops(track_id: String, car_id: String, laps: Variant, sector_laps: Variant, up: Variant = null) -> Dictionary:
	var res: Dictionary = {laps = PackedInt32Array(), sectors = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()],
		records = PackedInt32Array(), points = 0, points_total = get_points()}
	if not Cars.has_car(car_id) or Tracks.signature(track_id) == "":
		return res
	var lv: Array = Array(Upgrades.clean(up))
	var date: String = _now()
	_mutex.lock()
	var cur: Dictionary = get_tops(track_id)
	var changed: bool = false
	var m: Dictionary = TopLists.merge(cur.laps, laps, car_id, lv, date)
	res.laps = m.places
	var lists: Dictionary = {laps = m.list, sectors = [[], [], []]}
	changed = changed or not m.places.is_empty()
	for k in Sectors.COUNT:
		var times := PackedFloat64Array()
		if sector_laps is Array:
			for lap: Variant in sector_laps:
				if (lap is Array or lap is PackedFloat64Array) and k < lap.size():
					times.append(float(lap[k]) if _is_num(lap[k]) else INF)
		var ms: Dictionary = TopLists.merge(cur.sectors[k], times, car_id, lv, date)
		lists.sectors[k] = ms.list
		res.sectors[k] = ms.places
		if not ms.places.is_empty():
			changed = true
			if ms.places[0] == 1:
				res.records.append(k)
	for p: int in res.laps:
		res.points += TopLists.points_for(p)
	for k in Sectors.COUNT:
		for p: int in res.sectors[k]:
			res.points += TopLists.points_for(p)
	if changed:
		(_all().tops as Dictionary)[track_id] = {sig = Tracks.signature(track_id), physics = Car.PHYSICS_VERSION,
			laps = _top_json(lists.laps), sectors = [_top_json(lists.sectors[0]), _top_json(lists.sectors[1]), _top_json(lists.sectors[2])]}
		var best: Array = []
		for k in Sectors.COUNT:
			best.append(_top_json([lists.sectors[k][0]])[0] if not (lists.sectors[k] as Array).is_empty() else null)
		(_all().sectors as Dictionary)[track_id] = {sig = Tracks.signature(track_id), physics = Car.PHYSICS_VERSION, best = best}
		var c: Dictionary = _career()
		c.points = maxi(0, int(c.points) + int(res.points))
		_write()
	res.points_total = int(_career().points)
	_mutex.unlock()
	return res


static func _top_json(list: Array) -> Array:
	var out: Array = []
	for e: Dictionary in list:
		out.append({time = float(e.time), car = str(e.car), up = Array(Upgrades.clean(e.get("up"))), date = str(e.get("date", ""))})
	return out


# ---- ghosts ------------------------------------------------------------------------

## The saved ghost of the best run on a track with a car, unchecked (Replay.unpack_ghost
## checks and decodes it), or null.
static func load_ghost(track_id: String, car_id: String = Cars.DEFAULT_CAR) -> Variant:
	_mutex.lock()
	var g: Variant = _entry("ghosts", track_id, car_id)
	_mutex.unlock()
	return g


## Save the ghost of a track and car (Replay.pack_ghost output). False when the file can't be written.
static func save_ghost(track_id: String, car_id: String, ghost: Dictionary) -> bool:
	_mutex.lock()
	var ok: bool = _set_entry("ghosts", track_id, car_id, ghost)
	_mutex.unlock()
	return ok


# ---- settings -----------------------------------------------------------------------

## A remembered setting (see SETTINGS for the names and defaults; a stored value of another
## type reads as the default). Names not in SETTINGS return what was stored, or `fallback`.
static func get_setting(name: String, fallback: Variant = null) -> Variant:
	_mutex.lock()
	var v: Variant = (_all().settings as Dictionary).get(name)
	_mutex.unlock()
	if SETTINGS.has(name):
		var d: Variant = SETTINGS[name]
		return v if typeof(v) == typeof(d) else d
	return fallback if v == null else v


static func set_setting(name: String, value: Variant) -> bool:
	_mutex.lock()
	(_all().settings as Dictionary)[name] = value
	var ok: bool = _write()
	_mutex.unlock()
	return ok


# ---- best scores -----------------------------------------------------------------------

## The best score on a track with a car: {score, date}, or {} (also for one made under other rules or
## physics, or on another version of the track).
static func get_best_score(track_id: String, car_id: String) -> Dictionary:
	_mutex.lock()
	var e: Variant = _entry("scores", track_id, car_id)
	var out: Dictionary = {}
	if e is Dictionary and JsMath.same(e.get("rules"), ScoreState.SCORE_RULES) and JsMath.same(e.get("physics"), Car.PHYSICS_VERSION) and \
			_same_track(e, track_id) and _is_num(e.get("score")) and float(e.score) > 0.0:
		out = {score = float(e.score), date = str(e.get("date", ""))}
	_mutex.unlock()
	return out


## Save a race's score on a track with a car if it beats the best. True when it is a new best (0 never is).
static func submit_score(track_id: String, car_id: String, score: float) -> bool:
	if not is_finite(score) or not (score > 0.0):
		return false
	var prev: Dictionary = get_best_score(track_id, car_id)
	if not prev.is_empty() and prev.score >= score:
		return false
	_mutex.lock()
	_set_entry("scores", track_id, car_id, {score = score, date = _now(), rules = ScoreState.SCORE_RULES, physics = Car.PHYSICS_VERSION,
		sig = Tracks.signature(track_id)})
	_mutex.unlock()
	return true


# ---- AI networks ---------------------------------------------------------------------------

## A car's saved network file (slot: BEST_SLOT, the one training fills), or null.
static func load_network(car_id: String = Cars.DEFAULT_CAR, slot: String = BEST_SLOT) -> Variant:
	_mutex.lock()
	var n: Variant = _entry("networks", car_id, slot)
	_mutex.unlock()
	return n if n is Dictionary else null


## Keep `data` (a network file) as car `car_id`'s network (slot: BEST_SLOT). False when the file
## can't be written (it is kept for this session all the same) or the car is unknown.
static func save_network(data: Dictionary, car_id: String = Cars.DEFAULT_CAR, slot: String = BEST_SLOT) -> bool:
	if not Cars.has_car(car_id):
		return false
	_mutex.lock()
	var ok: bool = _set_entry("networks", car_id, slot, data)
	_mutex.unlock()
	return ok


## The cars (picker order) that have a saved network in `slot`.
static func network_cars(slot: String = BEST_SLOT) -> PackedStringArray:
	var out: PackedStringArray = []
	for id: String in Cars.ids():
		if load_network(id, slot) != null:
			out.append(id)
	return out


static func _now() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"


# ---- the career (v6.5.0: money, points, cars, rewards paid; see sim/economy.gd) -----------

static func _career() -> Dictionary:
	return _all().career


static func get_money() -> int:
	_mutex.lock()
	var n: int = int(_career().money)
	_mutex.unlock()
	return n


static func get_points() -> int:
	_mutex.lock()
	var n: int = int(_career().points)
	_mutex.unlock()
	return n


## Add `n` to the money (negative takes it away; the total never goes below 0). Returns the total.
static func add_money(n: int) -> int:
	return _add("money", n)


## Add `n` to the career points (negative takes them away; never below 0). Returns the total.
static func add_points(n: int) -> int:
	return _add("points", n)


static func _add(key: String, n: int) -> int:
	_mutex.lock()
	var c: Dictionary = _career()
	c[key] = maxi(0, int(c[key]) + n)
	var total: int = c[key]
	_write()
	_mutex.unlock()
	return total


## The cars owned, in picker order (the starting cars always).
static func owned_cars() -> PackedStringArray:
	_mutex.lock()
	var out := PackedStringArray(_career().cars)
	_mutex.unlock()
	return out


static func owns_car(id: String) -> bool:
	return owned_cars().has(id)


## Own car `id` without paying (the terminal's unlock, tests). True when it was not owned yet.
static func give_car(id: String) -> bool:
	if not Cars.has_car(id):
		return false
	_mutex.lock()
	var c: Dictionary = _career()
	var is_new: bool = not (c.cars as Array).has(id)
	if is_new:
		(c.cars as Array).append(id)
		_repair_career(_data) # (picker order)
		_write()
	_mutex.unlock()
	return is_new


## Buy car `id` for `price`: "" when bought (the money is taken and the car owned, in one
## write), "owned" when it already is, "money" when the money is short, "unknown" for an id the
## game doesn't know.
static func purchase_car(id: String, price: int) -> String:
	if not Cars.has_car(id):
		return "unknown"
	_mutex.lock()
	var c: Dictionary = _career()
	var err: String = ""
	if (c.cars as Array).has(id):
		err = "owned"
	elif int(c.money) < price:
		err = "money"
	else:
		c.money = int(c.money) - maxi(0, price)
		(c.cars as Array).append(id)
		_repair_career(_data)
		_write()
	_mutex.unlock()
	return err


## The reward ids already paid on a track with a car (sim/economy.gd).
static func paid_rewards(track_id: String, car_id: String) -> PackedStringArray:
	_mutex.lock()
	var p: Variant = (_career().paid as Dictionary).get(track_id)
	var out := PackedStringArray(p.get(car_id, []) if p is Dictionary and p.get(car_id) is Array else [])
	_mutex.unlock()
	return out


## Mark rewards `ids` paid on a track with a car and add `money` and `points` (one write).
static func pay_rewards(track_id: String, car_id: String, ids: PackedStringArray, money: int, points: int) -> bool:
	_mutex.lock()
	var c: Dictionary = _career()
	if not (c.paid.get(track_id) is Dictionary):
		c.paid[track_id] = {}
	if not (c.paid[track_id].get(car_id) is Array):
		c.paid[track_id][car_id] = []
	var list: Array = c.paid[track_id][car_id]
	for id: String in ids:
		if id.begins_with("under-"): # (v6.30: one margin under the author time per track and car, the best paid)
			for old: Variant in list.duplicate():
				if old is String and String(old).begins_with("under-"):
					list.erase(old)
		if not list.has(id):
			list.append(id)
	c.money = maxi(0, int(c.money) + money)
	c.points = maxi(0, int(c.points) + points)
	var ok: bool = _write()
	_mutex.unlock()
	return ok


## What the upgrade to save version 4 paid for the medals already held ({money, points, medals}),
## once: {} afterwards (and for a new career that held no medals).
static func take_welcome() -> Dictionary:
	_mutex.lock()
	var c: Dictionary = _career()
	var w: Variant = c.get("welcome")
	var out: Dictionary = (w as Dictionary).duplicate() if w is Dictionary else {}
	if c.has("welcome"):
		c.erase("welcome")
		_write()
	_mutex.unlock()
	return out


## True when every track is open whatever the medals held (the terminal's `unlock all`, v6.7.0).
## Unlocks.is_open reads it first.
static func tracks_unlocked() -> bool:
	_mutex.lock()
	var on: bool = _career().get("tracks_unlocked") == true
	_mutex.unlock()
	return on


## Open every track (on) or go back to unlocking them by medals (off). True when it changed.
static func unlock_tracks(on: bool = true) -> bool:
	_mutex.lock()
	var c: Dictionary = _career()
	var was: bool = c.get("tracks_unlocked") == true
	if on and not was:
		c.tracks_unlocked = true
		_write()
	elif not on and was:
		c.erase("tracks_unlocked")
		_write()
	_mutex.unlock()
	return on != was


## The tracks opened by medals, for good (v6.8.0; the first track is always open and isn't listed).
static func opened_tracks() -> PackedStringArray:
	_mutex.lock()
	var out := PackedStringArray(_career().tracks_open)
	_mutex.unlock()
	return out


## Open track `id` for good (Unlocks.claim). True when it was not open by a medal yet.
static func open_track(id: String) -> bool:
	if id == "":
		return false
	_mutex.lock()
	var open: Array = _career().tracks_open
	var is_new: bool = not open.has(id)
	if is_new:
		open.append(id)
		_write()
	_mutex.unlock()
	return is_new


## Start the career over (the terminal's `reset career confirm`): $0, 0 points, only the starting
## cars, no rewards paid (so medals and AI wins pay again when they are next won), the tracks flag
## off. The tracks medals opened stay open (only those the flag opened lock again). Best times,
## scores, ghosts, AI networks and settings are kept, and (v6.14) the cup trophies; the cup payouts
## and a cup in progress go.
## v6.17.0: back to a fresh install (the terminal's `reset everything`). First the save as the game
## holds it is written next to the file as backup_path() ("trackrush_save.backup.json"); a backup
## already there is kept, renamed with its date and time ("trackrush_save.backup-2026-11-10-14-32-05.json"),
## so no backup is ever overwritten. If the backup can't be written nothing is wiped ({ok = false}).
## Then everything but the settings goes: best times and splits, ghosts, scores (so every medal),
## the archive of older track versions, every car's AI network, and the whole career (money, points,
## cars: only the starting ones, paid rewards, upgrades, opened tracks: only the first, the unlock
## flag, the cup payouts, trophies and the cup in progress, the welcome note). The settings stay
## (graphics, sound, display, the ghost toggle) except the menu's picked car and AI opponent, which go
## back to their defaults (the other cars aren't owned any more, and My AI has no network).
## Returns {ok, backup: the backup's real path (globalized), kept: an older backup's new real path or ""}.
## Network files the player saved with "Save best network" (the networks folder) are left alone.
static func reset_everything() -> Dictionary:
	_mutex.lock()
	var d: Dictionary = _all()
	var bk: String = backup_path()
	var kept: String = ""
	if FileAccess.file_exists(bk):
		var stamp: String = Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(bk)).replace("T", "-").replace(":", "-")
		var old_name: String = "%s.backup-%s.json" % [path.get_basename(), stamp]
		var n: int = 2
		while FileAccess.file_exists(old_name):
			old_name = "%s.backup-%s-%d.json" % [path.get_basename(), stamp, n]
			n += 1
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(bk), ProjectSettings.globalize_path(old_name)) != OK:
			_mutex.unlock()
			return {ok = false, backup = ProjectSettings.globalize_path(bk), kept = ""}
		kept = ProjectSettings.globalize_path(old_name)
	var ok: bool = false
	var f := FileAccess.open(bk, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_json_safe(d), "", false, true))
		ok = f.get_error() == OK
		f.close()
	if not ok:
		_mutex.unlock()
		return {ok = false, backup = ProjectSettings.globalize_path(bk), kept = kept}
	var settings: Dictionary = (d.get("settings", {}) as Dictionary).duplicate(true)
	settings.erase("car")
	settings.erase("opponent")
	var fresh: Dictionary = {version = VERSION, records = {}, ghosts = {}, scores = {}, settings = settings, networks = {}, archive = {}, sectors = {}, tops = {}, tops_seeded = true}
	_start_career(fresh)
	_repair_career(fresh)
	_start_fresh(fresh)
	fresh.career.tracks_open = Array(Unlocks.from_records(fresh))
	_data = fresh
	_write()
	_mutex.unlock()
	return {ok = true, backup = ProjectSettings.globalize_path(bk), kept = kept}


## Where reset_everything() writes its backup: next to the save file, "<name>.backup.json".
static func backup_path() -> String:
	return path.get_basename() + ".backup.json"


static func reset_career() -> void:
	_mutex.lock()
	var open: Array = (_career().tracks_open as Array).duplicate()
	var tro: Variant = _cups().get("trophies", {})
	var fresh: Variant = _career().get("fresh", {}) # (these tracks have started anew already)
	_all().career = {fresh = fresh, money = 0, points = 0, cars = Array(_starting_cars()), paid = {}, tracks_open = open, upgrades = {}}
	if tro is Dictionary and not (tro as Dictionary).is_empty():
		_all().career.cups = {paid = [], trophies = (tro as Dictionary).duplicate(true)}
	_write()
	_mutex.unlock()


# ---- car upgrades (v6.11.0; sim/upgrades.gd, sim/economy.gd buy_upgrade) -----------------

## The upgrade levels of car `car_id`: [engine, tyres, nitro, loose, weight, super], each 0..its
## part's top (Upgrades.max_level; all 0 for a car not owned or never upgraded).
static func get_upgrades(car_id: String) -> PackedInt32Array:
	_mutex.lock()
	var c: Dictionary = _career()
	var out: PackedInt32Array = Upgrades.stock()
	if (c.cars as Array).has(car_id):
		out = Upgrades.clean((c.upgrades as Dictionary).get(car_id))
	_mutex.unlock()
	return out


## Buy level `level` of part `part` for car `car_id` at `price`: "" (bought: the money taken and
## the level kept, in one write), "unknown" (car or part), "locked" (the car isn't owned), "max"
## (the part is at the top level), "order" (`level` isn't the next one), "needs" (v6.34: the part
## that opens it isn't there yet: the supercharger needs engine 5), "money" (not enough).
## (v6.34) fitted false: a missed trial, so the level is not kept and half the price comes back
## (price - price / 2 is taken).
static func purchase_upgrade(car_id: String, part: String, level: int, price: int, fitted: bool = true) -> String:
	var i: int = Upgrades.index_of(part)
	if not Cars.has_car(car_id) or i < 0:
		return "unknown"
	_mutex.lock()
	var c: Dictionary = _career()
	var err: String = ""
	var lv: PackedInt32Array = Upgrades.clean((c.upgrades as Dictionary).get(car_id))
	if not (c.cars as Array).has(car_id):
		err = "locked"
	elif lv[i] >= Upgrades.max_level(i):
		err = "max"
	elif level != lv[i] + 1:
		err = "order"
	elif not Upgrades.is_open(part, lv):
		err = "needs"
	elif int(c.money) < price:
		err = "money"
	elif fitted:
		c.money = int(c.money) - maxi(0, price)
		lv[i] = level
		c.upgrades[car_id] = Array(lv)
		_write()
	else:
		c.money = int(c.money) - maxi(0, price - price / 2)
		_write()
	_mutex.unlock()
	return err


## Set car `car_id`'s levels without paying (the terminal's `upgrade`; tests). False for a car
## not owned or unknown; levels are clamped to 0..MAX_LEVEL.
static func set_upgrades(car_id: String, levels: PackedInt32Array) -> bool:
	if not Cars.has_car(car_id):
		return false
	_mutex.lock()
	var c: Dictionary = _career()
	var ok: bool = (c.cars as Array).has(car_id)
	if ok:
		var lv: PackedInt32Array = Upgrades.clean(levels)
		if Upgrades.is_stock(lv):
			(c.upgrades as Dictionary).erase(car_id)
		else:
			c.upgrades[car_id] = Array(lv)
		_write()
	_mutex.unlock()
	return ok


# ---- car setups (v6.38.0: the wing per track, Upgrades.with_setup; v6.39.0: the tyres, Tyres.fit) ----

## The keys a setup holds, each [lowest, highest, default] (v6.38: the wing, 0 off .. 5; the default, 5,
## uses whatever wing the car has; v6.39: the tyre compound, Tyres.DEFS' index, Medium the default).
const SETUP_KEYS: Dictionary = {wing = [0, 5, 5], compound = [0, 3, 1]}


## Every key of SETUP_KEYS from `d` (a file's entry): numbers clamped to their range, anything else the default.
static func _clean_setup(d: Variant) -> Dictionary:
	var out: Dictionary = {}
	for k: String in SETUP_KEYS:
		var r: Array = SETUP_KEYS[k]
		var v: Variant = (d as Dictionary).get(k) if d is Dictionary else null
		out[k] = clampi(int(v), int(r[0]), int(r[1])) if _is_num(v) and is_finite(float(v)) else int(r[2])
	return out


## A clean setup as the file keeps it: only the keys that aren't at their default.
static func _setup_set(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in d:
		if SETUP_KEYS.has(k) and int(d[k]) != int(SETUP_KEYS[k][2]):
			out[k] = int(d[k])
	return out


## Car `car_id`'s setup on track `track_id`: {wing, compound} (the defaults for a car not owned or never set up
## there). Upgrades.with_setup(levels, setup) gives the levels it races with.
static func get_setup(car_id: String, track_id: String) -> Dictionary:
	_mutex.lock()
	var c: Dictionary = _career()
	var out: Dictionary = _clean_setup({})
	var sets: Variant = c.get("setups")
	if (c.cars as Array).has(car_id) and sets is Dictionary and (sets as Dictionary).get(car_id) is Dictionary:
		out = _clean_setup(sets[car_id].get(track_id))
	_mutex.unlock()
	return out


## Set key `key` (SETUP_KEYS: "wing", "compound") of car `car_id`'s setup on track `track_id` to `value` (clamped
## to its range; the default drops it). False for a car not owned or unknown, an unknown key or no
## track. Free.
static func set_setup(car_id: String, track_id: String, key: String, value: int) -> bool:
	return SETUP_KEYS.has(key) and put_setup(car_id, track_id, {key: value})


## (v7.3.0) Set the keys of car `car_id`'s setup on track `track_id` that `setup` has (a preset: all of them), in
## one write; what else it has is left out. False for a car not owned or unknown, or no track.
static func put_setup(car_id: String, track_id: String, setup: Dictionary) -> bool:
	if not Cars.has_car(car_id) or track_id == "":
		return false
	_mutex.lock()
	var c: Dictionary = _career()
	var ok: bool = (c.cars as Array).has(car_id)
	if ok:
		if not (c.get("setups") is Dictionary):
			c.setups = {}
		var per: Dictionary = c.setups[car_id] if (c.setups as Dictionary).get(car_id) is Dictionary else {}
		var one: Dictionary = _clean_setup(per.get(track_id))
		for key: String in SETUP_KEYS:
			if setup.has(key):
				one[key] = clampi(int(setup[key]), int(SETUP_KEYS[key][0]), int(SETUP_KEYS[key][1]))
		one = _setup_set(one)
		if one.is_empty():
			per.erase(track_id)
		else:
			per[track_id] = one
		if per.is_empty():
			(c.setups as Dictionary).erase(car_id)
		else:
			c.setups[car_id] = per
		if (c.setups as Dictionary).is_empty():
			c.erase("setups")
		_write()
	_mutex.unlock()
	return ok


# ---- presets (v7.3.0: setups a car keeps by name, to load on any track) ------------------------------

## How many a car can keep, and how many letters a name can have.
const PRESETS: int = 3
const PRESET_NAME: int = 16


## A preset's name as it is kept: one line without spaces at its ends, at most PRESET_NAME letters; anything
## else gets the number of its place `k`: "Preset 2".
static func preset_name(v: Variant, k: int) -> String:
	var out: String = ""
	if v is String:
		for ch: String in (v as String):
			out += ch if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127 else " "
	out = out.strip_edges().left(PRESET_NAME).strip_edges()
	return out if out != "" else "Preset %d" % (k + 1)


## PRESETS places from `v` (a file's entry, [{name, wing?, compound?} or null]): {name, wing, compound} with the
## values in range, {} for an empty place.
static func clean_presets(v: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in PRESETS:
		var one: Variant = (v as Array)[k] if v is Array and k < (v as Array).size() else null
		if one is Dictionary and not (one as Dictionary).is_empty():
			var p: Dictionary = _clean_setup(one)
			p.name = preset_name((one as Dictionary).get("name"), k)
			out.append(p)
		else:
			out.append({})
	return out


## Clean presets as the file keeps them: only what isn't at its default, null for an empty place, no empty
## places at the end ([]: none at all).
static func presets_json(list: Array) -> Array:
	var out: Array = []
	for p: Dictionary in list:
		if p.is_empty():
			out.append(null)
		else:
			var one: Dictionary = _setup_set(p)
			one.name = String(p.name)
			out.append(one)
	while not out.is_empty() and out.back() == null:
		out.pop_back()
	return out


## Car `car_id`'s presets, one for each of its PRESETS places: {name, wing, compound} (the same keys as
## get_setup), {} for an empty place (all of them for a car not owned).
static func get_presets(car_id: String) -> Array[Dictionary]:
	_mutex.lock()
	var c: Dictionary = _career()
	var all: Variant = c.get("presets")
	var out: Array[Dictionary] = clean_presets(all.get(car_id) if all is Dictionary and (c.cars as Array).has(car_id) else null)
	_mutex.unlock()
	return out


## Keep `setup` ({wing, compound}, as get_setup gives it) as `name` at place `k` (0..PRESETS - 1) of car
## `car_id`'s presets, in place of what is there. False for a car not owned or unknown, or no such place. Free.
static func set_preset(car_id: String, k: int, name: String, setup: Dictionary) -> bool:
	var p: Dictionary = _clean_setup(setup)
	p.name = preset_name(name, k)
	return _put_preset(car_id, k, p)


## Empty place `k` of car `car_id`'s presets (false: as set_preset, or it is empty).
static func drop_preset(car_id: String, k: int) -> bool:
	return _put_preset(car_id, k, {})


static func _put_preset(car_id: String, k: int, p: Dictionary) -> bool:
	if not Cars.has_car(car_id) or k < 0 or k >= PRESETS:
		return false
	_mutex.lock()
	var c: Dictionary = _career()
	var all: Dictionary = c.presets if c.get("presets") is Dictionary else {}
	var list: Array[Dictionary] = clean_presets(all.get(car_id))
	var ok: bool = (c.cars as Array).has(car_id) and not (p.is_empty() and list[k].is_empty())
	if ok:
		list[k] = p
		var kept: Array = presets_json(list)
		if kept.is_empty():
			all.erase(car_id)
		else:
			all[car_id] = kept
		if all.is_empty():
			c.erase("presets")
		else:
			c.presets = all
		_write()
	_mutex.unlock()
	return ok


# ---- looks (v6.41.0: paint, livery and underglow per car, sim/looks.gd) ------------------------

## Every key of Looks.KEYS from `d` (a file's entry): numbers clamped to their range, anything else 0 (factory).
static func _clean_looks(d: Variant) -> Dictionary:
	var out: Dictionary = {}
	for k: String in Looks.KEYS:
		var r: Array = Looks.KEYS[k]
		var v: Variant = (d as Dictionary).get(k) if d is Dictionary else null
		out[k] = clampi(int(v), int(r[0]), int(r[1])) if _is_num(v) and is_finite(float(v)) else int(r[2])
	return out


## Clean looks as the file keeps them: only the keys that aren't factory.
static func _looks_set(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in d:
		if Looks.KEYS.has(k) and int(d[k]) != int(Looks.KEYS[k][2]):
			out[k] = int(d[k])
	return out


## Car `car_id`'s looks: {paint, livery, glow} (all 0, factory, for a car not owned or never changed).
static func get_looks(car_id: String) -> Dictionary:
	_mutex.lock()
	var c: Dictionary = _career()
	var out: Dictionary = _clean_looks({})
	var lk: Variant = c.get("looks")
	if (c.cars as Array).has(car_id) and lk is Dictionary:
		out = _clean_looks((lk as Dictionary).get(car_id))
	_mutex.unlock()
	return out


## Set key `key` (Looks.KEYS: "paint", "livery", "glow") of car `car_id`'s looks to `value` (clamped to its
## range; factory drops it). False for a car not owned or unknown, or an unknown key. Free.
static func set_look(car_id: String, key: String, value: int) -> bool:
	if not Cars.has_car(car_id) or not Looks.KEYS.has(key):
		return false
	_mutex.lock()
	var c: Dictionary = _career()
	var ok: bool = (c.cars as Array).has(car_id)
	if ok:
		if not (c.get("looks") is Dictionary):
			c.looks = {}
		var one: Dictionary = _clean_looks((c.looks as Dictionary).get(car_id))
		one[key] = clampi(value, int(Looks.KEYS[key][0]), int(Looks.KEYS[key][1]))
		one = _looks_set(one)
		if one.is_empty():
			(c.looks as Dictionary).erase(car_id)
		else:
			c.looks[car_id] = one
		if (c.looks as Dictionary).is_empty():
			c.erase("looks")
		_write()
	_mutex.unlock()
	return ok


# ---- championships (v6.14.0; sim/cups.gd, sim/cup_run.gd, sim/economy.gd claim_cup) ----------

## The career's cups section ({paid, trophies, run?}), made when missing (not written until a change).
static func _cups() -> Dictionary:
	var c: Dictionary = _career()
	if not (c.get("cups") is Dictionary):
		c.cups = {paid = [], trophies = {}}
	return c.cups


## The cup reward ids paid (sim/economy.gd).
static func cup_paid() -> PackedStringArray:
	_mutex.lock()
	var out := PackedStringArray(_cups().paid)
	_mutex.unlock()
	return out


## The end of a cup (Economy.claim_cup), in one write: rewards `ids` paid with `money` and `points`, the
## trophy (place `place` at `level` in cup `cup`, the best kept) and the cup in progress cleared.
static func finish_cup(cup: String, level: String, place: int, ids: PackedStringArray, money: int, points: int) -> bool:
	_mutex.lock()
	var c: Dictionary = _career()
	var cu: Dictionary = _cups()
	for id: String in ids:
		if not (cu.paid as Array).has(id):
			(cu.paid as Array).append(id)
	c.money = maxi(0, int(c.money) + money)
	c.points = maxi(0, int(c.points) + points)
	_keep_place(cu, cup, level, place)
	cu.erase("run")
	var ok: bool = _write()
	_mutex.unlock()
	return ok


static func _keep_place(cu: Dictionary, cup: String, level: String, place: int) -> void:
	if place < 1 or place > 6 or cup == "" or level == "":
		return
	if not (cu.trophies.get(cup) is Dictionary):
		cu.trophies[cup] = {}
	var was: int = int(cu.trophies[cup].get(level, 0))
	if was == 0 or place < was:
		cu.trophies[cup][level] = place


## Every cup's best place per level: {cup id: {level id: place}} (a copy).
static func cup_trophies() -> Dictionary:
	_mutex.lock()
	var out: Dictionary = (_cups().trophies as Dictionary).duplicate(true)
	_mutex.unlock()
	return out


## The best place in cup `cup` at `level` (0: never finished it).
static func cup_place(cup: String, level: String) -> int:
	var t: Variant = cup_trophies().get(cup)
	return int((t as Dictionary).get(level, 0)) if t is Dictionary else 0


## Set the place of cup `cup` at `level` without paying (the terminal's `cup award`); 0 clears it.
static func set_cup_place(cup: String, level: String, place: int) -> void:
	_mutex.lock()
	var cu: Dictionary = _cups()
	if place <= 0:
		if cu.trophies.get(cup) is Dictionary:
			(cu.trophies[cup] as Dictionary).erase(level)
			if (cu.trophies[cup] as Dictionary).is_empty():
				(cu.trophies as Dictionary).erase(cup)
	else:
		if not (cu.trophies.get(cup) is Dictionary):
			cu.trophies[cup] = {}
		cu.trophies[cup][level] = clampi(place, 1, 6)
	_write()
	_mutex.unlock()


## Every trophy gone (the terminal's `cup clear`); the cup rewards paid stay paid.
static func clear_cup_trophies() -> void:
	_mutex.lock()
	_cups().trophies = {}
	_write()
	_mutex.unlock()


## The cup in progress (CupRun.to_dict()), {} when none.
static func get_cup_run() -> Dictionary:
	_mutex.lock()
	var r: Variant = _cups().get("run")
	var out: Dictionary = (r as Dictionary).duplicate(true) if r is Dictionary else {}
	_mutex.unlock()
	return out


static func set_cup_run(d: Dictionary) -> bool:
	_mutex.lock()
	_cups().run = d.duplicate(true)
	var ok: bool = _write()
	_mutex.unlock()
	return ok


static func clear_cup_run() -> void:
	_mutex.lock()
	var cu: Dictionary = _cups()
	if cu.has("run"):
		cu.erase("run")
		_write()
	_mutex.unlock()
