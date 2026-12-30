## land_biomes.gd (v8.2): how the ground of every biome looks, for land.gdshaderinc (docs/3d-offroad.md).
## ------------------------------------------------------------------
## A biome's ground is made of ROLES; each says which photo it takes (LAYERS of assets/real/tex/tr_wild, made by
## tools/real/wild_land/textures.py), how big one tile is, and the two colours it wanders between: the lush or damp one
## (hollows, along water) and the dry one (ridges, open ground). The photo only gives the pattern: the shader divides it by
## its mean, so any photo can take any colour, and far away the ground has exactly the colours named here.
##
##   role: [layer, tile m, colour, dry colour, relief 0..2, roughness]
##   open, patch      open ground and the patches in it        woods    the floor under trees
##   stones           cover G, and slopes too steep for soil   cliff    rock faces (projected from the sides)
##   verge            the worn strip beside the road           wet      cover B: mud, river banks, a dry or frozen lake
##   cap              snow (or drifted sand) on top of all     canopy   the woods from far away, as a roof of crowns
## The rest, all optional:
##   snow  {line: true = only from the snow line up (tools/land/look.py: where the road turns white), band m, slope: steeper than this
##          it slides off, drift: patches where the wind took it, amount}; without a line: snow everywhere
##   tufts  m: how high what grows or lies about stands, for the middle distance
##   ripples  height of wind ripples in the sand;  ice: 1 = "wet" is clear ice;  puddles 0..1 even when it is dry
##   strata  [m a layer, contrast]: bands of colour round all rock;  moor 0..1: share of the aerial photo in the middle distance
##   growth  [share of woods, tree line, rock]: for the land beyond the maps; the line as a share of the grid's height range, may be > 1
##   water  [deep colour, shallow colour, m one sees down]
##   steep  [from, to]: slopes (m per m) where the soil ends and rock begins;  patchy 0..1: how much "patch" there is
extends RefCounted

const LAYERS := {"grass": 0, "straw": 1, "leaves": 2, "litter": 3, "mud": 4, "earth": 5, "scree": 6, "rock": 7, "strata": 8,
	"sand": 9, "clay": 10, "snow": 11, "ice": 12, "moor": 13, "spruce": 14, "crowns": 15, "tussock": 16, "waste": 17, "boulders": 18, "crag": 19}
## Mean colour (linear) of every layer, printed by textures.py.
const MEAN: Array[Vector3] = [Vector3(0.2247, 0.1853, 0.1191), Vector3(0.3392, 0.2694, 0.2057), Vector3(0.1360, 0.0919, 0.0463),
	Vector3(0.1765, 0.1304, 0.0712), Vector3(0.0819, 0.0645, 0.0428), Vector3(0.1613, 0.1166, 0.0767), Vector3(0.2068, 0.1830, 0.1517),
	Vector3(0.1863, 0.1397, 0.1020), Vector3(0.1497, 0.0916, 0.0561), Vector3(0.2417, 0.2014, 0.1465), Vector3(0.4754, 0.3297, 0.2114),
	Vector3(0.7570, 0.7744, 0.7833), Vector3(0.0901, 0.1558, 0.1849), Vector3(0.1152, 0.0959, 0.0634), Vector3(0.0428, 0.0603, 0.0306),
	Vector3(0.1149, 0.1279, 0.0517), Vector3(0.0769, 0.0678, 0.0424), Vector3(0.1203, 0.0989, 0.0860), Vector3(0.1669, 0.1564, 0.1207),
	Vector3(0.2866, 0.2735, 0.2563)]
## What a layer looks like from further off: the photo from the air and its size (m); the rest: the photo itself, 8 times as large.
const FROM_AIR := {"grass": ["tussock", 15.0], "straw": ["tussock", 19.0], "litter": ["tussock", 17.0], "mud": ["waste", 20.0],
	"earth": ["waste", 21.0], "rock": ["crag", 26.0]}
const ROLES: PackedStringArray = ["open", "patch", "woods", "stones", "cliff", "verge", "wet", "cap", "canopy"]

const SNOW := ["snow", 4.0, 0xe4e9ef, 0xdce2ea, 1.0, 0.7]
const TABLE := {
	"alpine": {
		"open": ["grass", 2.6, 0x4a5030, 0x6d6342, 0.9, 0.95], "patch": ["straw", 2.8, 0x635a3b, 0x7c704d, 0.9, 0.95],
		"woods": ["litter", 2.9, 0x3c3625, 0x4e422c, 1.0, 0.95], "stones": ["scree", 3.1, 0x66645e, 0x817d74, 1.0, 0.9],
		"cliff": ["rock", 7.0, 0x565450, 0x7c7870, 1.3, 0.85], "verge": ["earth", 3.0, 0x5b5140, 0x756954, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x40382a, 0x5a4e3a, 1.0, 0.5], "cap": SNOW, "canopy": ["spruce", 52.0, 0x28321f, 0x5e4c26, 1.0, 1.0],
		"snow": {"line": true, "band": 26.0, "slope": 1.15, "drift": 0.5, "amount": 1.0}, "moor": 0.4, "tufts": 0.24,
		"growth": [0.55, 0.5, 0.3], "water": [0x2f5a5c, 0x6f8f80, 1.6], "steep": [0.80, 1.20], "patchy": 0.5,
	},
	"pass": {
		"open": ["grass", 2.6, 0x474c2f, 0x665f42, 0.9, 0.95], "patch": ["scree", 3.4, 0x5f5e58, 0x79756c, 1.0, 0.92],
		"woods": ["litter", 2.9, 0x393322, 0x4a3f2b, 1.0, 0.95], "stones": ["scree", 3.1, 0x5f605f, 0x7a7872, 1.1, 0.9],
		"cliff": ["rock", 7.0, 0x4e4f51, 0x73706b, 1.4, 0.85], "verge": ["earth", 3.0, 0x595041, 0x71675a, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x3b352b, 0x554b3c, 1.0, 0.5], "cap": SNOW, "canopy": ["spruce", 52.0, 0x222d1e, 0x343d29, 1.0, 1.0],
		"snow": {"line": true, "band": 30.0, "slope": 1.1, "drift": 0.6, "amount": 1.0}, "moor": 0.5, "tufts": 0.24,
		"growth": [0.5, 0.45, 0.45], "water": [0x24484e, 0x5f7f78, 2.0], "steep": [0.74, 1.10], "patchy": 0.45,
	},
	"desert": {
		"open": ["sand", 2.6, 0x946a4e, 0xa98262, 0.8, 0.95], "patch": ["earth", 3.4, 0x86624b, 0x9d795e, 1.0, 0.95],
		"woods": ["earth", 3.0, 0x7c5c47, 0x93745a, 1.0, 0.95], "stones": ["scree", 3.4, 0x7a5843, 0x93715a, 1.1, 0.9],
		"cliff": ["strata", 6.5, 0x80513a, 0xa07354, 1.3, 0.9], "verge": ["earth", 3.0, 0x927057, 0xa98b6f, 1.0, 0.95],
		"wet": ["clay", 2.6, 0xa0866c, 0xb69d82, 1.0, 0.85], "cap": ["sand", 2.6, 0xa87a5a, 0xba9070, 0.6, 0.95],
		"canopy": ["crowns", 40.0, 0x5c5439, 0x786a49, 0.6, 1.0], "strata": [5.0, 0.55], "ripples": 0.3, "moor": 0.25, "tufts": 0.13,
		"growth": [0.05, 9.0, 0.35], "water": [0x4a5a40, 0x7c7450, 0.8], "steep": [0.6, 0.9], "patchy": 0.55,
	},
	"canyon": {
		"open": ["sand", 2.6, 0x906349, 0xa57b5d, 0.8, 0.95], "patch": ["earth", 3.2, 0x815843, 0x98735a, 1.0, 0.95],
		"woods": ["earth", 3.0, 0x6f5442, 0x876954, 1.0, 0.95], "stones": ["scree", 3.4, 0x775440, 0x906c55, 1.1, 0.9],
		"cliff": ["strata", 6.0, 0x704533, 0xa47456, 1.4, 0.9], "verge": ["earth", 3.0, 0x8a664e, 0xa3846a, 1.0, 0.95],
		"wet": ["sand", 3.0, 0xa08b72, 0xb29d84, 0.8, 0.9], "cap": ["sand", 2.6, 0xa0705a, 0xb28668, 0.6, 0.95],
		"canopy": ["crowns", 40.0, 0x4b4d36, 0x6b5f44, 0.6, 1.0], "strata": [4.2, 0.8], "ripples": 0.2, "moor": 0.25, "tufts": 0.13,
		"growth": [0.12, 9.0, 0.45], "water": [0x5a4a34, 0x86704c, 0.5], "steep": [0.55, 0.85], "patchy": 0.6,
	},
	"autumn": {
		"open": ["grass", 2.6, 0x4a5230, 0x686541, 1.0, 0.95], "patch": ["leaves", 1.9, 0x6a4b2e, 0x85653e, 0.9, 0.9],
		"woods": ["leaves", 1.8, 0x59402a, 0x7b5735, 1.0, 0.9], "stones": ["scree", 3.1, 0x5e5b51, 0x757064, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x504d43, 0x6d675d, 1.2, 0.85], "verge": ["earth", 3.0, 0x574a39, 0x70614b, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x3a2f20, 0x52432e, 1.0, 0.45], "cap": ["leaves", 1.9, 0x865a34, 0xa47a48, 1.0, 0.9],
		"canopy": ["crowns", 60.0, 0x5c3a1d, 0x8f6d35, 1.0, 1.0], "moor": 0.25, "tufts": 0.26,
		"growth": [0.85, 9.0, 0.1], "water": [0x252a1c, 0x4a4630, 0.9], "steep": [0.7, 1.05], "patchy": 0.25, "puddles": 0.25,
	},
	"arctic": {
		"open": SNOW, "patch": ["snow", 5.5, 0xdfe5ed, 0xe4e9ef, 1.4, 0.6],
		"woods": ["snow", 4.0, 0xd2d9e1, 0xdde2e9, 1.3, 0.75], "stones": ["scree", 3.1, 0x5a5c60, 0x77787c, 1.0, 0.9],
		"cliff": ["rock", 7.0, 0x4b4d50, 0x6c6c6e, 1.3, 0.85], "verge": ["snow", 3.0, 0xcfd5dd, 0xdbe0e7, 1.6, 0.6],
		"wet": ["ice", 9.0, 0x5d7886, 0x90a4ae, 1.0, 0.25], "cap": SNOW, "canopy": ["spruce", 52.0, 0x3d4a4e, 0x7e8b94, 1.0, 1.0],
		"snow": {"amount": 0.97, "slope": 1.0, "drift": 0.25}, "ice": 1.0, "tufts": 0.12,
		"growth": [0.35, 0.9, 0.25], "water": [0x16242a, 0x35464a, 1.5], "steep": [0.85, 1.25], "patchy": 0.5,
	},
	"highland": {
		"open": ["grass", 2.6, 0x434c2c, 0x67633f, 1.0, 0.95], "patch": ["straw", 2.4, 0x43342f, 0x5f4e42, 1.2, 0.95],
		"woods": ["litter", 2.9, 0x38321f, 0x493f2a, 1.0, 0.95], "stones": ["scree", 3.1, 0x5b5b58, 0x737069, 1.0, 0.9],
		"cliff": ["rock", 6.5, 0x474742, 0x6a675f, 1.3, 0.85], "verge": ["earth", 3.0, 0x514839, 0x6b5f4d, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x33291d, 0x4a3c2b, 1.0, 0.35], "cap": SNOW, "canopy": ["spruce", 52.0, 0x232e1f, 0x384128, 1.0, 1.0],
		"snow": {"line": true, "band": 36.0, "slope": 1.0, "drift": 0.8, "amount": 0.97}, "moor": 0.45, "tufts": 0.36,
		"growth": [0.3, 0.45, 0.4], "water": [0x1a1f1e, 0x40382a, 0.9], "steep": [0.74, 1.12], "patchy": 0.6, "puddles": 0.4,
	},
	"pinewood": {
		"open": ["grass", 2.6, 0x4a522f, 0x716a45, 0.9, 0.95], "patch": ["straw", 2.8, 0x6d6143, 0x867a59, 0.9, 0.95],
		"woods": ["litter", 2.9, 0x4c3d29, 0x625038, 1.0, 0.95], "stones": ["scree", 3.1, 0x69655c, 0x817b6f, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x5c5850, 0x79726a, 1.2, 0.85], "verge": ["earth", 3.0, 0x7d6d55, 0x968469, 0.9, 0.95],
		"wet": ["mud", 2.2, 0x4a3d2a, 0x6a583c, 1.0, 0.5], "cap": ["sand", 2.6, 0x9c8a6c, 0xb09e80, 0.6, 0.95],
		"canopy": ["spruce", 60.0, 0x28361f, 0x424c2c, 1.0, 1.0], "moor": 0.2, "tufts": 0.26,
		"growth": [0.85, 9.0, 0.1], "water": [0x22302e, 0x5a5236, 1.4], "steep": [0.75, 1.1], "patchy": 0.35,
	},
	"dunes": {
		"open": ["sand", 2.4, 0xb29067, 0xc2a479, 0.6, 0.95], "patch": ["sand", 2.4, 0xad8a61, 0xbd9e74, 0.6, 0.95],
		"woods": ["sand", 2.6, 0xa0855f, 0xb09670, 0.8, 0.95], "stones": ["sand", 2.4, 0x9f7e57, 0xb39269, 0.8, 0.95],
		"cliff": ["strata", 7.0, 0x9a7d5a, 0xb69874, 1.0, 0.9], "verge": ["sand", 2.4, 0xb0906a, 0xc2a580, 0.8, 0.95],
		"wet": ["clay", 2.6, 0xc9bfab, 0xddd5c4, 1.3, 0.85], "cap": ["sand", 2.4, 0xb59870, 0xcab08a, 0.5, 0.95],
		"canopy": ["crowns", 40.0, 0x4a5632, 0x666a44, 0.8, 1.0], "ripples": 1.0, "tufts": 0.0,
		"growth": [0.0, 9.0, 0.0], "water": [0x2c5046, 0x6f8456, 1.0], "steep": [3.0, 4.0], "patchy": 0.5,
	},
	"frozen": {
		"open": SNOW, "patch": ["snow", 5.5, 0xdde3eb, 0xe4e9ef, 1.4, 0.6],
		"woods": ["snow", 4.0, 0xced5dc, 0xdbe0e6, 1.3, 0.75], "stones": ["scree", 3.1, 0x605f5e, 0x7a7773, 1.0, 0.9],
		"cliff": ["rock", 7.0, 0x4c4d4e, 0x6f6d69, 1.3, 0.85], "verge": ["snow", 3.0, 0xd0d6dd, 0xdce0e6, 1.6, 0.6],
		"wet": ["ice", 9.0, 0x2c4852, 0x547078, 1.0, 0.12], "cap": SNOW, "canopy": ["spruce", 52.0, 0x34403c, 0x75827f, 1.0, 1.0],
		"snow": {"amount": 0.95, "slope": 1.0, "drift": 0.3}, "ice": 1.0, "tufts": 0.12,
		"growth": [0.6, 2.0, 0.2], "water": [0x16262c, 0x35484c, 1.6], "steep": [0.85, 1.25], "patchy": 0.5,
	},
	"jungle": {
		"open": ["grass", 2.4, 0x3b4a28, 0x515a34, 1.1, 0.85], "patch": ["mud", 2.2, 0x5e4030, 0x755743, 1.0, 0.6],
		"woods": ["litter", 2.6, 0x2f3a1e, 0x4a4a2a, 1.0, 0.85], "stones": ["scree", 3.1, 0x4a4c38, 0x605e48, 1.0, 0.85],
		"cliff": ["rock", 6.0, 0x46473a, 0x6a6555, 1.3, 0.8], "verge": ["mud", 2.4, 0x6f4833, 0x865d43, 1.1, 0.55],
		"wet": ["mud", 2.2, 0x553825, 0x6d4c38, 1.0, 0.3], "cap": ["leaves", 1.9, 0x4a482c, 0x625638, 1.0, 0.8],
		"canopy": ["crowns", 70.0, 0x223a1b, 0x3f5529, 1.1, 1.0], "moor": 0.0, "tufts": 0.42,
		"growth": [0.95, 9.0, 0.1], "water": [0x6a4526, 0x7c5632, 0.25], "steep": [1.75, 2.3], "patchy": 0.2, "puddles": 0.8,
	},
}


static func of(name: String) -> Dictionary:
	return TABLE.get(name, TABLE["alpine"])


## The colour the ground has from a few metres away, by role (linear): for grass blades, dust and the like that have to fit it.
static func colour(name: String, role := "open", dry := 0.5) -> Color:
	var r: Array = of(name)[role]
	return _lin(r[2]).lerp(_lin(r[3]), dry)


static func _lin(hex: int) -> Color:
	return Color.hex((hex << 8) | 255).srgb_to_linear()


## The biome's numbers for a material of land.gdshaderinc. y0, y1: the lowest and highest ground of the place;
## snow_line: m, for the biomes with one, where no map says it.
static func apply(m: ShaderMaterial, name: String, y0: float, y1: float, snow_line: float) -> void:
	var b := of(name)
	var a := PackedVector4Array()
	var d := PackedVector4Array()
	var c := PackedVector4Array()
	var f := PackedVector4Array()
	for r in ROLES:
		var e: Array = b[r]
		var l: int = LAYERS[e[0]]
		var u := _lin(e[2])
		var v := _lin(e[3])
		var mean := MEAN[l]
		a.append(Vector4(u.r / mean.x, u.g / mean.y, u.b / mean.z, e[1]))
		d.append(Vector4(v.r / mean.x, v.g / mean.y, v.b / mean.z, l))
		var air: Array = FROM_AIR.get(e[0], [e[0], float(e[1]) * 8.0])
		var other := MEAN[LAYERS[air[0]]]
		c.append(Vector4(e[4], e[5], air[1], LAYERS[air[0]]))
		f.append(Vector4(mean.x / other.x, mean.y / other.y, mean.z / other.z, 0.0))
	m.set_shader_parameter("role_a", a)
	m.set_shader_parameter("role_b", d)
	m.set_shader_parameter("role_c", c)
	m.set_shader_parameter("role_m", f)
	var s: Dictionary = b.get("snow", {})
	var line := -1e5
	if s.has("line"):
		line = snow_line
	m.set_shader_parameter("snow", Vector4(line, s.get("band", 1.0), s.get("slope", 1.0), s.get("amount", 0.0)))
	m.set_shader_parameter("drift", s.get("drift", 0.0))
	m.set_shader_parameter("ripples", b.get("ripples", 0.0))
	m.set_shader_parameter("ice", b.get("ice", 0.0))
	m.set_shader_parameter("puddles", b.get("puddles", 0.0))
	m.set_shader_parameter("moor", b.get("moor", 0.0))
	m.set_shader_parameter("patchy", b.get("patchy", 0.4))
	m.set_shader_parameter("tufts", b.get("tufts", 0.0))
	var gr: Array = b.get("growth", [0.4, 9.0, 0.3])
	m.set_shader_parameter("growth", Vector4(gr[0], y0 + (y1 - y0) * float(gr[1]), maxf(40.0, (y1 - y0) * 0.15), gr[2]))
	var st: Array = b.get("strata", [4.0, 0.0])
	var sl: Array = b.get("steep", [0.65, 1.0])
	m.set_shader_parameter("strata", Vector2(st[0], st[1]))
	m.set_shader_parameter("steep", Vector2(sl[0], sl[1]))


## The colours of the woods beyond the grid (land_woods.gdshader): the canopy's.
static func apply_woods(m: ShaderMaterial, name: String, snow_line: float) -> void:
	var b := of(name)
	for q: Array in [["lush", 0.0], ["dry", 1.0]]:
		var c := colour(name, "canopy", q[1])
		m.set_shader_parameter(q[0], Vector3(c.r, c.g, c.b))
	var s: Dictionary = b.get("snow", {})
	m.set_shader_parameter("snow", Vector4(snow_line if s.has("line") else -1e5, s.get("band", 1.0), 1.0, s.get("amount", 0.0)))


static func apply_water(m: ShaderMaterial, name: String) -> void:
	var w: Array = of(name).get("water", [0x223030, 0x4a4a38, 1.0])
	m.set_shader_parameter("water_deep", Color.hex((int(w[0]) << 8) | 255))
	m.set_shader_parameter("water_shallow", Color.hex((int(w[1]) << 8) | 255))
	m.set_shader_parameter("water_clear", w[2])
	for q: Array in [["wood_look", "canopy", 0.45], ["land_look", "open", 0.9], ["rock_look", "cliff", 0.9]]:
		var c := colour(name, q[1], 0.4)
		m.set_shader_parameter(q[0], Vector3(c.r, c.g, c.b) * float(q[2]))
