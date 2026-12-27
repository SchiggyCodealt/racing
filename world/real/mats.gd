## mats.gd (v8.0): the realistic world's shared materials, by the texture folders of assets/real/tex/.
## ------------------------------------------------------------------
##   Mats.tex("asphalt_02", 4.0) -> StandardMaterial3D   albedo, normal, ao/roughness/metal; one tile = 4 m
##       (UV in metres: a mesh gives its UVs in metres and the material scales them)
##   Mats.world("grass", 3.0)                            the same, mapped from world space (triplanar)
## Cached: ask for the same thing again and get the same material, so meshes can share draw calls.
extends RefCounted

static var _cache := {}
static var _lock := Mutex.new()


static func tex(id: String, tile := 2.0, tint := Color.WHITE, rough := 1.0) -> StandardMaterial3D:
	return _make(id, tile, tint, rough, false)


static func world(id: String, tile := 2.0, tint := Color.WHITE, rough := 1.0) -> StandardMaterial3D:
	return _make(id, tile, tint, rough, true)


static func map(id: String, which: String) -> Texture2D:
	var p := "res://assets/real/tex/%s/%s.jpg" % [id, which]
	return load(p) if ResourceLoader.exists(p) else null


static func _make(id: String, tile: float, tint: Color, rough: float, tri: bool) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [id, tile, tint.to_html(), rough, tri]
	_lock.lock()
	var m: StandardMaterial3D = _cache.get(key)
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = tint
		m.albedo_texture = map(id, "albedo")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var n := map(id, "normal")
		if n != null:
			m.normal_enabled = true
			m.normal_texture = n
		var arm := map(id, "arm")
		if arm != null:
			m.ao_enabled = true
			m.ao_texture = arm
			m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.roughness_texture = arm
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.metallic = 1.0
			m.metallic_texture = arm
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.roughness = rough
		m.uv1_scale = Vector3.ONE / tile
		if tri:
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
		_cache[key] = m
	_lock.unlock()
	return m
