## air.gd (v8.0): light, sky, haze, weather and the picture's grading for a track with a real place.
## ------------------------------------------------------------------
## World adds one of these while it shows such a track and its theme has a "real" part (themes.gd): it then sets
## World's Environment and sun from that part instead of the classic look, and World.classic_env() puts
## everything back for the next classic track.
##
##   air.setup(world, theme, site)      once
##   air.apply_quality(q)               q = Themes.QUALITY[level]; the realistic numbers are q.real
##   air.set_weather("rain")            WEATHERS below; only for looks, the grip never changes
##   air.tick(delta)                    every frame: the sky's drift, the wind, the eye in tunnels, the rain box
##
## Units: the sun's energy is the brightness of a white wall that faces it, sky.energy that of a white thing in
## the shade under the whole sky. On a clear afternoon the first is about five times the second; the ground gives
## a good part of the sun back (ground.albedo), warm from below: without it shaded walls go blue.
##
## Global shader parameters (project.godot), for any material of the realistic world:
##   real_wet   0..1    how wet the ground is (darker, smoother; puddles from about 0.7)
##   real_wind  xy = its direction (x, z), z = strength (1 = a fresh breeze), w = seconds, for sway
##   real_air   x = the sky picture's turn (radians), y = rain 0..1, z = snow 0..1, w = the eye's exposure now
extends Node3D

const Themes = preload("res://world/themes.gd")
const SKY_SHADER = preload("res://world/shaders/sky_real.gdshader")
const FALL_SHADER = preload("res://world/shaders/rain.gdshader")
const SKY_DRIFT := 0.00012  # rad/s, the clouds' slow turn (about 0.4 degrees a minute)

## What each weather does to the theme's clear day: factors on sun, sky and haze, and
## veil: 0..1 cloud closed over the sky picture; soft: the sun's size in degrees (shadows soften);
## wet, rain, snow: 0..1; wind: factor; sat: factor on the colours.
const WEATHERS := {
	"clear": {"sun": 1.0, "sky": 1.0, "haze": 1.0, "veil": 0.0, "soft": 0.0, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.0, "sat": 1.0},
	"high_clouds": {"sun": 0.72, "sky": 1.12, "haze": 1.5, "veil": 0.42, "soft": 1.2, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.1, "sat": 0.97},
	"haze": {"sun": 0.8, "sky": 1.15, "haze": 4.5, "veil": 0.1, "soft": 0.8, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 0.6, "sat": 0.93},
	"rain": {"sun": 0.06, "sky": 0.95, "haze": 6.0, "veil": 1.0, "soft": 6.0, "wet": 1.0, "rain": 0.7, "snow": 0.0, "wind": 1.7, "sat": 0.88},
	"snow": {"sun": 0.12, "sky": 1.1, "haze": 10.0, "veil": 1.0, "soft": 6.0, "wet": 0.25, "rain": 0.0, "snow": 0.8, "wind": 1.0, "sat": 0.9},
	"mist": {"sun": 0.3, "sky": 1.1, "haze": 22.0, "veil": 0.9, "soft": 4.0, "wet": 0.35, "rain": 0.0, "snow": 0.0, "wind": 0.4, "sat": 0.9},
}
## The eye: how fast it gets used to the dark and to the light (1/s), and how much of the way it goes.
## At 160 km/h the road is dim for the first 60 m of a tunnel and the harbour glares for the first 60 m after it.
const EYE_TO_DARK := 1.1
const EYE_TO_LIGHT := 1.8

var world: Node3D
var look: Dictionary = {}
var site: Site
var weather := "clear"
## Exposure factor of the eye right now (1 in the open).
var eye := 1.0

var _q: Dictionary = {}
var _mat: ShaderMaterial
var _fall: MeshInstance3D
var _tunnels: Array = []
var _at := 0
var _turn := 0.0
var _clock := 0.0
var _exposure := 1.0
var _eye_set := false


func setup(p_world: Node3D, theme: Dictionary, p_site: Site) -> void:
	name = "Air"
	world = p_world
	look = theme["real"]
	site = p_site
	weather = String(look.get("weather", "clear"))
	_mat = ShaderMaterial.new()
	_mat.shader = SKY_SHADER
	_mat.set_shader_parameter("sky_map", load("res://assets/real/sky/%s.hdr" % look["sky"]["map"]))
	if site != null and FileAccess.file_exists(site.path("air.json")):
		_tunnels = site.json("air").get("tunnels", [])
		for t: Dictionary in _tunnels:
			_add_probes(t)
		_add_mirrors(site.json("air").get("mirrors", []))
	apply()


## The light and the picture, from the theme's numbers and the weather.
func apply() -> void:
	var env: Environment = world.env
	var sun: DirectionalLight3D = world.sun
	var w: Dictionary = WEATHERS.get(weather, WEATHERS["clear"])
	var s: Dictionary = look["sky"]
	var su: Dictionary = look["sun"]
	var f: Dictionary = look["fog"]
	var t: Dictionary = look["tone"]
	var g: Dictionary = look["glow"]

	var dir := Themes.sun_direction(look)
	world.sun_dir = dir
	var sun_col := Themes.col(su["color"])
	var sun_e := float(su["energy"]) * float(w["sun"])
	sun.light_color = sun_col
	sun.light_energy = sun_e
	sun.basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.BACK)

	var sky_e := float(s["energy"]) * float(w["sky"])
	var veil := float(w["veil"])
	var sky_col := _v3(s["mean"]).lerp(Vector3(0.97, 1.0, 1.06), veil)
	var gr: Dictionary = look["ground"]
	var lin := sun_col.srgb_to_linear()
	var on_ground := Vector3(lin.r, lin.g, lin.b) * sun_e * dir.y * float(gr["lit"]) + sky_col * sky_e
	_mat.set_shader_parameter("sun_dir", dir)
	_mat.set_shader_parameter("sun_color", sun_col)
	_mat.set_shader_parameter("sun_glow", float(s["glow"]))
	_mat.set_shader_parameter("energy", sky_e)
	_mat.set_shader_parameter("tint", _v3(s["tint"]))
	_mat.set_shader_parameter("neutral", float(s["neutral"]))
	var hz := _v3(f["color"]).lerp(Vector3(0.95, 1.0, 1.06), veil)
	_mat.set_shader_parameter("haze_color", hz)
	_mat.set_shader_parameter("haze_height", float(s["haze_height"]) * sqrt(float(w["haze"])))
	_mat.set_shader_parameter("haze_amount", clampf(float(s["haze"]) * sqrt(float(w["haze"])), 0.0, 1.0))
	_mat.set_shader_parameter("ground", _v3(gr["albedo"]) * on_ground)
	_mat.set_shader_parameter("overcast", veil)
	_mat.set_shader_parameter("overcast_color", Vector3(0.93, 0.98, 1.06))
	env.sky.sky_material = _mat
	env.ambient_light_energy = 1.0

	# the air: clear up to "near", then haze in the colour of the horizon that grows to "most" at "far" (a dry May day:
	# the houses across the harbour are sharp, the mountains behind them pale and blue). Worse weather pulls it closer.
	var hf := float(w["haze"])
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = float(f["near"]) / hf
	env.fog_depth_end = float(f["far"]) / hf
	env.fog_depth_curve = float(f["curve"])
	env.fog_density = lerpf(float(f["most"]), 1.0, veil)
	env.fog_light_color = Color(hz.x, hz.y, hz.z).linear_to_srgb()
	env.fog_light_energy = sky_e
	env.fog_sun_scatter = float(f["scatter"]) * float(w["sun"])
	env.fog_aerial_perspective = float(f["aerial"])
	env.fog_sky_affect = 0.0
	env.fog_height = float(f.get("height", 0.0))
	env.fog_height_density = 0.05 if weather == "mist" else 0.0

	# the picture
	env.tonemap_mode = {"agx": Environment.TONE_MAPPER_AGX, "aces": Environment.TONE_MAPPER_ACES, "filmic": Environment.TONE_MAPPER_FILMIC}[t["mapper"]]
	_exposure = float(t["exposure"])
	env.tonemap_exposure = _exposure * eye
	env.tonemap_white = float(t["white"])
	env.tonemap_agx_white = float(t["white"])
	env.tonemap_agx_contrast = float(t["contrast"])
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(t.get("punch", 1.0))
	env.adjustment_saturation = float(t["saturation"]) * float(w["sat"])

	# glow: only from things much brighter than a sunlit white wall (the sun, its glints, lamps)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_normalized = true
	env.glow_intensity = float(g["intensity"])
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = float(g["threshold"])
	env.glow_hdr_scale = 1.5
	env.glow_hdr_luminance_cap = 8.0
	var lv: Array = g["levels"]
	for k in 7:
		env.set_glow_level(k, float(lv[k]) if k < lv.size() else 0.0)

	RenderingServer.global_shader_parameter_set("real_wet", float(w["wet"]))
	var wd: Dictionary = look.get("wind", {"to": 60.0, "strength": 0.5})
	var a := deg_to_rad(float(wd["to"]))
	_wind = Vector4(sin(a), cos(a), float(wd["strength"]) * float(w["wind"]), 0.0)
	_make_fall(w)
	apply_quality(_q)


var _wind := Vector4(1, 0, 0.5, 0)
var _mirrors: Array[ReflectionProbe] = []


## "clear" | "high_clouds" | "haze" | "rain" | "snow" | "mist". Looks only.
func set_weather(what: String) -> void:
	if WEATHERS.has(what) and what != weather:
		weather = what
		apply()
		for p: ReflectionProbe in find_children("*", "ReflectionProbe", false, false):
			p.position.y += 0.002 if fmod(p.position.y, 0.004) < 0.002 else -0.002 # (moved: they are drawn anew)


## The realistic part of a quality level (themes.gd QUALITY[...].real, reasons beside the numbers there).
func apply_quality(q: Dictionary) -> void:
	_q = q
	if q.is_empty():
		return
	var r: Dictionary = q["real"]
	var env: Environment = world.env
	var sun: DirectionalLight3D = world.sun
	env.glow_enabled = r["glow"]
	env.ssao_enabled = int(r["ssao"]) > 0
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.8
	env.ssao_power = 1.5
	env.ssao_detail = 0.4
	env.ssao_light_affect = 0.0
	if int(r["ssao"]) > 0:
		RenderingServer.environment_set_ssao_quality(int(r["ssao"]) as RenderingServer.EnvironmentSSAOQuality, true, 0.5, 2, 60.0, 260.0)
	env.ssil_enabled = r["ssil"]
	env.ssil_radius = 6.0
	env.ssil_intensity = 0.8
	env.ssr_enabled = r["ssr"]
	env.ssr_max_steps = 48
	env.sdfgi_enabled = r["sdfgi"]
	var soft := float(WEATHERS[weather]["soft"])
	# the real sun is 0.53 degrees across: with it the shadow of a roof edge softens and that of a wheel stays sharp
	sun.light_angular_distance = maxf(soft, 0.53) if r["contact"] else 0.0
	sun.shadow_blur = 1.0 if r["contact"] else 1.0 + minf(soft, 2.0)
	sun.shadow_opacity = 1.0
	sun.directional_shadow_split_1 = 0.045
	sun.directional_shadow_split_2 = 0.14
	sun.directional_shadow_split_3 = 0.4
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	for p in _mirrors:
		p.visible = r["mirrors"]
	if _fall != null:
		(_fall.material_override as ShaderMaterial).set_shader_parameter("share", float(r["fall"]))


func tick(delta: float) -> void:
	_clock = fmod(_clock + delta, 3600.0)
	if world.quality != "low":
		_turn = fmod(_turn + delta * SKY_DRIFT, TAU)
	_wind.w = _clock
	RenderingServer.global_shader_parameter_set("real_wind", _wind)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var target := 1.0
		if not _tunnels.is_empty():
			target = _eye_target(cam.global_position)
		if not _eye_set:
			eye = target
			_eye_set = true
		eye = lerpf(eye, target, 1.0 - exp(-delta * (EYE_TO_DARK if target > eye else EYE_TO_LIGHT)))
		world.env.tonemap_exposure = _exposure * eye
		if _fall != null:
			_fall.global_position = cam.global_position
	RenderingServer.global_shader_parameter_set("real_air", Vector4(_turn, float(WEATHERS[weather]["rain"]), float(WEATHERS[weather]["snow"]), eye))


## The next picture starts with the eye already used to where it is (after a cut or a restart).
func cut() -> void:
	_eye_set = false


# ---- tunnels --------------------------------------------------------------------

## How much brighter the eye wants the picture at `p`: 1 outside, the tunnel's own figure well inside it.
func _eye_target(p: Vector3) -> float:
	var tr := site.track
	var n := tr.count
	# the camera moves a few metres a frame: look on from the last place, all round only when that is far off
	var best := INF
	var at := _at
	for k in range(-12, 13):
		var i := posmod(_at + k, n)
		var d := Vector2(tr.px[i] - p.x, tr.pz[i] - p.z).length_squared()
		if d < best:
			best = d
			at = i
	if best > 900.0:
		for i in range(0, n, 6):
			var d := Vector2(tr.px[i] - p.x, tr.pz[i] - p.z).length_squared()
			if d < best:
				best = d
				at = i
	_at = at
	var s := at * tr.seg_len
	var e := 1.0
	for t: Dictionary in _tunnels:
		var side := absf((p.x - tr.px[at]) * tr.nx[at] + (p.z - tr.pz[at]) * tr.nz[at])
		if side > float(t["half"]) + 4.0 or p.y < tr.py[at] - 3.0 or p.y > tr.py[at] + float(t["height"]):
			continue
		var f := smoothstep(float(t["from"]), float(t["from"]) + 30.0, s) * (1.0 - smoothstep(float(t["to"]) - 10.0, float(t["to"]) + 4.0, s))
		e = maxf(e, lerpf(1.0, float(t["eye"]), f))
	return e


## The lamps of the tunnels in the colour and at the level of air.json ("lamp": the colour, "lamps": the light on road
## and cars, "lining": that on the walls), so that inside is a warm half-light with pools and the mouth a bright hole.
## For the track's node once it stands; the lamps and the lining themselves are world/real/land.gd's.
func light_tunnels(node: Node) -> void:
	if _tunnels.is_empty() or not _tunnels[0].has("lamp"):
		return
	var t: Dictionary = _tunnels[0]
	var col := Themes.col(int(t["lamp"]))
	for l: OmniLight3D in node.find_children("lamp_*", "OmniLight3D", true, false):
		l.light_color = col
		l.light_energy = float(t["lamps"])
	for g: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		var m := g.material_override as ShaderMaterial
		if m != null and m.shader != null and m.shader.resource_path.ends_with("/land_tunnel.gdshader"):
			m.set_shader_parameter("lamp_color", col)
			m.set_shader_parameter("lamp_energy", float(t["lining"]))


## Reflection probes along a tunnel: inside them the light from the sky counts no longer (interior), a dim warm
## light of the lamps takes its place, and the car's paint mirrors the tunnel instead of a blue sky.
func _add_probes(t: Dictionary) -> void:
	var from := float(t["from"])
	var to := float(t["to"])
	var step := 60.0 # few, as each takes about eight frames to draw, one after the other, when it first comes in sight
	var n := maxi(1, ceili((to - from) / step))
	step = (to - from) / n
	for k in n:
		# (its light fades over blend_distance inside the box: so the box is wider and deeper than the tunnel)
		var p := _probe("tunnel%d" % k, from + (k + 0.5) * step, Vector3(float(t["half"]) * 2.0 + 12.0, float(t["height"]) + 6.0, step + 14.0),
			float(t["height"]) * 0.5 - 2.0, 2.5)
		p.interior = true
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = Themes.col(int(t["color"]))
		p.ambient_color_energy = float(t["light"])
		p.blend_distance = 4.0


## The streets in the glass and in the paint: where the houses stand close, the cars, the shop windows and the
## smooth asphalt mirror them and not only the sky (air.json "mirrors": metre of the lap, length, half width).
## Drawn once, without the cars; the light in the shade stays the sky's.
func _add_mirrors(list: Array) -> void:
	for m: Array in list:
		var p := _probe("street%d" % int(m[0]), float(m[0]), Vector3(float(m[2]) * 2.0, 34.0, float(m[1])), 13.0, 2.2)
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		p.blend_distance = 6.0
		_mirrors.append(p)


## A probe at a metre of the lap, turned along the road; mid = its box's middle and eye = its viewpoint above the road.
func _probe(nm: String, s: float, size: Vector3, mid: float, eye_y: float) -> ReflectionProbe:
	var tr := site.track
	var i := tr.wrap(roundi(s / tr.seg_len))
	var a := tr.wrap(i - 4)
	var b := tr.wrap(i + 4)
	var p := ReflectionProbe.new()
	p.name = nm
	p.size = size
	p.box_projection = true
	p.origin_offset = Vector3(0.0, eye_y - mid, 0.0)
	p.max_distance = 160.0
	p.mesh_lod_threshold = 8.0 # (the picture is 256 pixels wide)
	p.cull_mask = 0xFFFFF & ~CarModel.CAR_LAYER
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.position = Vector3(tr.px[i], tr.py[i] + mid, tr.pz[i])
	p.rotation.y = atan2(tr.px[b] - tr.px[a], tr.pz[b] - tr.pz[a])
	add_child(p)
	return p


# ---- rain and snow ----------------------------------------------------------------

## Falling drops or flakes near the camera: one mesh of thin quads, moved and wrapped round the camera by its
## vertex shader (one draw call, no particles to simulate).
func _make_fall(w: Dictionary) -> void:
	if _fall != null:
		_fall.free()
		_fall = null
	if float(w["rain"]) <= 0.0 and float(w["snow"]) <= 0.0:
		return
	var snow := float(w["snow"]) > 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in (3600 if snow else 3000):
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		var r := Vector2(rng.randf(), rng.randf())
		var o := v.size()
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			uv.append(c)
			uv2.append(r)
		for j: int in [0, 1, 2, 0, 2, 3]:
			idx.append(o + j)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var mat := ShaderMaterial.new()
	mat.shader = FALL_SHADER
	mat.set_shader_parameter("snow", 1.0 if snow else 0.0)
	mat.set_shader_parameter("amount", float(w["snow"]) if snow else float(w["rain"]))
	_fall = MeshInstance3D.new()
	_fall.name = "Fall"
	_fall.mesh = m
	_fall.material_override = mat
	_fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fall.top_level = true
	add_child(_fall)


static func _v3(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])
