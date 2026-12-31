## road_look.gd (v8.2): how the road of an off-road track looks, along its length: worked out once a track from its data.
## ------------------------------------------------------------------
## Everything follows rules (surface, curvature, bank, jumps, barriers), so it works on any road:
##   var k := RoadLook.of(site, ctx)
##   k.lat, k.brake, k.power        the racing line (data/sites/<id>/road_line.json of tools/land/road_look.py, else guessed here)
##   k.w1, k.w2                     how much of the road is the first and the second loose surface (Surfaces.slots), blended wider
##                                  than the physics does; the rest is asphalt
##   k.v1, k.v2                     what lies beside the asphalt there: the loose surface that is nearest along the road; snow only
##                                  where the land has it (a track with one loose surface has a shoulder of gravel as its second)
##   k.near                         how much of it the tyres and the wind have carried onto the asphalt
##   k.bend                         how sharp the corner is, 0..1;  k.snow  snow about, 0..1
##   k.ridge_l, k.ridge_r           m: the ridge of loose stuff beside the road (snow bank, sand, gravel windrow, earth bank)
##   k.edge(i, side, e) -> Vector3  a point on the ground e m outside the road's edge, on the verge as it is drawn
##   k.foot(x, z) -> float          the ground at (x, z) as it is drawn (road, verge or land): what stands there stands on this
##   k.place                        PLACES entry: colours, paint, barriers, signs
## (v8.3) The walled tracks (k.walled: barriers at both edges all the way) are drawn by road_race.gd and what it calls, from their
## rows in WALLED and k.plan (road_plan.gd: kerbs, kinds of barrier, bridges, the tunnel, lamps ...).
## (v8.4) So are the real circuits (k.circuit: BuiltTrack.edges), whose barriers stand back from the road: k.edges (road_edges.gd) says
## what lies between; their roads are road_circuit.gd's.
extends RefCounted

const Self = preload("res://world/wild/road_look.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const Plan = preload("res://world/wild/road_plan.gd")
const VNoise = preload("res://world/noise.gd")
const RoadEdges = preload("res://world/wild/road_edges.gd")
const Biomes = preload("res://world/wild/land_biomes.gd")
const KINDS := {"shoulder": 1, "dirt": 0, "gravel": 1, "sand": 2, "snow": 3, "ice": 4, "mud": 5}
const MAPS: PackedStringArray = ["wr_dirt", "wr_gravel", "wr_sand", "wr_snow", "wr_ice", "wr_mud"]
## the ridge beside the road (m) that each surface leaves
const RIDGE := {"asphalt": 0.0, "dirt": 0.10, "gravel": 0.13, "sand": 0.24, "snow": 0.54, "ice": 0.38, "mud": 0.20, "shoulder": 0.05}
## the verge's columns, m beyond the road's edge
const COLS: PackedFloat32Array = [0.0, 0.22, 0.55, 0.95, 1.45, 2.1, 3.0]
const TALUS := 0.62  # how steep loose earth lies

## Colours are sRGB. centre = [dash, period (m), half width, half gap of a double line], edge = [m from the edge, half width];
## barriers = [where the land falls away, elsewhere] (road_barriers.gd), ends = what closes their open ends; poles = "snow" (where
## snow lies) or "post" beside the road, `every` m; yellow: corner signs in yellow; rust, dirty: of the kit (road_kit.gd);
## aged: how cracked and mended its asphalt is, 0..1.
const PLACES := {
	"alpine": {"dirt": "#7b6a52", "gravel": "#7f7a70", "snow": "#e9eef4", "tone": "#66645f", "paint": "#cfcec6", "centre": [3.0, 12.0, 0.06, 0.0], "edge": [0.40, 0.06], "worn": 0.40, "aged": 0.55,
		"barriers": ["rail", "wood"], "ends": "bale", "poles": "snow"},
	"pass": {"dirt": "#75695a", "gravel": "#7a766e", "snow": "#e8edf3", "tone": "#605f5c", "paint": "#cfcec6", "centre": [3.0, 12.0, 0.06, 0.0], "edge": [0.40, 0.06], "worn": 0.44, "aged": 0.60,
		"barriers": ["parapet", "rail"], "ends": "tyre_stack", "poles": "snow"},
	"desert": {"dirt": "#966f54", "gravel": "#967a62", "sand": "#bd9063", "tone": "#7a746b", "paint": "#c9992e", "centre": [3.0, 12.0, 0.055, 0.0], "edge": [0.0, 0.0], "worn": 0.46, "aged": 0.65,
		"barriers": ["rail_wood", "blocks"], "ends": "tyre_stack", "poles": "post", "every": 48.0, "yellow": true, "rust": 0.35, "dirty": 1.0},
	"canyon": {"dirt": "#92654d", "gravel": "#926f58", "sand": "#b98760", "tone": "#6f6861", "paint": "#c9952b", "centre": [60.0, 60.0, 0.05, 0.12], "edge": [0.45, 0.05], "worn": 0.42, "aged": 0.75,
		"barriers": ["rail_rust", "rail_wood"], "ends": "bale", "poles": "post", "every": 48.0, "yellow": true, "rust": 0.6, "dirty": 1.0},
	"autumn": {"dirt": "#5b4b3b", "gravel": "#7a7163", "mud": "#4c3a2a", "tone": "#565550", "paint": "#cfcec6", "centre": [3.0, 8.0, 0.05, 0.0], "edge": [0.0, 0.0], "worn": 0.52, "aged": 0.50,
		"barriers": ["wood", "stone"], "ends": "bale", "poles": "post", "sign": "deer"},
	"arctic": {"dirt": "#6d6458", "gravel": "#8f8e8c", "snow": "#e6ebf3", "ice": "#a9c0cc", "tone": "#5a5b5e", "paint": "#c9cac8", "centre": [3.0, 12.0, 0.06, 0.0], "edge": [0.0, 0.0], "worn": 0.55, "aged": 0.55,
		"barriers": ["rail", "rail"], "ends": "tyre_stack", "poles": "snow", "sign": "deer"},
	"highland": {"dirt": "#685c4c", "gravel": "#78746b", "snow": "#e7ecf2", "tone": "#5f6060", "paint": "#d2d1ca", "centre": [2.0, 8.0, 0.05, 0.0], "edge": [0.0, 0.0], "worn": 0.46, "aged": 0.60,
		"barriers": ["stone", "stone"], "ends": "bale", "poles": "snow"},
	"pinewood": {"dirt": "#83694c", "gravel": "#8b7f6b", "sand": "#b49b74", "tone": "#61605c", "paint": "#cfcec6", "centre": [3.0, 12.0, 0.055, 0.0], "edge": [0.0, 0.0], "worn": 0.5, "aged": 0.40,
		"barriers": ["wood", "rail_wood"], "ends": "bale", "poles": "post", "sign": "deer"},
	"dunes": {"dirt": "#ac8e66", "gravel": "#a59072", "sand": "#c3a57d", "tone": "#827b70", "paint": "#d0cbbb", "centre": [3.0, 12.0, 0.055, 0.0], "edge": [0.0, 0.0], "worn": 0.5, "aged": 0.30,
		"barriers": ["blocks", "blocks"], "ends": "tyre_stack", "poles": "post", "every": 48.0, "yellow": true, "dirty": 1.0},
	"frozen": {"dirt": "#6d6458", "gravel": "#8f8e8c", "snow": "#e8edf4", "ice": "#a9c0cc", "tone": "#5c5d60", "paint": "#c9cac8", "centre": [3.0, 12.0, 0.06, 0.0], "edge": [0.0, 0.0], "worn": 0.55, "aged": 0.50,
		"barriers": ["rail", "wood"], "ends": "bale", "poles": "snow", "sign": "snow"},
	"jungle": {"dirt": "#84492c", "gravel": "#7f573d", "mud": "#684432", "tone": "#54534e", "paint": "#c8c6bb", "centre": [3.0, 8.0, 0.05, 0.0], "edge": [0.0, 0.0], "worn": 0.58, "aged": 0.70,
		"barriers": ["rail_rust", "blocks"], "ends": "tyre_stack", "poles": "post", "rust": 0.65, "dirty": 1.0},
}

## The tracks with walls. tone, paint, dirt, gravel, rust, dirty, yellow as above; and
##   dust [colour, how much 0..1] on the asphalt; rubber: how black the racing line, groove: how wide; aged; joints: m between joints across; lanes: m, a
##   motorway's lanes; wet: 0..1 after rain; stone: of its cobbles; cobbles: true = in its towns, or the kinds of spot they lie round
##   centre, edge: painted lines as above; kerbs: two colours; apron: m of it beside the road; band [m, colour]: painted inner edge
##   street: "all" or the spots round which the road is a street (crossings, covers); zebra: false = none
##   walls: road_plan.gd _wall(); club: the tints of painted steel and blocks, belts: of the tyre walls
##   lamps {piece, every (m), side, out (m from the edge), high, reach (of the arm), power, color, cone, light: energy of the real ones}
##   tunnel, gallery: m, how long; flyovers, footbridges: how many; bridge: "stone" or "steel"; row: its name on wr_names
##   lamp_glow, board_glow: how bright lamps and lit boards look (against the place's daylight)
##   boards: hoardings a km; brands: rows of tr_banners it uses; banner: share of the walls under printed cloth
const WALLED := {
	"farmland": {"dirt": "#6f5f49", "gravel": "#847c6c", "tone": "#525355", "paint": "#dcdcd6", "dust": ["#6d6350", 0.08], "rubber": 1.9, "groove": 6.0, "aged": 0.45,
		"centre": [0.0, 12.0, 0.0, 0.0], "edge": [0.45, 0.06], "kerbs": ["#1d6b3a", "#e6e5df"], "apron": 1.0, "dirty": 0.6, "rust": 0.10,
		"walls": {"base": ["club", "club", "armco", "club"], "outside": "tyres", "sharp": 130.0, "start": "club", "fence": ["start", "tyres"]}, "club": ["#1c5b33", "#dedfda"], "belts": ["#1c5b33", "#dedfda"],
		"footbridges": 1, "row": 0, "boards": 7.0, "banner": 0.22, "gantry": "#1c5b33"},
	"speedway": {"dirt": "#6b6455", "gravel": "#7d7a70", "tone": "#47484b", "paint": "#e4e4de", "dust": ["#5b564c", 0.06], "rubber": 1.2, "groove": 13.0, "aged": 0.25, "joints": 0.0,
		"centre": [0.0, 12.0, 0.0, 0.0], "edge": [0.35, 0.05], "band": [2.7, "#7d93a8"], "apron": 1.0, "dirty": 0.35,
		"walls": {"base": ["white"], "fence": ["outer", "start"]}, "club": ["#27457c", "#e8e8e6"], "belts": ["#b02020", "#dedfda"],
		"lamps": {"piece": "flood", "every": 118.0, "side": "outside", "out": 6.5, "high": 25.0, "reach": 0.4, "power": 3800.0, "color": "#f1f4ff", "cone": 0.0, "light": 420.0, "range": 95.0},
		"row": 1, "boards": 9.0, "banner": 0.34, "flags": true, "gantry": "#22252b", "lamp_glow": 14.0, "board_glow": 0.35},
	"quarry": {"dirt": "#a08a66", "gravel": "#a2947a", "tone": "#6e6a62", "paint": "#cfcab8", "dust": ["#b39c74", 0.42], "rubber": 0.75, "aged": 0.75,
		"centre": [0.0, 12.0, 0.0, 0.0], "edge": [0.40, 0.055], "kerbs": ["#c9582a", "#ded8c8"], "apron": 1.0, "dirty": 1.0, "rust": 0.30, "yellow": true,
		"walls": {"base": ["lego", "armco", "lego", "lego_high"], "outside": "tyres", "water": "armco", "start": "lego", "fence": ["lego_high"]}, "club": ["#c99a1c", "#1d1d1f"], "belts": ["#c9582a", "#d8d3c6"],
		"footbridges": 1, "bridge": "steel", "row": 2, "boards": 4.0, "banner": 0.12, "gantry": "#c9582a"},
	"vineyards": {"dirt": "#8a7050", "gravel": "#9a8a6e", "tone": "#6b6862", "paint": "#d8d6cc", "dust": ["#a08c6a", 0.17], "rubber": 0.55, "aged": 0.60, "stone": "#8f8371", "cobbles": true,
		"centre": [3.0, 12.0, 0.055, 0.0], "edge": [0.40, 0.055], "apron": 0.9, "dirty": 0.8, "rust": 0.25, "street": [],
		"walls": {"base": ["wood", "stone", "rail", "wood", "stone"], "outside": "bales", "town": "parapet", "water": "rail", "bridge": "stone", "start": "wood", "fence": []}, "club": ["#5c1730", "#e6dfc8"], "belts": ["#5c1730", "#e6dfc8"],
		"bridge": "stone", "row": 3, "boards": 1.6, "banner": 0.10, "gantry": "#5c1730"},
	"bay": {"dirt": "#8d8068", "gravel": "#a09a8c", "tone": "#54565a", "paint": "#e0ded6", "dust": ["#8a8272", 0.08], "rubber": 1.35, "aged": 0.45, "stone": "#92887a", "cobbles": ["mark:church"],
		"centre": [3.0, 9.0, 0.06, 0.0], "edge": [0.42, 0.06], "kerbs": ["#1f5fa8", "#e8e6df"], "apron": 2.2, "dirty": 0.5, "street": "all",
		"walls": {"base": ["concrete", "armco", "concrete"], "outside": "tecpro", "water": "sea", "bridge": "concrete", "start": "concrete", "fence": ["concrete", "tecpro"]}, "club": ["#2a6db0", "#dedfda"], "belts": ["#1f5fa8", "#e8e6df"],
		"lamps": {"piece": "prom", "every": 30.0, "side": "inland", "out": 1.5, "high": 4.3, "reach": 0.0, "power": 26.0, "color": "#ffd9a0", "cone": 0.0, "light": 6.0, "range": 16.0},
		"gallery": 88.0, "footbridges": 1, "bridge": "stone", "row": 4, "boards": 6.0, "banner": 0.40, "gantry": "#17408c", "lamp_glow": 5.0, "board_glow": 0.12},
	"cliffs": {"dirt": "#6f6450", "gravel": "#8a8576", "tone": "#484b4e", "paint": "#e4e3da", "dust": ["#8a8068", 0.15], "rubber": 1.15, "groove": 7.0, "aged": 0.72, "stone": "#77756f", "cobbles": true,
		"centre": [3.0, 9.0, 0.075, 0.0], "edge": [0.40, 0.07], "kerbs": ["#b02020", "#e6e5df"], "apron": 0.9, "dirty": 0.6, "rust": 0.35, "street": ["mark:harbour"],
		"walls": {"base": ["stone", "rail_posts", "stone"], "outside": "bales", "town": "parapet", "water": "rail_posts", "bridge": "parapet", "start": "rail_posts", "fence": []}, "club": ["#b02020", "#eeeeea"], "belts": ["#b02020", "#eeeeea"],
		"bridge": "stone", "row": 6, "boards": 1.6, "banner": 0.10, "gantry": "#e8e8e4"},
	"beach": {"dirt": "#c0a67c", "gravel": "#b8a98a", "sand": "#d3b98c", "tone": "#6a6966", "paint": "#e6e2d4", "dust": ["#cbb184", 0.26], "rubber": 0.75, "aged": 0.35,
		"centre": [3.0, 9.0, 0.06, 0.0], "edge": [0.40, 0.06], "kerbs": ["#d5a51c", "#1f5fa8"], "apron": 2.0, "dirty": 0.45, "street": "all", "yellow": true,
		"walls": {"base": ["rw"], "outside": "tyres", "ramp": "ramp", "bridge": "concrete", "fence": []}, "club": ["#c01c1c", "#eeeeea"], "belts": ["#d5a51c", "#1f5fa8"],
		"footbridges": 1, "row": 7, "boards": 6.0, "banner": 0.30, "gantry": "#e2b21e", "show": true, "lamp_glow": 2.2},
	"city": {"dirt": "#5b5a57", "gravel": "#6b6a68", "tone": "#44464a", "paint": "#e8e8e2", "dust": ["#55534e", 0.05], "rubber": 0.55, "aged": 0.40, "joints": 12.0, "lanes": 3.6, "wet": 0.78,
		"centre": [0.0, 18.0, 0.0, 0.0], "edge": [0.40, 0.09], "apron": 2.2, "dirty": 0.6, "street": "all", "zebra": false,
		"walls": {"base": ["step", "step_noise", "step", "step_noise_b", "step"], "outside": "step", "bridge": "step", "fence": []}, "club": ["#1f5fa8", "#dedfda"], "belts": ["#c01c1c", "#dedfda"],
		"lamps": {"piece": "mast", "every": 34.0, "side": "turns", "out": 1.25, "high": 9.75, "reach": 2.7, "power": 520.0, "color": "#ffdcae", "cone": 1.0, "light": 160.0, "range": 27.0},
		"tunnel": 300.0, "flyovers": 2, "footbridges": 1, "bridge": "steel", "row": 5, "boards": 5.0, "banner": 0.0, "gantry": "#5b6068", "gantries": 4, "lamp_glow": 16.0, "board_glow": 0.55},
	# (v8.4) the real circuits: see road_circuit.gd, road_plan.gd _set_back()
	"parkland": {"dirt": "#7a6a4f", "gravel": "#a5967a", "paved": "#8b8984", "tone": "#4c4b4a", "paint": "#ecece8", "dust": ["#5f5c52", 0.03], "rubber": 1.7, "groove": 7.0, "aged": 0.12,
		"centre": [0.0, 12.0, 0.0, 0.0], "edge": [0.10, 0.075], "kerb_sets": [["#1f55a8", "#e9e9e6"], ["#b8201f", "#e9e9e6"]], "stripe": 1.9, "kerb_back": "#3b6a4c", "back_wide": 1.1, "band_a": "#2b5da6", "band_b": "#c9ccca", "bands": [1.9, 2.6], "apron": 0.35, "dirty": 0.35, "rust": 0.05,
		"walls": {"base": ["armco"], "near": ["armco", "concrete"], "outside": "tyres", "start": "concrete", "fence": ["start", "tyres", "folk"]}, "club": ["#1f55a8", "#e4e4e0"], "belts": ["#1f55a8", "#e4e4e0"],
		"row": 0, "names": 0, "boards": 5.0, "banner": 0.30, "gantry": "#23262b"},
	"styria": {"dirt": "#6f6148", "gravel": "#9c9484", "paved": "#868582", "tone": "#4e4d4c", "paint": "#ecece8", "dust": ["#5f5c52", 0.03], "rubber": 1.5, "groove": 6.0, "aged": 0.16,
		"centre": [0.0, 12.0, 0.0, 0.0], "edge": [0.10, 0.075], "kerb_sets": [["#c0211f", "#ecebe6"]], "stripe": 2.1, "kerb_back": "#2f7d45", "back_wide": 1.5, "band_a": "#a32626", "band_b": "#d3d1ca", "bands": [2.2, 3.0], "apron": 0.35, "dirty": 0.35, "rust": 0.05,
		"walls": {"base": ["armco"], "near": ["armco"], "outside": "tyres", "start": "concrete", "fence": ["start", "tyres", "folk"]}, "club": ["#c0211f", "#e4e4e0"], "belts": ["#c0211f", "#e4e4e0"],
		"row": 1, "names": 1, "boards": 5.0, "banner": 0.30, "gantry": "#23262b"},
	"sarthe": {"dirt": "#7c6a4c", "gravel": "#a8926c", "paved": "#878379", "tone": "#6b6862", "paint": "#e2e0d6", "dust": ["#7d725c", 0.10], "rubber": 0.9, "groove": 6.0, "aged": 0.72,
		"fresh": {"tone": "#4a4b4d", "rubber": 1.5, "aged": 0.12, "dust": ["#5f5c52", 0.03]}, "public": [[0.143, 0.820]],
		"centre": [3.0, 13.0, 0.07, 0.0], "edge": [0.10, 0.075], "kerb_sets": [["#b8201f", "#e6e4dc"], ["#dba91b", "#1f4f9c"]], "stripe": 1.8, "kerb_back": "#4a7350", "back_wide": 1.0, "band_a": "#1f4f9c", "band_b": "#dba91b", "bands": [1.6, 2.6], "apron": 0.35, "dirty": 0.6, "rust": 0.14, "reflectors": true,
		"walls": {"base": ["armco"], "near": ["armco"], "outside": "tyres", "start": "concrete", "ranges": [[0.822, 0.97, "concrete"]], "fence": ["start", "tyres", "concrete", "folk"]}, "club": ["#1f4f9c", "#e4e4e0"], "belts": ["#dba91b", "#1f4f9c"],
		"row": 2, "names": 2, "boards": 2.2, "banner": 0.12, "gantry": "#23262b", "board_glow": 0.10, "lamp_glow": 3.0},
}

static var _cache := {}
static var _lock := Mutex.new()

## barriers at both edges all the way; what lies where on such a track
var walled := false
## (v8.4) a real circuit with run-off; `walled` too, as it is drawn by the same builders
var circuit := false
var edges: RoadEdges
var plan: Plan
var c: TrackCtx
var site: Site
var t: BuiltTrack
var place: Dictionary
var n := 0
## metres along the road between two samples as the textures run: a lap is a whole number of their 240 m
var sl := 2.0
var slots := PackedInt32Array([-1, -1])
var lat := PackedFloat32Array()
var brake := PackedFloat32Array()
var power := PackedFloat32Array()
var w1 := PackedFloat32Array()
var w2 := PackedFloat32Array()
var v1 := PackedFloat32Array()
var v2 := PackedFloat32Array()
var near := PackedFloat32Array()
var bend := PackedFloat32Array()
var snow := PackedFloat32Array()
var ridge_l := PackedFloat32Array()
var ridge_r := PackedFloat32Array()
var cones: Cones
var kick := PackedFloat32Array()  # 1 on the ramps of the jumps
## the verge as it is drawn: heights, COLS.size() a sample, and how much its outer columns are stretched (left, right)
var y_l := PackedFloat32Array()
var y_r := PackedFloat32Array()
var ext_l := PackedFloat32Array()
var ext_r := PackedFloat32Array()


static func of(p_site: Site, p_c: RefCounted) -> Self:
	_lock.lock()
	var k: Self = _cache.get(p_site.id)
	if k == null or k.t != p_c.track or k.site != p_site:
		k = Self.new()
		k._make(p_site, p_c)
		_cache.clear()  # (one track at a time)
		_cache[p_site.id] = k
	_lock.unlock()
	return k


func _make(p_site: Site, p_c: TrackCtx) -> void:
	site = p_site
	c = p_c
	t = c.track
	n = t.count
	circuit = t.edges != null
	walled = circuit or not t.open_edges
	place = WALLED.get(t.theme, WALLED.farmland) if walled else PLACES.get(t.theme, PLACES.alpine)
	sl = maxf(1.0, roundf(n * t.seg_len / 240.0)) * 240.0 / n if t.closed else t.seg_len
	slots = Surfaces.slots(t)
	_shares()
	_line()
	_ridges()
	if circuit:
		edges = RoadEdges.new(self)
	else:
		_verge()
	if walled:
		plan = Plan.new(self)
	if circuit:
		edges.corners(plan.corners)


## The surface in slot k (0, 1): its name, "" when the track has none.
func surface(k: int) -> String:
	return Surfaces.id(slots[k]) if slots[k] >= 0 else ""


## The look of slot k: its surface; the second one of a track that has one only: "shoulder", the gravel beside its asphalt.
func ground(k: int) -> String:
	return surface(k) if slots[k] >= 0 else ("shoulder" if k == 1 else "dirt")


func color(what: String) -> Color:
	if what == "shoulder":
		var c := Biomes.colour(String(site.info.get("biome", t.theme)), "verge", 0.55)
		c = c.lerp(Color(0.33, 0.33, 0.33) * (c.r + c.g + c.b), 0.35)
		return Color(c.r * 0.80, c.g * 0.80, c.b * 0.80).linear_to_srgb()
	return Color.html(place.get(what, {"dirt": "#7b6a52", "gravel": "#7f7a70", "sand": "#d6b384", "snow": "#e9eef4", "ice": "#a9c0cc", "mud": "#4c3a2a"}.get(what, "#808080")))


## What the wheels throw at the things beside this road: the colour of its commonest loose surface, a bit darker.
func dust() -> Color:
	var s := surface(0) if t.verge == slots[0] or surface(1) == "" else surface(1)
	if ["snow", "ice", ""].has(s):
		s = "dirt"
	var c := color(s).srgb_to_linear()
	return Color(c.r * 0.8, c.g * 0.8, c.b * 0.8).linear_to_srgb()


## The stones that lie about: between grey and the road's own dust (linear, against the kit's concrete).
func stone() -> Color:
	var c := color("gravel").srgb_to_linear()
	var g := (c.r + c.g + c.b) / 3.0
	return Color(lerpf(c.r, g, 0.5) * 3.6, lerpf(c.g, g, 0.5) * 3.6, lerpf(c.b, g, 0.5) * 3.6)


## A moving average over ±r samples, in one pass.
func smooth(a: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var sum := 0.0
	for k in range(-r, r + 1):
		sum += a[t.wrap(k)]
	for i in n:
		out[i] = sum / (2 * r + 1)
		sum += a[t.wrap(i + r + 1)] - a[t.wrap(i - r)]
	return out


func _shares() -> void:
	for a: PackedFloat32Array in [w1, w2, v1, v2, near, snow]:
		a.resize(n)
	if not t.has_surfaces():
		return
	var a1 := PackedFloat32Array()
	var a2 := PackedFloat32Array()
	a1.resize(n)
	a2.resize(n)
	for i in n:
		a1[i] = 1.0 if t.surface[i] == slots[0] else 0.0
		a2[i] = 1.0 if t.surface[i] == slots[1] else 0.0
	w1 = smooth(smooth(a1, 5), 5)
	w2 = smooth(smooth(a2, 5), 5)
	# beside the asphalt: what is nearest along the road, changing over slowly; the track's commonest where neither is near
	var white := _white()
	var f1 := smooth(smooth(a1, 60), 40)
	var f2 := smooth(smooth(a2, 60), 40)
	var m1 := 1.0 if t.verge == slots[0] else 0.0
	var c1 := smooth(smooth(a1, 14), 12)
	var c2 := smooth(smooth(a2, 14), 12)
	var s1 := 1.0 if ["snow", "ice"].has(surface(0)) else 0.0
	var s2 := 1.0 if ["snow", "ice"].has(surface(1)) else 0.0
	for i in n:
		var sum := f1[i] + f2[i] + 0.02
		v1[i] = clampf((f1[i] + 0.02 * m1) / sum, 0.0, 1.0)
		if surface(0) == "ice" or surface(1) == "ice":
			v1[i] = 1.0 if surface(0) == "snow" else 0.0
		elif surface(0) == "snow":
			v1[i] = white[i]
		elif surface(1) == "snow":
			v1[i] = 1.0 - white[i]
		elif slots[1] < 0:
			v1[i] = 0.25
		v2[i] = 1.0 - v1[i]
		near[i] = clampf((c1[i] + c2[i]) * 2.0, 0.0, 1.0)
		var a := 1.0 - w1[i] - w2[i]
		snow[i] = s1 * (w1[i] + a * v1[i]) + s2 * (w2[i] + a * v2[i])


## How white the land beside the road is, 0..1 (land.gdshaderinc: the biome's snow line).
func _white() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var b: Dictionary = Biomes.of(String(site.info.get("biome", t.theme))).get("snow", {})
	if b.is_empty():
		return out
	var line := float(site.info.get("snow", 1e5 if b.has("line") else -1e5))
	for i in n:
		out[i] = smoothstep(-0.7, 0.7, (t.py[i] - line) / float(b.get("band", 1.0)) + (VNoise.fbm(i * t.seg_len * 0.02, 5.0, 2, c.seed + 9) - 0.5) * 0.8)
	return out


## The racing line: from the site's data, else a rough one: across to the inside of the corners, out before and after them.
func _line() -> void:
	bend.resize(n)
	for i in n:
		bend[i] = absf(c.kappa[i])
	bend = smooth(bend, 4)
	for i in n:
		bend[i] = smoothstep(0.004, 0.030, bend[i])
	if FileAccess.file_exists(site.path("road_line.json")):
		var j: Dictionary = site.json("road_line")
		if int(j.n) == n:
			lat = PackedFloat32Array(j.lat)
			brake = PackedFloat32Array(j.brake)
			power = PackedFloat32Array(j.power)
			return
	var a := PackedFloat32Array()
	a.resize(n)
	for i in n:
		a[i] = clampf(c.kappa[i] * 90.0, -1.0, 1.0)
	var wide := smooth(smooth(a, 26), 20)
	var close := smooth(smooth(a, 8), 6)
	lat.resize(n)
	brake.resize(n)
	power.resize(n)
	for i in n:
		lat[i] = clampf(close[i] * 1.7 - wide[i] * 0.9, -1.0, 1.0) * maxf(t.hw[i] - 1.7, 0.5)
	lat = smooth(lat, 5)
	var tight := smooth(bend, 6)
	for i in n:
		brake[i] = clampf((tight[t.wrap(i + 14)] - tight[i]) * 1.6, 0.0, 1.0)
		power[i] = clampf((tight[t.wrap(i - 10)] - tight[i]) * 1.3, 0.0, 1.0)


func _ridges() -> void:
	kick.resize(n)
	for k: Dictionary in t.kickers:
		var len := posmod(int(k.land) - int(k.foot), n) if t.closed else int(k.land) - int(k.foot)
		for q in len + 1:
			kick[t.wrap(int(k.foot) + q)] = 1.0
	kick = smooth(kick, 2)
	if walled:
		ridge_l.resize(n)
		ridge_r.resize(n)
		cones = Cones.new(t)
		return
	var r1: float = RIDGE.get(ground(0), 0.0)
	var r2: float = RIDGE.get(ground(1), 0.0)
	ridge_l.resize(n)
	ridge_r.resize(n)
	var kap := smooth(c.kappa, 5)
	for i in n:
		var a := 1.0 - w1[i] - w2[i]
		var by := r1 * v1[i] + r2 * v2[i]
		var base := r1 * w1[i] + r2 * w2[i] + a * by * (0.75 if snow[i] > 0.5 else 0.25)
		for o in 2:
			var side := 1.0 if o == 0 else -1.0
			# the outside of a corner: what the tyres throw there; an earth or snow bank behind a banked one
			var outside := clampf(-side * kap[i] * 34.0, 0.0, 1.0)
			var h := base * (1.0 + 0.9 * outside) + outside * clampf(absf(t.bank[i]) * 2.2, 0.0, 0.45) * (1.0 - a * 0.6)
			h *= 0.62 + 0.76 * VNoise.fbm(i * t.seg_len * 0.07, side * 9.0 + 2.0, 2, c.seed + 5)
			# a jump: earth, sand or snow pushed up along both its sides
			h = lerpf(h, 0.42 * (0.7 + 0.6 * VNoise.fbm(i * t.seg_len * 0.16, side * 5.0 + 7.0, 2, c.seed + 6)), kick[i] * (1.0 - a))
			if not t.fenced.is_empty() and (t.fenced[i] & (1 << o)) != 0:
				h *= 0.35  # (a barrier stands there)
			if o == 0:
				ridge_l[i] = h
			else:
				ridge_r[i] = h
	ridge_l = smooth(ridge_l, 1)
	ridge_r = smooth(ridge_r, 1)
	# room for the cones
	cones = Cones.new(t)
	for q in cones.count():
		for o in range(-2, 3):
			var i := t.wrap(cones.sample[q] + o)
			var f := 0.15 if absi(o) < 2 else 0.6
			if cones.side[q] > 0.0:
				ridge_l[i] = minf(ridge_l[i], f * r1 + 0.01)
			else:
				ridge_r[i] = minf(ridge_r[i], f * r1 + 0.01)


## The ridge's shape across the verge: 0..1 at each of COLS.
const RIDGE_AT: PackedFloat32Array = [0.0, 0.10, 0.62, 1.0, 0.70, 0.22, 0.0]
## and that of a bank the plough has thrown up: steep towards the road
const PLOUGHED: PackedFloat32Array = [0.0, 0.26, 0.92, 1.0, 0.66, 0.24, 0.0]


## The ground beside the road as it is drawn: from the road's edge down like loose earth lies until it meets the land, plus the ridge.
func _verge() -> void:
	var m := COLS.size()
	# (walled: level out to the apron's end, under it; the slope begins there)
	var flat := float(place.apron) if walled else 0.12
	var deep := 0.05 if walled else 0.0
	for side: float in [1.0, -1.0]:
		var y := PackedFloat32Array()
		var ext := PackedFloat32Array()
		y.resize(n * m)
		ext.resize(n)
		for i in n:
			# how far out the slope meets the land: farther beside a jump
			var top := c.edge_y(i, side)
			var f := lerpf(1.0, 1.9, kick[i] * clampf((w1[i] + w2[i]) * 2.0, 0.0, 1.0))  # (its flanks are trodden earth too)
			var last := COLS[m - 1]
			if kick[i] > 0.02 or absf(t.bank[i]) > 0.05 or walled:
				var e := last
				while e < 9.0:
					var x := t.px[i] + t.nx[i] * side * (t.hw[i] + e)
					var z := t.pz[i] + t.nz[i] * side * (t.hw[i] + e)
					if top - (e - flat - 0.18) * TALUS <= site.height(x, z):
						break
					e += 1.0
				f = maxf(f, (e + 1.0) / last if e > last else 1.0)
			ext[i] = f
		var st := smooth(ext, 2)
		for i in n:
			ext[i] = maxf(1.0, st[i])
		var r := ridge_l if side > 0.0 else ridge_r
		for i in n:
			var top := c.edge_y(i, side)
			var ox := t.px[i] + t.nx[i] * side * t.hw[i]
			var oz := t.pz[i] + t.nz[i] * side * t.hw[i]
			y[i * m] = top - deep
			var steep := TALUS
			if walled:
				# (steeper where the land is still far below at its end)
				var e := out(m - 1, ext[i])
				steep = maxf(TALUS, (top - deep - site.height(ox + t.nx[i] * side * e, oz + t.nz[i] * side * e)) / maxf(e - flat, 0.5))
			for q in range(1, m):
				var e := out(q, ext[i])
				var g := site.height(ox + t.nx[i] * side * e, oz + t.nz[i] * side * e)
				var fall := top - deep - maxf(e - flat, 0.0) * steep
				# (the land may stand higher than the road: it is followed up over the first metre)
				var h := maxf(fall, g) if g < top else lerpf(top, g, smoothstep(0.0, 1.2, e - flat + 0.12))
				y[i * m + q] = h + r[i] * lerpf(RIDGE_AT[q], PLOUGHED[q], snow[i]) + 0.012
		if side > 0.0:
			y_l = y
			ext_l = ext
		else:
			y_r = y
			ext_r = ext


## Column q of the verge, m beyond the road's edge, stretched by f.
static func out(q: int, f: float) -> float:
	var e := COLS[q]
	return e if f <= 1.0 else e * lerpf(1.0, f, smoothstep(0.2, 1.4, e))


## A point e m outside the road's edge on side s (+1 left, -1 right; e < 0: on the road), on the ground as it is drawn.
func edge(i: int, s: float, e: float) -> Vector3:
	var x := t.px[i] + t.nx[i] * s * (t.hw[i] + e)
	var z := t.pz[i] + t.nz[i] * s * (t.hw[i] + e)
	if e <= 0.0:
		return Vector3(x, c.surf_y(i, s * (t.hw[i] + e)), z)
	if circuit:
		return edges.ground(i, s, e)
	var m := COLS.size()
	var f: float = ext_l[i] if s > 0.0 else ext_r[i]
	var y := y_l if s > 0.0 else y_r
	for q in range(1, m):
		var e1 := out(q, f)
		if e <= e1:
			var e0 := out(q - 1, f)
			return Vector3(x, maxf(lerpf(y[i * m + q - 1], y[i * m + q], (e - e0) / (e1 - e0)), site.height(x, z) if q > 3 else -INF), z)
	return Vector3(x, site.height(x, z), z)


## The same where something stands: beyond the verge's ragged end, on the land that shows there.
func ground_at(i: int, s: float, e: float) -> Vector3:
	var p := edge(i, s, e)
	if e > 1.2:
		p.y = lerpf(p.y, minf(p.y, site.height(p.x, p.z)), smoothstep(1.2, 2.0, e))
	return p


## The ground under (x, z): the road, the verge or the land.
func foot(x: float, z: float) -> float:
	var p := site.near(x, z, 25.0)
	if int(p.i) < 0 or float(p.d) > 9.0:
		return site.height(x, z)
	return ground_at(int(p.i), float(p.side), float(p.d)).y
