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
##
## (v8.2) The places of the off-road tracks. A theme's numbers describe its place in its usual weather (real.weather);
## another weather changes them by the ratio of the two. What a track has now is its site.json's `weather` (a name from
## WEATHERS or ALIASES, spaces or underscores), so it is one value a track that can vary later. New there:
##   real.air    {mist: 1/m where it is thickest, mist_height: m, mist_all: 0..1 outside hollows too, bank: 1/m in low clouds,
##               bank_at: 0..1 between the lowest and the highest road, bank_half: m, bank_sky: 0..1, drift: colour}: what the
##               veil draws (world/shaders/air_veil.gdshader), scaled by the weather's mist, bank, drift and shade (cloud shadows)
##               (v8.3) own: {mist, bank, drift, shade, wet ...}: the place's own amounts of these in its usual weather, instead of the weather's
##   real.night  {moon, glow, stars, aurora, north: degrees, lamp: the aurora's light on the snow, cleared: 1 when the
##               picture has no moon of its own}: world/shaders/sky_night.gdshader
##   real.loose  the colours of what the wheels throw up there, by surface, and `off`: what lies beside asphalt (an entry of
##               CarEffects.LOOSE; "land" = grass and earth)
extends Node3D

const Themes = preload("res://world/themes.gd")
const SKY_SHADER = preload("res://world/shaders/sky_real.gdshader")
const NIGHT_SHADER = preload("res://world/shaders/sky_night.gdshader")
const FALL_SHADER = preload("res://world/shaders/rain.gdshader")
const VEIL_SHADER = preload("res://world/shaders/air_veil.gdshader")
const VEIL_RAIN_SHADER = preload("res://world/shaders/air_veil_rain.gdshader")
const HAZE := "res://data/haze.json" # the colours of the haze round the horizon (tools/real/sky/make_haze.py)
const NOISE = preload("res://assets/real/sky/air_noise.png")
const SKY_DRIFT := 0.00012  # rad/s, the clouds' slow turn (about 0.4 degrees a minute)

## What each weather does to the theme's clear day: factors on sun, sky and haze, and
## veil: 0..1 cloud closed over the sky picture; soft: the sun's size in degrees (shadows soften);
## wet, rain, snow: 0..1; wind: factor; sat: factor on the colours.
## (v8.2) mist, bank, drift, shade, leaves: 0..1, 0 when missing (real.air says what they mean at a place): mist in hollows,
## low cloud, sand or snow blown along the ground, the share of the land in cloud shadow, falling leaves; passing: the rain
## comes with the cloud shadows and goes with them.
const WEATHERS := {
	"clear": {"sun": 1.0, "sky": 1.0, "haze": 1.0, "veil": 0.0, "soft": 0.0, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.0, "sat": 1.0},
	"high_clouds": {"sun": 0.72, "sky": 1.12, "haze": 1.5, "veil": 0.42, "soft": 1.2, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.1, "sat": 0.97},
	"haze": {"sun": 0.8, "sky": 1.15, "haze": 4.5, "veil": 0.1, "soft": 0.8, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 0.6, "sat": 0.93},
	"rain": {"sun": 0.06, "sky": 0.95, "haze": 6.0, "veil": 1.0, "soft": 6.0, "wet": 1.0, "rain": 0.8, "snow": 0.0, "wind": 1.7, "sat": 0.88, "mist": 1.0, "bank": 1.0},
	"snow": {"sun": 0.12, "sky": 1.1, "haze": 10.0, "veil": 1.0, "soft": 6.0, "wet": 0.25, "rain": 0.0, "snow": 0.8, "wind": 1.0, "sat": 0.9},
	"mist": {"sun": 0.3, "sky": 1.1, "haze": 22.0, "veil": 0.9, "soft": 4.0, "wet": 0.35, "rain": 0.0, "snow": 0.0, "wind": 0.4, "sat": 0.9},
	"crisp": {"sun": 1.0, "sky": 1.0, "haze": 1.0, "veil": 0.0, "soft": 0.0, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.0, "sat": 1.0, "shade": 0.16},
	"fair": {"sun": 1.0, "sky": 1.0, "haze": 1.0, "veil": 0.0, "soft": 0.0, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.0, "sat": 1.0, "shade": 0.24},
	"morning_mist": {"sun": 0.9, "sky": 1.05, "haze": 2.5, "veil": 0.0, "soft": 1.0, "wet": 0.2, "rain": 0.0, "snow": 0.0, "wind": 0.6, "sat": 0.97, "mist": 1.0, "leaves": 1.0},
	"cloud_banks": {"sun": 1.0, "sky": 1.05, "haze": 1.3, "veil": 0.0, "soft": 0.8, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.3, "sat": 1.0, "bank": 1.0, "shade": 0.36},
	"showers": {"sun": 0.95, "sky": 1.05, "haze": 1.8, "veil": 0.0, "soft": 1.0, "wet": 0.45, "rain": 0.3, "snow": 0.0, "wind": 1.6, "sat": 0.97, "bank": 0.5, "shade": 0.5, "passing": 1.0},
	"light_snow": {"sun": 0.6, "sky": 1.05, "haze": 3.0, "veil": 0.0, "soft": 2.0, "wet": 0.1, "rain": 0.0, "snow": 0.65, "wind": 1.0, "sat": 0.95, "drift": 0.6},
	"blowing_sand": {"sun": 0.85, "sky": 1.1, "haze": 3.5, "veil": 0.0, "soft": 1.0, "wet": 0.0, "rain": 0.0, "snow": 0.0, "wind": 1.7, "sat": 0.96, "drift": 1.0},
}
## What tools/land/terrain.py calls some of them.
const ALIASES := {"sunny": "fair", "golden": "clear", "aurora": "clear", "hazy": "haze", "cloudbanks": "cloud_banks"}
const CLOUD_SPEED := 11.0 # m/s, of the shadows of clouds in a wind of strength 1
const SUN_IN_SHADE := 0.10 # of the sun's light comes through a cloud
## The eye: how fast it gets used to the dark and to the light (1/s), and how much of the way it goes.
## At 160 km/h the road is dim for the first 60 m of a tunnel and the harbour glares for the first 60 m after it.
const EYE_TO_DARK := 1.1
const EYE_TO_LIGHT := 1.8

var world: Node3D
var look: Dictionary = {}
var site: Site
var weather := "clear"
## (v8.2) How wet the ground is, 0..1 (as the global real_wet).
var wet := 0.0
## Exposure factor of the eye right now (1 in the open).
var eye := 1.0

var _q: Dictionary = {}
var _mat: ShaderMaterial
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
	_own = named(String(look.get("weather", "clear")), "clear")
	weather = named(String(site.info.get("weather", "")), _own) if site != null else _own
	_mat = ShaderMaterial.new()
	_mat.shader = NIGHT_SHADER if look.has("night") else SKY_SHADER
	_mat.set_shader_parameter("squeeze", float(look["sky"].get("squeeze", 1.0)))
	_mat.set_shader_parameter("sky_map", load("res://assets/real/sky/%s.hdr" % look["sky"]["map"]))
	if site != null and FileAccess.file_exists(site.path("air.json")):
		_tunnels = site.json("air").get("tunnels", [])
		for t: Dictionary in _tunnels:
			_add_probes(t)
		_add_mirrors(site.json("air").get("mirrors", []))
	if look.has("night"):
		_make_night()
	if look.has("air"):
		_make_haze(String(look["sky"]["map"]))
		if site != null:
			_make_veil()
	apply()


## The light and the picture, from the theme's numbers and the weather.
func apply() -> void:
	var env: Environment = world.env
	var sun: DirectionalLight3D = world.sun
	var w := _now()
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
	_sun_energy = sun_e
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
	_mat.set_shader_parameter("sun_disc", float(s.get("disc", 60.0)) * minf(1.0, float(w["sun"])))
	_mat.set_shader_parameter("energy", sky_e)
	_mat.set_shader_parameter("tint", _v3(s["tint"]))
	_mat.set_shader_parameter("neutral", float(s["neutral"]))
	var hz := (_v3(f["color"]) if _haze.is_empty() else _haze_colours(_v3(f["color"]), _v3(s["tint"]), veil)).lerp(Vector3(0.95, 1.0, 1.06), veil)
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
	_haze_one = hz
	env.fog_light_color = Color(hz.x, hz.y, hz.z).linear_to_srgb()
	env.fog_light_energy = sky_e
	env.fog_sun_scatter = float(f["scatter"]) * float(w["sun"]) if _haze.is_empty() else 0.0 # (the sky's own colours have it)
	env.fog_aerial_perspective = float(f["aerial"])
	env.fog_sky_affect = 0.0
	env.fog_height = float(f.get("height", 0.0))
	env.fog_height_density = 0.05 if weather == "mist" and not look.has("air") else 0.0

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

	wet = float(w["wet"])
	RenderingServer.global_shader_parameter_set("real_wet", wet)
	var wd: Dictionary = look.get("wind", {"to": 60.0, "strength": 0.5})
	var a := deg_to_rad(float(wd["to"]))
	_wind = Vector4(sin(a), cos(a), float(wd["strength"]) * float(w["wind"]), 0.0)
	_sky_col = sky_col * sky_e
	_set_veil(w, Vector3(lin.r, lin.g, lin.b) * sun_e, sky_e, dir)
	_make_fall(w)
	apply_quality(_q)


var _wind := Vector4(1, 0, 0.5, 0)
var _mirrors: Array[ReflectionProbe] = []
## (v8.2) the weather the theme's numbers are for
var _own := "clear"
var _sun_energy := 1.0
var _sky_col := Vector3.ONE


## The name in WEATHERS that `what` means ("blowing sand", "sunny"), `other` when there is none.
static func named(what: String, other: String) -> String:
	var k := what.replace(" ", "_")
	k = ALIASES.get(k, k)
	return k if WEATHERS.has(k) else other


## The weather's numbers for this place: factors against the weather its theme is written for, amounts as they are.
func _now() -> Dictionary:
	var w: Dictionary = WEATHERS[weather].duplicate()
	var o: Dictionary = WEATHERS[_own]
	for k: String in ["sun", "sky", "haze", "wind", "sat"]:
		w[k] = float(w[k]) / float(o[k])
	w["veil"] = maxf(0.0, float(w["veil"]) - float(o["veil"]))
	for k: String in ["mist", "bank", "drift", "shade", "leaves", "passing"]:
		w[k] = float(w.get(k, 0.0))
	if weather == _own:
		w.merge((look.get("air", {}) as Dictionary).get("own", {}), true)
	return w


## A name from WEATHERS or ALIASES. Looks only.
func set_weather(what: String) -> void:
	what = named(what, weather)
	if what != weather:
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
	var soft := maxf(float(WEATHERS[weather]["soft"]), float((look.get("night", {}) as Dictionary).get("soft", 0.0)))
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
	for f in _falls:
		(f.material_override as ShaderMaterial).set_shader_parameter("share", float(r["fall"]))
	_veil_steps = int(r.get("veil", 0))
	if _veil != null:
		_veil.visible = _veil_on and _veil_steps > 0
		var c := _haze_least if _veil.visible else _haze_one
		env.fog_light_color = Color(c.x, c.y, c.z).linear_to_srgb()
		_veil_mat.set_shader_parameter("steps", _veil_steps)
		if not _veil.visible:
			_sunny = 1.0
			sun.light_energy = _sun_energy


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
		if not _falls.is_empty():
			# how fast the camera goes: rain and snow lean with it (not over a cut)
			var v := (cam.global_position - _cam_at) / maxf(delta, 1e-4)
			_cam_at = cam.global_position
			if v.length() < 140.0:
				_cam_vel = _cam_vel.lerp(v, 1.0 - exp(-delta * 25.0))
			for f in _falls:
				f.global_position = cam.global_position
				var m := f.material_override as ShaderMaterial
				m.set_shader_parameter("inside", 1.0 if cam is ChaseCamera and (cam as ChaseCamera).in_car() else 0.0)
				m.set_shader_parameter("cam_vel", _cam_vel)
		_tick_clouds(delta, cam.global_position)
	if _lamp != null:
		# (the aurora's light swells and fades slowly, as its curtains do)
		_lamp.light_energy = _lamp_energy * (0.8 + 0.25 * sin(_clock * 0.23) + 0.15 * sin(_clock * 0.61 + 1.0))
	RenderingServer.global_shader_parameter_set("real_air", Vector4(_turn, _rain, float(WEATHERS[weather]["snow"]), eye))


## The next picture starts with the eye already used to where it is (after a cut or a restart).
func cut() -> void:
	_eye_set = false


# ---- the haze, in the colours of the sky (v8.2) ------------------------------------------

## data/haze.json of this sky: colours round the horizon (columns, the sun in the middle) for the lowest 45 degrees (rows from the
## horizon up); empty on a track with a real place, whose haze has its theme's one colour.
var _haze := PackedVector3Array()
var _haze_w := 0
var _haze_map: ImageTexture
var _haze_tint := Vector3.ONE
var _haze_least := Vector3.ONE
var _haze_one := Vector3.ONE


func _make_haze(map: String) -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HAZE))
	if not all.has(map):
		return
	var a: Array = all[map]
	var v := PackedFloat32Array(a[2])
	_haze_w = int(a[0])
	for k in v.size() / 3:
		var c := Vector3(v[k * 3], v[k * 3 + 1], v[k * 3 + 2])
		# (a little of the picture's own land has got into its lowest rows: less colour there)
		_haze.append(c.lerp(Vector3.ONE * _lum(c), 0.35))
	_haze_map = ImageTexture.create_from_image(Image.create_from_data(_haze_w, int(a[1]), false, Image.FORMAT_RGBF, _haze.to_byte_array()))


static func _lum(c: Vector3) -> float:
	return c.dot(Vector3(0.2126, 0.7152, 0.0722))


## Tells the sky what colour its haze has: the picture's own near the horizon, in the sky's `tint` and turned a little towards the
## theme's `hue`. Returns one colour for all directions, for the engine's fog: that of the darker part of the horizon, so that where there is
## no veil (quality low) nothing far away is paler than the sky. With the veil the fog has the darkest of all of them (_haze_least), and
## the veil adds what is missing to the right one in each direction: it only ever adds.
func _haze_colours(hue: Vector3, tint: Vector3, closed: float) -> Vector3:
	_haze_tint = tint * Vector3.ONE.lerp(hue / _lum(hue), 0.6) * 0.97
	_mat.set_shader_parameter("haze_own", 1.0)
	for m: ShaderMaterial in [_mat, _veil_mat]:
		if m != null:
			m.set_shader_parameter("haze_map", _haze_map)
			m.set_shader_parameter("haze_tint", _haze_tint)
			m.set_shader_parameter("haze_over", Vector4(0.95, 1.0, 1.06, closed))
	_haze_least = Vector3.INF
	for k in _haze_w * 6: # (up to 27 degrees)
		_haze_least = _haze_least.min(_haze[k])
	_haze_least = (_haze_least * _haze_tint).lerp(Vector3(0.95, 1.0, 1.06), closed)
	var by := Array(_haze.slice(0, _haze_w))
	by.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _lum(a) < _lum(b))
	return by[_haze_w * 2 / 5] * _haze_tint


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


# ---- the veil: mist, low cloud, blowing sand and snow, the shadows of clouds (v8.2) -----

var _veil: MeshInstance3D
var _veil_mat: ShaderMaterial
var _veil_on := false
var _veil_steps := 0
## where the cloud shadows have come to (m), how much of the land they take, the light left in one and where the camera is
var _clouds := Vector2.ZERO
var _shade := 0.0
var _keep := 1.0
var _in_shade := SUN_IN_SHADE
var _sunny := 1.0
var _shade_set := false
var _passing := 0.0
var _rain := 0.0
var _noise: Image


## Leaves whose edges are smoothed by their alpha are drawn among the see-through things, though they are as solid as the ground: they have
## to be there before the veil, or the far woods stand black before the pale hills behind them.
func _leaves_first() -> void:
	if world.track_node == null:
		return
	var known := {} # {Shader: does it do so?}
	for g: GeometryInstance3D in world.track_node.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array[Material] = [g.material_override]
		var mesh: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh != null else g.mesh if g is MeshInstance3D else null
		if mesh != null and g.material_override == null:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i))
				if g is MeshInstance3D:
					mats.append(g.get_surface_override_material(i))
		for m in mats:
			if m is ShaderMaterial and m.shader != null:
				if not known.has(m.shader):
					known[m.shader] = m.shader.code.contains("alpha_to_coverage")
				if known[m.shader]:
					m.render_priority = Material.RENDER_PRIORITY_MIN


func _make_veil() -> void:
	_veil_mat = ShaderMaterial.new()
	_veil_mat.shader = VEIL_SHADER
	_veil_mat.render_priority = Material.RENDER_PRIORITY_MIN + 1 # (before everything else that is see-through)
	_leaves_first.call_deferred() # (they come after the air)
	_veil_mat.set_shader_parameter("noise_map", NOISE)
	var g := Image.create_from_data(site.nx, site.nz, false, Image.FORMAT_RF, site.h.to_byte_array())
	_veil_mat.set_shader_parameter("land_map", ImageTexture.create_from_image(g))
	var size := Vector2((site.nx - 1) * site.step, (site.nz - 1) * site.step)
	_veil_mat.set_shader_parameter("land_box", Vector4(site.x0 - site.step * 0.5, site.z0 - site.step * 0.5, 1.0 / (size.x + site.step), 1.0 / (size.y + site.step)))
	_veil_mat.set_shader_parameter("mist_map", ImageTexture.create_from_image(_hollows(g, size)))
	_noise = NOISE.get_image()
	if _noise.is_compressed():
		_noise.decompress()
	var m := QuadMesh.new()
	m.size = Vector2.ONE
	_veil = MeshInstance3D.new()
	_veil.name = "Veil"
	_veil.mesh = m
	_veil.material_override = _veil_mat
	_veil.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.top_level = true
	add_child(_veil)


## On a map of about 16 m a point: R where mist gathers, 0..1: in ground that lies lower than the land round it, and over water;
## G where sand and snow blow off a crest.
func _hollows(g: Image, size: Vector2) -> Image:
	var w := maxi(8, roundi(size.x / 16.0))
	var d := maxi(8, roundi(size.y / 16.0))
	var fine: Image = g.duplicate()
	fine.resize(w, d, Image.INTERPOLATE_TRILINEAR)
	var wide: Array[PackedFloat32Array] = []
	for by: int in [9, 24]: # (the mean over about 150 and 400 m)
		var im: Image = g.duplicate()
		im.resize(maxi(3, w / by), maxi(3, d / by), Image.INTERPOLATE_TRILINEAR)
		im.resize(w, d, Image.INTERPOLATE_CUBIC)
		wide.append(im.get_data().to_float32_array())
	var h := fine.get_data().to_float32_array()
	var out := PackedByteArray()
	out.resize(w * d * 2)
	for i in w * d:
		out[i * 2] = int(smoothstep(0.15, 0.95, maxf((wide[0][i] - h[i]) / 5.0, (wide[1][i] - h[i]) / 14.0)) * 255.0)
		out[i * 2 + 1] = int(smoothstep(0.5, 4.0, h[i] - wide[0][i]) * 255.0)
	for b: Dictionary in site.info.get("water", []):
		if b.get("kind", "") == "wash":
			continue
		for p: Array in b.get("line", b.get("poly", [])):
			var x := roundi((float(p[0]) - site.x0) / size.x * w)
			var z := roundi((float(p[1]) - site.z0) / size.y * d)
			for k in range(-2, 3):
				for j in range(-2, 3):
					if x + j >= 0 and x + j < w and z + k >= 0 and z + k < d:
						var o := ((z + k) * w + x + j) * 2
						out[o] = maxi(out[o], 255 - (absi(j) + absi(k)) * 45)
	return Image.create_from_data(w, d, false, Image.FORMAT_RG8, out)


## Whether the full-screen pass over the land is drawn now.
func has_veil() -> bool:
	return _veil != null and _veil.visible


func _set_veil(w: Dictionary, sun_light: Vector3, sky_e: float, dir: Vector3) -> void:
	_rain = float(w["rain"])
	_passing = float(w["passing"])
	_shade = 0.0
	if _veil == null:
		return
	var a: Dictionary = look["air"]
	var mist := float(a.get("mist", 0.0)) * float(w["mist"])
	var bank := float(a.get("bank", 0.0)) * float(w["bank"])
	var drift := float(w["drift"])
	_shade = float(w["shade"])
	_veil_on = true
	_veil.visible = _veil_steps > 0
	_veil_mat.shader = VEIL_RAIN_SHADER if _rain > 0.0 else VEIL_SHADER
	var lo := INF
	var hi := -INF
	for y in site.track.py:
		lo = minf(lo, y)
		hi = maxf(hi, y)
	var lv := _lum(sun_light) * dir.y
	var sv := _lum(_sky_col)
	_in_shade = float(a.get("in_shade", SUN_IN_SHADE))
	_keep = (lv * _in_shade + sv) / maxf(lv + sv, 0.001)
	var env: Environment = world.env
	for kv: Array in [["sun_dir", dir], ["sun_light", sun_light], ["sky_energy", sky_e], ["mist", mist], ["mist_height", float(a.get("mist_height", 5.0))],
			["mist_all", float(a.get("mist_all", 0.0))], ["mist_tint", _v3(a.get("mist_tint", Vector3.ONE))], ["bank", bank],
			["bank_y", Vector4(lerpf(lo, hi, float(a.get("bank_at", 0.8))), float(a.get("bank_half", 20.0)), float(a.get("bank_sky", 0.5)), float(a.get("bank_wide", 1100.0)))],
			["drift", drift], ["drift_color", _v3(a.get("drift", [0.8, 0.6, 0.4]))], ["shade", _shade], ["shade_keep", _keep], ["rain", _rain],
			["fog", Vector4(env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, env.fog_density)],
			["fog_color", _haze_least * sky_e]]:
		_veil_mat.set_shader_parameter(kv[0], kv[1])
	_shade_set = false


## The clouds go on; under one the sun is weak, and a shower comes with it.
func _tick_clouds(delta: float, at: Vector3) -> void:
	if _veil == null:
		return
	_veil.visible = _veil_on and _veil_steps > 0 and world.env.fog_enabled
	if _shade <= 0.0 or not _veil.visible:
		return
	_clouds += Vector2(_wind.x, _wind.y) * CLOUD_SPEED * maxf(_wind.z, 0.3) * delta
	var s := _shade_at(at)
	if not _shade_set:
		_sunny = 1.0 - s
		_shade_set = true
	_sunny = lerpf(_sunny, 1.0 - s, 1.0 - exp(-delta * 2.5))
	world.sun.light_energy = _sun_energy * lerpf(_in_shade, 1.0, _sunny)
	_veil_mat.set_shader_parameter("here", lerpf(_keep, 1.0, _sunny))
	_veil_mat.set_shader_parameter("cloud_move", _clouds)
	if _passing > 0.0:
		_rain = float(WEATHERS[weather]["rain"]) * lerpf(1.0, smoothstep(0.85, 0.35, _sunny), _passing)
		for f in _falls:
			(f.material_override as ShaderMaterial).set_shader_parameter("amount", _rain)
			f.visible = _rain > 0.01
		_veil_mat.set_shader_parameter("rain", _rain)


## 0 in the sun .. 1 in a cloud's shadow (as cloud_shadow() of the shader).
func _shade_at(p: Vector3) -> float:
	var d: Vector3 = world.sun_dir
	var q := (Vector2(p.x, p.z) + Vector2(d.x, d.z) / maxf(d.y, 0.2) * (400.0 - p.y) - _clouds) / 1500.0
	var n := _noise_at(q) * 0.75 + _noise_at(q * 3.1 + Vector2(0.37, 0.37)) * 0.25
	return smoothstep(1.0 - _shade - 0.10, 1.0 - _shade + 0.10, n)


func _noise_at(q: Vector2) -> float:
	var n := _noise.get_width()
	var x := q.x * n - 0.5
	var y := q.y * n - 0.5
	var i := floori(x)
	var k := floori(y)
	var a := lerpf(_noise.get_pixel(posmod(i, n), posmod(k, n)).r, _noise.get_pixel(posmod(i + 1, n), posmod(k, n)).r, x - i)
	var b := lerpf(_noise.get_pixel(posmod(i, n), posmod(k + 1, n)).r, _noise.get_pixel(posmod(i + 1, n), posmod(k + 1, n)).r, x - i)
	return lerpf(a, b, y - k)


# ---- the night (v8.2) ---------------------------------------------------------------

var _lamp: DirectionalLight3D
var _lamp_energy := 0.0


func _make_night() -> void:
	var n: Dictionary = look["night"]
	var a := deg_to_rad(float(n.get("north", 180.0)))
	for k: String in ["moon", "glow", "stars", "aurora"]:
		_mat.set_shader_parameter(k, float(n.get(k, 0.0)))
	_mat.set_shader_parameter("cleared", float(n.get("cleared", 0.35)))
	_mat.set_shader_parameter("north", Vector2(sin(a), cos(a)))
	_mat.set_shader_parameter("noise_map", NOISE)
	_lamp_energy = float(n.get("lamp", 0.0))
	if _lamp_energy > 0.0:
		# (a wide sky light, no sun: no shadows, no shine)
		_lamp = DirectionalLight3D.new()
		_lamp.name = "Aurora"
		_lamp.light_color = Color(0.35, 1.0, 0.62)
		_lamp.light_energy = _lamp_energy
		_lamp.light_specular = 0.25
		_lamp.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_lamp.basis = Basis.looking_at(-Vector3(sin(a), 1.3, cos(a)).normalized())
		add_child(_lamp)


# ---- what falls: rain, snow, leaves ---------------------------------------------------

var _falls: Array[MeshInstance3D] = []
var _cam_at := Vector3.ZERO
var _cam_vel := Vector3.ZERO


## Falling drops, flakes or leaves near the camera: one mesh of thin quads each, moved and wrapped round the camera by its
## vertex shader (one draw call, no particles to simulate).
func _make_fall(w: Dictionary) -> void:
	for f in _falls:
		f.free()
	_falls.clear()
	if float(w["rain"]) > 0.0:
		_add_fall("Rain", 0, 3000 + int(4500.0 * float(w["rain"])), float(w["rain"]), Vector3(30, 16, 30))
	if float(w["snow"]) > 0.0:
		_add_fall("Snow", 1, 4200, float(w["snow"]), Vector3(26, 16, 26))
	if float(w["leaves"]) > 0.0:
		_add_fall("Leaves", 2, 260, float(w["leaves"]), Vector3(44, 14, 44))


func _add_fall(nm: String, kind: int, count: int, amount: float, box: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8 + kind
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in count:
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
	m.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	var mat := ShaderMaterial.new()
	mat.shader = FALL_SHADER
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("amount", amount)
	mat.set_shader_parameter("box", box)
	# (their light: mostly the sky's, a part of the sun's)
	var l: Vector3 = _sky_col * 1.1 + Vector3.ONE * _sun_energy * (0.16 if kind < 2 else 0.45)
	mat.set_shader_parameter("light", l)
	var f := MeshInstance3D.new()
	f.name = nm
	f.mesh = m
	f.material_override = mat
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.top_level = true
	add_child(f)
	_falls.append(f)


static func _v3(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])
