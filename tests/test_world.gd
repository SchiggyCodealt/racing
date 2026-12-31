extends RefCounted
## test_world.gd: headless checks of the 3D world (world/): noise and random ports,
## themes and quality levels, car models, chase camera, track meshes, fleet; (v8.2) the tracks with land of their
## own (world/wild/): road, verge, barriers, signs, cones, checkpoints, all layers and quality levels; the road
## surfaces: dust and snow spray (pooled, scaled by quality), surface-coloured tyre marks; (v6.10)
## the AI opponent's dust, no camera rumble on loose ground but mud and snow on
## the screen (world/screen_grime.gd: builds, fades, quality, setting, the middle kept clear);
## the themes of v6.4: the arctic sky's northern lights; (v6.12.0) the cars' sound (audio/): every car's
## engine character, the pitch following the rpm (and the gear changes), the levels, the limiter,
## crackle, turbo and nitro, the script time, and a car's events (wall hits, landings, nitro, the
## turbo's blow-off) and ground loops from the sim's state; (v7.4.0) the pieces all eleven upgrade parts
## put on every car.
## The pictures themselves are checked by eye with tests/visual/world_*.gd.

const VNoise = preload("res://world/noise.gd")
const Themes = preload("res://world/themes.gd")
const TrackMesh = preload("res://world/track_mesh.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const Shapes = preload("res://world/car_shapes.gd")
const Kit = preload("res://world/car_kit.gd")
const CarBuild = preload("res://world/car_build.gd")
const CarParts = preload("res://world/car_parts.gd")
const CarReal = preload("res://world/car_real.gd")
const Views = preload("res://world/car_views.gd")
const RealTrack = preload("res://world/real/real_track.gd")
const RoadLook = preload("res://world/wild/road_look.gd")
const Trackside = preload("res://world/wild/trackside.gd")
const Barriers = preload("res://world/wild/road_barriers.gd")


func run(t) -> bool:
	_noise(t)
	_themes(t)
	_cars(t)
	_camera(t)
	_views(t)
	_tracks(t)
	_wild_roads(t)
	_circuit_roads(t)
	_wild_layers(t)
	_surfaces(t)
	# (the sound before the fleet and the threaded build: the audio thread lets go of a freed
	# player's playback a moment later, and quitting right after a free counts it as leaked)
	_engine_sound(t)
	_car_sound(t)
	_fleet(t)
	_threaded(t)
	return true


func _near(a: float, b: float, eps := 1e-12) -> bool:
	return absf(a - b) <= eps


func _noise(t) -> void:
	t.section("noise and random numbers = the JS (trackMesh.js)")
	# reference values from node (the JS functions verbatim)
	var seed := VNoise.track_seed("lighthouse-bay")
	t.check(seed == 3307829481, "track seed of lighthouse-bay (%d)" % seed)
	var r := VNoise.Rng.new(seed ^ 0x9e3779b9)
	var a := r.next()
	var b := r.next()
	var c := r.next()
	t.check(_near(a, 0.32860470563173294) and _near(b, 0.6063826936297119) and _near(c, 0.14256579498760402), "mulberry32 sequence")
	t.check(_near(VNoise.vnoise(3.7, -12.25, 5), 0.25340890675818084), "vnoise")
	t.check(_near(VNoise.vnoise(-1003.4, 77.1, seed + 41), 0.3429865046370618), "vnoise, big seed")
	t.check(_near(VNoise.vnoise(0.5, 0.5, -7), 0.47894758341135457), "vnoise, negative seed")
	t.check(_near(VNoise.fbm(12.5, -3.25, 3, seed + 31), 0.5796967497860075), "fbm 3 octaves")
	t.check(_near(VNoise.fbm(-0.37, 2.2, 4, 11), 0.503399964159159), "fbm 4 octaves")
	var fast := VNoise.fast_fbm(seed, 4)
	var lo := INF
	var hi := -INF
	for k in 2000:
		var v := 0.5 + 0.5 * fast.get_noise_2d(k * 0.37, k * 0.11)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	t.check(lo >= 0.0 and hi <= 1.0 and hi - lo > 0.4, "fast fbm stays in 0..1 with spread (%.2f..%.2f)" % [lo, hi])


func _themes(t) -> void:
	t.section("themes and quality levels")
	var keys := ["sky", "sun", "hemi", "env", "fog", "exposure", "bloom", "ground", "hills", "mountains", "mountainStyle", "accent", "lamps", "scenery", "tuft"]
	for nm: String in Themes.NAMES:
		var th: Dictionary = Themes.THEMES[nm]
		var missing := []
		for k: String in keys:
			if not th.has(k):
				missing.append(k)
		t.check(missing.is_empty(), "theme %s has every field %s" % [nm, missing])
	t.check(Themes.get_theme("nope") == Themes.THEMES["meadow"], "unknown theme -> meadow")
	for q: String in Themes.QUALITY_ORDER:
		var d: Dictionary = Themes.QUALITY[q]
		t.check(d.has("scenery") and d.has("shadow") and d.has("tufts") and d.has("lamp_lights") and d.has("terrain_shadows"), "quality %s complete" % q)
	var low: Dictionary = Themes.QUALITY["low"]
	# v8.0: ultra above high; the realistic part of each level (world/real/) gets lighter level by level
	var falls := true
	for k: String in ["shadow", "shadow_dist", "splits", "msaa", "ssao", "plants", "plant_near", "plant_far", "grass", "fall"]:
		for i in Themes.QUALITY_ORDER.size() - 1:
			falls = falls and float(Themes.QUALITY[Themes.QUALITY_ORDER[i]]["real"][k]) >= float(Themes.QUALITY[Themes.QUALITY_ORDER[i + 1]]["real"][k])
	t.check(Themes.QUALITY_ORDER == ["ultra", "high", "medium", "low"] and Themes.QUALITY.keys() == Themes.QUALITY_ORDER and falls, "four levels, each lighter than the one before")
	t.check(not low["bloom"] and not low["ssao"] and not low["tufts"] and float(low["scenery"]) < 0.5 and int(low["msaa"]) == 0, "low stays light")
	var w := World.new()
	var auroras := []
	for nm: String in Themes.NAMES:
		w.set_theme(nm)
		t.check(w.theme_name == nm and _near(w.env.fog_depth_end, float(Themes.THEMES[nm]["fog"]["far"]), 1e-3), "World.set_theme(%s)" % nm)
		if float(w.sky_mat.get_shader_parameter("aurora")) > 0.0:
			auroras.append(nm)
	# v6.4: the arctic night has the northern lights in its sky, no other theme does
	t.check(auroras == ["arctic"], "northern lights in the sky of %s only" % [auroras])
	w.set_quality("low")
	t.check(w.quality == "low" and w.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and not w.env.glow_enabled, "World.set_quality(low)")
	w.free()
	_real_light(t)


## v8.0: the realistic light of a track with a real place (world/real/air.gd), and not a trace of it on the others.
func _real_light(t) -> void:
	var props := func(o: Object) -> Dictionary:
		var d := {}
		for p: Dictionary in o.get_property_list():
			if int(p.usage) & PROPERTY_USAGE_STORAGE and p.name != "sky" and p.name != "script":
				d[p.name] = o.get(p.name)
		return d
	var tr := Tracks.build("monaco")
	var site := Site.of(tr)
	var fresh := World.new()
	fresh.set_theme("alpine")
	var w := World.new()
	w.set_theme("riviera")
	var plain: bool = w.air == null
	w.set_theme("riviera", site)
	var on: bool = w.air != null and w.env.sky.sky_material != w.sky_mat and w.env.tonemap_mode != fresh.env.tonemap_mode and w.sun_dir.z > 0.0
	t.check(plain and on, "riviera: the classic look without a site, the realistic light with it")
	for q: String in Themes.QUALITY_ORDER:
		w.set_quality(q)
		on = on and is_equal_approx(w.sun.directional_shadow_max_distance, float(Themes.QUALITY[q]["real"]["shadow_dist"]))
	t.check(on, "its shadows follow the realistic part of every quality level")
	var probes := w.air.find_children("*", "ReflectionProbe", false, false)
	var shown := func() -> int: return probes.filter(func(p: Node) -> bool: return p.visible).size()
	var at_low: int = shown.call()
	w.set_quality("high")
	t.check(at_low > 0 and at_low < shown.call() and probes.size() <= int(ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count")),
		"low keeps only the tunnel's %d reflection probes, high has %d, and all fit into the atlas" % [at_low, shown.call()])
	var eyes := [500.0, 1300.0, 1660.0, 2000.0].map(func(m: float) -> float:
		var i := tr.wrap(roundi(m / tr.seg_len))
		return snappedf(w.air._eye_target(Vector3(tr.px[i], tr.py[i] + 1.5, tr.pz[i])), 0.01))
	t.check(eyes[0] == 1.0 and eyes[1] == 1.0 and eyes[2] > 1.5 and eyes[3] == 1.0, "the eye opens in the tunnel and only there: %s" % [eyes])
	var seen := []
	for k: String in World.Air.WEATHERS:
		w.set_weather(k)
		seen.append(w.air.weather)
	t.check(seen == World.Air.WEATHERS.keys(), "every weather can be set: %s" % [seen])
	w.set_quality("high")
	w.set_theme("alpine")
	var a: Dictionary = props.call(fresh.env)
	var b: Dictionary = props.call(w.env)
	var sa: Dictionary = props.call(fresh.sun)
	var sb: Dictionary = props.call(w.sun)
	var off := []
	for k: String in a:
		if a[k] != b[k]:
			off.append(k)
	for k: String in sa:
		if sa[k] != sb[k]:
			off.append("sun " + k)
	t.check(w.air == null and w.env.sky.sky_material == w.sky_mat and off.is_empty(), "back on a classic track nothing of it is left %s" % [off])
	w.free()
	fresh.free()


func _cars(t) -> void:
	t.section("car models")
	for id: String in Cars.ids():
		var car := CarModel.new(id)
		t.tree.root.add_child(car)
		var tris := car.triangles()
		t.check(tris > 8000 and car.skeleton.get_bone_count() == Kit.BONE_COUNT and car.opaque_mesh.skin != null and car.opaque_mesh.mesh != null,
			"%s builds: one skinned mesh of %d triangles on %d bones" % [id, tris, car.skeleton.get_bone_count()])
		var state := {"x": 10.0, "y": 2.0, "z": -5.0, "yaw": 0.7, "pitch": 0.02, "roll": -0.03, "steer_angle": 0.3, "wheel_rot": 1.2,
			"vx": 3.0, "vz": 20.0, "speed": 20.2, "boost": 1.0, "boosting": true, "drifting": true, "slip": 0.4}
		var prev := state.duplicate()
		prev["x"] = 9.0
		car.update(state, prev, 0.5, 1.0 / 60.0)
		var p := car.position
		t.check(p.is_finite() and _near(p.x, 9.5, 1e-6) and _near(p.z, -5.0, 1e-6), "%s interpolates its position" % id)
		t.check(_near(car.rotation.y, 0.7, 1e-6), "%s faces its yaw" % id)
		# wheels: the fronts steer, the rears don't; all of them roll by wheel_rot
		var sk := car.skeleton
		var fl := sk.get_bone_pose(Kit.UPRIGHT0)
		var rl := sk.get_bone_pose(Kit.UPRIGHT0 + 2)
		var spin := sk.get_bone_pose(Kit.SPIN0 + 3)
		t.check(_near(fl.basis.get_euler().y, 0.3, 1e-4) and rl.basis.is_equal_approx(Basis.IDENTITY) and
			spin.basis.is_equal_approx(Basis(Vector3.RIGHT, 1.2)), "%s: front wheels steer 0.3 rad, every wheel rolls" % id)
		# the steering wheel turns with the front wheels and the hands stay on it (arm IK)
		var sw := sk.get_bone_pose(Kit.STEERING)
		var turned := sw.basis.get_rotation_quaternion().get_angle()
		var gap := 0.0
		var joint := 0.0
		for side in 2:
			var hd_r: Vector3 = car.rig["hands"][side]
			var el_r: Vector3 = car.rig["elbows"][side]
			var fore := sk.get_bone_pose(Kit.ARM_FL if side == 0 else Kit.ARM_FR)
			var upper := sk.get_bone_pose(Kit.ARM_UL if side == 0 else Kit.ARM_UR)
			gap = maxf(gap, (fore * hd_r).distance_to(sw * hd_r))
			joint = maxf(joint, (fore * el_r).distance_to(upper * el_r))
		t.check(_near(turned, 0.3 * CarModel.WHEEL_TURN, 0.02) and gap < 0.002 and joint < 1e-4,
			"%s: steering wheel turned %.2f rad, hands on it (%.4f m off), elbows joined" % [id, turned, gap])
		var look := sk.get_bone_pose(Kit.HEAD_BONE).basis * Vector3(0, 0, 1)
		t.check(look.x > 0.1, "%s: the driver looks into the left turn (%.2f)" % [id, look.x])
		var prof := CarModel.profile(id)
		t.check((prof["parts"] as Array).size() > 3 and (prof["wheels"] as Array).size() == 2 and prof.has("rim"), "%s side profile" % id)
		car.free()
	_car_motion(t)
	_car_lights(t)
	var ghost := CarModel.new("dune", {"ghost": true})
	ghost.update({"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0}, null, 1.0, 1.0 / 60.0)
	var gd := ghost.opaque_mesh.material_override as ShaderMaterial
	var gm := (gd.next_pass if gd != null else null) as StandardMaterial3D
	t.check(gm != null and gd.shader.code.contains("depth_draw_always") and gd.render_priority < gm.render_priority and gm.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED,
		"ghost: its depth first, then the colour on the front-most surface only (nothing of its inside shows)")
	t.check(ghost.position.is_finite() and ghost.glass_mesh == null and gm != null and gm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and
		ghost.smoke == null and ghost.headlights.is_empty(), "ghost: see-through, driver included, no glass, smoke or lights; updates with a minimal state")
	ghost.free()
	var light := CarModel.new("racer", {"detail": 0})
	var full := CarModel.new("racer")
	t.check(light.triangles() < full.triangles() * 0.6, "low detail: %d triangles against %d" % [light.triangles(), full.triangles()])
	light.free()
	full.free()
	_car_upgrades(t)
	_car_parts(t)
	_car_looks(t)


## v6.11.0: the upgrades' parts on the model (CarBuild.upgrades): one more skinned mesh with the car's
## material, more of it at higher levels, none on a stock car or a ghost. v8.0: the pieces modelled with the realistic cars
## (world/car_parts.gd) are on every one of them; the cars without a new body have the old ones (car_parts_old.gd: mud flaps only
## with wheel arches and without their own).
func _car_upgrades(t) -> void:
	var stock := CarModel.new("racer", {"levels": [0, 0, 0, 0]})
	var none := CarModel.new("racer")
	var ghost := CarModel.new("racer", {"ghost": true, "levels": [3, 3, 3, 3, 3]})
	t.check(stock.upgrade_mesh == null and none.upgrade_mesh == null and ghost.upgrade_mesh == null and stock.triangles() == none.triangles(),
		"a stock car and a ghost draw no upgrade parts")
	stock.free()
	ghost.free()
	var lines: PackedStringArray = []
	var ok := true
	var grow_max := 0.0
	for id: String in Cars.ids():
		var real := CarReal.has(id)
		var most := 12000 + 1900 * maxi(CarBuild.rig(id)["nozzles"].size() - 2, 0) if real else 6000 # (tips and rings for every tail pipe)
		var tri := {}
		for lv: Array in [[1, 0, 0, 0], [3, 0, 0, 0], [0, 1, 0, 0], [0, 3, 0, 0], [0, 0, 1, 0], [0, 0, 3, 0], [0, 0, 0, 3], [0, 0, 0, 0, 1], [0, 0, 0, 0, 3], [3, 3, 3, 3, 3],
				[10, 0, 0, 0], [0, 10, 0, 0], [0, 0, 10, 0], [0, 0, 0, 10], [0, 0, 0, 0, 10], [10, 10, 10, 10, 10]]:
			var kit = CarBuild.upgrades(id, PackedInt32Array(lv), 1)
			tri[",".join(lv.map(func(x: int) -> String: return str(x)))] = kit.triangles()
		var flaps: bool = tri["0,0,0,3"] > 0
		var want_flaps: bool = real or not (id in ["drifter", "dune", "apex", "quadra"])
		# (each part adds its own pieces: everything at 3 is the sum of the parts at 3)
		ok = ok and tri["1,0,0,0"] > 0 and tri["3,0,0,0"] >= tri["1,0,0,0"] and tri["0,1,0,0"] > 0 and tri["0,0,3,0"] > tri["0,0,1,0"] and flaps == want_flaps and \
			tri["3,3,3,3,3"] == tri["3,0,0,0"] + tri["0,3,0,0"] + tri["0,0,3,0"] + tri["0,0,0,3"] + tri["0,0,0,0,3"] and \
			tri["10,10,10,10,10"] == tri["10,0,0,0"] + tri["0,10,0,0"] + tri["0,0,10,0"] + tri["0,0,0,10"] + tri["0,0,0,0,10"] and tri["0,0,10,0"] > tri["0,0,3,0"] and \
			tri["10,10,10,10,10"] < most and tri["0,0,0,0,1"] > 0 and tri["0,0,0,0,10"] >= tri["0,0,0,0,1"]
		# (v6.16: level 10 grows the parts only a little past level 3: the box round them at most 6 cm bigger each way;
		# v8.0: without the paint on the tyres, which goes all round at 10; mud flaps grow down 8 cm)
		var paint := 0 if real else 1
		var b3: AABB = _kit_box(CarBuild.upgrades(id, PackedInt32Array([3, 3 * paint, 3, 3, 3]), 1))
		var b10: AABB = _kit_box(CarBuild.upgrades(id, PackedInt32Array([10, 10 * paint, 10, 10, 10]), 1))
		var d0: Vector3 = (b3.position - b10.position).abs()
		var d1: Vector3 = (b10.end - b3.end).abs()
		var grow: float = maxf(maxf(d0.x, maxf(d0.y, d0.z)), maxf(d1.x, maxf(d1.y, d1.z)))
		ok = ok and grow < (0.09 if real else 0.06)
		grow_max = maxf(grow_max, grow)
		var car := CarModel.new(id, {"levels": [3, 3, 3, 3, 3]})
		t.tree.root.add_child(car)
		ok = ok and car.upgrade_mesh != null and car.upgrade_mesh.material_override == car.materials[0] and car.upgrade_mesh.skin == car.opaque_mesh.skin and \
			car.triangles() == int(CarModel.meshes(id, 1)["triangles"]) + tri["3,3,3,3,3"] and tri["3,3,3,3,3"] < most
		lines.append("%s %d%s" % [id, tri["3,3,3,3,3"], "" if flaps else " (no flaps)"])
		car.free()
	var low := CarModel.new("thunder", {"levels": [3, 3, 3, 3, 3], "detail": 0})
	ok = ok and low.upgrade_mesh != null and CarBuild.upgrades("thunder", PackedInt32Array([3, 3, 3, 3, 3]), 0).triangles() < CarBuild.upgrades("thunder", PackedInt32Array([3, 3, 3, 3, 3]), 1).triangles()
	low.free()
	none.free()
	t.check(ok, "the upgrades on the model (one skinned mesh with the car's material, triangles with everything at 3: %s): exhaust tips, painted tyres, nitro rings, mud flaps, hub covers (on every realistic car); fewer triangles on low detail; v6.16: everything at 10 is the sum of the parts at 10, at most %.1f cm bigger round than at 3" % [", ".join(lines), grow_max * 100.0])


## v7.4.0: the pieces of the supercharger, the aero tune, the brakes, the suspension, the wing and the nitro tune
## (world/car_parts.gd) on every car: some at every level and more surface with each; everything at its top is
## the sum of the parts and stays within a budget; no triangle inside out; nothing in the road; every piece on the
## body touches the car it is on (at level 1 and at the top), so a change to a car's shape can't leave one floating.
## v8.0: on a realistic car all of that goes for all eleven parts at every level; what turns with a wheel stays inside its rim and
## at most 2.5 cm outside its tyre; the coil-overs stay inside the wheel houses (nothing of them shows above the body); the pieces are measured for
## the car they are on (tools/real/car/fit_upgrades.gd), quick to build, and another level is there at once.
func _car_parts(t) -> void:
	var top := PackedInt32Array([10, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5])
	var grows := true
	var least := INF
	var shrunk: PackedStringArray = []
	var sums := true
	var inside_out := 0
	var low := INF
	var most := [0, 0]       # (the cars with old pieces, the realistic ones)
	var most_light := [0, 0]
	var loose: PackedStringArray = []
	var islands := 0
	var boxed := true
	var off_wheel: PackedStringArray = []
	var showing: PackedStringArray = []
	var slowest := 0.0
	var quick := INF
	var fitted: PackedStringArray = []
	for id: String in Cars.ids():
		var rig := CarBuild.rig(id)
		var real := CarReal.has(id)
		var kind := int(real)
		var body: Dictionary = _solid(CarBuild.build(id, 1)["opaque"])
		if real:
			fitted.append(id)
			boxed = boxed and CarParts.fit(id).has("wheels") and CarParts.fit(id)["bottles"].size() == 2 and CarParts.fit(id)["sill"].size() > 8
		var sum := 0
		for p in top.size():
			var lv := PackedInt32Array()
			lv.resize(top.size())
			var before := 0.0
			var wide := 0.0
			var tips := _solid(CarParts.piece(id, CarParts.ENGINE, top, rig, 1)) if real and p == CarParts.NITRO else {} # (its rings sit on them)
			for k in range(1, top[p] + 1):
				if p < CarParts.BLOWER and k < top[p] and not real:
					continue # (the first five: _car_upgrades)
				lv[p] = k
				if p == CarParts.NITRO:
					lv[CarParts.ENGINE] = top[CarParts.ENGINE] # (the collars sit on the engine's tips)
				var t0 := Time.get_ticks_usec()
				var kit: Kit = CarParts.piece(id, p, lv, rig, 1)
				if real and slowest > 0.0:
					quick = minf(quick, (Time.get_ticks_usec() - t0) / 1000.0)
				slowest = maxf(slowest, (Time.get_ticks_usec() - t0) / 1000.0)
				var area := 0.0
				for i in range(0, kit.idx.size(), 3):
					var a := kit.pos[kit.idx[i]]
					var n := (kit.pos[kit.idx[i + 1]] - a).cross(kit.pos[kit.idx[i + 2]] - a)
					area += n.length() * 0.5
					if n.length() > 1e-9 and n.dot(kit.nor[kit.idx[i]] + kit.nor[kit.idx[i + 1]] + kit.nor[kit.idx[i + 2]]) <= 0.0:
						inside_out += 1
				if p == CarParts.WEIGHT and real: # (windows and blades: its size counts)
					grows = grows and area > 0.05 and _reach(kit, rig) > wide + 0.004
					wide = _reach(kit, rig)
				elif p >= CarParts.BLOWER or real:
					var more: bool = area > (0.005 if p == CarParts.TYRES else 0.02) and area > before * 1.01
					grows = grows and more
					if not more:
						shrunk.append("%s's %s %d" % [id, Upgrades.PARTS[p].name, k])
					if k > 1:
						least = minf(least, area / before - 1.0)
					before = area
				if real and p in [CarParts.WEIGHT, CarParts.BRAKES, CarParts.TYRES] and not _on_wheels(kit, rig, p != CarParts.TYRES):
					off_wheel.append("%s's %s %d" % [id, Upgrades.PARTS[p].name, k])
				if kit.pos.is_empty() or p in [CarParts.TYRES, CarParts.WEIGHT, CarParts.BRAKES]:
					continue # (on the wheels)
				low = minf(low, _kit_box(kit).position.y)
				if (p >= CarParts.BLOWER or real) and (k == 1 or k == top[p]):
					for isle: PackedInt32Array in _islands(kit):
						islands += 1
						if not _touches(kit, isle, body) and (tips.is_empty() or not _touches(kit, isle, tips)):
							loose.append("%s's %s %d at %s" % [id, Upgrades.PARTS[p].name, k, kit.pos[kit.idx[isle[0] * 3]]])
				if real and p == CarParts.SPRINGS and rig["wheels"][0]["c"].x > 0.0 and k == top[p] and not CarParts.mounts(id, rig).get("bare", false) and _shows(kit, body):
					showing.append(id)
			sum += CarParts.piece(id, p, lv, rig, 1).triangles()
		var all := CarBuild.upgrades(id, top, 1).triangles()
		sums = sums and all == sum
		var pipes := maxi(rig["nozzles"].size() - 2, 0) if real else 0 # (every tail pipe has its own tip and rings: more than two of them may cost more)
		most[kind] = maxi(most[kind], all - pipes * 1900)
		most_light[kind] = maxi(most_light[kind], CarBuild.upgrades(id, top, 0).triangles() - pipes * 500)
		var car := CarModel.new(id, {"levels": top})
		var in_car: AABB = car.upgrade_mesh.mesh.get_aabb()
		boxed = boxed and car.upgrade_mesh.custom_aabb.encloses(in_car) and in_car.end.y < 2.0
		car.free()
	t.check(CarParts.Old.PLACES.size() == Cars.ids().size() and grows, "every part has a piece on every car (all eleven on %s, six on the others), at least %.0f %% more of it at each level%s" % [", ".join(fitted), least * 100.0,
		"" if shrunk.is_empty() else ": not " + ", ".join(shrunk)])
	t.check(sums and most[0] < 12500 and most_light[0] < 5500 and most[1] < 31500 and most_light[1] < 8300, "everything at its top is the sum of the parts: with two tail pipes at most %d triangles, %d on low detail (the old pieces: %d, %d)" % [most[1], most_light[1], most[0], most_light[0]])
	t.check(inside_out == 0 and low > 0.045 and boxed, "no triangle inside out (%d), nothing in the road (lowest %.2f m), all of it inside the box that decides what is drawn" % [inside_out, low])
	t.check(loose.is_empty(), "each of the %d separate pieces touches its car%s" % [islands, "" if loose.is_empty() else ": " + "; ".join(loose)])
	t.check(off_wheel.is_empty() and showing.is_empty(), "covers and brakes stay inside the rims, paint and covers on the tyres' side; no coil-over shows above the body%s" % ["" if off_wheel.is_empty() and showing.is_empty() else ": " + ", ".join(off_wheel) + " / " + ", ".join(showing)])
	var lv2 := top.duplicate()
	lv2[CarParts.WING] = 4
	CarBuild.upgrades("racer", lv2, 1).to_mesh(true)
	lv2[CarParts.WING] = 3
	var t1 := Time.get_ticks_usec()
	CarBuild.upgrades("racer", lv2, 1).to_mesh(true)
	var again := (Time.get_ticks_usec() - t1) / 1000.0
	t.check(slowest < 400.0 and again < 250.0, "the slowest piece is built in %.0f ms, another level is on the car in %.0f ms (limits for a busy machine: 400, 250)" % [slowest, again])


## How far the pieces on the front left wheel reach from its middle.
static func _reach(kit: Kit, rig: Dictionary) -> float:
	var c: Vector3 = rig["wheels"][0]["c"]
	var r := 0.0
	for i in kit.pos.size():
		if kit.bones[i * 4] == Kit.SPIN0:
			r = maxf(r, Vector2(kit.pos[i].y - c.y, kit.pos[i].z - c.z).length())
	return r


## Whether everything of the kit hangs on a wheel, inside its rim (or its tyre) and at most 2.5 cm outside its side.
static func _on_wheels(kit: Kit, rig: Dictionary, in_rim: bool) -> bool:
	for i in kit.pos.size():
		var b := kit.bones[i * 4]
		var w := b - (Kit.SPIN0 if b >= Kit.SPIN0 else Kit.UPRIGHT0)
		if w < 0 or w > 3:
			return false
		var wd: Dictionary = rig["wheels"][w]
		var c: Vector3 = wd["c"]
		var p := kit.pos[i]
		if Vector2(p.y - c.y, p.z - c.z).length() > float(wd["r"]) * (0.68 if in_rim else 1.0) or absf(p.x) > absf(c.x) + float(wd["w"]) * 0.5 + 0.025 or absf(p.x) < absf(c.x) - float(wd["w"]) * 0.5:
			return false
	return true


## Whether a corner of the kit has nothing of the body above it (the wheels don't count: their bones spin).
static func _shows(kit: Kit, body: Dictionary) -> bool:
	var soup := PackedVector3Array()
	var bpos: PackedVector3Array = body["pos"]
	for i: int in body["idx"]:
		soup.append(bpos[i])
	var m := TriangleMesh.new()
	m.create_from_faces(soup)
	for i in range(0, kit.pos.size(), 7):
		if m.intersect_ray(kit.pos[i] + Vector3(0, 0.002, 0), Vector3.UP).is_empty():
			return true
	return false


## The triangles of a kit with their boxes: {pos, idx, lo, hi} (_touches).
static func _solid(kit: Kit) -> Dictionary:
	var lo := PackedVector3Array()
	var hi := PackedVector3Array()
	for i in range(0, kit.idx.size(), 3):
		var a := kit.pos[kit.idx[i]]
		var b := kit.pos[kit.idx[i + 1]]
		var c := kit.pos[kit.idx[i + 2]]
		lo.append(a.min(b).min(c))
		hi.append(a.max(b).max(c))
	return {"pos": kit.pos, "idx": kit.idx, "lo": lo, "hi": hi}


## The kit's triangles (their numbers) in groups that hang together: they share corners, or their boxes overlap.
static func _islands(kit: Kit) -> Array:
	var up := {} # corner (0.1 mm grid) -> the number of its group
	var groups: Array = [] # [box, triangles] or null
	for i in range(0, kit.idx.size(), 3):
		var g := -1
		var box := AABB(kit.pos[kit.idx[i]], Vector3.ZERO)
		for j in 3:
			var p := kit.pos[kit.idx[i + j]]
			box = box.expand(p)
			var q := Vector3i((p * 10000.0).round())
			var o: int = up.get(q, -1)
			while o >= 0 and groups[o] is int: # (merged into another one)
				o = groups[o]
			if o >= 0 and g >= 0 and o != g:
				groups[g] = [groups[g][0].merge(groups[o][0]), groups[g][1] + groups[o][1]]
				groups[o] = g
			elif o >= 0:
				g = o
			if g < 0:
				g = groups.size()
				groups.append([box, []])
			up[q] = g
		groups[g][0] = groups[g][0].merge(box)
		groups[g][1].append(i / 3)
	var out: Array = groups.filter(func(x: Variant) -> bool: return x is Array)
	var again := true
	while again:
		again = false
		for i in out.size():
			for j in range(out.size() - 1, i, -1):
				if (out[i][0] as AABB).grow(0.001).intersects(out[j][0]):
					out[i] = [out[i][0].merge(out[j][0]), out[i][1] + out[j][1]]
					out.remove_at(j)
					again = true
	return out.map(func(x: Array) -> PackedInt32Array: return PackedInt32Array(x[1]))


## Whether an edge of the kit's triangles `isle` goes through a triangle of `body` (_solid), or one of its edges
## through one of theirs.
static func _touches(kit: Kit, isle: PackedInt32Array, body: Dictionary) -> bool:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in isle:
		for j in 3:
			lo = lo.min(kit.pos[kit.idx[i * 3 + j]])
			hi = hi.max(kit.pos[kit.idx[i * 3 + j]])
	var blo: PackedVector3Array = body["lo"]
	var bhi: PackedVector3Array = body["hi"]
	var bpos: PackedVector3Array = body["pos"]
	var bidx: PackedInt32Array = body["idx"]
	for n in blo.size():
		var l := blo[n]
		var h := bhi[n]
		if l.x > hi.x or h.x < lo.x or l.y > hi.y or h.y < lo.y or l.z > hi.z or h.z < lo.z:
			continue
		var t0 := [bpos[bidx[n * 3]], bpos[bidx[n * 3 + 1]], bpos[bidx[n * 3 + 2]]]
		for i in isle:
			var t1 := [kit.pos[kit.idx[i * 3]], kit.pos[kit.idx[i * 3 + 1]], kit.pos[kit.idx[i * 3 + 2]]]
			for e in 3:
				if Geometry3D.segment_intersects_triangle(t1[e], t1[(e + 1) % 3], t0[0], t0[1], t0[2]) != null or \
						Geometry3D.segment_intersects_triangle(t0[e], t0[(e + 1) % 3], t1[0], t1[1], t1[2]) != null:
					return true
	return false


## v6.41.0: the looks on the model: the paint, the livery and its box in the car shader, the trim that
## stands out on the paint, the underglow (a decal and a light under the car that skip the car itself);
## none of it on a ghost or a car without looks.
func _car_looks(t) -> void:
	var ok := true
	var boxes: PackedStringArray = []
	for id: String in Cars.ids():
		var b: Vector4 = CarBuild.body_box(id)
		ok = ok and b.x < b.y and b.z < b.w and b.y - b.x > 3.0 and b.y - b.x < 6.0 and b.w - b.z > 0.5 and b.w - b.z < 1.8 and b.z >= 0.0
		boxes.append("%s %.1f x %.2f m" % [id, b.y - b.x, b.w - b.z])
		var car := CarModel.new(id, {"looks": {"paint": 7, "livery": 3, "glow": 2}})
		var mat: ShaderMaterial = car.get("_mat")
		ok = ok and int(mat.get_shader_parameter("livery")) == 3 and (mat.get_shader_parameter("body_box") as Vector4) == b and \
			(mat.get_shader_parameter("paint") as Color).is_equal_approx(Color("#3a86ff")) and (mat.get_shader_parameter("trim") as Color).v > 0.9 and \
			car.glow_decal != null and car.glow_light != null and car.glow_decal.modulate.is_equal_approx(Color("#ff2bd6")) and \
			car.glow_light.light_color.is_equal_approx(Color("#ff2bd6")) and car.glow_decal.cull_mask & CarModel.CAR_LAYER == 0 and \
			car.glow_light.light_cull_mask & CarModel.CAR_LAYER == 0 and not car.glow_light.shadow_enabled
		car.free()
	var plain := CarModel.new("racer")
	var pm: ShaderMaterial = plain.get("_mat")
	var white := CarModel.new("racer", {"looks": {"paint": 11}})
	var ghost := CarModel.new("racer", {"ghost": true, "looks": {"paint": 7, "livery": 3, "glow": 2}})
	var tinted := CarModel.new("racer", {"color": Color("#ff0000"), "looks": {"paint": 7, "livery": 1}})
	var tm: ShaderMaterial = tinted.get("_mat")
	var rest: bool = int(pm.get_shader_parameter("livery")) == 0 and plain.glow_decal == null and plain.glow_light == null and \
		(pm.get_shader_parameter("paint") as Color).is_equal_approx(Color(String(Cars.get_car("racer").look.color))) and \
		((white.get("_mat") as ShaderMaterial).get_shader_parameter("trim") as Color).v < 0.2 and \
		ghost.glow_decal == null and int(ghost.looks.livery) == 0 and int(ghost.looks.glow) == 0 and \
		(tm.get_shader_parameter("paint") as Color).is_equal_approx(Color("#ff0000")) and int(tm.get_shader_parameter("livery")) == 1
	for c: Node in [plain, white, ghost, tinted]:
		c.free()
	t.check(ok and rest, "the looks on the model (v6.41): blue paint, the sash livery inside the body's box (%s), white trim on blue, dark on white; a magenta underglow under it (a decal and a light, not on the car itself); none on a stock car or a ghost; a colour given by the caller wins over the paint" % ", ".join(boxes))


static func _kit_box(kit: RefCounted) -> AABB:
	var pos: PackedVector3Array = kit.get("pos")
	var box := AABB(pos[0], Vector3.ZERO)
	for p: Vector3 in pos:
		box = box.expand(p)
	return box


## Drives a car through `frames` frames of a motion (`f` changes the state each frame); returns the last state.
func _drive(car: CarModel, frames: int, from: Dictionary, f: Callable) -> Dictionary:
	var st := from.duplicate()
	for k in frames:
		f.call(st, k)
		car.update(st, null, 1.0, 1.0 / 60.0)
	return st


func _car_motion(t) -> void:
	t.section("car models: body, suspension and driver in motion")
	var base := {"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "steer_angle": 0.0, "wheel_rot": 0.0,
		"forward_speed": 30.0, "speed": 30.0, "grounded": true, "braking": false}
	for id: String in ["dune", "vortex", "racer"]:
		var car := CarModel.new(id)
		var sk := car.skeleton
		# a left turn at 18 m/s²: the body rolls out of it over the wheels, the driver leans out
		_drive(car, 60, base, func(st: Dictionary, k: int) -> void:
			st.yaw = 0.6 * k / 60.0
			st.steer_angle = 0.2)
		var body := sk.get_bone_pose(Kit.BODY)
		var torso := sk.get_bone_pose(Kit.TORSO)
		var lean := (torso.basis * Vector3.UP).x - (body.basis * Vector3.UP).x
		t.check(body.basis.get_euler().z > 0.03 and lean < -0.05 and sk.get_bone_pose(Kit.UPRIGHT0 + 2).origin.is_zero_approx(),
			"%s: rolls %.3f rad out of a left turn on its wheels, the driver leans out (%.2f)" % [id, body.basis.get_euler().z, lean])
		# braking hard at speed: the nose dives, the brake lights glow, the Vortex's wing tilts up
		car.reset_effects()
		_drive(car, 40, base, func(st: Dictionary, k: int) -> void:
			st.forward_speed = 40.0 - 12.0 * k / 60.0
			st.braking = true)
		body = sk.get_bone_pose(Kit.BODY)
		var nose := (body * Vector3(0, 0.5, 2.0)).y - 0.5
		var glow := float(car.materials[0].get_shader_parameter("tail_glow"))
		var flap := sk.get_bone_pose(Kit.FLAP).basis.get_euler().x - body.basis.get_euler().x
		t.check(nose < -0.03 and glow > 3.0 and (flap > 0.4 if id == "vortex" else absf(flap) < 1e-6),
			"%s: under braking the nose dives %.3f m, tail lights %.2f, wing %.2f rad" % [id, nose, glow, flap])
		# a jump: the wheels droop in the air; the landing sinks the body onto them, then it settles
		car.reset_effects()
		var air := _drive(car, 30, base, func(st: Dictionary, k: int) -> void:
			var tt := k / 60.0
			st.grounded = false
			st.y = 2.0 + 2.0 * tt - 9.81 * tt * tt)
		var droop := sk.get_bone_pose(Kit.UPRIGHT0).origin.y
		var low := 0.0
		var after := air.duplicate()
		after.grounded = true
		after.y = 0.0
		for k in 90:
			car.update(after, null, 1.0, 1.0 / 60.0)
			low = minf(low, sk.get_bone_pose(Kit.BODY).origin.y)
		var settled := sk.get_bone_pose(Kit.BODY).origin.y
		t.check(droop < -0.04 and low < -0.02 and absf(settled) < 0.01,
			"%s: wheels droop %.3f m in the air, the body sinks %.3f m on landing and settles" % [id, droop, low])
		# the finish: a fist pump (above the helmet in an open car, under the roof in a closed one)
		car.reset_effects()
		_drive(car, 5, base, func(_st: Dictionary, _k: int) -> void: pass)
		car.celebrate()
		var top := -INF
		var side := 0 if float(car.rig["hip"].x) >= 0.0 else 1
		var hd_r: Vector3 = car.rig["hands"][side]
		for k in 60:
			car.update(base, null, 1.0, 1.0 / 60.0)
			top = maxf(top, (sk.get_bone_pose(Kit.ARM_FL if side == 0 else Kit.ARM_FR) * hd_r).y)
		var head_y: float = car.rig["head"].y
		var ok: bool = (top > head_y + 0.1) if car.rig["open"] else (top > hd_r.y + 0.08 and top < float(car.rig["roof"]) - 0.05)
		for k in int(CarModel.CELEBRATION * 60.0):
			car.update(base, null, 1.0, 1.0 / 60.0)
		t.check(ok and car.celebration < 0.0, "%s: fist pump up to %.2f m (head %.2f m), then back on the wheel" % [id, top, head_y])
		car.free()


func _car_lights(t) -> void:
	t.section("car models: headlights follow the theme and quality")
	var w := World.new()
	t.tree.root.add_child(w)
	w.set_theme("night")
	w.set_quality("high")
	var car := CarModel.new("thunder")
	w.add_child(car)
	var ghost := CarModel.new("thunder", {"ghost": true})
	w.add_child(ghost)
	var kinds := func() -> String:
		var out := []
		for n in car.headlights:
			out.append(n.get_class())
		return ",".join(out)
	var st := {"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0}
	car.update(st)
	t.check(kinds.call() == "SpotLight3D,SpotLight3D" and car.detail == 1, "night, high: two spot lights (%s)" % kinds.call())
	var beams: bool = car.headlights.all(func(l: SpotLight3D) -> bool: return l.light_projector == null or l.shadow_enabled and l.shadow_caster_mask == 0)
	t.check(beams, "a headlight with a beam's picture has the (empty) shadow map it takes")
	w.set_quality("medium")
	t.check(kinds.call() == "SpotLight3D", "night, medium: one (%s)" % kinds.call())
	w.set_quality("low")
	t.check(kinds.call() == "Decal" and car.detail == 0, "night, low: a light pool decal and the light mesh (%s, detail %d)" % [kinds.call(), car.detail])
	w.set_theme("meadow")
	car.update(st)
	t.check(car.headlights.is_empty() and ghost.headlights.is_empty(), "day: no headlights; a ghost never has them")
	w.free()


func _camera(t) -> void:
	t.section("chase camera")
	var cam := ChaseCamera.new()
	var car := {"x": 0.0, "y": 1.0, "z": 0.0, "yaw": 0.0, "vx": 0.0, "vz": 0.0, "speed": 0.0}
	cam.snap(car)
	t.check(cam.position.distance_to(Vector3(0, 4.4, -9)) < 1e-4, "snap: 9 m behind, 3.4 m above")
	var fwd := -cam.transform.basis.z
	t.check(fwd.z > 0.9 and fwd.y < 0.0, "looks ahead and a little down")
	car["vz"] = 70.0
	car["speed"] = 70.0
	car["forward_speed"] = 70.0
	for k in 120:
		car["z"] = float(car["z"]) + 70.0 / 60.0
		cam.update(car, 1.0 / 60.0)
	t.check(cam.fov > 80.0 and cam.dist > 9.5, "speed widens the view and drops the camera back (fov %.1f, %.2f m)" % [cam.fov, cam.dist])
	car["boost"] = 1.0
	for k in 60:
		cam.update(car, 1.0 / 60.0)
	t.check(cam.kick > 0.9, "nitro kick eases in (%.2f)" % cam.kick)
	# a wall hit shakes, reduced motion does not
	car["wall_hits"] = 0
	cam.update(car, 1.0 / 60.0)
	car["wall_hits"] = 1
	car["hit_wall"] = true
	car["wall_impact"] = 15.0
	cam.update(car, 1.0 / 60.0)
	t.check(cam.shake > 0.1, "a hit at 15 m/s shakes (%.2f)" % cam.shake)
	ChaseCamera.reduce_motion = true
	car["wall_hits"] = 2
	cam.update(car, 1.0 / 60.0)
	t.check(cam.shake == 0.0, "no shake with reduced motion")
	ChaseCamera.reduce_motion = false
	var sd := ChaseCamera.smooth_damp(0.0, 1.0, 0.0, 0.3, INF, 1.0 / 60.0)
	var v := Vector2(0.0, 0.0)
	for k in 300:
		v = ChaseCamera.smooth_damp(v.x, 1.0, v.y, 0.3, INF, 1.0 / 60.0)
	t.check(sd.x > 0.0 and sd.x < 0.1 and absf(v.x - 1.0) < 1e-3, "smooth_damp eases to the target")
	var tr := Tracks.build("rookie-oval")
	ChaseCamera.overview_pose(cam, tr)
	t.check((-cam.transform.basis.z).y < -0.9 and cam.position.y > 200.0, "overview looks down from high above")
	cam.free()


## world/car_views.gd: the views from the bonnet and from the driver's eyes.
func _views(t) -> void:
	t.section("the views from the car")
	t.check(Views.step("chase") == "bonnet" and Views.step("bonnet") == "cockpit" and Views.step("cockpit") == "chase" and Views.step("?") == "bonnet" and
		Views.clean(3) == "chase" and Views.clean("cockpit") == "cockpit", "behind the car, the bonnet, the cockpit and round again; anything else is behind the car")
	var bad := PackedStringArray()
	for id: String in Cars.ids():
		var rig: Dictionary = CarBuild.rig(id)
		var hull: AABB = CarModel.meshes(id, 1)["aabb"]
		var box := CarBuild.body_box(id)
		var seat := Views.new(id, rig)
		var head: Vector3 = rig["head"]
		if not hull.has_point(seat.eye) or seat.eye.distance_to(head) > 0.25 or (is_finite(float(rig["roof"])) and seat.eye.y > float(rig["roof"]) - 0.03):
			bad.append("%s: the eye %s" % [id, seat.eye])
		if seat.bonnet.x != 0.0 or seat.bonnet.z < seat.eye.z + 0.3 or seat.bonnet.z > box.y - 0.5 or seat.bonnet.y > hull.end.y + 0.1 or seat.bonnet.y < 0.4:
			bad.append("%s: the bonnet camera %s" % [id, seat.bonnet])
		# straight ahead at rest: from the eye, level but for a little down
		var f := Views.Feel.new()
		f.car = Transform3D(Basis(Vector3.UP, 0.7), Vector3(10, 2, -5))
		f.body = f.car
		for v: String in ["cockpit", "bonnet"]:
			var p := seat.pose(v, f, 1.0 / 60.0)
			var to := f.car.basis.inverse() * -p.basis.z
			if p.origin.distance_to(f.car * (seat.eye if v == "cockpit" else seat.bonnet)) > 1e-4 or absf(to.x) > 1e-4 or to.z < 0.99 or absf(to.y) > 0.1 or (p.basis.y).y < 0.98:
				bad.append("%s: %s looks %s" % [id, v, to])
	t.check(bad.is_empty(), "nine cars: the eyes at the driver's head, inside the car, the bonnet camera ahead of them; both look ahead%s" % ("" if bad.is_empty() else ": " + "; ".join(bad)))
	# a blower on the bonnet: the camera sits before it, never behind or in it
	bad.clear()
	for id: String in Cars.ids():
		var rig: Dictionary = CarBuild.rig(id)
		for k in [1, 3, 5]:
			var up := PackedInt32Array([10, 0, 0, 0, 0, k, 0, 0, 0, 0, 0])
			var seat := Views.new(id, rig, up)
			var front := CarParts.blower_front(id, rig, k)
			if front > Views.new(id, rig).bonnet.z and (seat.bonnet.z < front + 0.03 or seat.bonnet.z > CarBuild.body_box(id).y - 0.2):
				bad.append("%s %d: the camera at %s, the blower ends at %.2f" % [id, k, seat.bonnet, front])
	t.check(bad.is_empty(), "a blower on the bonnet has the bonnet camera before it%s" % ("" if bad.is_empty() else ": " + "; ".join(bad)))
	# a left corner under brakes: into the corner, out of it and forward with the head; none of it with less motion
	var rig: Dictionary = CarBuild.rig("racer")
	var f := Views.Feel.new()
	f.steer = 0.3
	f.across = 14.0
	f.along = -14.0
	f.body = Transform3D(Basis.from_euler(Vector3(0.04, 0.0, -0.03)), Vector3(0, -0.05, 0))
	var ends := {}
	for still: bool in [false, true]:
		var seat := Views.new("racer", rig)
		for k in 120:
			ends[still] = seat.pose("cockpit", f, 1.0 / 60.0, still)
	var into: Vector3 = -(ends[false] as Transform3D).basis.z
	var moved: Vector3 = f.body.affine_inverse() * (ends[false] as Transform3D).origin - (rig["eye"] as Vector3)
	t.check(into.x > 0.1 and into.x < 0.4 and moved.x < -0.01 and moved.z > 0.01 and moved.length() < 0.09,
		"in a left corner under brakes the eyes look into it (%.2f) and the head moves out and forward (%.3f, %.3f m)" % [into.x, moved.x, moved.z])
	var calm: Transform3D = ends[true]
	t.check(absf(calm.basis.z.x) < 1e-4 and calm.origin.distance_to(rig["eye"]) < 1e-3, "with less motion they only go where the car goes")
	# a kerb's jolt reaches the car, not the whole picture; a steady climb doesn't leave the head behind
	var neck := Views.Neck.new()
	neck.reset(0.0)
	var jolt := absf(neck.follow(0.01, 1.0 / 60.0, 0.022))
	neck.reset(0.0)
	var climb := 0.0
	for k in 240:
		climb = neck.follow(k * 0.1, 1.0 / 60.0, 0.022) - k * 0.1
	t.check(jolt < 0.006 and absf(climb) < 0.002, "a jolt of 1 cm moves the eyes %.1f mm; climbing 6 m/s they are %.1f mm behind" % [jolt * 1000.0, absf(climb) * 1000.0])

	# the camera with a car: chase goes on unseen behind the others
	var cam := ChaseCamera.new()
	var other := ChaseCamera.new()
	var car := CarModel.new("racer", {"detail": 0})
	t.tree.root.add_child(car)
	cam.follow(car)
	var st := {"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "vx": 0.0, "vz": 30.0, "speed": 30.0, "forward_speed": 30.0, "steer_angle": 0.05, "grounded": true}
	cam.snap(st)
	other.snap(st)
	var coarse := car.triangles()
	var seen := {}
	for k in 180:
		st["z"] = float(st["z"]) + 0.5
		st["yaw"] = float(st["yaw"]) + 0.004
		if k == 60:
			cam.view = "cockpit"
		elif k == 120:
			cam.view = "bonnet"
		car.update(st, null, 1.0, 1.0 / 60.0)
		cam.update(car.pose, 1.0 / 60.0)
		other.update(car.pose, 1.0 / 60.0)
		if k == 60 or k == 120:
			var eye: Vector3 = car.global_transform.affine_inverse() * cam.position
			var hair: Vector3 = car.skeleton.get_bone_pose(Kit.HEAD_BONE).basis.get_scale()
			seen[cam.view] = [eye.distance_to(rig["eye"]) < 0.12, cam.near < 0.1, cam.fov, car.triangles() > coarse * 3, hair.x < 0.01]
	cam.view = "chase"
	var one := cam.transform.origin
	cam.update(car.pose, 1.0 / 60.0)
	other.update(car.pose, 1.0 / 60.0)
	var c: Array = seen["cockpit"]
	var b: Array = seen["bonnet"]
	t.check(c[0] and c[1] and c[2] >= 72.0 and c[2] <= 78.0 and c[3] and c[4] and not b[0] and b[1] and b[3] and not b[4],
		"cockpit: at the eyes at once, near things drawn, %.0f degrees, the finest mesh whatever the detail and no helmet; the bonnet: the helmet is back" % c[2])
	t.check(one.is_finite() and cam.transform.is_equal_approx(other.transform) and is_equal_approx(cam.fov, other.fov) and is_equal_approx(cam.near, 0.3) and car.triangles() == coarse and
		car.skeleton.get_bone_pose(Kit.HEAD_BONE).basis.get_scale().x > 0.99, "back behind the car as if it had never been away; the car's mesh and head too")
	cam.free()
	other.free()
	car.free()


func _tracks(t) -> void:
	t.section("track meshes")
	for id: String in ["silverstone", "spielberg", "le-mans"]:
		# (v8.4: every track has a land of its own; the older look, which is what a track without one gets, between walls)
		var bare: Dictionary = Tracks.build(id).def.duplicate(true)
		bare.erase("site")
		bare.edges = "walls"
		var tr := Tracks.build_def(bare)
		var t0 := Time.get_ticks_msec()
		var node := TrackMesh.build(tr)
		var ms := Time.get_ticks_msec() - t0
		var terrain = node.terrain
		var ctx: TrackCtx = node.ctx
		t.check(node.get_child_count() > 20, "%s builds in %d ms (%d nodes, %d scenery)" % [id, ms, node.get_child_count(), ctx.scenery_count])
		# the terrain never covers the road: at every sample it is below both road edges
		var worst := -INF
		for i in range(0, tr.count, 3):
			for s: float in [1.0, -1.0]:
				var e := Vector2(tr.px[i] + tr.nx[i] * s * tr.hw[i], tr.pz[i] + tr.nz[i] * s * tr.hw[i])
				worst = maxf(worst, terrain.height_at(e.x, e.y) - ctx.edge_y(i, s))
		t.check(worst < 0.05, "%s: terrain stays under the road edges (worst %.3f m)" % [id, worst])
		var gates := 0
		for n in node.get_children():
			if String(n.name).begins_with("gate-lights"):
				gates += 1
		node.set_checkpoint_state(0, "passed") # (no gate to colour any more: does nothing)
		t.check(gates == (1 if tr.closed else 2) and node.cp_materials.size() == tr.cp_samples.size() and not node.cp_materials.any(func(m: Variant) -> bool: return m != null),
			"%s: lit gates only at the start and finish (v6.27: no checkpoint gates; the checkpoints still count)" % id)
		t.check(node.find_child("barriers-*", false, false) != null and node.cone_mmi == null, "%s: barriers, no cones" % id)
		# scenery stays off the road and out of the sea
		var bad := 0
		var full := 0
		for d: Dictionary in node.detail_nodes:
			var mmi: MultiMeshInstance3D = d["node"]
			if d["kind"] != "scenery" or not d.has("buffer"):
				continue
			var buf: PackedFloat32Array = d["buffer"]
			for k in mmi.multimesh.instance_count:
				var o := Vector3(buf[k * 16 + 3], buf[k * 16 + 7], buf[k * 16 + 11])
				if terrain.edge_dist(o.x, o.z) < 12.0 or (terrain.has_water and terrain.sea_at(o.x, o.z) > 0.2):
					bad += 1
			full += mmi.multimesh.instance_count
		t.check(full > 500 and bad == 0, "%s: %d scenery instances, none on the road or in the sea" % [id, full])
		node.apply_quality(Themes.QUALITY["low"])
		var shown := 0
		var tufts_hidden := true
		for d: Dictionary in node.detail_nodes:
			var mmi: MultiMeshInstance3D = d["node"]
			if d["kind"] == "tuft":
				tufts_hidden = tufts_hidden and not mmi.visible
			else:
				shown += mmi.multimesh.visible_instance_count
		t.check(tufts_hidden and shown < full * 0.5, "%s: low quality thins the scenery (%d of %d) and drops the grass" % [id, shown, full])
		if id == "night-highway":
			t.check(node.find_child("skyline", false, false) != null and node.find_child("glow-stripes-0", false, false) != null, "night: skyline and glowing stripes")
			t.check(node.lamp_lights.size() > 10 and not node.lamp_lights[0].visible, "night: lamp lights (off on low)")
		if id == "lighthouse-bay":
			t.check(node.find_child("lighthouse", false, false) != null and node.find_child("sea", false, false) != null, "seaside: sea and lighthouse")
		node.free()


## (v8.2) The roads through land of their own, world/wild/road*.gd and trackside.gd, on every one of the tracks that have it.
func _wild_roads(t) -> void:
	t.section("the off-road tracks: road and trackside (v8.2)")
	RealTrack.only = PackedStringArray(["road", "trackside"])
	var worst_ms := 0
	var worst_draws := 0
	var worst_tris := 0
	var ids := PackedStringArray()
	var no_nodes := PackedStringArray()
	var off_edge := 0.0        # m the road's mesh is off the road the cars drive on
	var gap := 0.0             # m the verge ends above or below the land
	var hole := 0.0            # m from a barrier's line to its nearest piece
	var hole_at := ""
	var in_road := PackedStringArray()
	var cones_off := 0
	var states_ok := true
	var give_ok := true
	var given := 0
	var quality_ok := true
	for id: String in Tracks.ids():
		var tr := Tracks.build(id)
		var site := Site.of(tr)
		if site == null or site.kind != "wild" or tr.edges != null: # (the real circuits: _circuit_roads)
			continue
		ids.append(id)
		var t0 := Time.get_ticks_msec()
		var node := TrackMesh.build(tr)
		worst_ms = maxi(worst_ms, Time.get_ticks_msec() - t0)
		var k := RoadLook.of(site, node.ctx)
		var road: Node3D = node.get_node_or_null(^"road")
		var side: Node3D = node.get_node_or_null(^"trackside")
		# its nodes
		var want: Array[String] = ["road-surface-0", "road-verge-0", "start-arch", "things"]
		if not tr.closed:
			want.append("finish-arch")
		for q in tr.cp_samples.size():
			want.append("checkpoint-light-%d-l" % q)
			want.append("checkpoint-light-%d-r" % q)
		if not tr.fences.is_empty():
			want.append("barriers-*-0")
		for w in want:
			if road == null or side == null or road.find_child(w, false, false) == null:
				no_nodes.append(id + "/" + w)
		if road == null or side == null:
			node.free()
			continue
		# what one view may draw: the road within 700 m ahead, and all its pieces
		var draws := 0
		var tris := 0
		for l: Node3D in [road, side]:
			for n in l.get_children():
				var m: Mesh = n.multimesh.mesh if n is MultiMeshInstance3D else (n.mesh if n is MeshInstance3D else null)
				if m == null or n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: # (a barrier's twin that throws its shadow, near by only)
					continue
				draws += m.get_surface_count()
				var many: int = n.multimesh.instance_count if n is MultiMeshInstance3D else 1
				for q in m.get_surface_count():
					tris += m.surface_get_array_index_len(q) / 3 * many
		worst_draws = maxi(worst_draws, draws)
		worst_tris = maxi(worst_tris, tris)
		# the road lies where the cars drive, and its verge ends on the land
		var arr: Array = (road.get_node(^"road-surface-0") as MeshInstance3D).mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var row := 1   # points across: those of the first sample (UV: m left of the middle, m along); five, or more where a band is painted
		while is_equal_approx(uv[row].y, uv[0].y):
			row += 1
		for v in range(0, pos.size(), 37):
			var i := v / row
			off_edge = maxf(off_edge, pos[v].distance_to(node.ctx.P(i, uv[v].x)))
		var bridges: Array = site.info.get("bridges", [])   # (there the road stands free of the ground)
		for i in range(0, tr.count, 7):
			if bridges.any(func(b: Array) -> bool: return i >= int(b[0]) - 6 and i <= int(b[1]) + 6):
				continue
			for s: float in [1.0, -1.0]:
				var far := RoadLook.out(RoadLook.COLS.size() - 1, k.ext_l[i] if s > 0.0 else k.ext_r[i])
				var p := k.edge(i, s, far - 0.001)
				gap = maxf(gap, absf(p.y - site.height(p.x, p.z)))
		# the barriers: a piece at every metre of their lines, on the ground
		var ends := {}   # cell -> [[from, to], ...]
		for n in road.get_children():
			var nm := String(n.name)
			if not nm.begins_with("barriers-") or nm.contains("reflector") or nm.contains("wood_post"):
				continue
			var half := 1.0 if not (nm.contains("bale") or nm.contains("tyre")) else 0.55
			var buf: PackedFloat32Array = n.multimesh.buffer
			for q in buf.size() / 16:
				var o := q * 16
				var c := Vector3(buf[o + 3], buf[o + 7], buf[o + 11])
				var x := Vector3(buf[o], buf[o + 4], buf[o + 8]) * half
				for cx in [-1, 0, 1]:
					for cz in [-1, 0, 1]:
						(ends.get_or_add(Vector2i(floori(c.x / 4.0) + cx, floori(c.z / 4.0) + cz), []) as Array).append([c - x, c + x])
		for f: Dictionary in tr.fences:
			var line := Barriers.Line.new(k, f)
			var at := 0
			for m in range(1, floori(line.length()) - 1):
				var u := line.at(m, at)
				at = u[1]
				var p: Vector3 = u[0]
				var best := INF
				for e: Array in ends.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
					best = minf(best, Geometry3D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p))
				if best > hole:
					hole = best
					hole_at = "%s, sample %d" % [id, line.idx[at]]
		# nothing beside the road stands on it
		var things: Node3D = road.get_node(^"things")
		for q in things.count():
			var p: Vector3 = things._p[q]
			if things._r[q] > 0.0 and float(site.near(p.x, p.z, 25.0).d) < 0.35:
				in_road.append("%s (%.0f, %.0f)" % [id, p.x, p.z])
		# the cones: the game's own, at the edge, and thrown and put back by it
		if node.cones.count() > 0:
			for q in node.cones.count():
				if absf(node.cone_rest[q].origin.y - k.edge(node.cones.sample[q], node.cones.side[q], Cones.EDGE).y) > 0.02:
					cones_off += 1
			node.knock_cone(0, 10.0, 5.0)
			var fell: bool = node._cone_down[0] == 1 and node._flying.size() == 1
			node.reset_cones()
			give_ok = give_ok and fell and node._cone_down[0] == 0 and node._flying.is_empty()
		# signs and posts: down when a car comes along the edge, standing after a restart
		for i in tr.count:
			for s: float in [1.0, -1.0]:
				var lat := s * (tr.hw[i] + 1.6)
				node.touch(Vector3(tr.px[i] + tr.nx[i] * lat, tr.py[i], tr.pz[i] + tr.nz[i] * lat), Vector3(tr.tx[i], 0.0, tr.tz[i]) * 25.0)
		var down: int = things._down.count(1)
		given += down
		node.reset_cones()
		give_ok = give_ok and (down > 20 or not tr.open_edges) and things._down.count(1) == 0
		# the checkpoints' lights
		for q in tr.cp_samples.size():
			var seen := {}
			for st: String in ["next", "passed", "idle"]:
				node.set_checkpoint_state(q, st)
				seen[node.cp_materials[q].albedo_color] = true
				states_ok = states_ok and node.cp_materials[q].albedo_color.is_equal_approx(Themes.col(TrackMesh.GATE_STATE[st]["color"]))
			var light := road.get_node(NodePath("checkpoint-light-%d-l" % q)) as MeshInstance3D
			states_ok = states_ok and seen.size() == 3 and light.material_override == node.cp_materials[q]
		# quality: low sees less far, high as before
		var ranges := func() -> float:
			var sum := 0.0
			for n in side.get_children():
				if n is MultiMeshInstance3D and n.visible:
					sum += n.visibility_range_end
			return sum
		node.apply_quality(Themes.QUALITY["high"])
		var high: float = ranges.call()
		node.apply_quality(Themes.QUALITY["low"])
		var low: float = ranges.call()
		node.apply_quality(Themes.QUALITY["high"])
		quality_ok = quality_ok and low < high * 0.75 and is_equal_approx(ranges.call(), high)
		node.free()
	RealTrack.only = PackedStringArray()
	t.check(ids.size() == 19 and no_nodes.is_empty(), "%d tracks with a land of their own: surface, verge, arches, checkpoint lights, barriers %s" % [ids.size(), "" if no_nodes.is_empty() else str(no_nodes)])
	t.check(worst_ms < 3000, "road and trackside build in %d ms at most" % worst_ms)
	t.check(worst_draws < 700 and worst_tris < 1500000, "a whole track of them: %d draw calls and %d triangles at most, before anything is hidden" % [worst_draws, worst_tris])
	t.check(off_edge < 0.01 and gap < 0.06, "the road lies where the cars drive (%.3f m off), its verge ends on the land (%.3f m)" % [off_edge, gap])
	t.check(hole < 0.45, "barriers without a gap: every metre of their lines has a piece within %.2f m (%s)" % [hole, hole_at])
	t.check(in_road.is_empty(), "no sign, post or tent stands on a road %s" % ["" if in_road.is_empty() else str(in_road)])
	t.check(cones_off == 0 and give_ok, "cones stand on the ground as it is drawn; cones and %d signs and posts give way and stand again after a restart" % given)
	t.check(states_ok, "every checkpoint's lights show next, passed and idle in their own colours")
	t.check(quality_ok, "low quality hides the small things sooner, high brings them back")


## (v8.4) The real circuits: road and trackside, the barriers drawn where the car hits them.
func _circuit_roads(t) -> void:
	t.section("the real circuits: road, run-off, barriers (v8.4)")
	RealTrack.only = PackedStringArray(["road", "trackside"])
	for id: String in ["silverstone", "spielberg", "le-mans"]:
		var tr := Tracks.build(id)
		var site := Site.of(tr)
		var t0 := Time.get_ticks_msec()
		var node := TrackMesh.build(tr)
		var ms := Time.get_ticks_msec() - t0
		var road: Node3D = node.get_node_or_null(^"road")
		var gone := PackedStringArray()
		for w: String in ["road-surface-0", "road-paint-0", "kerb*", "run-off-0", "barriers-*-0", "things", "checkpoint-light-%d-l" % (tr.cp_samples.size() - 1)]:
			if road == null or road.find_child(w, false, false) == null:
				gone.append(w)
		t.check(gone.is_empty() and node.get_node_or_null(^"trackside") != null and ms < 8000, "%s: surface, paint, kerbs, run-off, barriers, lights in %d ms %s" % [id, ms, "" if gone.is_empty() else "missing: " + str(gone)])
		if road == null:
			node.free()
			continue
		var cells := {}
		for n in road.get_children():
			if String(n.name).begins_with("barriers-") and n is MultiMeshInstance3D:
				var buf: PackedFloat32Array = n.multimesh.buffer
				for q in buf.size() / 16:
					var c := Vector2(buf[q * 16 + 3], buf[q * 16 + 11])
					(cells.get_or_add(Vector2i(floori(c.x / 4.0), floori(c.y / 4.0)), []) as Array).append(c)
		var points := 0
		var seen := 0
		for i in range(0, tr.count, 3):
			for o in 2:
				var w: float = tr.edges.wall[i * 2 + o]
				if w < 0.0:
					continue
				points += 1
				var e: float = (tr.hw[i] + w) * (1.0 if o == 0 else -1.0)
				var p := Vector2(tr.px[i] + tr.nx[i] * e, tr.pz[i] + tr.nz[i] * e)
				var best := INF
				for cx in [-1, 0, 1]:
					for cz in [-1, 0, 1]:
						for c: Vector2 in cells.get(Vector2i(floori(p.x / 4.0) + cx, floori(p.y / 4.0) + cz), []):
							best = minf(best, c.distance_to(p))
				seen += int(best < 1.5)
		# (the rest: far inside tight bends, where the line of points at one distance from the road folds over itself)
		t.check(points > 1000 and seen >= 0.97 * points, "%s: a barrier is drawn at %d of the %d places where the car hits one" % [id, seen, points])
		var things: Node3D = road.get_node(^"things")
		var on := 0
		for q in things.count():
			on += int(things._r[q] > 0.0 and float(site.near(things._p[q].x, things._p[q].z, 25.0).d) < 0.35)
		t.check(on == 0, "%s: none of the %d boards and posts stands on the road" % [id, things.count()])
		node.free()
	RealTrack.only = PackedStringArray()


## (v8.2) A whole world of each kind of land: every layer is there, with its nodes, and knows the quality levels.
func _wild_layers(t) -> void:
	t.section("the off-road tracks: all layers (v8.2)")
	var need := {"land": ["near", "far"], "road": ["road-surface-0"], "trackside": ["small-*", "far-*"], "village": ["give", "moves", "smoke"], "plants": ["view", "push"]}
	for id: String in ["mountain-pass", "dune-sea", "monsoon-trail"]:
		var tr := Tracks.build(id)
		var t0 := Time.get_ticks_msec()
		var node := TrackMesh.build(tr)
		var ms := Time.get_ticks_msec() - t0
		var gone := PackedStringArray()
		for l: String in need:
			var root := node.get_node_or_null(NodePath(l))
			for n: String in need[l]:
				if root == null or root.find_child(n, false, false) == null:
					gone.append(l + "/" + n)
		t.check(gone.is_empty() and ms < 8000, "%s: %s, all in %d ms %s" % [id, ", ".join(need.keys()), ms, "" if gone.is_empty() else "missing: " + str(gone)])
		var plants: Dictionary = node.stats.get("plants", {})
		var many := 0
		for w: String in plants:
			many += plants[w]
		t.check(many > 1000, "%s: %d plants and stones" % [id, many])
		for q: String in ["low", "medium", "ultra", "high"]:
			node.apply_quality(Themes.QUALITY[q])
		t.check(node.touchers.size() >= 3 and node.resetters.size() >= 2, "%s: bushes, fences and signs listen to the cars, and stand again" % id)
		node.free()
	# far woods lie in the haze: everything with leaves is drawn before the veil
	var w := World.build(Tracks.build("monsoon-trail"), "high")
	w.air._leaves_first()
	var veil: int = w.air._veil_mat.render_priority
	var kinds := {}
	var late := PackedStringArray()
	for g: MultiMeshInstance3D in w.track_node.get_node("plants").find_children("*", "MultiMeshInstance3D", true, false):
		var m := g.material_override as ShaderMaterial
		if m != null and m.shader.code.contains("alpha_to_coverage"):
			kinds[m.shader.resource_path.get_file()] = true
			if m.render_priority >= veil:
				late.append(g.name)
	t.check(kinds.size() >= 2 and late.is_empty(), "leaves are drawn before the haze (%s)%s" % [", ".join(kinds.keys()), "" if late.is_empty() else "; not: " + ", ".join(late.slice(0, 5))])
	w.free()


func _surfaces(t) -> void:
	t.section("road surfaces: dirt and snow")
	# the road's look on Ramp Rally: all dirt where the physics has dirt, none on the asphalt, blended only near the borders
	var rr := Tracks.build("ramp-rally")
	var hv := Tracks.build("hairpin-valley")
	for tr: BuiltTrack in [rr, hv]:
		var k := RoadLook.of(Site.of(tr), TrackCtx.analyse(tr, Themes.get_theme(tr.theme)))
		var right := 0
		var wrong := 0
		for i in tr.count:
			if tr.surface[tr.wrap(i - 12)] != tr.surface[i] or tr.surface[tr.wrap(i + 12)] != tr.surface[i]:
				continue
			var loose := k.w1[i] + k.w2[i]
			if absf(loose - (0.0 if tr.surface[i] == Surfaces.ASPHALT else 1.0)) < 0.01:
				right += 1
			else:
				wrong += 1
		t.check(wrong == 0 and right > 500 and [k.surface(0), k.surface(1)].has("dirt" if tr == rr else "snow"), "%s: the road shows what the tyres feel (%d samples, %d wrong)" % [tr.id, right, wrong])

	# the tyres on loose ground: dust on dirt, snow spray on snow, made only when needed, pooled;
	# tyre marks of the surface's colour (faint ones without a slide); fewer puffs at low quality
	var counts: Dictionary = {}
	for q: float in [1.0, 0.3]:
		CarEffects.spark_share = q
		for sid: String in ["dirt", "snow", "asphalt"]:
			var tr := rr if sid != "snow" else hv
			var i := 0
			for k in tr.count:
				if tr.surface[k] == Surfaces.index_of(sid) and tr.surface[tr.wrap(k + 40)] == Surfaces.index_of(sid) and k > 20:
					i = k + 10
					break
			var car := CarModel.new("dune")
			t.tree.root.add_child(car)
			var y := tr.heading(i)
			var st := {"x": tr.px[i], "y": tr.py[i], "z": tr.pz[i], "yaw": y, "vx": sin(y) * 25.0, "vz": cos(y) * 25.0, "speed": 25.0,
				"forward_speed": 25.0, "idx": i, "grounded": true, "slip": 0.5}
			var emitted := 0
			for f in 60:
				st.x = tr.px[i] + sin(y) * 25.0 * f / 60.0
				st.z = tr.pz[i] + cos(y) * 25.0 * f / 60.0
				car.update(st, null, 1.0, 1.0 / 60.0, tr)
				var pool: CarEffects.Spray = car.dust if sid == "dirt" else car.spray
				emitted = pool.alive if pool != null else 0
			var mark := Color(0, 0, car.skids.newest_tint.x, car.skids.newest_tint.y) if car.skids.used > 0 else Color(0, 0, 0, 0)
			counts["%s %s" % [sid, q]] = {alive = emitted, dust = car.dust != null, spray = car.spray != null, mark = mark, smoke = car.smoke.node.visible}
			car.free()
	CarEffects.spark_share = 1.0
	var d1: Dictionary = counts["dirt 1.0"]
	var s1: Dictionary = counts["snow 1.0"]
	var a1: Dictionary = counts["asphalt 1.0"]
	t.check(d1.dust and not d1.spray and d1.alive > 12 and s1.spray and not s1.dust and s1.alive > 12 and not a1.dust and not a1.spray and a1.smoke and not d1.smoke,
		"a sliding Dune at 90 km/h for 1 s: %d dust puffs on dirt, %d snow puffs on snow (pools made only there), tyre smoke only on asphalt" % [d1.alive, s1.alive])
	t.check(counts["dirt 0.3"].alive < d1.alive * 0.5 and counts["snow 0.3"].alive < s1.alive * 0.5,
		"low quality: %d dust and %d snow puffs (30 %% of the emission)" % [counts["dirt 0.3"].alive, counts["snow 0.3"].alive])
	t.check(d1.mark.b > 0.99 and d1.mark.a == 0.0 and s1.mark.a > 0.99 and a1.mark.b == 0.0 and a1.mark.a == 0.0,
		"tyre marks take the colour of the surface: dirt %.2f, snow %.2f, none on asphalt" % [d1.mark.b, s1.mark.a])

	# (v6.10) the AI opponent's ghost throws up dust too (opts.dust); the best-run ghost doesn't
	var gd := {}
	for with_dust: bool in [true, false]:
		var gcar := CarModel.new("racer", {"ghost": true, "dust": with_dust})
		t.tree.root.add_child(gcar)
		var gi := 400
		var gy := rr.heading(gi)
		var gst := {"x": rr.px[gi], "y": rr.py[gi], "z": rr.pz[gi], "yaw": gy, "vx": sin(gy) * 30.0, "vz": cos(gy) * 30.0, "speed": 30.0,
			"forward_speed": 30.0, "idx": gi, "grounded": true, "slip": 0.2}
		for f in 40:
			gcar.update(gst, null, 1.0, 1.0 / 60.0, rr)
		gd[with_dust] = gcar.dust.alive if gcar.dust != null else 0
		gcar.free()
	t.check(gd[true] > 5 and gd[false] == 0, "the AI opponent's ghost throws up dust on dirt (%d puffs), the best-run ghost none" % gd[true])

	# (v6.10) no more camera rumble on loose ground (the screen gets mud and snow instead); the
	# wall shake stays (see the camera section)
	var cam := ChaseCamera.new()
	cam.set_track(rr)
	var ci := 400
	var cy := rr.heading(ci)
	var cst := {"x": rr.px[ci], "y": rr.py[ci], "z": rr.pz[ci], "yaw": cy, "vx": sin(cy) * 35.0, "vz": cos(cy) * 35.0, "speed": 35.0, "idx": ci, "grounded": true}
	cam.snap(cst, rr)
	for f in 90:
		cam.update(cst, 1.0 / 60.0)
	t.check(cam.shake == 0.0, "the camera stays still on dirt at 126 km/h (shake %.3f)" % cam.shake)
	cam.free()
	_screen_grime(t, rr, hv)


## (v6.10) world/screen_grime.gd: mud and snow on the screen.
func _screen_grime(t, rr: BuiltTrack, hv: BuiltTrack) -> void:
	var dirt_i := 400 # (Ramp Rally: dirt from sample 168 to 730)
	var tar_i := 40   # (asphalt)
	var snow_i := 650 # (Hairpin Valley: snow from 492 to 815)
	var pose := func(tr: BuiltTrack, i: int, speed: float, slip: float, dx := 0.0) -> CarEffects.Pose:
		var y := tr.heading(i)
		return CarEffects.Pose.new().read({"x": tr.px[i] + sin(y) * dx, "y": tr.py[i], "z": tr.pz[i] + cos(y) * dx, "yaw": y,
			"vx": sin(y) * speed, "vz": cos(y) * speed, "speed": speed, "forward_speed": speed, "idx": i, "grounded": true, "slip": slip})
	var drive := func(g: ScreenGrime, tr: BuiltTrack, p: CarEffects.Pose, secs: float, ahead := Vector2.ZERO) -> void:
		for f in roundi(secs * 60.0):
			g.update(1.0 / 60.0, p, tr, ahead)
	# whether anything is drawn inside the keep-out ellipse around the middle of the screen
	var clear := func(g: ScreenGrime) -> bool:
		for b: ScreenGrime.Blob in g.blobs():
			if g.keep_metric(b.pos, g.reach(b)) < 0.999:
				return false
		return true
	var g := ScreenGrime.new(rr)
	t.tree.root.add_child(g)
	var s := g.screen()
	# the middle of the screen (30..70 % each way) lies inside the keep-out ellipse
	var mid_in := g.keep_metric(s * 0.3, 0.0) < 1.0 and g.keep_metric(s * 0.7, 0.0) < 1.0 and \
		g.keep_metric(Vector2(s.x * 0.3, s.y * 0.7), 0.0) < 1.0 and g.keep_metric(Vector2(s.x * 0.7, s.y * 0.3), 0.0) < 1.0
	var clear_all := true
	# dirt at 126 km/h, sliding a little: mud builds up
	for k in 6:
		drive.call(g, rr, pose.call(rr, dirt_i, 35.0, 0.3), 0.5)
		clear_all = clear_all and clear.call(g)
	var mud := {n = g.count(), fly = g.flyer_count(), level = g.level, film = g.film, frost = g.frost, kinds = _kinds(g)}
	# then asphalt: it stops, slides off and fades
	drive.call(g, rr, pose.call(rr, tar_i, 35.0, 0.0), 2.5)
	clear_all = clear_all and clear.call(g)
	var off := {n = g.count(), film = g.film}
	drive.call(g, rr, pose.call(rr, tar_i, 35.0, 0.0), 4.0)
	var off2 := {n = g.count() + g.flyer_count(), film = g.film, vis = g._rect.visible}
	t.check(mid_in and mud.n >= 12 and mud.kinds.x == mud.n and mud.fly > 0 and mud.level.x > 0.6 and mud.film > 0.4 and mud.frost == 0.0,
		"dirt at 126 km/h for 3 s: %d mud splats, %d clods flying past, a film of mud %.2f, no frost" % [mud.n, mud.fly, mud.film])
	t.check(off.n == 0 and off.film < 0.15 and off2.n == 0 and off2.film == 0.0 and not off2.vis,
		"then asphalt: the splats gone after 2.5 s, the film %.2f, nothing left after 6.5 s" % off.film)
	t.check(clear_all, "nothing ever drawn inside the keep-out ellipse around the middle of the screen")
	# standing still: nothing; a car close ahead on the dirt throws its dust at the screen
	g.clear()
	var still: CarEffects.Pose = pose.call(rr, dirt_i, 0.0, 0.0)
	drive.call(g, rr, still, 2.0)
	var n_still := g.count()
	var ahead := ScreenGrime.ahead_of(still, pose.call(rr, dirt_i + 6, 30.0, 0.0), rr)
	var behind := ScreenGrime.ahead_of(still, pose.call(rr, dirt_i - 6, 30.0, 0.0), rr)
	var far := ScreenGrime.ahead_of(still, pose.call(rr, dirt_i + 25, 30.0, 0.0), rr)
	var on_tar := ScreenGrime.ahead_of(pose.call(rr, tar_i, 0.0, 0.0), pose.call(rr, tar_i + 6, 30.0, 0.0), rr)
	drive.call(g, rr, still, 2.0, ahead)
	t.check(n_still == 0 and ahead.x > 0.5 and behind == Vector2.ZERO and far.x < 0.1 and on_tar == Vector2.ZERO and g.count() > 3,
		"standing on the dirt: no mud; a car 12 m ahead at 108 km/h throws %.2f of its dust at the screen (%d splats; none from behind, %.2f from 50 m, none on asphalt)" % [
			ahead.x, g.count(), far.x])
	# fewer at low quality
	g.clear()
	CarEffects.spark_share = 0.3
	var low_max := 0
	for k in 8:
		drive.call(g, rr, pose.call(rr, dirt_i, 35.0, 0.3), 0.5)
		low_max = maxi(low_max, g.count())
	CarEffects.spark_share = 1.0
	t.check(low_max <= roundi(ScreenGrime.MAX_SPLATS * 0.3) and low_max < mud.n,
		"low quality: at most %d splats (%d at most, high: %d)" % [low_max, roundi(ScreenGrime.MAX_SPLATS * 0.3), mud.n])
	# the setting switches it off
	ScreenGrime.enabled = false
	drive.call(g, rr, pose.call(rr, dirt_i, 35.0, 0.3), 1.0)
	var off_n := g.count() + g.flyer_count()
	var off_vis := g.visible
	ScreenGrime.enabled = true
	drive.call(g, rr, pose.call(rr, dirt_i, 35.0, 0.3), 1.0)
	t.check(off_n == 0 and not off_vis and g.count() > 0, "the setting off: nothing on the screen; on again: mud again (%d)" % g.count())
	g.free()
	# snow: flecks of snow and frost, no mud
	var gs := ScreenGrime.new(hv)
	t.tree.root.add_child(gs)
	var clear_snow := true
	for k in 8:
		drive.call(gs, hv, pose.call(hv, snow_i, 35.0, 0.2), 0.5)
		clear_snow = clear_snow and clear.call(gs)
	var ks := _kinds(gs)
	t.check(ks.y >= 10 and ks.x == 0 and gs.frost > 0.4 and gs.film == 0.0 and clear_snow,
		"snow at 126 km/h for 4 s: %d flecks of snow (melting into drops), frost %.2f, no mud, the middle kept clear" % [ks.y, gs.frost])
	gs.free()


## Splats of mud (x) and snow (y) on the screen.
static func _kinds(g: ScreenGrime) -> Vector2i:
	var k := Vector2i.ZERO
	for b: ScreenGrime.Blob in g.blobs():
		if b.kind == 0:
			k.x += 1
		elif b.kind == 1:
			k.y += 1
	return k


func _fleet(t) -> void:
	t.section("AI fleet")
	var tr := Tracks.build("rookie-oval")
	var fleet := AIFleet.new(4)
	var car := {"x": tr.px[10], "y": tr.py[10], "z": tr.pz[10], "yaw": tr.heading(10), "idx": 10}
	var other := car.duplicate()
	other["x"] = float(other["x"]) + 0.3  # a clone driving the same line: drawn once
	var far := {"x": tr.px[100], "y": tr.py[100], "z": tr.pz[100], "yaw": tr.heading(100), "idx": 100}
	var agents := [{"car": car, "prev": null, "alive": true}, {"car": other, "prev": null, "alive": true},
		{"car": far, "prev": null, "alive": true}, {"car": far, "prev": null, "alive": false}]
	fleet.update(agents, tr, 0, 0.0, 1.0)
	var shown := 0
	for k in 4:
		if fleet.is_drawn(k):
			shown += 1
	t.check(shown == 2, "overlapping clones are drawn once, dead cars hidden (%d shown)" % shown)
	t.check(fleet.has_selected_view and _near(float(fleet.selected_view["x"]), tr.px[10], 1e-4), "selected view follows the viewed car")
	fleet.free()


var _built: Node3D = null


func _threaded(t) -> void:
	t.section("threaded track build")
	var tr := Tracks.build("ramp-rally")
	# (as game/app.gd does it: the shaders with an #include are loaded before, and the renderer gets its answers meanwhile)
	var held := _shaders("res://world")
	var task := WorkerThreadPool.add_task(func() -> void: _built = World.build_track_node(tr))
	var t0 := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(task) and Time.get_ticks_msec() - t0 < 60000:
		RenderingServer.force_sync()
		OS.delay_msec(1)
	if not t.check(held.size() > 10 and WorkerThreadPool.is_task_completed(task), "the build in a worker thread comes to its end"):
		return
	WorkerThreadPool.wait_for_task_completion(task)
	var world := World.new()
	var node: Node3D = world.show_track(tr, _built)
	t.check(_built != null and node == _built and node.get_parent() == world and world.render_stats()["build_ms"] > 0,
		"World.build_track_node in a worker thread, then show_track(track, node) (%d ms)" % world.render_stats()["build_ms"])
	world.free()
	_built = null


static func _shaders(dir: String) -> Array[Shader]:
	var out: Array[Shader] = []
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			out.append_array(_shaders(dir.path_join(f.trim_suffix("/"))))
		elif f.get_extension() == "gdshader":
			out.append(load(dir.path_join(f)))
	return out



# ---------------------------------------------------------------- sound (v6.12.0)

## Goertzel power of `s` (Hann window) at `f` Hz.
static func _gz(s: PackedFloat32Array, f: float, rate: float, a: int = 0, n: int = -1) -> float:
	if n < 0:
		n = s.size() - a
	var c := 2.0 * cos(TAU * f / rate)
	var s1 := 0.0
	var s2 := 0.0
	var k := TAU / (n - 1)
	for i in n:
		var s0 := s[a + i] * (0.5 - 0.5 * cos(k * i)) + c * s1 - s2
		s2 = s1
		s1 = s0
	return s1 * s1 + s2 * s2 - c * s1 * s2


## dB the firing frequency `f0` stands above 2.5 semitones either side.
static func _prominence(s: PackedFloat32Array, f0: float, rate: float, a: int = 0, n: int = -1) -> float:
	var p := _gz(s, f0, rate, a, n)
	var q := 0.5 * (_gz(s, f0 * pow(2.0, -2.5 / 12.0), rate, a, n) + _gz(s, f0 * pow(2.0, 2.5 / 12.0), rate, a, n))
	return 10.0 * log(maxf(p, 1e-30) / maxf(q, 1e-30)) / log(10.0)


## The strongest frequency within ±40 % of `f0` (quarter-semitone steps).
static func _peak_near(s: PackedFloat32Array, f0: float, rate: float, a: int = 0, n: int = -1) -> float:
	var best := -1.0
	var at := f0
	for k in range(-24, 25):
		var f := f0 * pow(2.0, k / 48.0)
		var p := _gz(s, f, rate, a, n)
		if p > best:
			best = p
			at = f
	return at


static func _rms_db(s: PackedFloat32Array, a: int = 0, n: int = -1) -> float:
	if n < 0:
		n = s.size() - a
	var e := 0.0
	for i in n:
		e += s[a + i] * s[a + i]
	return linear_to_db(maxf(1e-10, sqrt(e / maxf(1, n))))


## Render `seconds` of voice `v` at `rpm` and `load` (block by block, as the game feeds it).
static func _drive_voice(v: EngineVoice, at_rpm: float, ld: float, seconds: float, block: int = 400) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	v.rpm = at_rpm
	v.load = ld
	v.throttle = ld
	for i in int(seconds * v.mix_rate / block):
		out.append_array(v.render_mono(block))
	return out


func _engine_sound(t) -> void:
	t.section("sound: the engines (audio/engine_voice.gd, v6.12.0)")
	var keys := ["name", "cylinders", "intervals", "amps", "jitter", "pulse", "pipe", "body", "direct", "tone", "rough", "intake",
		"whine", "turbo", "turbo_hz", "rattle", "drive", "off", "crackle", "limiter_hz", "gain"]
	var bad := []
	for cid: String in Cars.ids():
		if not EngineVoice.ENGINES.has(cid):
			bad.append(cid)
			continue
		var e: Dictionary = EngineVoice.ENGINES[cid]
		for k: String in keys:
			if not e.has(k):
				bad.append("%s.%s" % [cid, k])
		if (e.intervals as Array).size() != int(e.cylinders) or (e.amps as Array).size() != int(e.cylinders) or (e.body as Array).size() != 3:
			bad.append(cid + ": slots")
	t.check(bad.is_empty() and EngineVoice.ENGINES.size() == Cars.ids().size(), "every car has an engine with every parameter %s" % [bad])
	var E := EngineVoice.ENGINES
	var turbos := []
	for cid: String in E:
		if float(E[cid].turbo) > 0.0:
			turbos.append(cid)
	var jit := 0.0
	var pipe_lo := 1e9
	for cid: String in E:
		jit = maxf(jit, float(E[cid].jitter))
		pipe_lo = minf(pipe_lo, float(E[cid].pipe[0]))
	var uneven := false
	for v: float in E.thunder.intervals:
		uneven = uneven or absf(v - 1.0) > 0.02
	t.check(int(E.racer.cylinders) == 6 and int(E.kestrel.cylinders) == 4 and int(E.thunder.cylinders) == 8 and int(E.drifter.cylinders) == 4
		and int(E.dune.cylinders) == 4 and int(E.vortex.cylinders) == 12 and turbos == ["drifter", "quadra", "sarthe"] and float(E.dune.rattle) > 0.2
		and is_equal_approx(float(E.dune.jitter), jit) and uneven and is_equal_approx(float(E.thunder.pipe[0]), pipe_lo)
		and float(E.vortex.pulse[1]) > float(E.kestrel.pulse[1]) and float(E.thunder.crackle) >= 0.5
		and int(E.apex.cylinders) == 10 and float(E.apex.pulse[1]) > float(E.vortex.pulse[1]) and float(Cars.spec("apex").redline) > 11000.0
		and int(E.quadra.cylinders) == 5 and (E.quadra.intervals as Array).size() == 5 and float(E.quadra.turbo) > float(E.drifter.turbo) and float(E.quadra.crackle) > float(E.thunder.crackle)
		and int(E.sarthe.cylinders) == 4 and float(E.sarthe.whine[0]) > float(E.apex.whine[0]) and float(E.sarthe.crackle) < float(E.racer.crackle),
		"the characters: Racer a V6, Kestrel a four, Thunder a cross-plane V8 (uneven firing, the deepest pipe, big crackle), Drifter, Quadra and Sarthe the turbos, Dune the roughest (rattle, jitter), Vortex a V12, Apex a V10 revving past 11,000 (the brightest), Quadra a five (the loudest turbo, the most crackle), Sarthe a hybrid V4 (v6.29: the electric motor's whine the loudest, little crackle)")
	t.check(EngineVoice.of("nope") == E.racer and is_equal_approx(EngineVoice.firing_hz(4, 6000.0), 200.0) and is_equal_approx(EngineVoice.firing_hz(8, 3000.0), 200.0),
		"firing frequency = rpm / 120 × cylinders (4 at 6000 rpm: 200 Hz); an unknown car sounds like the Racer")
	# pitch, level, gear change: each car at a third and two thirds of its redline, on load
	var rate := 24000.0
	var rows := PackedStringArray()
	var all_ok := true
	var levels := []
	var usec := 0
	var samples := 0
	for cid: String in Cars.ids():
		var v := EngineVoice.new(cid, rate)
		var red := Cars.spec(cid).redline
		var lo_rpm := red * 0.35
		var hi_rpm := red * 0.7
		var cyl := int(E[cid].cylinders)
		var t0 := Time.get_ticks_usec()
		var a := _drive_voice(v, lo_rpm, 1.0, 0.6)
		var b := _drive_voice(v, hi_rpm, 1.0, 0.6)
		usec += Time.get_ticks_usec() - t0
		samples += a.size() + b.size()
		var n := 8192
		var start := a.size() - n
		var pa := _prominence(a, EngineVoice.firing_hz(cyl, lo_rpm), rate, start, n)
		var pb := _prominence(b, EngineVoice.firing_hz(cyl, hi_rpm), rate, start, n)
		var fa := _peak_near(a, EngineVoice.firing_hz(cyl, lo_rpm), rate, start, n)
		var fb := _peak_near(b, EngineVoice.firing_hz(cyl, hi_rpm), rate, start, n)
		var lvl := _rms_db(b, start, n)
		var pk := 0.0
		for x in b:
			pk = maxf(pk, absf(x))
		levels.append(lvl)
		var ok := pa >= 6.0 and pb >= 6.0 and absf(fb / fa - 2.0) < 0.08 and lvl > -24.0 and lvl < -11.0 and pk < 1.0
		all_ok = all_ok and ok
		rows.append("%s %d / %d Hz (+%.0f / +%.0f dB, x%.2f) %.1f dBFS" % [cid, roundi(fa), roundi(fb), pa, pb, fb / fa, lvl])
	t.check(all_ok, "the pitch is the firing frequency of the rpm (a third / two thirds of the redline: twice as high), each car about as loud: " + ", ".join(rows))
	var spread: float = levels.max() - levels.min()
	t.check(spread < 6.0, "every car's engine within %.1f dB of the others at two thirds of the redline on load" % spread)
	var us := float(usec) / samples
	t.check(us < 6.0, "script time %.2f µs a sample: %.2f ms a 60 Hz frame for the player's engine (24 kHz)" % [us, us * 400.0 / 1000.0])
	# a gear change: the revs drop with the drive cut, then pick up from the lower rpm
	var g := EngineVoice.new("racer", rate)
	var red_r := Cars.spec("racer").redline
	var up := _drive_voice(g, red_r * 0.9, 1.0, 0.4)
	var shift := _drive_voice(g, red_r * 0.62, 0.0, 0.15)
	var on := _drive_voice(g, red_r * 0.64, 1.0, 0.4)
	var f_up := _peak_near(up, EngineVoice.firing_hz(6, red_r * 0.9), rate, up.size() - 4096, 4096)
	var f_on := _peak_near(on, EngineVoice.firing_hz(6, red_r * 0.64), rate, 0, 4096)
	t.check(absf(f_on / f_up - 0.64 / 0.9) < 0.05 and _rms_db(shift) < _rms_db(up) - 2.0,
		"a gear change: %d Hz on load, quieter off load in the shift, then %d Hz in the next gear (x%.2f, the rpm x%.2f)" % [roundi(f_up), roundi(f_on), f_on / f_up, 0.64 / 0.9])
	# the limiter, the crackle on a lift, the turbo, nitro
	var lm := EngineVoice.new("kestrel", rate)
	lm.limiter = true
	_drive_voice(lm, Cars.spec("kestrel").redline, 1.0, 0.5)
	var fired0 := lm.fired
	t.check(lm.cut > 0 and lm.fired > 0, "on the rev limiter the ignition cuts (%d cut, %d fired)" % [lm.cut, fired0])
	var th := EngineVoice.new("thunder", rate)
	_drive_voice(th, Cars.spec("thunder").redline * 0.85, 1.0, 0.5)
	var p0 := th.popped
	var lift := _drive_voice(th, Cars.spec("thunder").redline * 0.8, 0.0, 1.0)
	t.check(p0 == 0 and th.popped > 3, "Thunder: no pops on load, %d crackles on a lift from high revs" % th.popped)
	var dr := EngineVoice.new("drifter", rate)
	_drive_voice(dr, Cars.spec("drifter").redline * 0.8, 1.0, 1.5)
	var spool_on := dr.spool
	_drive_voice(dr, Cars.spec("drifter").redline * 0.7, 0.0, 0.5)
	t.check(spool_on > 0.6 and dr.spool < 0.2, "Drifter: the turbo spools up on load (%.2f) and falls on a lift (%.2f)" % [spool_on, dr.spool])
	var plain := EngineVoice.new("racer", rate)
	var nit := EngineVoice.new("racer", rate)
	nit.boost = 1.0
	var x0 := _drive_voice(plain, red_r * 0.7, 1.0, 0.5)
	var x1 := _drive_voice(nit, red_r * 0.7, 1.0, 0.5)
	var hi0 := 0.0
	var hi1 := 0.0
	for i in range(1, x0.size()):
		hi0 += (x0[i] - x0[i - 1]) * (x0[i] - x0[i - 1])
		hi1 += (x1[i] - x1[i - 1]) * (x1[i] - x1[i - 1])
	var louder := _rms_db(x1) - _rms_db(x0)
	var brighter := 10.0 * log(hi1 / maxf(hi0, 1e-20)) / log(10.0) - louder
	t.check(louder > 0.5 and brighter > 0.5, "nitro: %.1f dB louder and %.1f dB brighter (the highs against the level)" % [louder, brighter])
	var r1 := EngineVoice.new("dune", rate)
	var r2 := EngineVoice.new("dune", rate)
	t.check(_drive_voice(r1, 4000.0, 1.0, 0.2) == _drive_voice(r2, 4000.0, 1.0, 0.2), "the same car and inputs give the same sound (seeded)")
	t.check(not is_nan(lift[lift.size() - 1]) and _rms_db(lift) > -60.0, "off throttle the engine is still heard (engine braking, %.1f dBFS)" % _rms_db(lift))


func _car_sound(t) -> void:
	t.section("sound: a car's sounds from the sim (audio/car_audio.gd, v6.12.0)")
	var track := Tracks.build("rookie-oval")
	var car := Car.new(track, track.start_idx, Cars.spec("thunder"))
	var ca := CarAudio.new(null, "thunder")
	var ctrl := Car.Controls.new(0.0, 1.0, false, 0.0)
	var hit_step := -1
	var hit_event := -1
	var max_scrape := 0.0
	var max_wind := [0.0, 0.0]
	for i in 60 * 40:
		car.step(track, ctrl, 1.0 / 60.0)
		var before := int(ca.events.get("hit_light", 0)) + int(ca.events.get("hit_medium", 0)) + int(ca.events.get("hit_heavy", 0))
		ca.update(car, track, 1.0 / 60.0)
		var after := int(ca.events.get("hit_light", 0)) + int(ca.events.get("hit_medium", 0)) + int(ca.events.get("hit_heavy", 0))
		if hit_step < 0 and car.wall_hits > 0:
			hit_step = i
		if hit_event < 0 and after > before:
			hit_event = i
		max_scrape = maxf(max_scrape, float(ca.levels.get("scrape", 0.0)))
		if float(ca.levels.get("wind", 0.0)) > max_wind[0]:
			max_wind = [float(ca.levels.get("wind", 0.0)), car.speed]
		if hit_step >= 0 and i > hit_step + 60:
			break
	t.check(hit_step > 0 and hit_event == hit_step, "flat out into Rookie Oval's first corner: a wall hit sound in the step the car hits (step %d, %s)" % [hit_step, ca.events])
	t.check(int(ca.events.get("hit_heavy", 0)) + int(ca.events.get("hit_medium", 0)) > 0, "at speed it is a medium or heavy hit")
	t.check(max_wind[0] > 0.2 and max_wind[1] > 40.0, "wind with speed (up to %.2f at %.0f m/s); the scrape along the wall up to %.2f" % [max_wind[0], max_wind[1], max_scrape])
	# the hit sizes by the speed into the wall
	var sizes := {}
	for sp: float in [3.0, 8.0, 20.0]:
		var c2 := Car.new(track, track.start_idx, Cars.spec("racer"))
		var a2 := CarAudio.new(null, "racer")
		a2.update(c2, track, 1.0 / 60.0)
		c2.wall_hits += 1
		c2.hit_wall = true
		c2.wall_impact = sp
		a2.update(c2, track, 1.0 / 60.0)
		sizes[sp] = a2.events.keys()
		a2.free()
	t.check(sizes[3.0] == ["hit_light"] and sizes[8.0] == ["hit_medium"] and sizes[20.0] == ["hit_heavy"], "hits by the speed into the wall: 3 m/s light, 8 medium, 20 heavy %s" % [sizes])
	var c3 := Car.new(track, track.start_idx, Cars.spec("racer"))
	var a3 := CarAudio.new(null, "racer")
	a3.update(c3, track, 1.0 / 60.0)
	c3.wall_hits += 1
	c3.wall_impact = 0.5
	a3.update(c3, track, 1.0 / 60.0)
	t.check(a3.events.is_empty(), "a touch below %.1f m/s makes no hit sound" % CarAudio.HIT_MIN)
	# a landing: in the air falling at 7 m/s, then down
	c3.grounded = false
	c3.vy = -7.0
	for i in 20:
		a3.update(c3, track, 1.0 / 60.0)
	c3.grounded = true
	a3.update(c3, track, 1.0 / 60.0)
	var landed := int(a3.events.get("land", 0))
	c3.grounded = false
	c3.vy = -1.0
	a3.update(c3, track, 1.0 / 60.0)
	c3.grounded = true
	a3.update(c3, track, 1.0 / 60.0)
	t.check(landed == 1 and int(a3.events.get("land", 0)) == 1, "a landing at 7 m/s thumps, a hop at 1 m/s does not")
	c3.boosting = true
	a3.update(c3, track, 1.0 / 60.0)
	a3.update(c3, track, 1.0 / 60.0)
	t.check(int(a3.events.get("nitro_on", 0)) == 1, "the nitro lighting is heard once")
	# a respawn jump (far away in one frame) makes no hit or landing
	c3.x += 100.0
	c3.wall_hits += 3
	c3.wall_impact = 20.0
	a3.update(c3, track, 1.0 / 60.0)
	t.check(not a3.events.has("hit_heavy"), "a respawn (a jump of 100 m) starts over: no hit from it")
	# the ground under the car
	var ramp := Tracks.build("ramp-rally")
	var hair := Tracks.build("hairpin-valley")
	var dirt := 0
	var snow := 0
	for i in ramp.count:
		if CarAudio.loose_at(ramp, i).x > 0.95:
			dirt += 1
	for i in hair.count:
		if CarAudio.loose_at(hair, i).y > 0.95:
			snow += 1
	var none := true
	for i in range(0, track.count, 7):
		none = none and CarAudio.loose_at(track, i) == Vector2.ZERO
	t.check(dirt > ramp.count / 4 and snow > hair.count / 8 and none and CarAudio.loose_at(null, 3) == Vector2.ZERO,
		"the ground: Ramp Rally's dirt (%d of %d samples), Hairpin Valley's snow (%d of %d), Rookie Oval none" % [dirt, ramp.count, snow, hair.count])
	# gravel on the dirt at speed: its loop level, none on asphalt
	var c4 := Car.new(ramp, ramp.start_idx, Cars.spec("dune"))
	var a4 := CarAudio.new(null, "dune")
	var di := -1
	for i in ramp.count:
		if CarAudio.loose_at(ramp, i).x > 0.99:
			di = i
			break
	c4.idx = di
	c4.speed = 30.0
	c4.slip = 0.2
	for i in 30:
		a4.update(c4, ramp, 1.0 / 60.0)
	var g_dirt := float(a4.levels.get("gravel", 0.0))
	c4.idx = ramp.start_idx
	for i in 120:
		a4.update(c4, ramp, 1.0 / 60.0)
	t.check(g_dirt > 0.3 and float(a4.levels.get("gravel", 0.0)) < 0.01 and float(a4.levels.get("road", 0.0)) > 0.1,
		"the Dune at 30 m/s: gravel %.2f on the dirt, %.3f on asphalt (road roar %.2f there)" % [g_dirt, float(a4.levels.get("gravel", 0.0)), float(a4.levels.get("road", 0.0))])
	c4.slip = 0.8
	for i in 30:
		a4.update(c4, ramp, 1.0 / 60.0)
	t.check(float(a4.levels.get("tyre_squeal", 0.0)) > 0.3, "sliding on asphalt: the tyres squeal (%.2f)" % float(a4.levels.get("tyre_squeal", 0.0)))
	# in the tree (headless: the dummy audio driver): the engine is fed, the turbo blows off on a lift
	GameAudio.setup_buses()
	var holder := Node3D.new()
	t.tree.root.add_child(holder)
	var c5 := Car.new(track, track.start_idx, Cars.spec("drifter"))
	var a5 := CarAudio.new(null, "drifter")
	holder.add_child(a5)
	c5.gear = 3
	c5.rpm = Cars.spec("drifter").redline * 0.85
	c5.throttle = 1.0
	# (the game's audio thread asks for the engine as it plays; here each frame renders its 1/60 s)
	for i in 90:
		a5.update(c5, track, 1.0 / 60.0)
		a5.engine.render_mono(400)
	var sp_on := a5.engine.spool
	c5.throttle = 0.0
	for i in 10:
		a5.update(c5, track, 1.0 / 60.0)
		a5.engine.render_mono(400)
	var player: AudioStreamPlayer = a5.get("_engine_player")
	t.check(player != null and player.playing and player.bus == "Engine" and a5.updates == 100, "in the tree the engine plays on the Engine bus (headless: the dummy driver)")
	var ahead := a5.queued()
	t.check(ahead > 0.0 and ahead <= CarAudio.LEAD_MIN + 0.005,
		"at 60 frames a second the engine is rendered %.0f ms ahead of what has played (the generator's ring is bigger than its buffer_length: counted from the empty ring)" % (ahead * 1000.0))
	t.check(sp_on > 0.5 and int(a5.events.get("blowoff", 0)) == 1, "the Drifter's turbo (spool %.2f) blows off once on the lift" % sp_on)
	var per := float(a5.usec) / a5.updates
	t.check(per < 2000.0, "a car's sound costs %.2f ms of script time a frame (engine, events, loops)" % (per / 1000.0))
	holder.free()
	var pos := CarAudio.new(null, "vortex", {"positional": true})
	t.check(pos.positional and is_equal_approx(pos.level, 0.6) and is_equal_approx(pos.engine.mix_rate, CarAudio.ENGINE_RATE_3D),
		"another car's sound: positional, quieter (0.6), a lighter engine voice (%d Hz)" % int(CarAudio.ENGINE_RATE_3D))
	pos.free()
	ca.free()
	a3.free()
	a4.free()
