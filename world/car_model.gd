class_name CarModel
extends Node3D
## car_model.gd
## ------------------------------------------------------------------
## A detailed procedural car: the player's car, a watched AI car or a
## see-through ghost, in the shape of one of the six cars. The whole car is
## one skinned mesh (world/car_build.gd, world/car_kit.gd) drawn with one
## material (world/shaders/car.gdshader), plus its tinted glass; a
## Skeleton3D moves the parts every frame:
##   - wheels: tyre, spoked rim and brake disc spin; the hub and caliper steer
##     (front) and travel; the suspension arms stretch between body and wheel
##   - body: squats under power, dives under braking, rolls out of corners and
##     sinks and rebounds on landings, while the wheels stay on the road; the
##     wheels droop in the air; the Vortex's wing tilts up as an air brake
##   - driver: the steering wheel turns with the front wheels and the arms
##     follow it (two-bone IK), the head looks into corners and leans with the
##     lateral g, the body rocks under braking and acceleration and bumps on
##     landings, and a fist pump at the finish (celebrate())
##   - lights: tail lights glow brighter when braking; on themes with
##     "headlights" (night, dusk) the lamps burn brighter and light the road
##     (two spot lights on high, one on medium, a light pool decal on low)
## plus a soft contact shadow, tyre smoke, skid marks, wall sparks and nitro
## flames (world/car_effects.gd); on dirt and packed snow (v6.3) the tyres throw
## up dust or snow and leave marks of the surface's colour (needs the track:
## update()'s `track`, else the World's). Under a World on low quality the car uses
## its lighter mesh and no panel lines.
##
## Use:
##   var car := CarModel.new("thunder")                    # body colour from the car's look
##   var ghost := CarModel.new("racer", {ghost = true, color = Color("#8fd6ff")})
##   add_child(car)
##   # every frame: the car's state after the last physics step, the state before it,
##   # how far the frame is between them (0..1) and the frame time
##   car.update(state, prev_state, alpha, delta)
##   car.celebrate()          # the fist pump (at the finish)
##   car.reset_effects()      # after a restart / respawn (ends a celebration too)
##   ghost.set_fade(f)        # 0..1 (CarModel.ghost_fade() gives the web game's fade)
##   CarModel.profile("kestrel")  # side view polygons for small pictures
##
## A state is the sim's car object or a Dictionary with its fields (x, y, z,
## yaw, pitch, roll, steer_angle, wheel_rot, vx, vz, speed, forward_speed,
## side_speed, grounded, slip, drifting, braking, throttle, steer, boost,
## boosting, hit_wall, wall_hits, wall_impact, wall_scrape, wall_x, wall_z,
## wall_nx, wall_nz, idx); missing fields fall back as in the web game.
## Car frame: x = left, y = up, z = forward; the origin is on the road
## between the axles. A ghost makes no smoke, skid marks or sparks and has no
## lights or glass; it shows the nitro jets (and with opts.dust, v6.10, dust and snow spray). The car's meshes are on visual
## layer CAR_LAYER (the contact shadow and the headlights skip them).
## v6.11.0: opts.levels, the car's upgrade levels in the order of sim/upgrades.gd: what they add is
## drawn as one more skinned mesh with the car's material (world/car_parts.gd: a piece for each part,
## all eleven since v7.4); not on a ghost.
## v6.41.0: opts.looks, the car's cosmetics {paint, livery, glow} (sim/looks.gd, SaveData.get_looks): the
## paint as its body colour (unless opts.color), the livery drawn by the car shader over the painted
## body, and underglow: a coloured glow on the road under the car (a decal and a small light); not on a ghost.

## v8.0.0: the cars of world/car_real.gd (first the racer) come from files made in tools/real/car/ and have their own
## shaders (car_real.gdshader), a shadow mesh, working instruments (update() feeds them from the state's gear, rpm and
## boost) and rig["eye"], where the driver's eyes are; everything else is as for the other cars.
##
## `view` says which camera follows the car (ChaseCamera sets it): from "bonnet" and "cockpit" it shows its finest mesh with
## the whole inside whatever the graphics level, from "cockpit" without the driver's own head. feel() is what those cameras go by.

const Shapes = preload("res://world/car_shapes.gd")
const CarBuild = preload("res://world/car_build.gd")
const Kit = preload("res://world/car_kit.gd")
const Themes = preload("res://world/themes.gd")
const CAR_SHADER = preload("res://world/shaders/car.gdshader")
const Real = preload("res://world/car_real.gd")
const GLASS_SHADER = preload("res://world/shaders/car_glass.gdshader")
const GHOST_DEPTH = preload("res://world/shaders/ghost_depth.gdshader")
const Views = preload("res://world/car_views.gd")
const BEAM = preload("res://assets/real/tex/headlight/beam.png")

const CAR_LAYER := 2
## Steering wheel turns per radian of front wheel angle.
const WHEEL_TURN := 3.2
## Lamp glow (shader emission): headlights by day and on headlight themes; tail lights and brake lights.
const HEAD_DAY := 2.2
const HEAD_NIGHT := 4.5
const TAIL_ON := 0.75
const TAIL_BRAKE := 3.4
## How long the fist pump lasts (s).
const CELEBRATION := 3.6
## The revs at the end of the instruments' scale.
const REVS_TOP := 8200.0
## When a ghost is drawn among what is see-through (the AI's sensor rays come later: 10).
const GHOST_PRIORITY := 5
## How many upgrade meshes are kept for the next model that shows the same levels.
const UP_KEPT := 24

var car_id := "racer"
var ghost := false
## (v6.10) a ghost that throws up dust and snow on loose ground (opts.dust: the AI opponent you
## race, so its spray can reach your screen; the best-run ghost stays clean)
var throws_dust := false
## 1: the full mesh, 0: the lighter one (low quality).
var detail := 1
var skeleton: Skeleton3D
var opaque_mesh: MeshInstance3D
var glass_mesh: MeshInstance3D = null
## (v8.0) A realistic car's shadow is cast by a simpler mesh of its own (null: the body casts it).
var shadow_mesh: MeshInstance3D = null
## (v8.0) opts.rival: one of a field of cars (a lighter mesh when the car has one)
var rival := false
## (v8.0) brake dust and road dirt on a realistic car, 0..1 (-1: some on a track, hardly any elsewhere)
var dirt := -1.0
## (v6.11) the upgrades' parts (null: a stock car or a ghost) and the levels they show
var upgrade_mesh: MeshInstance3D = null
## (v6.41) the cosmetics this model shows ({paint, livery, glow}, all 0 when factory) and the underglow's
## decal and light (null when off)
var looks := {"paint": 0, "livery": 0, "glow": 0}
var glow_decal: Decal = null
var glow_light: OmniLight3D = null
var levels := PackedInt32Array()
## "chase", "bonnet" or "cockpit": from where the camera sees this car (world/car_views.gd)
var view := "chase":
	set(v):
		if v == view:
			return
		var was := _detail()
		view = v
		if _detail() != was:
			_apply_detail()
		if glass_mesh != null and Real.has(car_id):
			(glass_mesh.material_override as ShaderMaterial).set_shader_parameter("inside", 1.0 if v == "cockpit" else 0.0)
		_pose_bones()
## The car's opaque material (a ShaderMaterial; a StandardMaterial3D for a ghost) and the glass's.
var materials: Array[Material] = []
var rig: Dictionary
var wheels: Array = [] # {c: Vector3 centre at rest, r, front}
var smoke: CarEffects.TyreSmoke = null
var skids: CarEffects.SkidMarks = null
var sparks: CarEffects.Sparks = null
## dust (dirt) and snow spray from the tyres on loose ground (made the first time they are needed)
var dust: CarEffects.Spray = null
var spray: CarEffects.Spray = null
## (v8.2) stones, clods and lumps of snow off the wheels (made the first time they are needed)
var clods: CarEffects.Clods = null
var flame: CarEffects.NitroFlame
var wall := CarEffects.WallState.new()
## The pose drawn last frame (interpolated); the camera can use it.
var pose := CarEffects.Pose.new()
## Seconds since celebrate() (-1: not celebrating).
var celebration := -1.0
## The headlight nodes in use (SpotLight3D or a Decal), [] by day.
var headlights: Array[Node3D] = []

var _mat: ShaderMaterial = null
var _ghost_mat: StandardMaterial3D = null
var _world: World = null
var _theme_name := ""
var _night := 0.0
var _quality := "high"
var _forced_detail := -1
var _att := Vector2.ZERO  # pitch, roll of the wheels' frame
var _rel := Vector2.ZERO  # body pitch, roll against the wheels (squat, dive, roll)
var _rel_v := Vector2.ZERO
var _ax := 0.0            # smoothed longitudinal and lateral acceleration (m/s²)
var _ay := 0.0
var _yaw_rate := 0.0
var _last_fs := 0.0
var _last_yaw := 0.0
var _last_y := 0.0
var _vy := 0.0
var _air_vy := 0.0
var _was_grounded := true
var _heave := 0.0
var _heave_v := 0.0
var _bob := 0.0
var _bob_v := 0.0
var _droop := 0.0
var _flap := 0.0
var _spin_angle := 0.0
var _steer_vis := 0.0
var _brake_glow := TAIL_ON
var _head_glow := HEAD_DAY
var _set_glow := Vector2(-1, -1)
var _smoke_acc := 0.0
var _dust_acc := 0.0
var _spray_acc := 0.0
var _spray_wheel := 0
## the track whose surfaces coloured the spray and the tyre marks (_surface_colours)
var _fx_track: BuiltTrack = null
var _spray_col: Dictionary = {"dust": Color(0.62, 0.5, 0.37), "snow": Color(0.95, 0.97, 1.0)}
## (v8.2) the colours of a place's loose ground by surface (themes.gd real.loose; empty: the surfaces' own), and what flies
var _place_col: Dictionary = {}
var _clod_acc := 0.0
var _air_time := 0.0
## how dirty the car has got since it was built, 0..1, and in what colour
var _soiled := 0.0
var _soil := Color(0.115, 0.098, 0.082)
var _soil_shown := -1.0
var _first := true
var _fade := 1.0
var _fist_side := 0
var _heat := 0.0        # (v8.0) the brake discs, 0..1
var _shown: Array = []  # what the instruments show
var _feel := Views.Feel.new()
var _rest_upper: Array[Basis] = []  # inverse rest frames of the arm segments
var _rest_fore: Array[Basis] = []
var _paint := Color()

static var _mesh_cache: Dictionary = {}
static var _up_cache: Dictionary = {} # (upgrade_meshes)
static var _skin: Skin = null


## car_id: one of Cars.ids() (unknown: racer).
## opts: ghost (bool), color (Color or "#rrggbb": body colour, or the ghost's colour),
## detail (0 or 1: a fixed mesh whatever the quality), dust (bool, a ghost: throws_dust).
func _init(p_car_id := "racer", opts := {}) -> void:
	car_id = p_car_id if Shapes.shapes().has(p_car_id) else "racer"
	ghost = opts.get("ghost", false)
	throws_dust = ghost and bool(opts.get("dust", false))
	rival = bool(opts.get("rival", false))
	_forced_detail = int(opts.get("detail", -1))
	detail = _forced_detail if _forced_detail >= 0 else 1
	var look: Dictionary = Cars.get_car(car_id).get("look", {})
	_paint = Color(opts["color"]) if opts.has("color") else Color(str(look.get("color", "#d7263d")))
	if not ghost and opts.get("looks") is Dictionary:
		for k: String in looks:
			var r: Array = Looks.KEYS[k]
			looks[k] = clampi(int(opts.looks.get(k, 0)), int(r[0]), int(r[1]))
		if int(looks.paint) > 0 and not opts.has("color"):
			_paint = Looks.paint_color(car_id, int(looks.paint))
	name = "GhostCar" if ghost else "Car"
	var shape := Shapes.shape_of(car_id)
	rig = CarBuild.rig(car_id)
	for w: Dictionary in rig["wheels"]:
		wheels.append({"c": w["c"], "r": w["r"], "front": w["front"]})
	_fist_side = 0 if float(rig["hip"].x) >= 0.0 else 1
	for side in 2:
		var sh: Vector3 = rig["shoulders"][side]
		var el: Vector3 = rig["elbows"][side]
		var hd: Vector3 = rig["hands"][side]
		_rest_upper.append(_seg_basis(el - sh, (el - sh).cross(hd - sh), rig["poles"][side]).inverse())
		_rest_fore.append(_seg_basis(hd - el, (el - sh).cross(hd - sh), rig["poles"][side]).inverse())

	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	for b: String in Kit.BONE_NAMES:
		skeleton.add_bone(b)
	add_child(skeleton)
	opaque_mesh = MeshInstance3D.new()
	opaque_mesh.name = "Body"
	_setup_mesh(opaque_mesh)
	skeleton.add_child(opaque_mesh)

	if ghost:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(_paint, 0.4)
		gm.emission_enabled = true
		gm.emission = _paint
		gm.emission_energy_multiplier = 0.45
		gm.roughness = 0.35
		gm.metallic = 0.1
		# only the front-most surface: first the ghost's depth alone, then the colour where that depth is (no seats and
		# wheels through the body). Both after everything else that is see-through: the depth would cut holes in it.
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		gm.render_priority = GHOST_PRIORITY + 1
		_ghost_mat = gm
		materials.append(gm)
		var first := ShaderMaterial.new()
		first.shader = GHOST_DEPTH
		first.render_priority = GHOST_PRIORITY
		first.next_pass = gm
		opaque_mesh.material_override = first
		opaque_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var accent := Color(str(look.get("accent", "#1b1b1e")))
		# stripe: the accent colour, or (the racer) white on dark paint, near-black on light paint
		var lin := _paint.srgb_to_linear()
		var lum := (maxf(lin.r, maxf(lin.g, lin.b)) + minf(lin.r, minf(lin.g, lin.b))) / 2.0
		var stripe: Color = accent if shape["stripeAccent"] else Themes.col(0x1b1d22 if lum > 0.62 else 0xf4f4f2)
		if Real.has(car_id):
			_mat = Real.material(car_id)
		else:
			_mat = ShaderMaterial.new()
			_mat.shader = CAR_SHADER
		_mat.set_shader_parameter("paint", _paint)
		_mat.set_shader_parameter("accent", accent)
		_mat.set_shader_parameter("stripe", stripe)
		_mat.set_shader_parameter("livery", int(looks.livery)) # (v6.41)
		_mat.set_shader_parameter("body_box", CarBuild.body_box(car_id))
		_mat.set_shader_parameter("trim", Looks.trim(_paint))
		var sa := PackedVector4Array()
		var sb := PackedVector4Array()
		for m: Array in rig["seams"]:
			if sa.size() >= 12:
				break
			sa.append(Vector4(m[0], m[1], m[2], m[3]))
			sb.append(Vector4(m[4], m[5], 1.0, 0.0))
		_mat.set_shader_parameter("seam_count", sa.size())
		sa.resize(12)
		sb.resize(12)
		_mat.set_shader_parameter("seam_a", sa)
		_mat.set_shader_parameter("seam_b", sb)
		materials.append(_mat)
		opaque_mesh.material_override = _mat
		opaque_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if Real.has(car_id):
			opaque_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not rival:
				opaque_mesh.lod_bias = 3.0 # (the car the camera follows: the finer levels stay longer)
			shadow_mesh = MeshInstance3D.new()
			shadow_mesh.name = "Shadow"
			_setup_mesh(shadow_mesh)
			shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			skeleton.add_child(shadow_mesh)
		var gmat := Real.glass_material() if Real.has(car_id) else ShaderMaterial.new()
		if not Real.has(car_id):
			gmat.shader = GLASS_SHADER
		materials.append(gmat)
		glass_mesh = MeshInstance3D.new()
		glass_mesh.name = "Glass"
		_setup_mesh(glass_mesh)
		glass_mesh.material_override = gmat
		glass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skeleton.add_child(glass_mesh)
		levels = Upgrades.clean(opts.get("levels"))
		if not Upgrades.is_stock(levels):
			upgrade_mesh = MeshInstance3D.new()
			upgrade_mesh.name = "Upgrades"
			_setup_mesh(upgrade_mesh)
			upgrade_mesh.material_override = _mat
			upgrade_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			skeleton.add_child(upgrade_mesh)
	_apply_detail()

	if not ghost:
		# soft contact shadow under the car, projected on whatever is below (curbs, banking)
		var blob := Decal.new()
		blob.name = "ContactShadow"
		var bt := _blob(car_id, rig)
		blob.texture_albedo = bt[0]
		blob.texture_orm = _blob_dull()
		blob.size = Vector3(bt[1].x, 2.0, bt[1].y)
		blob.position = Vector3(0, 0.5, bt[2])
		blob.cull_mask = 0xFFFFF & ~CAR_LAYER
		blob.upper_fade = 0.2
		blob.lower_fade = 0.3
		blob.distance_fade_enabled = true
		blob.distance_fade_begin = 120.0
		blob.distance_fade_length = 40.0
		add_child(blob)
		if int(looks.glow) > 0:
			_add_underglow(shape, Looks.glow_color(int(looks.glow)))
		smoke = CarEffects.TyreSmoke.new(64)
		skids = CarEffects.SkidMarks.new(240)
		sparks = CarEffects.Sparks.new(160)
		for n in [smoke.node, skids.node, sparks.node]:
			add_child(n)

	flame = CarEffects.NitroFlame.new(rig["nozzles"], not ghost)
	add_child(flame.jets)
	if flame.glow != null:
		add_child(flame.glow)
	_pose_bones()


func _setup_mesh(mi: MeshInstance3D) -> void:
	mi.layers = CAR_LAYER
	mi.skeleton = NodePath("..")
	mi.skin = _shared_skin()


## Every bone's bind is the identity: a bone's pose is the transform of the car-frame vertices it carries.
static func _shared_skin() -> Skin:
	if _skin == null:
		_skin = Skin.new()
		for i in Kit.BONE_COUNT:
			_skin.add_bind(i, Transform3D.IDENTITY)
	return _skin


## The meshes of car `id` at `d` (0 light, 1 full, 2 for a realistic car's rivals and ghosts), built once and shared by
## every model of that car.
static func meshes(id: String, d: int) -> Dictionary:
	var key := "%s:%d" % [id, d]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	if Real.has(id):
		var m := Real.mesh(id, ["low", "opaque", "mid"][d])
		var g := Real.mesh(id, "low_glass" if d == 0 else "glass")
		var b := m.get_aabb().grow(0.12)
		b.size.y += 0.45
		_mesh_cache[key] = {"opaque": m, "glass": g, "shadow": Real.mesh(id, "shadow"), "aabb": b, "triangles": Real.triangles(m) + Real.triangles(g)}
		return _mesh_cache[key]
	var car := CarBuild.build(id, d)
	var opaque: ArrayMesh = car["opaque"].to_mesh(true)
	var glass: ArrayMesh = car["glass"].to_mesh(true)
	# the bones move parts a little (steering, suspension, a raised fist): a roomier box for culling
	var box := opaque.get_aabb().grow(0.12)
	box = box.merge(AABB(box.position, Vector3(box.size.x, box.size.y + 0.45, box.size.z)))
	var out := {"opaque": opaque, "glass": glass, "aabb": box, "triangles": car["opaque"].triangles() + car["glass"].triangles()}
	_mesh_cache[key] = out
	return out


## Which of meshes() this model shows: its detail, or (a rival or a ghost of a realistic car) the one in between.
func _level() -> int:
	return 2 if _detail() > 0 and (rival or ghost) and Real.has(car_id) else _detail()


## The detail drawn: the camera in or on the car sees all of it, at low graphics too.
func _detail() -> int:
	return 1 if view != "chase" else detail


func _apply_detail() -> void:
	var m := meshes(car_id, _level())
	if shadow_mesh != null:
		shadow_mesh.mesh = m["shadow"]
		shadow_mesh.custom_aabb = m["aabb"]
	opaque_mesh.mesh = m["opaque"]
	opaque_mesh.custom_aabb = m["aabb"]
	if glass_mesh != null:
		glass_mesh.mesh = m["glass"]
		glass_mesh.custom_aabb = m["aabb"]
		glass_mesh.visible = (m["glass"] as ArrayMesh).get_surface_count() > 0
	if upgrade_mesh != null:
		var u := upgrade_meshes(car_id, levels, _detail())
		upgrade_mesh.mesh = u["mesh"]
		upgrade_mesh.custom_aabb = (m["aabb"] as AABB).merge(u["aabb"])
	if _mat != null:
		_mat.set_shader_parameter("seam_strength", 1.0 if _detail() > 0 else 0.0)


## Triangles drawn per pass (opaque + glass, and the upgrades' parts).
func triangles() -> int:
	return int(meshes(car_id, _level())["triangles"]) + (int(upgrade_meshes(car_id, levels, _detail())["triangles"]) if upgrade_mesh != null else 0)


## (v6.11) The mesh of the upgrades' parts of car `id` at `levels` and `d`: {mesh, triangles, aabb}. The last
## UP_KEPT are kept (v7.4: every level bought is another mesh; the pieces they are put together from stay).
static func upgrade_meshes(id: String, lv: PackedInt32Array, d: int) -> Dictionary:
	var key := "%s:%s:%d" % [id, Upgrades.code(lv), d]
	if _up_cache.has(key):
		return _up_cache[key]
	var kit: Kit = CarBuild.upgrades(id, lv, d)
	var mesh := kit.to_mesh(true)
	# (as for the car's own box: room for what the bones move)
	var out := {"mesh": mesh, "triangles": kit.triangles(), "aabb": mesh.get_aabb().grow(0.12)}
	if _up_cache.size() >= UP_KEPT:
		_up_cache.erase(_up_cache.keys()[0])
	_up_cache[key] = out
	return out


## (v6.41) Underglow in colour `col`: a glowing decal on whatever is under the car (a little wider and
## longer than the car, so it shows round it) and a small light under the floor; neither touches the car.
func _add_underglow(shape: Dictionary, col: Color) -> void:
	glow_decal = Decal.new()
	glow_decal.name = "Underglow"
	glow_decal.texture_albedo = _glow_texture(false)
	glow_decal.texture_emission = _glow_texture(true) # (the emission isn't masked by the albedo's alpha: its own falloff)
	glow_decal.modulate = col
	glow_decal.emission_energy = 1.2
	glow_decal.albedo_mix = 0.35
	glow_decal.size = Vector3(4.2 * shape["width"] * (shape["track"] if not shape["fenders"] else 1.0), 1.4, 7.2 * (shape["front"] + shape["rear"]) / 2.0)
	glow_decal.position = Vector3(0, 0.45, 0)
	glow_decal.cull_mask = 0xFFFFF & ~CAR_LAYER
	glow_decal.upper_fade = 0.3
	glow_decal.lower_fade = 0.3
	glow_decal.sorting_offset = 1.0 # (over the contact shadow)
	glow_decal.distance_fade_enabled = true
	glow_decal.distance_fade_begin = 140.0
	glow_decal.distance_fade_length = 40.0
	add_child(glow_decal)
	glow_light = OmniLight3D.new()
	glow_light.name = "UnderglowLight"
	glow_light.light_color = col
	glow_light.light_energy = 1.6
	glow_light.omni_range = 3.2
	glow_light.position = Vector3(0, 0.22, 0)
	glow_light.shadow_enabled = false
	glow_light.light_cull_mask = 0xFFFFF & ~CAR_LAYER
	glow_light.distance_fade_enabled = true
	glow_light.distance_fade_begin = 80.0
	glow_light.distance_fade_length = 30.0
	add_child(glow_light)


static var _glow_tex := {}


## The underglow's shape: full under the car, fading out round it from a rounded rectangle its size; as
## alpha (the albedo's), or (`emission`) as the brightness on black.
static func _glow_texture(emission: bool) -> ImageTexture:
	if _glow_tex.has(emission):
		return _glow_tex[emission]
	var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 64:
			# how far outside a rounded rectangle about the car's size (0 at its edge, 1 at the image's edge)
			var ox := maxf((absf(x - 31.5) / 32.0 - 0.5) / 0.5, 0.0)
			var oy := maxf((absf(y - 47.5) / 48.0 - 0.64) / 0.36, 0.0)
			var d := minf(sqrt(ox * ox + oy * oy), 1.0)
			var a := pow(1.0 - d, 2.4)
			img.set_pixel(x, y, Color(a, a, a, 1.0) if emission else Color(1, 1, 1, a))
	img.generate_mipmaps()
	_glow_tex[emission] = ImageTexture.create_from_image(img)
	return _glow_tex[emission]


const BLOB_RIM := 0.5 ## m the contact shadow reaches beyond the car
static var _blob_tex: Dictionary = {}
static var _blob_orm: ImageTexture = null


## The shade of car `id` on the ground right below it (v8.2: its own outline): nearly black under the floor, blacker still where the tyres
## stand, soft for half a metre round it. [texture, size in m (x, z), its middle's z in the car's frame].
static func _blob(id: String, p_rig: Dictionary) -> Array:
	if _blob_tex.has(id):
		return _blob_tex[id]
	var hw := 0.0
	for w: Dictionary in p_rig["wheels"]:
		hw = maxf(hw, absf((w["c"] as Vector3).x) + 0.12)
	var bb := CarBuild.body_box(id)
	var zc := (bb.x + bb.y) * 0.5
	var hl := (bb.y - bb.x) * 0.5
	var size := Vector2(hw + BLOB_RIM, hl + BLOB_RIM) * 2.0
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 64:
			var p := Vector2((x + 0.5) / 64.0 - 0.5, (y + 0.5) / 128.0 - 0.5) * size
			var q := (p.abs() - Vector2(hw - 0.45, hl - 0.55)).max(Vector2.ZERO)
			var d := q.length() - 0.30 # (m outside the body's rounded outline, drawn in a little)
			var a := 0.90 * exp(-pow(maxf(d, 0.0) / 0.26, 1.3))
			for w: Dictionary in p_rig["wheels"]:
				var c: Vector3 = w["c"]
				var e := ((p - Vector2(c.x, c.z - zc)).abs() - Vector2(0.13, 0.14)).max(Vector2.ZERO).length()
				a = 1.0 - (1.0 - a) * (1.0 - 0.95 * exp(-e / 0.07))
			var rim := minf(1.0, minf(size.x * 0.5 - absf(p.x), size.y * 0.5 - absf(p.y)) / 0.15)
			img.set_pixel(x, y, Color(0, 0, 0, a * rim))
	img.generate_mipmaps()
	_blob_tex[id] = [ImageTexture.create_from_image(img), size, zc]
	return _blob_tex[id]


## No light from the sky there and no mirrored sky either (occlusion 0, rough).
static func _blob_dull() -> ImageTexture:
	if _blob_orm == null:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.0, 0.95, 0.0))
		_blob_orm = ImageTexture.create_from_image(img)
	return _blob_orm


static var _pool_tex: ImageTexture = null


## The low-quality headlight pool: a soft warm wedge, bright near the car (bottom of the image).
static func _pool_texture() -> ImageTexture:
	if _pool_tex != null:
		return _pool_tex
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		var along := y / 127.0 # 0 at the car end, 1 far ahead (a decal maps the image top to -z)
		for x in 64:
			var half := lerpf(0.18, 1.0, sqrt(along))
			var across := absf(x - 31.5) / 32.0 / half
			var a := (1.0 - smoothstep(0.35, 1.0, across)) * smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.35, 1.0, along)) * (1.0 - 0.5 * along)
			# emission ignores the alpha: the fade is in the colour (black outside the beam)
			img.set_pixel(x, y, Color(a, a * 0.9, a * 0.72, 1.0))
	img.generate_mipmaps()
	_pool_tex = ImageTexture.create_from_image(img)
	return _pool_tex


# ---- the world: theme and quality ------------------------------------------------

func _enter_tree() -> void:
	var p := get_parent()
	while p != null and not (p is World):
		p = p.get_parent()
	var n := p as World
	if n != _world:
		if _world != null and _world.quality_changed.is_connected(_on_quality):
			_world.quality_changed.disconnect(_on_quality)
		_world = n
		if _world != null:
			_world.quality_changed.connect(_on_quality)
	_sync_world(true)


func _exit_tree() -> void:
	if _world != null and _world.quality_changed.is_connected(_on_quality):
		_world.quality_changed.disconnect(_on_quality)
	_world = null


func _on_quality(_level: String) -> void:
	_sync_world(true)


## Follow the World's theme (headlights) and quality (mesh detail, headlight kind).
func _sync_world(force := false) -> void:
	var tn: String = _world.theme_name if _world != null else ""
	var q: String = _world.quality if _world != null else "high"
	if not force and tn == _theme_name and q == _quality:
		return
	_theme_name = tn
	_quality = q
	_night = float(Themes.get_theme(tn).get("headlights", 0.0)) if tn != "" else 0.0
	var d := _forced_detail if _forced_detail >= 0 else (0 if q == "low" else 1)
	if d != detail:
		detail = d
		_apply_detail()
	_soil_shown = -1.0
	if _mat != null and Real.has(car_id):
		_mat.set_shader_parameter("dirt", dirt if dirt >= 0.0 else (0.45 if _world != null else 0.06))
	_build_headlights()


func _build_headlights() -> void:
	for n in headlights:
		n.queue_free()
	headlights.clear()
	if ghost or _night <= 0.0:
		return
	var lamps: Array = _lamp_points()
	if _quality == "low":
		# no light: a glowing pool on the road ahead (one decal)
		var d := Decal.new()
		d.name = "HeadlightPool"
		d.texture_emission = _pool_texture()
		d.emission_energy = 0.3 * _night
		d.modulate = Color(1.0, 0.92, 0.78)
		d.size = Vector3(11.0, 3.0, 36.0)
		d.position = Vector3(0, 0.6, 19.5)
		d.cull_mask = 0xFFFFF & ~CAR_LAYER
		add_child(d)
		headlights.append(d)
		return
	var pts: Array = lamps if _quality == "high" else [(lamps[0] + lamps[1]) * 0.5]
	for p: Vector3 in pts:
		var l := SpotLight3D.new()
		l.name = "Headlight"
		l.position = p
		# aim ahead and a little down: the beam reaches the road ~12 m out
		l.rotation = Vector3(0, PI, 0) # a light shines down its -z: turn it to face +z
		l.rotate_object_local(Vector3.RIGHT, -0.035)
		l.light_color = Color(1.0, 0.93, 0.8)
		l.light_energy = (12.0 if pts.size() == 2 else 20.0) * _night
		l.spot_range = 80.0
		l.spot_angle = 22.0
		l.spot_angle_attenuation = 1.2
		l.spot_attenuation = 0.5
		if _world != null and _world.air != null:
			# (v8.2) a beam as a lamp throws it, far down the road and fading to the sides, no cone cut out of the dark
			l.light_projector = BEAM
			l.spot_angle = 44.0
			l.spot_angle_attenuation = 6.0
			l.light_energy *= 20.0
			l.spot_range = 130.0
			l.rotate_y(0.04 * signf(p.x))
		l.shadow_enabled = l.light_projector != null # (the engine only throws a picture with a light that has a shadow map ...
		l.shadow_caster_mask = 0                     # ... which stays empty: nothing is drawn into it)
		l.light_cull_mask = 0xFFFFF & ~CAR_LAYER
		l.light_specular = 0.3
		add_child(l)
		headlights.append(l)


## Where the headlights shine from (car frame): the outermost lamps at the nose.
func _lamp_points() -> Array:
	if rig.has("lamps"):
		return (rig["lamps"] as Array).map(func(q: Vector3) -> Vector3: return q + Vector3(0, 0, 0.12))
	var s := Shapes.shape_of(car_id)
	var x := 0.79
	var y := 0.49
	var z := 2.31
	if s["lights"] == "strip":
		x = 0.66
		y = 0.47
	elif s["lights"] == "buggy":
		x = 0.3
		y = 0.42
		z = 2.4
	elif s["lights"] == "nose":
		x = 0.22
		y = 0.3
		z = 2.4
	elif s["lights"] == "square":
		x = 0.54
		y = 0.66
		z = 2.42
	var a := Shapes.warp_point(s, x, y, z)
	return [a + Vector3(0, 0, 0.12), Vector3(-a.x, a.y, a.z + 0.12)]


# ---- per frame ----------------------------------------------------------------

## Draw the car between the previous physics step (prev_state, may be null) and the
## last one (state): alpha 0..1 is how far the frame is between them; dt the frame time.
## `track` (BuiltTrack, optional; else the World's) gives the road's tilt when the state has no
## pitch / roll, and the surface under the car (dust, snow, the marks' colour).
func update(state: Variant, prev_state: Variant = null, alpha := 1.0, dt := 1.0 / 60.0, track: BuiltTrack = null) -> void:
	dt = clampf(dt, 1e-4, 0.1)
	if _world != null:
		_sync_world()
	var car := pose.read(state, prev_state, alpha)
	# a jump of several metres means restart / respawn: snap, start new skid strips
	if not _first and (car.x - position.x) * (car.x - position.x) + (car.z - position.z) * (car.z - position.z) > 64.0:
		_first = true
		if skids != null:
			skids.lift(0)
			skids.lift(1)
	_dynamics(car, dt)

	# attitude: pitch / roll from the state when present (less the body's own squat and roll,
	# which the body bone shows), else follow the road (v1)
	var tilt := _att
	if car.has_att:
		tilt = Vector2(car.pitch, car.roll) - _rel
	elif car.grounded and track != null and car.idx >= 0:
		tilt = _road_tilt(car, track)
	var k := 1.0 if _first else 1.0 - exp(-dt * (30.0 if car.has_att else 14.0 if car.grounded else 2.0))
	_att += (tilt - _att) * k
	position = Vector3(car.x, car.y, car.z)
	rotation = Vector3(-_att.x, car.yaw, _att.y)

	# wheels
	var steer := car.steer_angle if car.has_steer_angle else car.steer * 0.42
	_steer_vis += (steer - _steer_vis) * (1.0 if _first else 1.0 - exp(-dt * 20.0))
	if car.has_wheel_rot:
		_spin_angle = car.wheel_rot
	else:
		_spin_angle = fmod(_spin_angle + car.forward_speed / 0.39 * dt, TAU)

	# lights
	var braking := car.braking if car.has_braking else (car.throttle < -0.05 and car.forward_speed > 0.5)
	_brake_glow += ((TAIL_BRAKE if braking else TAIL_ON) - _brake_glow) * (1.0 if _first else 1.0 - exp(-dt * 25.0))
	_head_glow = lerpf(HEAD_DAY, HEAD_NIGHT, clampf(_night, 0.0, 1.0))
	if _mat != null and (absf(_brake_glow - _set_glow.x) > 0.01 or absf(_head_glow - _set_glow.y) > 0.01):
		_set_glow = Vector2(_brake_glow, _head_glow)
		_mat.set_shader_parameter("tail_glow", _brake_glow)
		_mat.set_shader_parameter("head_glow", _head_glow)

	if _mat != null and Real.has(car_id) and not rival:
		_displays(state, car, braking, dt)

	# the active wing tilts up as an air brake when braking hard at speed
	var flap_to := 0.62 if braking and car.forward_speed > 20.0 else 0.0
	_flap += (flap_to - _flap) * (1.0 if _first else 1.0 - exp(-dt * 7.0))
	if celebration >= 0.0:
		celebration += dt
		if celebration > CELEBRATION:
			celebration = -1.0
	_pose_bones()

	var xf := global_transform if is_inside_tree() else transform

	if _mat != null:
		_get_dirty(car, track if track != null else (_world.track if _world != null else null), dt)

	# tyre smoke and skid marks from the rear wheels; on dirt and snow (v6.3) the marks take the
	# surface's colour, faint tracks stay behind even without a slide, and the tyres throw up
	# dust or snow instead of smoke
	if smoke != null:
		var slip := car.slip if car.has_slip else (0.75 if car.drifting else clampf((absf(car.side_speed) - 4.0) / 6.0, 0.0, 1.0))
		var sliding := car.grounded and slip > 0.3 and car.speed > 4.0
		var ground := ground_at(car, track if track != null else (_world.track if _world != null else null))
		var loose := ground.x + ground.y
		var rolling := car.grounded and loose > 0.4 and car.speed > 4.0
		var tint := Vector2(ground.z, ground.w)
		var sx := cos(car.yaw)
		var sz := -sin(car.yaw) # left vector
		for wi in 2:
			var c: Vector3 = wheels[2 + wi]["c"]
			var p: Vector3 = xf * Vector3(c.x, 0.03, c.z)
			if sliding:
				skids.add(wi, p, sx, sz, minf(0.75, 0.25 + slip * 0.6), tint)
				_smoke_acc += dt * 18.0 * slip * (1.0 - minf(1.0, loose))
				while _smoke_acc >= 1.0:
					_smoke_acc -= 1.0
					smoke.emit(p.x, p.y, p.z, car.vx, car.vz, slip)
			elif rolling:
				skids.add(wi, p, sx, sz, 0.3 * minf(1.0, loose), tint, 1.5)
			else:
				skids.lift(wi)
		smoke.update(dt)
		_loose_spray(car, ground, slip, xf, dt, track if track != null else (_world.track if _world != null else null))
	elif throws_dust:
		# (v6.10) an AI opponent's ghost throws up dust and snow too (no smoke or marks)
		var slip := car.slip if car.has_slip else (0.75 if car.drifting else clampf((absf(car.side_speed) - 4.0) / 6.0, 0.0, 1.0))
		var tr2: BuiltTrack = track if track != null else (_world.track if _world != null else null)
		_loose_spray(car, ground_at(car, tr2), slip, xf, dt, tr2)

	# sparks where the car hits or scrapes a wall (ghosts have none)
	if sparks != null:
		if _first:
			wall.ready = false
		var steps := CarEffects.wall_events(wall, car)
		if steps > 0:
			CarEffects.emit_sparks(sparks, wall, steps, car, car.x, car.y, car.z, car.yaw, sparks.max)
		sparks.update(dt)

	# nitro flames while boosting (a ghost shows them too)
	flame.update(car, dt, xf)
	_first = false


## (v8.0) A realistic car's instruments (speed, gear, revs, boost) and its glowing brake discs.
func _displays(state: Variant, car: CarEffects.Pose, braking: bool, dt: float) -> void:
	_heat = clampf(_heat + dt * ((car.forward_speed / 55.0) if braking and car.forward_speed > 8.0 else -0.35), 0.0, 1.0)
	var gear: Variant = state.get("gear")
	var rpm: Variant = state.get("rpm")
	var boost: Variant = state.get("boost")
	var now := [roundf(absf(car.forward_speed) * 3.6), -1.0 if car.forward_speed < -0.5 else float(gear) if gear != null else 1.0 + floorf(car.forward_speed / 12.0),
		snappedf(clampf((float(rpm) if rpm != null else 1000.0 + fmod(car.forward_speed, 12.0) * 500.0) / REVS_TOP, 0.0, 1.0), 0.01),
		snappedf(clampf(float(boost), 0.0, 1.0), 0.02) if boost != null else 0.0, snappedf(_heat, 0.02)]
	for i in now.size():
		if _shown.is_empty() or now[i] != _shown[i]:
			_mat.set_shader_parameter(["show_speed", "show_gear", "show_revs", "show_boost", "brake_heat"][i], now[i])
	_shown = now


## What the body and the driver feel: smoothed accelerations, landings, the springs.
func _dynamics(car: CarEffects.Pose, dt: float) -> void:
	if _first:
		_ax = 0.0
		_ay = 0.0
		_yaw_rate = 0.0
		_rel = Vector2.ZERO
		_rel_v = Vector2.ZERO
		_heave = 0.0
		_heave_v = 0.0
		_bob = 0.0
		_bob_v = 0.0
		_vy = 0.0
		_droop = 0.0 if car.grounded else 1.0
		_was_grounded = car.grounded
	else:
		var f := 1.0 - exp(-dt * 8.0)
		_yaw_rate += (angle_difference(_last_yaw, car.yaw) / dt - _yaw_rate) * f
		_ax += (clampf((car.forward_speed - _last_fs) / dt, -25.0, 25.0) - _ax) * f
		_ay += (clampf(car.forward_speed * _yaw_rate, -25.0, 25.0) - _ay) * f
		_vy += ((car.y - _last_y) / dt - _vy) * (1.0 - exp(-dt * 20.0))
	_last_fs = car.forward_speed
	_last_yaw = car.yaw
	_last_y = car.y
	if not car.grounded:
		_air_vy = _vy
	elif not _was_grounded:
		# landing: the body sinks onto the suspension and the driver into the seat
		var impact := clampf(-_air_vy, 0.0, 30.0)
		_heave_v -= minf(1.2, 0.1 * impact)
		_bob_v -= minf(0.9, 0.05 * impact)
	_was_grounded = car.grounded
	# squat / dive and roll against the wheels (the sim's own attitude coefficients)
	var target := Vector2(0.0032 * _ax, 0.0035 * _ay) if car.grounded else Vector2.ZERO
	target = target.clamp(Vector2(-0.07, -0.08), Vector2(0.07, 0.08))
	var n := int(ceil(dt / 0.02))
	var h := dt / n
	for _i in n:
		_rel_v += ((target - _rel) * 140.0 - _rel_v * 16.0) * h
		_rel += _rel_v * h
		_heave_v += (-_heave * 220.0 - _heave_v * 9.0) * h
		_heave = clampf(_heave + _heave_v * h, -0.11, 0.06)
		_bob_v += (-_bob * 90.0 - _bob_v * 6.0) * h
		_bob = clampf(_bob + _bob_v * h, -0.07, 0.05)
	_droop += ((0.0 if car.grounded else 1.0) - _droop) * (1.0 - exp(-dt * (25.0 if car.grounded else 6.0)))


## Start the fist pump (the finish).
func celebrate() -> void:
	celebration = 0.0


## A transform rotating by `b` about point `p`.
static func _about(b: Basis, p: Vector3) -> Transform3D:
	return Transform3D(b, p - b * p)


## An orthonormal frame with x along `d` and z along the arm's bend normal `n` (`pole` x d when n is ~0).
static func _seg_basis(d: Vector3, n: Vector3, pole: Vector3) -> Basis:
	var x := d.normalized()
	var z := n - x * n.dot(x)
	if z.length_squared() < 1e-8:
		z = x.cross(pole)
	z = z.normalized()
	return Basis(x, z.cross(x), z)


## Every bone for the current state.
func _pose_bones() -> void:
	var wheels_r: Array = rig["wheels"]
	# body: rel pitch / roll about a point between the axles at hub height, heave
	var pivot := Vector3(0, (float(wheels_r[0]["r"]) + float(wheels_r[2]["r"])) * 0.5, 0)
	var body := _about(Basis.from_euler(Vector3(-_rel.x, 0.0, _rel.y)), pivot)
	body.origin.y += _heave
	skeleton.set_bone_pose(Kit.BODY, body)
	# wheels: travel (droop in the air), steer (front), spin
	var spin := Basis(Vector3.RIGHT, _spin_angle)
	for i in 4:
		var w: Dictionary = wheels_r[i]
		var c: Vector3 = w["c"]
		var up := Transform3D(Basis.IDENTITY, Vector3(0, -0.07 * _droop, 0))
		if w["front"]:
			up = up * _about(Basis(Vector3.UP, _steer_vis), c)
		skeleton.set_bone_pose(Kit.UPRIGHT0 + i, up)
		skeleton.set_bone_pose(Kit.SPIN0 + i, up * _about(spin, c))
	# the steering wheel
	var wc: Vector3 = rig["wheel_c"]
	var wb: Basis = rig["wheel_basis"]
	var turn := clampf(-_steer_vis * WHEEL_TURN, -1.9, 1.9)
	var steering := body * _about(Basis(wb.z, turn), wc)
	skeleton.set_bone_pose(Kit.STEERING, steering)
	# the active wing (the cars without one keep the bone on the body)
	var flap: Vector3 = rig["flap"]
	skeleton.set_bone_pose(Kit.FLAP, body * _about(Basis(Vector3.RIGHT, _flap), flap) if flap != Vector3.ZERO else body)
	_pose_driver(body, steering)


func _pose_driver(body: Transform3D, steering: Transform3D) -> void:
	var hip: Vector3 = rig["hip"]
	var u: Vector3 = rig["u"]
	# celebration: 0..1 how far the fist is up, and the pump
	var raise := 0.0
	var pump := 0.0
	if celebration >= 0.0:
		raise = smoothstep(0.0, 0.35, celebration) * (1.0 - smoothstep(CELEBRATION - 0.6, CELEBRATION, celebration))
		pump = sin(maxf(0.0, celebration - 0.3) * TAU * 2.1)
	# torso: leans out of corners, forward under braking, back under power, bumps on landings
	var t_roll := clampf(0.01 * _ay, -0.17, 0.17)
	var t_pitch := clampf(-0.007 * _ax, -0.05, 0.12) + raise * (0.03 + 0.03 * pump)
	var torso := body * Transform3D(Basis.IDENTITY, Vector3(0, _bob, 0)) * _about(Basis(Vector3.BACK, t_roll) * Basis(Vector3.RIGHT, t_pitch), hip)
	skeleton.set_bone_pose(Kit.TORSO, torso)
	# head: looks into the corner, tilts against the g, nods under braking, looks up when celebrating
	var h_yaw := clampf(_steer_vis * 0.9 + _yaw_rate * 0.1, -0.55, 0.55)
	var h_roll := -0.7 * t_roll
	var h_pitch := clampf(-0.005 * _ax, -0.04, 0.1) - raise * (0.18 + 0.06 * pump)
	var head := torso * _about(Basis(u, h_yaw) * Basis(Vector3.BACK, h_roll) * Basis(Vector3.RIGHT, h_pitch), rig["neck"])
	if view == "cockpit": # (the camera is where the driver's eyes are: no helmet round it)
		head = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), torso * (rig["neck"] as Vector3))
	skeleton.set_bone_pose(Kit.HEAD_BONE, head)
	# arms: shoulders on the torso, hands on the steering wheel (or a fist in the air), IK elbows
	for side in 2:
		var sh_r: Vector3 = rig["shoulders"][side]
		var hd_r: Vector3 = rig["hands"][side]
		var sh: Vector3 = torso * sh_r
		var target: Vector3 = steering * hd_r
		if side == _fist_side and raise > 0.0:
			target = target.lerp(_fist(torso, side, pump), raise)
		var pole: Vector3 = torso.basis * (rig["poles"][side] as Vector3)
		var res := CarBuild.ik(sh, target, CarBuild.UPPER_ARM, CarBuild.FOREARM, pole)
		var el: Vector3 = res[0]
		var hd: Vector3 = res[1]
		var n := (el - sh).cross(hd - sh)
		var ru: Basis = _seg_basis(el - sh, n, pole) * _rest_upper[side]
		var rf: Basis = _seg_basis(hd - el, n, pole) * _rest_fore[side]
		var el_r: Vector3 = rig["elbows"][side]
		skeleton.set_bone_pose(Kit.ARM_UL if side == 0 else Kit.ARM_UR, Transform3D(ru, sh - ru * sh_r))
		skeleton.set_bone_pose(Kit.ARM_FL if side == 0 else Kit.ARM_FR, Transform3D(rf, el - rf * el_r))


## What the cameras in the car go by (world/car_views.gd), as drawn now.
func feel() -> Views.Feel:
	_feel.car = global_transform if is_inside_tree() else transform
	_feel.body = _feel.car * skeleton.get_bone_pose(Kit.BODY)
	_feel.steer = _steer_vis
	_feel.slide = angle_difference(pose.yaw, atan2(pose.vx, pose.vz)) if pose.speed > 6.0 and pose.forward_speed > 0.0 else 0.0
	_feel.along = _ax
	_feel.across = _ay
	return _feel


## Where the celebrating fist goes: above the helmet in an open car, in front of the visor
## under a roof or canopy.
func _fist(torso: Transform3D, side: int, pump: float) -> Vector3:
	var u: Vector3 = rig["u"]
	var f: Vector3 = rig["f"]
	var sh: Vector3 = rig["shoulders"][side]
	var out := Vector3(1.0 if side == 0 else -1.0, 0, 0)
	var p: Vector3
	if rig["open"]:
		p = sh + Vector3(0, 0.5 + 0.09 * pump, 0) + out * 0.1 + f * 0.06
	else:
		p = sh + u * (0.2 + 0.05 * pump) + f * (0.3 + 0.04 * pump) + out * 0.02
		p.y = minf(p.y, float(rig["roof"]) - 0.09)
	return torso * p


## Pitch / roll from the road under the car (carMesh.js carTilt, for states without them).
func _road_tilt(car: CarEffects.Pose, track: BuiltTrack) -> Vector2:
	var i := clampi(car.idx, 0, track.count - 1)
	var j := (i + 1) % track.N if track.closed else mini(i + 1, track.count - 1)
	var slope := (track.py[j] - track.py[i]) / track.seg_len
	var rel := cos(car.yaw - atan2(track.tx[i], track.tz[i]))
	return Vector2(atan(slope * rel), -track.bank[i] * rel)


## The loose ground under a car (v6.3): Vector4(dust, clumps, slot 1, slot 2) weights at its
## sample: how much of it throws dust that hangs and how much throws lumps that fall (snow, ice,
## mud; Surfaces.throw_of), and the weights of the track's two surface slots (Surfaces.slots: the
## tyre marks' colours). Zero on asphalt or without a track.
## (v8.2) Beside the road (on land of the track's own) it is all loose: the surface of the run-off where the road is asphalt.
## (v8.4) Beside a real circuit's road: gravel in slot 1, grass (half as much dust) in slot 2 (_surface_colours).
static func ground_at(car: CarEffects.Pose, tr: BuiltTrack) -> Vector4:
	if tr != null and tr.edges != null and car.idx >= 0:
		var g := _run_off(car, tr)
		return Vector4(g.x + 0.5 * g.y, 0.0, g.x, g.y)
	if tr == null or tr.surf_w.is_empty() or car.idx < 0:
		return Vector4.ZERO
	var n := tr.surf_n
	var i := clampi(car.idx, 0, tr.count - 1)
	var out := Vector4.ZERO
	if beside_road(car, tr) and tr.surface[i] == Surfaces.ASPHALT:
		var sl := Surfaces.slots(tr)
		var clumps := Surfaces.throw_of(tr.verge) == "clumps"
		return Vector4(0.0 if clumps else 1.0, 1.0 if clumps else 0.0, 1.0 if sl[0] == tr.verge else 0.0, 1.0 if sl[1] == tr.verge else 0.0)
	for s in n:
		var w := tr.surf_w[i * n + s]
		if w <= 0.0:
			continue
		var kind := Surfaces.throw_of(s)
		if kind == "puffs":
			out.x += w
		elif kind == "clumps":
			out.y += w
	var sw := Surfaces.slot_weights(tr, i)
	out.z = sw.x
	out.w = sw.y
	return out


## (v8.4) How much of the car stands on a real circuit's gravel (x) and grass (y).
static func _run_off(car: CarEffects.Pose, tr: BuiltTrack) -> Vector2:
	var i := clampi(car.idx, 0, tr.count - 1)
	return tr.edges.loose(tr, i, (car.x - tr.px[i]) * tr.nx[i] + (car.z - tr.pz[i]) * tr.nz[i])


## (v8.2) Whether the car's middle is beyond the road's edge, on a track with land of its own.
static func beside_road(car: CarEffects.Pose, tr: BuiltTrack) -> bool:
	if tr == null or tr.land == null or not tr.open_edges or car.idx < 0:
		return false
	var i := clampi(car.idx, 0, tr.count - 1)
	return absf((car.x - tr.px[i]) * tr.nx[i] + (car.z - tr.pz[i]) * tr.nz[i]) > tr.hw[i]


## The colours of what the track's surfaces throw up and of their tyre marks, set on the pools
## when the car meets a new track (v6.23: they are the track's own surfaces', not the table's first).
func _surface_colours(tr: BuiltTrack) -> void:
	_fx_track = tr
	_spray_col = {"dust": Color(0.62, 0.5, 0.37), "snow": Color(0.95, 0.97, 1.0)}
	if tr == null:
		return
	var used := tr.surfaces_used()
	var seen: Dictionary = {}
	for s in Surfaces.count():
		var sd: Dictionary = Surfaces.def(s)
		var kind := Surfaces.throw_of(s)
		if kind == "" or not used.has(String(sd.id)) or seen.has(kind):
			continue
		seen[kind] = true
		var key := "dust" if kind == "puffs" else "snow"
		# (v6.4: a surface's own spray colour, e.g. shaded snow that shows on a white road)
		_spray_col[key] = Color.html(sd.spray) if sd.has("spray") else Color.html(sd.road).lightened(0.38 if key == "dust" else 0.45)
	if dust != null:
		dust.set_color(_spray_col["dust"])
	if spray != null:
		spray.set_color(_spray_col["snow"])
	if skids != null:
		skids.set_slots(Surfaces.slots(tr) if tr.edges == null else PackedInt32Array([Surfaces.index_of("gravel"), Surfaces.index_of("dirt")]))
	_place_col = {}
	if tr.land != null:
		_place_col = (Themes.get_theme(tr.theme).get("real", {}) as Dictionary).get("loose", {})
		if skids != null and not _place_col.is_empty():
			skids.set_place(_place_col, Surfaces.slots(tr))


## The dust and snow spray of a car rolling or sliding on loose ground (`ground`: ground_at()). (v8.2) What flies depends on the
## surface (CarEffects.LOOSE), its colour on the place; stones and clods with it; a landing throws up a cloud; wet asphalt gives a
## mist of water. The field's and ghosts' cars throw less, and nothing far from the camera.
func _loose_spray(car: CarEffects.Pose, ground: Vector4, slip: float, xf: Transform3D, dt: float, tr: BuiltTrack = null) -> void:
	if tr != _fx_track:
		_surface_colours(tr)
	var wet: float = _world.air.wet if _world != null and _world.air != null else 0.0
	var loose := ground.x + ground.y
	var share := CarEffects.spark_share * _near_share()
	if car.grounded:
		if _air_time > 0.3 and loose > 0.3 and car.speed > 8.0 and share > 0.0:
			_landing(car, ground, xf, share, wet, tr)
		_air_time = 0.0
	else:
		_air_time += dt
	if car.grounded and car.speed > 3.0 and share > 0.0:
		var fast := minf(1.0, (car.speed - 3.0) / 35.0)
		var strength := clampf(fast * 0.6 + slip * 0.8, 0.0, 1.0)
		var rate := (fast * 38.0 + slip * 30.0) * share
		if loose > 0.05:
			_dust_acc = _spray_emit(ground.x, rate, _dust_acc, "dust", car, xf, strength, dt, tr, wet)
			_spray_acc = _spray_emit(ground.y, rate * 1.2, _spray_acc, "snow", car, xf, strength, dt, tr, wet)
			_throw(loose, car, xf, fast, slip, share, dt, tr, wet)
		elif wet > 0.25 and car.speed > 9.0:
			_spray_acc = _spray_emit(minf(1.0, wet * 1.3), fast * 34.0 * share, _spray_acc, "water", car, xf, fast, dt, tr, wet)
	if dust != null:
		dust.update(dt)
	if spray != null:
		spray.update(dt)
	if clods != null:
		clods.update(dt)


## How much of its dust a car throws up, by whose it is and how far from the camera: your own all of it.
func _near_share() -> float:
	var s := 0.55 if rival or ghost else 1.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and s < 1.0:
		s *= 1.0 - smoothstep(90.0, 260.0, cam.global_position.distance_to(global_position))
	return s if s > 0.05 else 0.0


## What the ground under the car throws up (an entry of CarEffects.LOOSE) and its colour: [Dictionary, Color]. kind: "dust",
## "snow" or "water".
func _look_of(kind: String, car: CarEffects.Pose, tr: BuiltTrack, wet: float) -> Array:
	if kind == "water":
		return [CarEffects.LOOSE["water"], Color(0.80, 0.83, 0.86)]
	var sid := ""
	var i := clampi(car.idx, 0, tr.count - 1) if tr != null else 0
	if tr != null and tr.edges != null:
		var g := _run_off(car, tr)
		sid = "gravel" if g.x >= g.y else "land"
		if not _place_col.has(sid): # (the stones' own grey, the earth under the grass)
			return [CarEffects.LOOSE["mud" if wet > 0.6 else sid], Color("#c3bdb0") if sid == "gravel" else Color("#7d6d4e")]
	if tr != null and not tr.surf_w.is_empty():
		if beside_road(car, tr) and tr.surface[i] == Surfaces.ASPHALT:
			sid = String(_place_col.get("off", Surfaces.id(tr.verge)))
		else:
			var best := 0.0
			for s in tr.surf_n:
				var w := tr.surf_w[i * tr.surf_n + s]
				if w > best and (Surfaces.throw_of(s) == ("puffs" if kind == "dust" else "clumps")):
					best = w
					sid = Surfaces.id(s)
	if not CarEffects.LOOSE.has(sid):
		return [CarEffects.LOOSE["dirt" if kind == "dust" else "snow"], _spray_col[kind]]
	var col: Color = Color.hex((int(_place_col[sid]) << 8) | 0xff) if _place_col.has(sid) else _spray_col[kind]
	if wet > 0.6 and (sid == "dirt" or sid == "gravel" or sid == "land"):
		return [CarEffects.LOOSE["mud"], col.darkened(0.35)] # (no dust in the rain)
	return [CarEffects.LOOSE[sid], col]


## Dust or snow puffs from the rear wheels (in turn) at `rate` a second × weight w; returns the
## accumulator. The pool is made the first time it is needed.
func _spray_emit(w: float, rate: float, acc: float, kind: String, car: CarEffects.Pose, xf: Transform3D, strength: float, dt: float, tr: BuiltTrack, wet: float) -> float:
	if w <= 0.05:
		return 0.0
	var what := _look_of(kind, car, tr, wet)
	acc += dt * rate * w * float(what[0].dust)
	if acc < 1.0:
		return acc
	var pool := _pool("dust" if kind == "dust" else "snow")
	while acc >= 1.0:
		acc -= 1.0
		_puff(pool, what, car, xf, strength, randf() * dt)
	return acc


func _pool(kind: String) -> CarEffects.Spray:
	var pool := dust if kind == "dust" else spray
	if pool == null:
		pool = CarEffects.Spray.new(kind, _spray_col.get(kind, Color(0.62, 0.5, 0.37)), 64 if rival or ghost else 176)
		add_child(pool.node)
		if kind == "dust":
			dust = pool
		else:
			spray = pool
	return pool


## One puff off the next rear wheel, `late` s ago, drifting outwards.
func _puff(pool: CarEffects.Spray, what: Array, car: CarEffects.Pose, xf: Transform3D, strength: float, late: float) -> void:
	_spray_wheel = 1 - _spray_wheel
	var c: Vector3 = wheels[2 + _spray_wheel]["c"]
	var p: Vector3 = xf * Vector3(c.x, 0.03, c.z - 0.25)
	var o := (xf.basis.x * signf(c.x)) * (0.3 + randf() * 1.3) * (0.4 + strength)
	pool.emit(p.x - car.vx * late, p.y, p.z - car.vz * late, car.vx, car.vz, strength, what[0], what[1], Vector2(o.x, o.z), late)


## Stones, clods and lumps off the wheels.
func _throw(loose: float, car: CarEffects.Pose, xf: Transform3D, fast: float, slip: float, share: float, dt: float, tr: BuiltTrack, wet: float) -> void:
	if car.speed < 5.0:
		return
	var what := _look_of("dust" if dust != null and spray == null else "snow" if spray != null and dust == null else ("dust" if ground_at(car, tr).x > 0.4 else "snow"), car, tr, wet)
	var d: Dictionary = what[0]
	_clod_acc += dt * float(d.lumps) * (fast * 16.0 + slip * 34.0) * share * loose
	if _clod_acc < 1.0:
		return
	if clods == null:
		clods = CarEffects.Clods.new(40 if rival or ghost else 96)
		add_child(clods.node)
	while _clod_acc >= 1.0:
		_clod_acc -= 1.0
		_clod(d, what[1], car, xf, 1.0 + slip)


func _clod(d: Dictionary, col: Color, car: CarEffects.Pose, xf: Transform3D, power: float) -> void:
	var c: Vector3 = wheels[2 + (randi() & 1)]["c"]
	var p: Vector3 = xf * Vector3(c.x + (randf() - 0.5) * 0.25, 0.1, c.z - 0.2)
	var li: Array = d["lump"]
	var size := lerpf(li[0], li[1], pow(randf(), 2.2))
	var keep := 0.25 + randf() * 0.5
	var side: Vector3 = xf.basis.x * (randf() - 0.5) * 5.0
	clods.emit(p, Vector3(car.vx * keep + side.x, (1.2 + randf() * 3.4) * minf(power, 1.6), car.vz * keep + side.z), size, col, d["wet"], d["bounce"], p.y - 0.08)


## A cloud and a shower of stones where the car comes down after a jump.
func _landing(car: CarEffects.Pose, ground: Vector4, xf: Transform3D, share: float, wet: float, tr: BuiltTrack) -> void:
	var kind := "dust" if ground.x >= ground.y else "snow"
	var what := _look_of(kind, car, tr, wet)
	var hard := clampf(_air_time, 0.4, 1.2)
	var pool := _pool(kind)
	for k in roundi(16.0 * share * hard):
		_puff(pool, what, car, xf, hard, 0.0)
	if float(what[0].lumps) > 0.0:
		if clods == null:
			clods = CarEffects.Clods.new(40 if rival or ghost else 96)
			add_child(clods.node)
		for k in roundi(18.0 * share * hard * float(what[0].lumps)):
			_clod(what[0], what[1], car, xf, 1.3)


## (v8.2) The car gets dirty on loose ground, in the ground's colour: a few minutes until it is caked. Asphalt keeps it as it is, rain washes
## a little of it off.
func _get_dirty(car: CarEffects.Pose, tr: BuiltTrack, dt: float) -> void:
	if tr == null or tr.land == null:
		return
	var g := ground_at(car, tr)
	var loose := minf(1.0, g.x + g.y)
	var wet: float = _world.air.wet if _world != null and _world.air != null else 0.0
	if loose > 0.3 and car.grounded and car.speed > 5.0:
		var what := _look_of("dust" if g.x >= g.y else "snow", car, tr, wet)
		var rate := minf(car.speed, 45.0) / 45.0 * loose * dt * (0.022 if wet > 0.6 else 0.012)
		var c: Color = (what[1] as Color).srgb_to_linear()
		c = Color(c.r * 0.8, c.g * 0.8, c.b * 0.8)
		_soil = _soil.lerp(c, minf(1.0, rate * 2.5 / maxf(_soiled, 0.12)))
		_soiled = minf(1.0, _soiled + rate)
	elif wet > 0.6:
		_soiled = maxf(0.0, _soiled - dt * 0.002)
	if absf(_soiled - _soil_shown) > 0.01:
		_soil_shown = _soiled
		_mat.set_shader_parameter("dirt", clampf((dirt if dirt >= 0.0 else 0.3) + _soiled * 0.9, 0.0, 1.0))
		_mat.set_shader_parameter("dirt_color", Vector3(_soil.r, _soil.g, _soil.b))


## Forget smoke, skid marks, sparks, dust, flames and a celebration (after a restart / respawn).
func reset_effects() -> void:
	if skids != null:
		skids.clear()
	if smoke != null:
		smoke.clear()
	if dust != null:
		dust.clear()
	if spray != null:
		spray.clear()
	if clods != null:
		clods.clear()
	if sparks != null:
		sparks.clear()
		wall.ready = false
	flame.clear()
	celebration = -1.0
	_first = true


## A ghost's visibility 0..1 (hidden when nearly faded out).
func set_fade(f: float) -> void:
	visible = f > 0.02
	if f == _fade:
		return
	_fade = f
	if _ghost_mat != null:
		_ghost_mat.albedo_color.a = 0.4 * f
	flame.set_opacity(f)


## The web game's ghost fade: faded where the ghost sits on the player's car (every race
## starts that way) or right in front of the camera; 0 when `on` is false.
static func ghost_fade(ghost_pos: Vector3, car_pos: Vector3, cam_pos: Vector3, on := true) -> float:
	if not on:
		return 0.0
	return minf(smoothstep(1.0, 4.5, ghost_pos.distance_to(car_pos)), smoothstep(2.5, 6.5, ghost_pos.distance_to(cam_pos)))


## Side view of car `id` for small car pictures (see CarBuild.profile).
static func profile(id: String) -> Dictionary:
	return CarBuild.profile(id)
