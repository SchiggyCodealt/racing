class_name CarStand
extends Control
## car_stand.gd (v6.43.0): a car on a turntable, behind the car page and the garage. The car's model
## (world/car_model.gd) with its upgrade levels (the parts they show) and its looks (paint, livery,
## underglow), in a SubViewport with a world of its own: a dark studio with a floor disc, a key light, a
## fill and a rim light. It turns slowly; a drag with the mouse turns it by hand (it carries on from there).
## (v7.0) It fills a whole page, drawn at the window's own pixels; `room` is the part of it the car should
## stand in (between the page's columns), so the camera moves over and back until it fits there.
##
##   var stand := CarStand.new()
##   stand.room = Rect2(440, 20, 480, 440)
##   stand.show_car("thunder", UiData.upgrade_levels("thunder"), UiData.get_looks("thunder"))

const CarBuildScript := preload("res://world/car_build.gd")

## A car turned any way fits in a box this wide and high (m), the near end bigger as the camera sees it.
const FITS := Vector2(5.9, 2.6)

## Turning speed (rad/s) when nobody drags it.
var spin := 0.4
## The part of the control the car stands in (no size: all of it).
var room := Rect2():
	set(v):
		room = v
		_fit()
## The car shown ("" none), and what its model shows, so an unchanged car is not rebuilt.
var car_id := ""
var model: CarModel = null
var _key := ""
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _pic: TextureRect
var _drag := false
var _idle := 0.0   # seconds since the last drag (the turning picks up again after a moment)


func _init() -> void:
	name = "CarStand"
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = "Drag to turn the car"
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA # (the thin edges of the wings)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_pic = TextureRect.new()
	_pic.texture = _vp.get_texture()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_SCALE
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.058, 0.066)
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.36, 0.44)
	sm.sky_horizon_color = Color(0.6, 0.62, 0.66)
	sm.ground_bottom_color = Color(0.05, 0.05, 0.06)
	sm.ground_horizon_color = Color(0.3, 0.31, 0.34)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 38, 0)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 20.0
	_vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, -130, 0)
	fill.light_energy = 0.35
	_vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, 180, 0)
	rim.light_energy = 0.45
	_vp.add_child(rim)
	# the floor: a dark disc that fades out at its edge (the underglow and the contact shadow land on it)
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "Floor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(11, 11)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = _floor_texture()
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.roughness = 0.85
	floor_mi.material_override = fm
	_vp.add_child(floor_mi)
	_pivot = Node3D.new()
	_pivot.name = "Turntable"
	_pivot.rotation.y = 0.75
	_vp.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 27.0
	_cam.position = Vector3(0, 2.15, 8.6)
	_vp.add_child(_cam)
	_cam.look_at_from_position(_cam.position, Vector3(0, 0.5, 0))
	_cam.current = true
	resized.connect(_fit)
	visibility_changed.connect(_on_shown)


func _on_shown() -> void:
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	_fit()


## The viewport at the window's pixels, the camera so the car fits `room`.
func _fit() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var k := get_global_transform_with_canvas().get_scale() * (get_viewport().get_final_transform().get_scale() if is_inside_tree() else Vector2.ONE)
	_vp.size = Vector2i(maxi(2, roundi(size.x * k.x)), maxi(2, roundi(size.y * k.y)))
	var r := room if room.size.x > 1.0 and room.size.y > 1.0 else Rect2(Vector2.ZERO, size)
	var ppm := minf(r.size.x / FITS.x, r.size.y / FITS.y) # px a metre
	var dist := _cam.position.distance_to(Vector3(0, 0.5, 0))
	_cam.fov = clampf(rad_to_deg(2.0 * atan(size.y / ppm * 0.5 / dist)), 12.0, 90.0)
	var off := (r.get_center() - size * 0.5) / ppm
	_cam.h_offset = -off.x
	_cam.v_offset = off.y


## Show car `id` with upgrade `levels` and `looks` ({paint, livery, glow}); rebuilt only when one changed.
func show_car(id: String, levels: PackedInt32Array, looks: Dictionary) -> void:
	var k := "%s|%s|%d,%d,%d" % [id, ",".join(Array(levels).map(func(x: int) -> String: return str(x))),
		int(looks.get("paint", 0)), int(looks.get("livery", 0)), int(looks.get("glow", 0))]
	if k == _key and model != null:
		return
	_key = k
	car_id = id
	if model != null:
		model.queue_free()
		_pivot.remove_child(model)
	model = CarModel.new(id, {"levels": levels, "looks": looks.duplicate()})
	_pivot.add_child(model)
	# the car's middle on the turntable's axis (its origin is between the axles)
	var box: Vector4 = CarBuildScript.body_box(id)
	model.position = Vector3(0, 0, -(box.x + box.y) * 0.5)


## The turntable's angle (rad), for tests.
func angle() -> float:
	return _pivot.rotation.y


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_idle += dt
	if not _drag and _idle > 1.2:
		_pivot.rotation.y = fmod(_pivot.rotation.y + spin * dt, TAU)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (e as InputEventMouseButton).pressed
		_idle = 0.0
		accept_event()
	elif e is InputEventMouseMotion and _drag:
		_pivot.rotation.y = fmod(_pivot.rotation.y + (e as InputEventMouseMotion).relative.x * 0.012, TAU)
		_idle = 0.0
		accept_event()


static var _floor_tex: ImageTexture = null


static func _floor_texture() -> ImageTexture:
	if _floor_tex != null:
		return _floor_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var a := clampf((1.0 - d) / 0.35, 0.0, 1.0)
			var ring := 0.03 if absf(d - 0.62) < 0.012 else 0.0 # (a faint ring: the turntable's edge)
			img.set_pixel(x, y, Color(0.105 + ring, 0.11 + ring, 0.122 + ring, a))
	_floor_tex = ImageTexture.create_from_image(img)
	return _floor_tex
