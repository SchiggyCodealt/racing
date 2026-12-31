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
##   water  [deep colour, shallow colour, m one sees down, (v8.3) 1 = milky with stone dust]
##   (v8.3, the walled tracks' places)
##   lot, pave   roles: asphalt lots and paving, where land_lots.bin (tools/land/look.py) or a town's blocks say so
##   fields  [size of the patchwork's tile m, how much 0..1, from so far off the road m, width of a hedge m (< 0: none)] and
##   crops   up to six of [share, role whose photo it takes, colour, dry colour, rows m apart (0: none), how strong 0..1, share of bare
##           ground between them, stripes of the mower 0..1]; on the map itself (land.gd: laid_out) only their colours, softly, since
##           plants.py and town.py lay out the real ones there;  soil: the colour between the rows;  streets: the lanes are a town's streets
##   worn    how wide the bare strip beside the road is (1 = usual; 0 = grass up to it, as on a circuit);  mown    0..1: stripes along the road;  drills 0..1: halves of blast holes on the rock
##   shore   [sand up to so many m over the sea, wet up to m];  sea: see apply_sea();  lights 0..1: lamps in the land far away, and in the water
##   (v8.4) tree_line  m over the lowest ground of the grid, instead of growth's share;  valley 0..1: beyond the map woods stand on the slopes only;
##   fields_top  [m over the lowest ground, slope]: no patchwork above and on steeper land
##   steep  [from, to]: slopes (m per m) where the soil ends and rock begins;  patchy 0..1: how much "patch" there is
extends RefCounted

const LAYERS := {"grass": 0, "straw": 1, "leaves": 2, "litter": 3, "mud": 4, "earth": 5, "scree": 6, "rock": 7, "strata": 8,
	"sand": 9, "clay": 10, "snow": 11, "ice": 12, "moor": 13, "spruce": 14, "crowns": 15, "tussock": 16, "waste": 17, "boulders": 18, "crag": 19,
	"turf": 20, "asphalt": 21, "paving": 22, "quarry": 23, "seacliff": 24, "damp": 25}
## Mean colour (linear) of every layer, printed by textures.py.
const MEAN: Array[Vector3] = [Vector3(0.2247, 0.1853, 0.1191), Vector3(0.3392, 0.2694, 0.2057), Vector3(0.1360, 0.0919, 0.0463),
	Vector3(0.1765, 0.1304, 0.0712), Vector3(0.0819, 0.0645, 0.0428), Vector3(0.1613, 0.1166, 0.0767), Vector3(0.2068, 0.1830, 0.1517),
	Vector3(0.1863, 0.1397, 0.1020), Vector3(0.1497, 0.0916, 0.0561), Vector3(0.2417, 0.2014, 0.1465), Vector3(0.4754, 0.3297, 0.2114),
	Vector3(0.7570, 0.7744, 0.7833), Vector3(0.0901, 0.1558, 0.1849), Vector3(0.1152, 0.0959, 0.0634), Vector3(0.0428, 0.0603, 0.0306),
	Vector3(0.1149, 0.1279, 0.0517), Vector3(0.0769, 0.0678, 0.0424), Vector3(0.1203, 0.0989, 0.0860), Vector3(0.1669, 0.1564, 0.1207),
	Vector3(0.2866, 0.2735, 0.2563), Vector3(0.0831, 0.0889, 0.0565), Vector3(0.0872, 0.0863, 0.0787), Vector3(0.1744, 0.1406, 0.1063),
	Vector3(0.2762, 0.1930, 0.1184), Vector3(0.3283, 0.2754, 0.2343), Vector3(0.1331, 0.1087, 0.0757)]
## What a layer looks like from further off: the photo from the air and its size (m); the rest: the photo itself, 8 times as large.
const FROM_AIR := {"grass": ["tussock", 15.0], "straw": ["tussock", 19.0], "litter": ["tussock", 17.0], "mud": ["waste", 20.0],
	"earth": ["waste", 21.0], "rock": ["crag", 26.0], "turf": ["tussock", 13.0], "seacliff": ["seacliff", 38.0], "quarry": ["quarry", 44.0]}
const ROLES: PackedStringArray = ["open", "patch", "woods", "stones", "cliff", "verge", "wet", "cap", "canopy", "lot", "pave"]
const LOT := ["asphalt", 3.4, 0x55554f, 0x6a6963, 0.8, 0.85]
const PAVE := ["paving", 2.6, 0x87807a, 0x9a938a, 0.8, 0.8]
const LAWN := ["turf", 1.5, 0x4a5730, 0x65673f, 0.9, 0.95]
const OAKS := ["crowns", 60.0, 0x2c3b1b, 0x4b5729, 1.0, 1.0]
const BEACH := ["sand", 2.6, 0xc6ad80, 0xd8c298, 0.6, 0.95]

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
	# (v8.3) the walled tracks' places (docs/3d-walled.md)
	"farmland": {
		"open": ["turf", 1.5, 0x4f652e, 0x6e783f, 0.9, 0.95], "patch": ["grass", 2.6, 0x5c7030, 0x807d42, 1.0, 0.95],
		"woods": ["litter", 2.9, 0x3b3421, 0x4c412b, 1.0, 0.95], "stones": ["scree", 3.1, 0x625f55, 0x7a7568, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x57523f, 0x726a55, 1.1, 0.85], "verge": ["earth", 3.0, 0x6a573d, 0x826c4e, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x40361f, 0x574a2f, 1.0, 0.45], "cap": BEACH, "canopy": OAKS, "tufts": 0.16, "mown": 0.20,
		"growth": [0.20, 9.0, 0.0], "water": [0x26322a, 0x565a3c, 1.1], "steep": [0.8, 1.2], "patchy": 0.35, "moor": 0.1,
		"fields": [2300.0, 1.0, 34.0, 2.6], "soil": 0x7a6143, "crops": [
			[0.28, "open", 0x55702d, 0x707c3b, 0.0, 0.0, 0.0, 0.0], [0.17, "open", 0x758a3e, 0x909650, 0.0, 0.0, 0.0, 0.20],
			[0.12, "patch", 0xa39a28, 0xbcae3a, 0.0, 0.0, 0.0, 0.0], [0.18, "patch", 0x939248, 0xb3a55c, 2.0, 0.22, 0.35, 0.0],
			[0.12, "open", 0x4a702c, 0x5f8038, 0.8, 0.75, 0.42, 0.0], [0.13, "verge", 0x6d5439, 0x826849, 0.9, 0.25, 0.5, 0.0]],
	},
	"vineyards": {
		"open": ["grass", 2.6, 0x67683a, 0x8b7e4c, 1.0, 0.95], "patch": ["straw", 2.8, 0x8d7b4c, 0xa8945f, 0.9, 0.95],
		"woods": ["litter", 2.9, 0x4a3d28, 0x5e4e34, 1.0, 0.95], "stones": ["scree", 3.1, 0x887a62, 0xa0927a, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x86775e, 0xa3937a, 1.2, 0.85], "verge": ["earth", 3.0, 0x86694a, 0x9d805e, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x584630, 0x725d42, 1.0, 0.45], "cap": BEACH, "canopy": ["crowns", 60.0, 0x36421f, 0x59602f, 1.0, 1.0],
		"moor": 0.1, "tufts": 0.2, "growth": [0.42, 9.0, 0.05], "water": [0x33463a, 0x6c6e4c, 1.0], "steep": [0.75, 1.1], "patchy": 0.5,
		"fields": [1900.0, 1.0, 26.0, 1.6], "soil": 0x94744f, "crops": [
			[0.44, "open", 0x43562a, 0x5e6c34, 2.5, 1.0, 0.48, 0.0], [0.11, "open", 0x5e684c, 0x788062, 7.0, 0.8, 0.55, 0.0],
			[0.17, "patch", 0xa28d58, 0xb8a169, 0.0, 0.0, 0.0, 0.18], [0.08, "open", 0x9c8724, 0xb69c2e, 0.8, 0.45, 0.35, 0.0],
			[0.08, "open", 0x5d4c7c, 0x786691, 1.8, 0.95, 0.34, 0.0], [0.12, "verge", 0x8c6848, 0xa27f5c, 0.9, 0.25, 0.5, 0.0]],
	},
	"speedway": {
		"open": LAWN, "patch": ["grass", 2.6, 0x5d6535, 0x7b7445, 1.0, 0.95],
		"woods": ["litter", 2.9, 0x443a2a, 0x574b38, 1.0, 0.95], "stones": ["scree", 3.1, 0x6c665a, 0x847d6f, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x6e5a44, 0x86705a, 1.1, 0.85], "verge": ["earth", 3.0, 0x7d6148, 0x94785c, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x4a3c28, 0x64543a, 1.0, 0.45], "cap": BEACH, "canopy": ["spruce", 60.0, 0x26331d, 0x3d4928, 1.0, 1.0],
		"moor": 0.1, "tufts": 0.12, "mown": 0.26, "growth": [0.80, 9.0, 0.0], "water": [0x26363a, 0x5c6248, 1.3], "steep": [0.8, 1.2], "patchy": 0.25,
		"fields": [2600.0, 0.9, 330.0, -20.0], "soil": 0x86644a, "crops": [
			[0.45, "open", 0x566532, 0x6f703e, 0.0, 0.0, 0.0, 0.0], [0.3, "patch", 0x7b7844, 0x958a55, 0.0, 0.0, 0.0, 0.15],
			[0.25, "verge", 0x7c5c42, 0x92725a, 1.0, 0.3, 0.5, 0.0]],
	},
	"quarry": {
		"open": ["earth", 3.2, 0x74664a, 0x8e7f59, 1.0, 0.95], "patch": ["scree", 3.2, 0x756c57, 0x8f8469, 1.0, 0.93],
		"woods": ["litter", 2.9, 0x5a5034, 0x716443, 1.0, 0.95], "stones": ["scree", 3.6, 0x807258, 0x9b8c6f, 1.2, 0.9],
		"cliff": ["quarry", 9.0, 0x8b7452, 0xb5a486, 1.3, 0.88], "verge": ["earth", 2.6, 0x8b7a5e, 0xa09174, 0.7, 0.95],
		"wet": ["clay", 2.6, 0xa89a7c, 0xc2b698, 1.0, 0.7], "cap": BEACH, "canopy": ["crowns", 45.0, 0x434d29, 0x626737, 0.9, 1.0],
		"strata": [7.5, 0.42], "moor": 0.15, "tufts": 0.08, "drills": 0.4, "growth": [0.45, 9.0, 0.2],
		"water": [0x0c7c86, 0x4fb8ac, 2.2, 1.0], "steep": [0.62, 0.95], "patchy": 0.5,
	},
	"bay": {
		"open": ["grass", 2.6, 0x565b34, 0x776f46, 1.0, 0.95], "patch": ["earth", 3.0, 0x7f6d51, 0x988467, 1.0, 0.95],
		"woods": ["litter", 2.9, 0x4c4029, 0x625236, 1.0, 0.95], "stones": ["scree", 3.1, 0x8f8571, 0xaca18b, 1.0, 0.9],
		"cliff": ["rock", 7.0, 0x8d826e, 0xb0a48c, 1.3, 0.85], "verge": ["earth", 3.0, 0x99866a, 0xb09d80, 0.8, 0.95],
		"wet": ["mud", 2.2, 0x574a34, 0x706048, 1.0, 0.45], "cap": ["sand", 2.6, 0xb39c76, 0xc9b38c, 0.8, 0.95],
		"canopy": ["crowns", 55.0, 0x2f3f1d, 0x505b2d, 1.0, 1.0], "moor": 0.2, "tufts": 0.18, "growth": [0.55, 9.0, 0.25],
		"water": [0x2b4c46, 0x6c7450, 1.0], "steep": [0.72, 1.05], "patchy": 0.45, "shore": [1.5, 0.45], "lights": 0.06,
		"sea": {"deep": 0x0c3857, "shallow": 0x24808a, "clear": 3.0, "chop": 0.55, "surf": 0.35, "caps": 0.0},
	},
	"cliffs": {
		"open": ["turf", 1.5, 0x475130, 0x626241, 1.0, 0.95], "patch": ["grass", 2.4, 0x5b5c33, 0x7a6e42, 1.1, 0.95],
		"woods": ["litter", 2.9, 0x3a331f, 0x4a3f2a, 1.0, 0.95], "stones": ["scree", 3.1, 0x4c4842, 0x676158, 1.0, 0.9],
		"cliff": ["seacliff", 9.0, 0x3b352e, 0x665d50, 1.5, 0.85], "verge": ["earth", 3.0, 0x685843, 0x806f57, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x3c3322, 0x524632, 1.0, 0.45], "cap": ["sand", 2.8, 0x7d6f58, 0x94866c, 0.8, 0.95],
		"canopy": ["crowns", 50.0, 0x33401f, 0x565c30, 0.9, 1.0], "strata": [5.5, 0.35], "moor": 0.25, "tufts": 0.14,
		"growth": [0.10, 9.0, 0.12], "water": [0x26322e, 0x545a44, 1.0], "steep": [0.80, 1.15], "patchy": 0.45, "shore": [1.7, 0.7],
		"fields": [1300.0, 0.85, 70.0, 1.5], "soil": 0x6d5942, "crops": [
			[0.42, "open", 0x4e612e, 0x656d3a, 0.0, 0.0, 0.0, 0.0], [0.26, "patch", 0x5c6634, 0x7a7443, 0.0, 0.0, 0.0, 0.0],
			[0.16, "open", 0x6b773c, 0x828049, 0.0, 0.0, 0.0, 0.14], [0.16, "patch", 0x82794a, 0x99895a, 0.0, 0.0, 0.0, 0.0]],
		"sea": {"deep": 0x16343e, "shallow": 0x46716a, "clear": 2.3, "chop": 1.75, "surf": 1.2, "caps": 0.8},
	},
	"beach": {
		"open": ["grass", 2.6, 0x757a42, 0x988d5a, 1.0, 0.95], "patch": ["sand", 2.6, 0xb9a176, 0xd0b98d, 0.8, 0.95],
		"woods": ["litter", 2.9, 0x5a4c33, 0x726145, 1.0, 0.95], "stones": ["scree", 3.1, 0x968a74, 0xb0a38c, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x9a8262, 0xb59d7c, 1.2, 0.85], "verge": ["sand", 2.6, 0xc0a87c, 0xd4bd92, 0.8, 0.95],
		"wet": ["damp", 2.4, 0x94805d, 0xab9570, 0.8, 0.5], "cap": BEACH, "canopy": ["crowns", 55.0, 0x3a4924, 0x5c6434, 1.0, 1.0],
		"ripples": 0.22, "moor": 0.1, "tufts": 0.16, "growth": [0.38, 9.0, 0.0], "water": [0x2a4a44, 0x7a7c58, 1.0], "steep": [0.7, 1.0],
		"patchy": 0.45, "shore": [4.2, 0.6],
		"fields": [2100.0, 0.7, 260.0, 1.4], "soil": 0xa08a64, "crops": [
			[0.45, "open", 0x6a723c, 0x8a8350, 0.0, 0.0, 0.0, 0.0], [0.35, "patch", 0x8f8455, 0xa89a68, 0.0, 0.0, 0.0, 0.1],
			[0.20, "open", 0x5a6c34, 0x70783f, 1.2, 0.5, 0.4, 0.0]],
		"sea": {"deep": 0x0b4a72, "shallow": 0x2da6aa, "clear": 5.5, "chop": 0.7, "surf": 1.0, "caps": 0.12},
	},
	"city": {
		"open": ["turf", 1.6, 0x3f4c27, 0x525a33, 0.9, 0.95], "patch": ["grass", 2.4, 0x454c2a, 0x5b5937, 1.0, 0.95],
		"woods": ["litter", 2.9, 0x3a3224, 0x4b4130, 1.0, 0.95], "stones": ["scree", 3.1, 0x5f5d58, 0x767369, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x5c5a55, 0x74716a, 1.0, 0.85], "verge": ["asphalt", 3.4, 0x53534f, 0x64635e, 0.8, 0.85],
		"wet": ["mud", 2.2, 0x35302a, 0x48423a, 1.0, 0.4], "cap": BEACH, "canopy": ["crowns", 50.0, 0x26311a, 0x3b4424, 1.0, 1.0],
		"tufts": 0.06, "growth": [0.22, 9.0, 0.0], "water": [0x10191c, 0x2a322e, 0.9], "steep": [0.8, 1.2], "patchy": 0.3, "puddles": 0.35,
		"fields": [1500.0, 1.0, 9.0, -20.0], "streets": 1.0, "soil": 0x4a4a48, "lights": 1.0, "crops": [
			[0.34, "lot", 0x4c4c49, 0x5d5c58, 0.0, 0.0, 0.0, 0.0], [0.36, "pave", 0x74706a, 0x88837b, 0.0, 0.0, 0.0, 0.0],
			[0.30, "open", 0x3f4c27, 0x525a33, 0.0, 0.0, 0.0, 0.1]],
	},
	# (v8.4) the real circuits (docs/3d-circuits.md); their fields on the map itself are the real ones (tools/land/nature.py), its crops the ones of the
	# patchwork beyond: 0 pasture, 1 mown in stripes, 2 wheat, 3 rape or maize, 4 cut hay or stubble, 5 the young or bare field
	"parkland": {
		"open": ["turf", 1.5, 0x475d32, 0x616d40, 0.9, 0.95], "patch": ["grass", 2.6, 0x566634, 0x777648, 1.0, 0.95],
		"woods": ["litter", 2.9, 0x3b3421, 0x4c412b, 1.0, 0.95], "stones": ["scree", 3.1, 0x6a675c, 0x827d70, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x57523f, 0x726a55, 1.1, 0.85], "verge": ["earth", 3.0, 0x6d5d43, 0x867354, 1.0, 0.95],
		"wet": ["mud", 2.2, 0x40361f, 0x574a2f, 1.0, 0.45], "cap": BEACH, "canopy": OAKS, "tufts": 0.12, "mown": 0.40, "worn": 0.0,
		"lot": ["asphalt", 3.4, 0x5b5b57, 0x6e6d68, 0.8, 0.88], "pave": ["asphalt", 5.5, 0x85827a, 0x9b978c, 0.9, 0.9],
		"growth": [0.20, 9.0, 0.0], "water": [0x26322a, 0x565a3c, 1.1], "steep": [0.8, 1.2], "patchy": 0.22, "moor": 0.08,
		"fields": [2300.0, 1.0, 34.0, 2.6], "soil": 0x7a6143, "crops": [
			[0.26, "open", 0x56702e, 0x727c3d, 0.0, 0.0, 0.0, 0.0], [0.12, "open", 0x55722d, 0x6f7f3c, 0.0, 0.0, 0.0, 0.30],
			[0.27, "patch", 0xa08d4c, 0xb9a35e, 2.0, 0.16, 0.30, 0.0], [0.13, "patch", 0x7f8a3a, 0x9c9a48, 0.0, 0.0, 0.0, 0.0],
			[0.10, "patch", 0xab9a5e, 0xc0af74, 0.0, 0.0, 0.0, 0.16], [0.12, "open", 0x4a702c, 0x5f8038, 0.8, 0.75, 0.42, 0.0]],
	},
	"styria": {
		"open": ["turf", 1.5, 0x4b6230, 0x697440, 1.0, 0.92], "patch": ["grass", 2.6, 0x586a34, 0x747642, 1.0, 0.93],
		"woods": ["litter", 2.9, 0x382f1e, 0x483d29, 1.0, 0.95], "stones": ["scree", 3.1, 0x66645d, 0x7f7b71, 1.0, 0.9],
		"cliff": ["rock", 7.0, 0x57544d, 0x7a756b, 1.3, 0.85], "verge": ["earth", 3.0, 0x64543c, 0x7d6b50, 1.0, 0.93],
		"wet": ["mud", 2.2, 0x3b321f, 0x52452d, 1.0, 0.4], "cap": SNOW, "canopy": ["spruce", 54.0, 0x24331c, 0x3a4a28, 1.0, 1.0],
		"lot": ["asphalt", 3.4, 0x575754, 0x6b6a66, 0.8, 0.82], "pave": ["scree", 4.2, 0x8a867b, 0xa09b8e, 0.7, 0.9],
		"snow": {"line": true, "band": 260.0, "slope": 1.05, "drift": 0.92, "amount": 0.92}, "moor": 0.12, "tufts": 0.14, "mown": 0.44, "worn": 0.0,
		"growth": [0.92, 4.0, 0.34], "tree_line": 1130.0, "valley": 1.0, "water": [0x24403a, 0x5d7560, 1.5], "steep": [0.80, 1.20], "patchy": 0.25,
		"fields": [1700.0, 1.0, 34.0, 1.6], "fields_top": [420.0, 0.30], "soil": 0x6f5a40, "crops": [
			[0.42, "open", 0x4f6931, 0x6c773f, 0.0, 0.0, 0.0, 0.0], [0.16, "open", 0x506e31, 0x6a7c3e, 0.0, 0.0, 0.0, 0.36],
			[0.14, "patch", 0xa59250, 0xbca763, 2.0, 0.16, 0.30, 0.0], [0.14, "open", 0x456b29, 0x5a7c35, 0.8, 0.7, 0.42, 0.0],
			[0.10, "patch", 0x8f9a4e, 0xaaa95e, 0.0, 0.0, 0.0, 0.22], [0.04, "verge", 0x6a553c, 0x7e694c, 0.9, 0.25, 0.5, 0.0]],
	},
	"sarthe": {
		"open": ["grass", 2.6, 0x59652f, 0x80794a, 1.0, 0.95], "patch": ["straw", 2.8, 0x776d43, 0x948457, 0.9, 0.95],
		"woods": ["litter", 2.9, 0x47392a, 0x5d4b35, 1.0, 0.95], "stones": ["scree", 3.1, 0x7a725f, 0x938a75, 1.0, 0.9],
		"cliff": ["rock", 6.0, 0x7a6a4e, 0x938265, 1.1, 0.85], "verge": ["earth", 2.8, 0x83704f, 0x9f8a66, 0.9, 0.95],
		"wet": ["mud", 2.2, 0x453a26, 0x5e5036, 1.0, 0.45], "cap": BEACH, "canopy": ["crowns", 60.0, 0x2c381c, 0x4b5429, 1.0, 1.0],
		"lot": ["asphalt", 3.4, 0x5c5a55, 0x716e67, 0.8, 0.88], "pave": ["sand", 2.8, 0xa0906e, 0xb8a785, 0.8, 0.95],
		"moor": 0.12, "tufts": 0.20, "mown": 0.20, "worn": 0.25, "growth": [0.60, 9.0, 0.0], "water": [0x26302a, 0x5c5a3e, 1.1], "steep": [0.8, 1.2], "patchy": 0.42,
		"fields": [2000.0, 1.0, 34.0, 2.4], "soil": 0x8f7a56, "crops": [
			[0.36, "open", 0x5e6c33, 0x807d47, 0.0, 0.0, 0.0, 0.0], [0.08, "open", 0x5a7031, 0x777d42, 0.0, 0.0, 0.0, 0.24],
			[0.18, "patch", 0xa89250, 0xbfa863, 2.0, 0.18, 0.32, 0.0], [0.22, "open", 0x4a6a2c, 0x5f7a36, 0.8, 0.75, 0.42, 0.0],
			[0.10, "patch", 0xa3935a, 0xb9a76c, 0.0, 0.0, 0.0, 0.14], [0.06, "verge", 0x8b7450, 0xa38b64, 0.9, 0.25, 0.5, 0.0]],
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
	var inv := PackedVector3Array()
	for r in ROLES:
		var e: Array = b.get(r, PAVE if r == "pave" else LOT)
		var l: int = LAYERS[e[0]]
		inv.append(Vector3.ONE / MEAN[l])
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
	m.set_shader_parameter("role_i", inv)
	_apply_fields(m, b)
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
	m.set_shader_parameter("growth", Vector4(gr[0], y0 + float(b.get("tree_line", (y1 - y0) * float(gr[1]))), 130.0 if b.has("tree_line") else maxf(40.0, (y1 - y0) * 0.15), gr[2]))
	m.set_shader_parameter("valley", b.get("valley", 0.0))
	var ft: Array = b.get("fields_top", [])
	if not ft.is_empty():
		m.set_shader_parameter("fields_top", Vector2(y0 + float(ft[0]), ft[1]))
	var st: Array = b.get("strata", [4.0, 0.0])
	var sl: Array = b.get("steep", [0.65, 1.0])
	m.set_shader_parameter("strata", Vector2(st[0], st[1]))
	m.set_shader_parameter("steep", Vector2(sl[0], sl[1]))


static func _apply_fields(m: ShaderMaterial, b: Dictionary) -> void:
	m.set_shader_parameter("mown", b.get("mown", 0.0))
	m.set_shader_parameter("worn_edge", b.get("worn", 1.0))
	m.set_shader_parameter("drills", b.get("drills", 0.0))
	m.set_shader_parameter("lights", b.get("lights", 0.0))
	if not b.has("fields"):
		return
	var fi: Array = b.fields
	m.set_shader_parameter("fields_tex", load("res://assets/real/tex/tr_wild/fields.png"))
	m.set_shader_parameter("fields", Vector4(fi[0], fi[1], fi[2], fi[3]))
	m.set_shader_parameter("streets", b.get("streets", 0.0))
	var s := _lin(b.soil)
	m.set_shader_parameter("crop_soil", Vector3(s.r, s.g, s.b))
	var a := PackedVector4Array()
	var d := PackedVector4Array()
	var c := PackedVector4Array()
	var upto := 0.0
	for i in 6:
		var e: Array = b.crops[mini(i, (b.crops as Array).size() - 1)]
		upto = upto + float(e[0]) if i < (b.crops as Array).size() else 9.0
		var u := _lin(e[2])
		var v := _lin(e[3])
		a.append(Vector4(u.r, u.g, u.b, upto))
		d.append(Vector4(v.r, v.g, v.b, ROLES.find(e[1])))
		c.append(Vector4(e[4], e[5], e[6], e[7]))
	m.set_shader_parameter("crop_a", a)
	m.set_shader_parameter("crop_b", d)
	m.set_shader_parameter("crop_c", c)


## The sea's edge on the land, for a place with a sea at `level` (site.json).
static func apply_shore(m: ShaderMaterial, name: String, level: float) -> void:
	var s: Array = of(name).get("shore", [1.5, 0.5])
	m.set_shader_parameter("tide", Vector4(level, s[0], s[1], 1.0))


## The sea (land_sea.gdshader). A biome's "sea": colour of deep water; colour of light scattered in shallow water; m one sees down; chop:
## how rough; surf: breakers on the sand; caps: white horses outside.
static func apply_sea(m: ShaderMaterial, name: String) -> void:
	var b := of(name)
	var s: Dictionary = b.get("sea", TABLE["bay"]["sea"])
	m.set_shader_parameter("deep", Color.hex((int(s.deep) << 8) | 255))
	m.set_shader_parameter("shallow", Color.hex((int(s.shallow) << 8) | 255))
	for k: String in ["clear", "chop", "surf", "caps"]:
		m.set_shader_parameter(k, s[k])
	for q: Array in [["bed", "cap", 0.8], ["wood_look", "canopy", 0.45], ["land_look", "open", 0.9], ["rock_look", "cliff", 0.8]]:
		var c := colour(name, q[1], 0.4)
		m.set_shader_parameter(q[0], Vector3(c.r, c.g, c.b) * float(q[2]))
	m.set_shader_parameter("lights", b.get("lights", 0.0))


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
	m.set_shader_parameter("milky", w[3] if w.size() > 3 else 0.0)
	m.set_shader_parameter("lights", of(name).get("lights", 0.0))
	for q: Array in [["wood_look", "canopy", 0.45], ["land_look", "open", 0.9], ["rock_look", "cliff", 0.9]]:
		var c := colour(name, q[1], 0.4)
		m.set_shader_parameter(q[0], Vector3(c.r, c.g, c.b) * float(q[2]))
