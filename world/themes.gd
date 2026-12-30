## themes.gd
## ------------------------------------------------------------------
## The look of each theme and the graphics quality levels (scene.js THEMES
## and QUALITY of the web game, same numbers). Colours are sRGB hex
## integers (0xRRGGBB), as in the JS; col() turns one into a Color and
## lin() into a linear Color (vertex colours, shader maths).
##
## Theme fields: sky (zenith, horizon, below, clouds, cloudLit, cloudShade,
## haze, stars), sun (color, intensity, elevation, azimuth in degrees),
## hemi (sky, ground, intensity), env (environment light scale), fog
## (color, near, far in m), exposure, bloom (strength, radius, threshold),
## ground colours, hills / mountains (m) and mountainStyle (peaks | mesa),
## accent (barrier panel colours), lamps (lit lamps and gates), scenery
## (species names), tuft (grass colours or null); extras: glow (night
## barrier stripes), skyline (night city), sea (seaside coast), posts (v6.23, false: no lamp
## posts along the road, the rally stages), headlights (0..1: how
## much the cars' headlights light the road, world/car_model.gd; none when missing);
## v6.28 extra: town (houses along the streets: {near, far} m from the road edge, at most max of
## them, h [min, max] m tall, facade colours and a roof colour; world/track_scenery.gd);
## v8.0: real (the look of the theme on tracks with a real place, or since v8.2 with land of their own; units and keys: world/real/air.gd);
## v6.4 extras: woods (a forest: {count, spacing, peak, near, open}, more trees close to the road, see
## world/track_scenery.gd; none = as before),
## sky.aurora (0..1: the northern lights, with auroraColor and auroraEdge for the
## curtains' fringe; world/shaders/sky.gdshader) and ground.roadSnow ([full, gone] m:
## the land beside snowy road is white up to `full` m from it, fading out by `gone` m;
## world/track_terrain.gd; scenery species with "onSnow" grow only there or only off it).
## Light intensities are the Three.js values; World converts them.
extends RefCounted

const THEMES := {
	"meadow": {
		"sky": {"zenith": 0x2a66cc, "horizon": 0xc7def0, "below": 0x6d8a4f, "clouds": 0.42, "cloudLit": 0xffffff, "cloudShade": 0x9fb2c8, "haze": 0.5},
		"sun": {"color": 0xfff0d8, "intensity": 3.3, "elevation": 54.0, "azimuth": 35.0},
		"hemi": {"sky": 0xd6ebff, "ground": 0x5d6f3c, "intensity": 0.3},
		"env": 1.0,
		"fog": {"color": 0xc4dbec, "near": 320.0, "far": 2900.0},
		"exposure": 1.0,
		"bloom": {"strength": 0.22, "radius": 0.45, "threshold": 1.15},
		"ground": {"a": 0x4b7a30, "b": 0x6a9541, "dry": 0x8f9150, "dirt": 0x86704f, "rock": 0x86847b, "snow": -1, "far": 0x648a45},
		"hills": 9.0, "mountains": 150.0, "mountainStyle": "peaks",
		"accent": [0x2f6df6, 0xf2f5fa], "lamps": false,
		"scenery": ["broadleaf", "pine", "bush", "rock"],
		"tuft": {"color": 0x6f9f3f, "tip": 0xa8c46a},
	},
	"desert": {
		"sky": {"zenith": 0x3c7cc9, "horizon": 0xf0dcc0, "below": 0xc8a06a, "clouds": 0.14, "cloudLit": 0xfff6ea, "cloudShade": 0xd2b9a0, "haze": 0.9},
		"sun": {"color": 0xffe1b0, "intensity": 3.6, "elevation": 46.0, "azimuth": 120.0},
		"hemi": {"sky": 0xffe9cc, "ground": 0xa07a4c, "intensity": 0.3},
		"env": 1.0,
		"fog": {"color": 0xe9d4b6, "near": 180.0, "far": 2300.0},
		"exposure": 0.95,
		"bloom": {"strength": 0.2, "radius": 0.45, "threshold": 1.3},
		"ground": {"a": 0xd6b07a, "b": 0xc89b62, "dry": 0xb98d58, "dirt": 0xa77a4f, "rock": 0xa86b45, "snow": -1, "far": 0xd3ab74},
		"hills": 7.0, "mountains": 130.0, "mountainStyle": "mesa",
		"accent": [0xe8742c, 0xf6efe4], "lamps": false,
		"scenery": ["saguaro", "barrel", "shrubDry", "rockRed"],
		"tuft": {"color": 0xb59a5c, "tip": 0xe0cc8a},
		"real": {
			# (v8.2) a hot, hazy plain, thin cloud: Scythian Tombs
			"sky": {"map": "desert", "squeeze": 0.55, "energy": 0.5, "mean": [1.017, 0.996, 0.985], "tint": [1.02, 1.0, 0.98], "haze": 0.85, "haze_height": 0.11, "glow": 0.3, "neutral": 0.1},
			"sun": {"color": 0xffe0b6, "energy": 2.35, "elevation": 27.0, "azimuth": 345.0},
			"ground": {"albedo": [0.46, 0.29, 0.18], "lit": 0.9},
			"fog": {"color": [1.12, 1.0, 0.86], "near": 260.0, "far": 7500.0, "curve": 0.62, "most": 0.9, "aerial": 0.0, "scatter": 0.18},
			"tone": {"mapper": "agx", "exposure": 1.2, "white": 14.0, "contrast": 1.6, "saturation": 1.18, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 250.0, "strength": 0.5},
			"weather": "haze",
			"air": {"drift": [0.72, 0.42, 0.24]},
			"loose": {"off": "dirt", "dirt": 0xb98a66, "gravel": 0xb8977a, "sand": 0xd0a57a},
		},
	},
	"alpine": {
		"sky": {"zenith": 0x1b58bd, "horizon": 0xd2e3f3, "below": 0xdbe5ee, "clouds": 0.36, "cloudLit": 0xffffff, "cloudShade": 0xa9b8cc, "haze": 0.4},
		"sun": {"color": 0xf1f5ff, "intensity": 3.0, "elevation": 34.0, "azimuth": 205.0},
		"hemi": {"sky": 0xdbe9ff, "ground": 0x9aa4b0, "intensity": 0.3},
		"env": 0.95,
		"fog": {"color": 0xcfe0ef, "near": 380.0, "far": 3300.0},
		"exposure": 0.88,
		"bloom": {"strength": 0.18, "radius": 0.4, "threshold": 1.7},
		"ground": {"a": 0xe9eef4, "b": 0xdfe6ee, "dry": 0x8f9a7c, "dirt": 0x7d7a74, "rock": 0x7c7f86, "snow": 0xf4f7fb, "far": 0xe4ebf2},
		"hills": 12.0, "mountains": 330.0, "mountainStyle": "peaks",
		"accent": [0xd6262e, 0xf4f6f8], "lamps": false,
		"scenery": ["pineSnow", "pine", "rockGrey"],
		"tuft": null,
		"real": {
			# (v8.2) a high valley in the first snow, crisp: Kloofendal 38d, small high clouds; the sun from behind the road's climb
			"sky": {"map": "alpine", "squeeze": 0.55, "energy": 0.46, "mean": [0.908, 1.008, 1.189], "tint": [0.97, 1.0, 1.04], "haze": 0.55, "haze_height": 0.07, "glow": 0.18, "neutral": 0.3},
			"sun": {"color": 0xffefda, "energy": 2.25, "elevation": 34.0, "azimuth": 22.0},
			"ground": {"albedo": [0.34, 0.35, 0.33], "lit": 0.8},
			"fog": {"color": [0.82, 0.98, 1.24], "near": 450.0, "far": 10000.0, "curve": 0.62, "most": 0.82, "aerial": 0.0, "scatter": 0.1},
			"tone": {"mapper": "agx", "exposure": 1.08, "white": 14.0, "contrast": 1.62, "saturation": 1.22, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 70.0, "strength": 0.5},
			"weather": "crisp",
			"air": {},
			"loose": {"off": "land", "land": 0x7d705a, "dirt": 0x9b8a70, "gravel": 0xa39d91, "snow": 0xeef2f7},
		},
	},
	"canyon": {
		"sky": {"zenith": 0x3874c2, "horizon": 0xeecaa6, "below": 0xa65a38, "clouds": 0.24, "cloudLit": 0xfff1e4, "cloudShade": 0xc9a58e, "haze": 0.8},
		"sun": {"color": 0xffd8a6, "intensity": 3.5, "elevation": 40.0, "azimuth": 300.0},
		"hemi": {"sky": 0xffe2c8, "ground": 0x8c4a2e, "intensity": 0.3},
		"env": 1.0,
		"fog": {"color": 0xe4bf9c, "near": 220.0, "far": 2500.0},
		"exposure": 0.95,
		"bloom": {"strength": 0.2, "radius": 0.45, "threshold": 1.3},
		"ground": {"a": 0xb4643a, "b": 0xc47a48, "dry": 0xa98a5a, "dirt": 0x8e4a2c, "rock": 0x9a4a2c, "snow": -1, "far": 0xb86a3e},
		"hills": 10.0, "mountains": 170.0, "mountainStyle": "mesa",
		"accent": [0x1f9fb8, 0xf3ebe1], "lamps": false,
		"scenery": ["shrubDry", "hoodoo", "rockRed", "juniper"],
		"tuft": {"color": 0x9f8a55, "tip": 0xd2b878},
		"real": {
			# (v8.2) late golden light along a gorge: Evening Road 01, rippled clouds
			"sky": {"map": "canyon", "squeeze": 0.55, "energy": 0.44, "mean": [0.868, 1.025, 1.145], "tint": [1.05, 1.0, 0.95], "haze": 0.7, "haze_height": 0.10, "glow": 0.35, "neutral": 0.2},
			"sun": {"color": 0xffcd92, "energy": 2.3, "elevation": 19.0, "azimuth": 210.0},
			"ground": {"albedo": [0.42, 0.21, 0.12], "lit": 0.6},
			"fog": {"color": [1.12, 0.96, 0.82], "near": 350.0, "far": 8000.0, "curve": 0.62, "most": 0.86, "aerial": 0.0, "scatter": 0.25},
			"tone": {"mapper": "agx", "exposure": 1.32, "white": 14.0, "contrast": 1.6, "saturation": 1.2, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 100.0, "strength": 0.35},
			"weather": "clear",
			"air": {"drift": [0.7, 0.38, 0.2]},
			"loose": {"off": "dirt", "dirt": 0xb97d5e, "gravel": 0xb48c70, "sand": 0xcf9f78},
		},
	},
	"dusk": {
		"sky": {"zenith": 0x1f2a63, "horizon": 0xff9152, "below": 0x3a2c38, "clouds": 0.5, "cloudLit": 0xffa070, "cloudShade": 0x5b4b72, "haze": 1.6},
		"sun": {"color": 0xff9a55, "intensity": 2.6, "elevation": 15.0, "azimuth": 250.0},
		"hemi": {"sky": 0x7378c0, "ground": 0x3c2a26, "intensity": 0.95},
		"env": 1.2,
		"fog": {"color": 0xc07a68, "near": 140.0, "far": 2400.0},
		"exposure": 1.1,
		"bloom": {"strength": 0.55, "radius": 0.55, "threshold": 0.9},
		"ground": {"a": 0x4a7332, "b": 0x5d8338, "dry": 0x7b7a46, "dirt": 0x6b5842, "rock": 0x6f6a66, "snow": -1, "far": 0x4c6e34},
		"hills": 9.0, "mountains": 120.0, "mountainStyle": "peaks",
		"accent": [0x8a3cf0, 0xf2f2f6], "lamps": true, "headlights": 0.5,
		"scenery": ["broadleaf", "pine", "bush", "rock"],
		"tuft": {"color": 0x58803a, "tip": 0x93a95a},
	},
	"night": {
		# the "sun" is the moon: cool, low light; most of the light comes from the lamps and stripes
		"sky": {"zenith": 0x040817, "horizon": 0x1b2850, "below": 0x0a1020, "clouds": 0.22, "cloudLit": 0x34405e, "cloudShade": 0x0b1020, "haze": 0.7, "stars": 1.0},
		"sun": {"color": 0xa9bcff, "intensity": 0.95, "elevation": 36.0, "azimuth": 140.0},
		"hemi": {"sky": 0x4a5f9a, "ground": 0x1c2030, "intensity": 1.1},
		"env": 2.4,
		"fog": {"color": 0x0b1224, "near": 220.0, "far": 2600.0},
		"exposure": 1.3,
		"bloom": {"strength": 0.5, "radius": 0.5, "threshold": 0.8},
		"ground": {"a": 0x3d5233, "b": 0x4a5e3a, "dry": 0x5d5e44, "dirt": 0x524638, "rock": 0x5c5d63, "snow": -1, "far": 0x2b3826},
		"hills": 6.0, "mountains": 30.0, "mountainStyle": "peaks",
		"accent": [0x16d0ff, 0xeef2f8], "lamps": true, "glow": true, "skyline": true, "headlights": 1.0,
		"scenery": ["pine", "broadleaf", "bush", "rock"],
		"tuft": {"color": 0x40603a, "tip": 0x6c8456},
	},
	"seaside": {
		"sky": {"zenith": 0x2470d4, "horizon": 0xcde6f6, "below": 0x2d6f8f, "clouds": 0.3, "cloudLit": 0xffffff, "cloudShade": 0xa7bccf, "haze": 0.6},
		"sun": {"color": 0xfff1d8, "intensity": 3.3, "elevation": 48.0, "azimuth": 205.0},
		"hemi": {"sky": 0xd8ecff, "ground": 0xb9a57c, "intensity": 0.32},
		"env": 1.0,
		"fog": {"color": 0xc9e0ee, "near": 380.0, "far": 3400.0},
		"exposure": 1.0,
		"bloom": {"strength": 0.22, "radius": 0.45, "threshold": 1.15},
		"ground": {"a": 0x6a9346, "b": 0x7fa04c, "dry": 0xb9a873, "dirt": 0xa98f62, "rock": 0x8e8a80, "snow": -1, "far": 0x14465f},
		"hills": 6.0, "mountains": 120.0, "mountainStyle": "peaks",
		"accent": [0x1d86d6, 0xf4f6f8], "lamps": false,
		"sea": {"level": 1.6, "water": 0x1b6a8c, "deep": 0x123f5a, "shallow": 0x58b8b4, "sand": 0xe4d2a0},
		"scenery": ["palm", "bushCoast", "rock"],
		"tuft": {"color": 0x8aa456, "tip": 0xd2c98a},
	},
	# v6.4 (tracks 13-15)
	"autumn": {
		# a golden autumn afternoon in a mixed forest: low warm sun, hazy air, the first snow on the peaks
		"sky": {"zenith": 0x2f63b6, "horizon": 0xdcd2bc, "below": 0x6f5a3a, "clouds": 0.3, "cloudLit": 0xfff1de, "cloudShade": 0xa6968e, "haze": 0.8},
		"sun": {"color": 0xffd49a, "intensity": 3.2, "elevation": 26.0, "azimuth": 235.0},
		"hemi": {"sky": 0xeadcc4, "ground": 0x6a4f2c, "intensity": 0.32},
		"env": 1.0,
		"fog": {"color": 0xd2c6ae, "near": 220.0, "far": 2600.0},
		"exposure": 0.98,
		"bloom": {"strength": 0.24, "radius": 0.45, "threshold": 1.2},
		"ground": {"a": 0x5a7630, "b": 0x80703a, "dry": 0x9a8442, "dirt": 0x6b4f33, "rock": 0x7b766c, "snow": 0xf1f3f5, "far": 0x5e6a30},
		"hills": 10.0, "mountains": 170.0, "mountainStyle": "peaks",
		"accent": [0xe0641c, 0xf5efe4], "lamps": false, "woods": {"count": 1.25, "spacing": 9.0, "peak": 0.85, "near": 90.0, "open": 0.3},
		"scenery": ["oakAutumn", "mapleRed", "birch", "pine", "bushAutumn", "rock"],
		"tuft": {"color": 0x8d7f40, "tip": 0xcfae5c},
		"real": {
			# (v8.2) a soft morning in the woods, mist in the hollows, leaves coming down: Kloofendal 28d Misty
			"sky": {"map": "autumn", "squeeze": 0.55, "energy": 0.58, "mean": [0.969, 0.999, 1.1], "tint": [1.0, 1.0, 1.0], "haze": 0.60, "haze_height": 0.10, "glow": 0.3, "neutral": 0.2},
			"sun": {"color": 0xffdfb2, "energy": 1.9, "elevation": 22.0, "azimuth": 140.0},
			"ground": {"albedo": [0.27, 0.19, 0.10], "lit": 0.55},
			"fog": {"color": [1.03, 1.0, 0.95], "near": 180.0, "far": 7000.0, "curve": 0.62, "most": 0.88, "aerial": 0.0, "scatter": 0.3},
			"tone": {"mapper": "agx", "exposure": 1.42, "white": 14.0, "contrast": 1.5, "saturation": 1.2, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 200.0, "strength": 0.3},
			"weather": "morning_mist",
			"air": {"mist": 0.010, "mist_height": 2.8, "mist_all": 0.03, "mist_tint": [1.06, 0.90, 0.68]},
			"loose": {"off": "land", "land": 0x5f4c39, "dirt": 0x7d6650, "gravel": 0x9a907f, "mud": 0x4c3a2a},
		},
	},
	"arctic": {
		# polar night: moonlight on the snow, stars and the northern lights; lamps, glowing stripes and headlights
		"sky": {"zenith": 0x020817, "horizon": 0x133652, "below": 0x0b1626, "clouds": 0.1, "cloudLit": 0x3a4f6e, "cloudShade": 0x0a111f, "haze": 0.5, "stars": 1.0,
			"aurora": 1.0, "auroraColor": 0x33ff9a, "auroraEdge": 0x8a4dff},
		"sun": {"color": 0xb4c8ff, "intensity": 1.05, "elevation": 32.0, "azimuth": 160.0},
		"hemi": {"sky": 0x4a6c9c, "ground": 0x50607a, "intensity": 1.1},
		"env": 2.2,
		"fog": {"color": 0x0d1b2d, "near": 240.0, "far": 2600.0},
		"exposure": 1.25,
		"bloom": {"strength": 0.5, "radius": 0.5, "threshold": 0.8},
		"ground": {"a": 0xdde6f0, "b": 0xd0dbe7, "dry": 0xa7b4c4, "dirt": 0x7c8492, "rock": 0x5b6270, "snow": 0xeef3f8, "far": 0x9fb0c6},
		"hills": 8.0, "mountains": 230.0, "mountainStyle": "peaks",
		"accent": [0x22c8f0, 0xeef4fa], "lamps": true, "glow": true, "headlights": 1.0,
		"scenery": ["pineSnow", "rockSnow", "pineSnow", "rockGrey"],
		"tuft": null,
		"real": {
			# (v8.2) Lapland at night: Qwantani Moonrise with a high moon, stars and the northern lights; the moon is the "sun"
			"sky": {"map": "arctic", "squeeze": 0.55, "energy": 0.013, "mean": [0.696, 1.044, 1.463], "tint": [0.62, 0.72, 0.9], "haze": 0.5, "haze_height": 0.07, "glow": 0.5, "neutral": 0.25},
			"sun": {"color": 0xc6d6ff, "energy": 0.15, "elevation": 30.0, "azimuth": 35.0},
			"ground": {"albedo": [0.62, 0.68, 0.78], "lit": 0.85},
			"fog": {"color": [0.42, 0.66, 1.05], "near": 400.0, "far": 9000.0, "curve": 0.62, "most": 0.8, "aerial": 0.0, "scatter": 0.0},
			"tone": {"mapper": "agx", "exposure": 2.1, "white": 14.0, "contrast": 1.5, "saturation": 1.15, "punch": 1.0},
			"glow": {"intensity": 0.5, "threshold": 1.6, "levels": [0.0, 0.7, 1.0, 0.9, 0.6, 0.3, 0.0]},
			"wind": {"to": 80.0, "strength": 0.25},
			"weather": "clear",
			"night": {"moon": 2.0, "glow": 0.5, "stars": 0.5, "aurora": 0.26, "north": 180.0, "lamp": 0.03, "soft": 2.2},
			"air": {},
			"loose": {"off": "snow", "dirt": 0x7d7468, "gravel": 0x8f8e8c, "snow": 0xe9eef5, "ice": 0xdfe8ee},
		},
	},
	"highland": {
		# cold, clear late autumn in the mountains: golden larches and moor grass, snow on the peaks and on
		# the land beside the snowy stretch of road (ground.roadSnow), where the pines are white too
		"sky": {"zenith": 0x2a62bb, "horizon": 0xd6e3ee, "below": 0x8a9a88, "clouds": 0.46, "cloudLit": 0xffffff, "cloudShade": 0x97a5b7, "haze": 0.5},
		"sun": {"color": 0xfff0da, "intensity": 3.2, "elevation": 38.0, "azimuth": 140.0},
		"hemi": {"sky": 0xd8e6f6, "ground": 0x6c6a4a, "intensity": 0.3},
		"env": 1.0,
		"fog": {"color": 0xcddae6, "near": 320.0, "far": 3100.0},
		"exposure": 0.94,
		"bloom": {"strength": 0.2, "radius": 0.45, "threshold": 1.4},
		"ground": {"a": 0x6c7638, "b": 0x8c7c3e, "dry": 0x9c8a58, "dirt": 0x6a5a44, "rock": 0x7a7a78, "snow": 0xf2f5f8, "far": 0x75804a,
			"roadSnow": [70.0, 190.0]},
		"hills": 8.0, "mountains": 300.0, "mountainStyle": "peaks",
		"accent": [0xd89a1c, 0xf3f2ee], "lamps": false,
		"scenery": ["larch", "pineLow", "pineHigh", "rockSnow", "bushAutumn"],
		"tuft": {"color": 0x7d7e3e, "tip": 0xc8b062},
		"real": {
			# (v8.2) broken cloud, showers passing, shafts of sun on the hills: Farm Field
			"sky": {"map": "highland", "squeeze": 0.55, "energy": 0.56, "mean": [0.93, 1.005, 1.153], "tint": [0.98, 1.0, 1.02], "haze": 0.65, "haze_height": 0.09, "glow": 0.2, "neutral": 0.25},
			"sun": {"color": 0xffeed4, "energy": 2.15, "elevation": 34.0, "azimuth": 22.0},
			"ground": {"albedo": [0.24, 0.26, 0.17], "lit": 0.7},
			"fog": {"color": [0.86, 0.98, 1.14], "near": 350.0, "far": 8000.0, "curve": 0.62, "most": 0.9, "aerial": 0.0, "scatter": 0.12},
			"tone": {"mapper": "agx", "exposure": 1.3, "white": 14.0, "contrast": 1.54, "saturation": 1.2, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 60.0, "strength": 0.6},
			"weather": "showers",
			"air": {"bank": 0.010, "bank_at": 1.15, "bank_half": 30.0, "bank_sky": 0.38},
			"loose": {"off": "land", "land": 0x62553f, "dirt": 0x8a7a63, "gravel": 0x99948a, "snow": 0xeef2f7},
		},
	},
	# v6.23 (the rally stages, tracks 16-19)
	"pinewood": {
		# a northern summer: tall pine forest with birches, moss and heather, a clear sky with fair-weather clouds
		"sky": {"zenith": 0x2b6ad0, "horizon": 0xcfe3f2, "below": 0x567a44, "clouds": 0.5, "cloudLit": 0xffffff, "cloudShade": 0xa3b6cc, "haze": 0.45},
		"sun": {"color": 0xfff2dc, "intensity": 3.3, "elevation": 42.0, "azimuth": 300.0},
		"hemi": {"sky": 0xd4e8ff, "ground": 0x4f6a3a, "intensity": 0.32},
		"env": 1.0,
		"fog": {"color": 0xc6dcea, "near": 300.0, "far": 2800.0},
		"exposure": 1.0,
		"bloom": {"strength": 0.22, "radius": 0.45, "threshold": 1.15},
		"ground": {"a": 0x3f6a2c, "b": 0x56803a, "dry": 0x84864c, "dirt": 0x7c7262, "rock": 0x8b8982, "snow": -1, "far": 0x3c6034},
		"hills": 11.0, "mountains": 90.0, "mountainStyle": "peaks",
		"accent": [0xf2c21a, 0xf4f3ee], "lamps": false, "woods": {"count": 1.5, "spacing": 8.0, "peak": 0.9, "near": 80.0, "open": 0.25},
		"scenery": ["pine", "pineTall", "birchGreen", "bush", "rock"], "posts": false,
		"tuft": {"color": 0x5f8f3a, "tip": 0xa6bf62},
		"real": {
			# (v8.2) a bright northern summer morning, fair-weather clouds: Sunflowers
			"sky": {"map": "pinewood", "squeeze": 0.55, "energy": 0.46, "mean": [0.919, 1.019, 1.045], "tint": [0.97, 0.98, 1.06], "haze": 0.6, "haze_height": 0.08, "glow": 0.2, "neutral": 0.25},
			"sun": {"color": 0xffecce, "energy": 2.25, "elevation": 32.0, "azimuth": 298.0},
			"ground": {"albedo": [0.24, 0.25, 0.15], "lit": 0.6},
			"fog": {"color": [0.86, 1.0, 1.16], "near": 500.0, "far": 10000.0, "curve": 0.62, "most": 0.85, "aerial": 0.0, "scatter": 0.15},
			"tone": {"mapper": "agx", "exposure": 1.3, "white": 14.0, "contrast": 1.62, "saturation": 1.22, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 110.0, "strength": 0.4},
			"weather": "fair",
			"air": {},
			"loose": {"off": "land", "land": 0x806a4d, "dirt": 0xa58a6a, "gravel": 0xb0a38d, "sand": 0xc7af8a},
		},
	},
	"dunes": {
		# the open desert at midday: pale dunes to the horizon, a white-hot sky, a few palms and dry scrub
		"sky": {"zenith": 0x3d84d2, "horizon": 0xf3e4c6, "below": 0xdbb97f, "clouds": 0.06, "cloudLit": 0xfff8ec, "cloudShade": 0xdcc4a4, "haze": 1.1},
		"sun": {"color": 0xffe8bc, "intensity": 3.8, "elevation": 58.0, "azimuth": 150.0},
		"hemi": {"sky": 0xfff0d4, "ground": 0xb89460, "intensity": 0.34},
		"env": 1.0,
		"fog": {"color": 0xeedcb8, "near": 170.0, "far": 2200.0},
		"exposure": 0.93,
		"bloom": {"strength": 0.2, "radius": 0.45, "threshold": 1.35},
		"ground": {"a": 0xe0bf86, "b": 0xd6af72, "dry": 0xcba266, "dirt": 0xbb915a, "rock": 0xb07a4c, "snow": -1, "far": 0xdfbb82},
		"hills": 17.0, "mountains": 60.0, "mountainStyle": "peaks",
		"accent": [0x1f8fd0, 0xf6efe4], "lamps": false,
		"scenery": ["shrubDry", "palmOasis", "rockRed", "shrubDry"], "posts": false,
		"tuft": null,
		"real": {
			# (v8.2) a low warm sun through blowing sand: Hilly Terrain 01
			"sky": {"map": "dunes", "squeeze": 0.55, "energy": 0.40, "mean": [0.788, 1.044, 1.184], "tint": [1.22, 0.97, 0.78], "haze": 0.9, "haze_height": 0.13, "glow": 0.45, "neutral": 0.15},
			"sun": {"color": 0xffc68c, "energy": 2.4, "elevation": 13.0, "azimuth": 192.0},
			"ground": {"albedo": [0.52, 0.37, 0.22], "lit": 0.9},
			"fog": {"color": [1.18, 0.99, 0.78], "near": 160.0, "far": 5500.0, "curve": 0.6, "most": 0.93, "aerial": 0.0, "scatter": 0.3},
			"tone": {"mapper": "agx", "exposure": 1.32, "white": 14.0, "contrast": 1.62, "saturation": 1.15, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 57.0, "strength": 0.9},
			"weather": "blowing_sand",
			"air": {"drift": [0.80, 0.58, 0.36]},
			"loose": {"off": "sand", "dirt": 0xc6a274, "gravel": 0xbfa580, "sand": 0xdcb98a},
		},
	},
	"frozen": {
		# a winter morning on a frozen lake: a low, rosy sun, long blue shadows, snowy pines along the shore
		"sky": {"zenith": 0x3a78c8, "horizon": 0xf6dccc, "below": 0xd5e0ea, "clouds": 0.2, "cloudLit": 0xffeede, "cloudShade": 0xa9b4cc, "haze": 0.7},
		"sun": {"color": 0xffe0c0, "intensity": 3.0, "elevation": 17.0, "azimuth": 120.0},
		"hemi": {"sky": 0xd6e4ff, "ground": 0xa8b4c4, "intensity": 0.4},
		"env": 1.0,
		"fog": {"color": 0xdfe6f0, "near": 280.0, "far": 2900.0},
		"exposure": 0.9,
		"bloom": {"strength": 0.22, "radius": 0.4, "threshold": 1.5},
		"ground": {"a": 0xe8eef5, "b": 0xdde6ef, "dry": 0xb4c0cc, "dirt": 0x8a929c, "rock": 0x70767e, "snow": 0xf4f7fb, "far": 0xdfe8f1},
		"hills": 3.0, "mountains": 150.0, "mountainStyle": "peaks",
		"accent": [0xe8421c, 0xf4f6f8], "lamps": false,
		"scenery": ["pineSnow", "pineSnow", "rockSnow"], "posts": false,
		"tuft": null,
		"real": {
			# (v8.2) a pale low sun over the ice, a little snow in the air: Snow Field
			"sky": {"map": "frozen", "squeeze": 0.55, "energy": 0.6, "mean": [0.995, 1.003, 0.982], "tint": [0.98, 1.0, 1.05], "haze": 0.75, "haze_height": 0.10, "glow": 0.3, "disc": 14.0, "neutral": 0.1},
			"sun": {"color": 0xffdcb6, "energy": 1.35, "elevation": 15.0, "azimuth": 214.0},
			"ground": {"albedo": [0.55, 0.60, 0.68], "lit": 0.9},
			"fog": {"color": [0.96, 1.0, 1.06], "near": 160.0, "far": 5000.0, "curve": 0.6, "most": 0.93, "aerial": 0.0, "scatter": 0.2},
			"tone": {"mapper": "agx", "exposure": 1.2, "white": 14.0, "contrast": 1.6, "saturation": 1.12, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 75.0, "strength": 0.6},
			"weather": "light_snow",
			"air": {"drift": [0.90, 0.94, 1.0]},
			"loose": {"off": "snow", "dirt": 0x7d7468, "gravel": 0x8f8e8c, "snow": 0xf0f4f8, "ice": 0xe4edf2},
		},
	},
	"jungle": {
		# the rainy season: a low grey sky, mist between the trees, everything dark green and dripping
		"sky": {"zenith": 0x6c7c8a, "horizon": 0xbcc5c6, "below": 0x48583f, "clouds": 0.9, "cloudLit": 0xd9dde0, "cloudShade": 0x6c7781, "haze": 1.4},
		"sun": {"color": 0xe8eef2, "intensity": 2.1, "elevation": 52.0, "azimuth": 80.0},
		"hemi": {"sky": 0xc4d0d8, "ground": 0x4a5a3a, "intensity": 0.6},
		"env": 1.3,
		"fog": {"color": 0xa9b7b3, "near": 80.0, "far": 1500.0},
		"exposure": 1.04,
		"bloom": {"strength": 0.2, "radius": 0.45, "threshold": 1.2},
		"ground": {"a": 0x2f5a26, "b": 0x437032, "dry": 0x5c6a38, "dirt": 0x5a4230, "rock": 0x5e5a54, "snow": -1, "far": 0x2e4f2c},
		"hills": 12.0, "mountains": 140.0, "mountainStyle": "peaks",
		"accent": [0xf08a1c, 0xf2efe6], "lamps": false, "headlights": 0.45,
		"woods": {"count": 1.6, "spacing": 7.5, "peak": 0.9, "near": 70.0, "open": 0.2},
		"scenery": ["palmJungle", "treeJungle", "fern", "treeJungle", "rock"], "posts": false,
		"tuft": {"color": 0x3f7a30, "tip": 0x7fae4a},
		"real": {
			# (v8.2) the monsoon: heavy cloud, rain, mist hanging in the trees: Overcast Soil
			"sky": {"map": "jungle", "squeeze": 0.55, "energy": 0.72, "mean": [1.008, 0.998, 1.0], "tint": [0.95, 1.0, 1.03], "haze": 0.85, "haze_height": 0.12, "glow": 0.0, "disc": 0.0, "neutral": 0.1},
			"sun": {"color": 0xf4f6f4, "energy": 0.32, "elevation": 48.0, "azimuth": 345.0},
			"ground": {"albedo": [0.15, 0.16, 0.10], "lit": 0.6},
			"fog": {"color": [0.80, 0.90, 0.90], "near": 40.0, "far": 3000.0, "curve": 0.6, "most": 0.93, "aerial": 0.0, "scatter": 0.0},
			"tone": {"mapper": "agx", "exposure": 1.45, "white": 14.0, "contrast": 1.6, "saturation": 1.18, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 120.0, "strength": 0.5},
			"weather": "rain",
			"air": {"mist": 0.005, "mist_height": 10.0, "mist_all": 0.12, "bank": 0.006, "bank_at": 0.95, "bank_half": 42.0, "bank_sky": 0.46, "bank_wide": 620.0},
			"loose": {"off": "land", "land": 0x74482f, "dirt": 0x8a5638, "gravel": 0x8a6248, "mud": 0x684432},
		},
	},
	# v6.28 (the grand-prix circuits, tracks 20-22)
	"riviera": {
		# a Mediterranean afternoon: a deep blue sky, the sea, pastel houses along the streets (town),
		# palms and steep hills behind
		"sky": {"zenith": 0x1f66cf, "horizon": 0xcfe4f4, "below": 0x2a6d92, "clouds": 0.12, "cloudLit": 0xffffff, "cloudShade": 0xb0c2d4, "haze": 0.55},
		"sun": {"color": 0xfff0d6, "intensity": 3.5, "elevation": 50.0, "azimuth": 200.0},
		"hemi": {"sky": 0xd8ecff, "ground": 0xb7a07a, "intensity": 0.32},
		"env": 1.0,
		"fog": {"color": 0xcbe1f0, "near": 380.0, "far": 3300.0},
		"exposure": 0.98,
		"bloom": {"strength": 0.22, "radius": 0.45, "threshold": 1.2},
		"ground": {"a": 0xa09a8c, "b": 0xb3ab98, "dry": 0x8f9a5c, "dirt": 0x8c867a, "rock": 0xa49a88, "snow": -1, "far": 0x14465f},
		"hills": 12.0, "mountains": 170.0, "mountainStyle": "peaks",
		"accent": [0xd8262e, 0xf4f4f2], "lamps": false,
		"sea": {"level": 1.0, "water": 0x1a6a96, "deep": 0x103e62, "shallow": 0x4fb3c0, "sand": 0xd8cdb4},
		"town": {"near": 7.0, "far": 210.0, "max": 420, "h": [9.0, 34.0], "roof": 0xb4583c,
			"facades": [0xf0c48a, 0xe8a888, 0xf3d68a, 0xf6efe2, 0xdc8f6e, 0xeccaa2, 0xd3dcb6, 0xf4b98e]},
		"scenery": ["palm", "bushCoast", "palm", "broadleaf"],
		"tuft": null,
		# (v8.0) the realistic look, on tracks with a real place (def.site); everything above is the classic one.
		# See world/real/air.gd for what the numbers mean; linear colours are [r, g, b].
		"real": {
			# Kloofendal 48d (Poly Haven): fair-weather clouds, the sun 48 degrees up as in the photograph; mean = the
			# colour of its light on level ground (tools/real/sky/make_sky.py prints it)
			"sky": {"map": "riviera", "energy": 0.48, "mean": [0.846, 0.997, 1.484], "tint": [0.96, 1.03, 0.98], "haze": 0.7, "haze_height": 0.085, "glow": 0.2, "neutral": 0.25},
			# about four in the afternoon at the end of May: from the south-west, over the Rock and the harbour
			"sun": {"color": 0xffeacd, "energy": 2.1, "elevation": 48.0, "azimuth": 318.0},
			# pale stone, asphalt and roofs; lit: the share of it that the sun reaches between the houses
			"ground": {"albedo": [0.42, 0.36, 0.28], "lit": 0.55},
			# clear, but it is the seaside: about 25 km of sight, the hills behind the town already pale
			"fog": {"color": [0.84, 1.03, 1.30], "near": 900.0, "far": 12000.0, "curve": 0.6, "most": 0.85, "aerial": 0.0, "scatter": 0.12},
			"tone": {"mapper": "agx", "exposure": 1.32, "white": 14.0, "contrast": 1.65, "saturation": 1.24, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 50.0, "strength": 0.55},
			"weather": "clear",
		},
	},
	"parkland": {
		# an English summer day on an old airfield: big fair-weather clouds, flat green fields, hedges and copses
		"sky": {"zenith": 0x3168c4, "horizon": 0xd2e0ec, "below": 0x6a8a4c, "clouds": 0.62, "cloudLit": 0xffffff, "cloudShade": 0x99a9bc, "haze": 0.6},
		"sun": {"color": 0xfff1dc, "intensity": 3.1, "elevation": 47.0, "azimuth": 160.0},
		"hemi": {"sky": 0xd6e6f8, "ground": 0x5a703c, "intensity": 0.34},
		"env": 1.0,
		"fog": {"color": 0xc8d8e6, "near": 330.0, "far": 3200.0},
		"exposure": 1.0,
		"bloom": {"strength": 0.22, "radius": 0.45, "threshold": 1.15},
		"ground": {"a": 0x4f8034, "b": 0x67923f, "dry": 0x8e9452, "dirt": 0x7f6c4e, "rock": 0x8a877e, "snow": -1, "far": 0x5e8642},
		"hills": 3.0, "mountains": 45.0, "mountainStyle": "peaks",
		"accent": [0x1f5fbf, 0xf3f5f8], "lamps": false,
		"scenery": ["broadleaf", "bush", "broadleaf", "birchGreen", "bush"],
		"tuft": {"color": 0x6a9a3c, "tip": 0xa9c266},
	},
	"styria": {
		# high summer in the Styrian hills: green meadows, dark spruce woods on the slopes, the Alps behind
		"sky": {"zenith": 0x2560c4, "horizon": 0xd0e2f2, "below": 0x5f7f4a, "clouds": 0.4, "cloudLit": 0xffffff, "cloudShade": 0xa2b2c6, "haze": 0.45},
		"sun": {"color": 0xfff3de, "intensity": 3.3, "elevation": 44.0, "azimuth": 230.0},
		"hemi": {"sky": 0xd6e8ff, "ground": 0x56703e, "intensity": 0.3},
		"env": 1.0,
		"fog": {"color": 0xc6daec, "near": 340.0, "far": 3300.0},
		"exposure": 0.98,
		"bloom": {"strength": 0.2, "radius": 0.45, "threshold": 1.2},
		"ground": {"a": 0x4c7c30, "b": 0x5f8c38, "dry": 0x8a8a4e, "dirt": 0x6e5e46, "rock": 0x80807a, "snow": 0xf0f4f8, "far": 0x4a7038},
		"hills": 16.0, "mountains": 280.0, "mountainStyle": "peaks",
		"accent": [0xe8501c, 0xf4f3ee], "lamps": false,
		"woods": {"count": 1.2, "spacing": 9.0, "peak": 0.6, "near": 140.0, "open": 0.45},
		"scenery": ["pine", "pineTall", "pine", "broadleaf", "rock"],
		"tuft": {"color": 0x5e9238, "tip": 0xa4c25e},
	},
	# v6.33 (Le Mans, track 23)
	"sarthe": {
		# a June evening in the Sarthe: a low golden sun, long shadows, pine and oak woods along the
		# straights, flat farmland beyond; the headlights just start to matter
		"sky": {"zenith": 0x2d5cb4, "horizon": 0xf0d4a8, "below": 0x6a7a48, "clouds": 0.32, "cloudLit": 0xfff0d8, "cloudShade": 0x9c90a0, "haze": 0.6},
		"sun": {"color": 0xffd9a0, "intensity": 2.9, "elevation": 17.0, "azimuth": 285.0},
		"hemi": {"sky": 0xe4dcd0, "ground": 0x5a6438, "intensity": 0.32},
		"env": 0.95,
		"fog": {"color": 0xe2d2b6, "near": 320.0, "far": 3400.0},
		"exposure": 1.0,
		"bloom": {"strength": 0.24, "radius": 0.5, "threshold": 1.1},
		"ground": {"a": 0x4f7a2e, "b": 0x6b8c3a, "dry": 0x9a9450, "dirt": 0x7c6646, "rock": 0x8a8478, "snow": -1, "far": 0x5c7c3c},
		"hills": 5.0, "mountains": 40.0, "mountainStyle": "peaks",
		"accent": [0x1c5cc8, 0xf4f2ec], "lamps": false, "headlights": 0.25,
		"woods": {"count": 1.3, "spacing": 9.0, "peak": 0.75, "near": 110.0, "open": 0.35},
		"scenery": ["pine", "broadleaf", "pineTall", "broadleaf", "bush"],
		"tuft": {"color": 0x6a9238, "tip": 0xb4c060},
	},
	# v8.2 (Mountain Pass): the high pass; a copy of alpine as the classic look, a light of its own as the realistic one
	"pass": {
		"sky": {"zenith": 0x1b58bd, "horizon": 0xd2e3f3, "below": 0xdbe5ee, "clouds": 0.36, "cloudLit": 0xffffff, "cloudShade": 0xa9b8cc, "haze": 0.4},
		"sun": {"color": 0xf1f5ff, "intensity": 3.0, "elevation": 34.0, "azimuth": 205.0},
		"hemi": {"sky": 0xdbe9ff, "ground": 0x9aa4b0, "intensity": 0.3},
		"env": 0.95,
		"fog": {"color": 0xcfe0ef, "near": 380.0, "far": 3300.0},
		"exposure": 0.88,
		"bloom": {"strength": 0.18, "radius": 0.4, "threshold": 1.7},
		"ground": {"a": 0xe9eef4, "b": 0xdfe6ee, "dry": 0x8f9a7c, "dirt": 0x7d7a74, "rock": 0x7c7f86, "snow": 0xf4f7fb, "far": 0xe4ebf2},
		"hills": 12.0, "mountains": 330.0, "mountainStyle": "peaks",
		"accent": [0xd6262e, 0xf4f6f8], "lamps": false,
		"scenery": ["pineSnow", "pine", "rockGrey"],
		"tuft": null,
		"real": {
			# (v8.2) a high pass between cloud banks: Kloppenheim 03, white cloud with blue gaps
			"sky": {"map": "pass", "squeeze": 0.55, "energy": 0.66, "mean": [0.98, 0.998, 1.076], "tint": [1.02, 1.0, 0.96], "haze": 0.72, "haze_height": 0.20, "glow": 0.18, "neutral": 0.25},
			"sun": {"color": 0xfff1de, "energy": 2.15, "elevation": 36.0, "azimuth": 300.0},
			"ground": {"albedo": [0.32, 0.32, 0.31], "lit": 0.75},
			"fog": {"color": [0.86, 0.98, 1.16], "near": 450.0, "far": 9000.0, "curve": 0.62, "most": 0.80, "aerial": 0.0, "scatter": 0.1},
			"tone": {"mapper": "agx", "exposure": 1.28, "white": 14.0, "contrast": 1.48, "saturation": 1.14, "punch": 1.0},
			"glow": {"intensity": 0.35, "threshold": 4.0, "levels": [0.0, 0.6, 1.0, 0.8, 0.5, 0.3, 0.0]},
			"wind": {"to": 40.0, "strength": 0.6},
			"weather": "cloud_banks",
			"air": {"bank": 0.011, "bank_at": 1.05, "bank_half": 36.0, "bank_sky": 0.42, "in_shade": 0.30},
			"loose": {"off": "land", "land": 0x7a705f, "dirt": 0x978a78, "gravel": 0x9d988e, "snow": 0xeef2f7},
		},
	},
}

const NAMES := ["meadow", "desert", "alpine", "canyon", "dusk", "night", "seaside", "autumn", "arctic", "highland",
	"pinewood", "dunes", "frozen", "jungle", "riviera", "parkland", "styria", "sarthe", "pass"]

## Quality levels (scene.js QUALITY, plus what Godot does with them): render scale
## (the web's pixel-ratio cap at 1x DPI), bloom (glow), sun shadow map size and
## distance, share of scenery drawn, grass tufts, scenery shadows, share of wall
## sparks and nitro glow; msaa, ssao, lamp lights and terrain shadows are Godot extras.
## (v8.0) "ultra", for strong graphics cards: chosen by hand only, the default stays "high" and auto_quality
## only ever steps down.
##
## real: the same for a track with a real place (world/real/): these replace shadow, shadow_dist, splits and
## msaa there and drive air.gd and the layers. Costs are for an RTX 3060 at 1080p, from published figures and
## the cost of similar scenes, not measured here (there was no graphics card where this was made):
##   shadow, shadow_dist, splits   the sun's shadow map: 420 m reaches to the next corner and across the harbour;
##                                 farther houses keep their own light and shade. 4096 with 4 splits is 1-2 ms of drawing.
##   filter     0-5, samples of the shadow's soft edge (RenderingServer.ShadowQuality)
##   contact    the sun has its real size: shadows sharpen towards what throws them. Twice the samples, so ultra only.
##   msaa       leaves, railings and wires need 4x (alpha to coverage gets its steps from it); about 1 ms
##   ssao       0 off, 1-4 its quality; at half size (0.5-1 ms). ssil: light bounced between what is seen, about 1.5 ms
##   ssr        screen-space reflections, only worth it on wet roads and the sea at the horizon
##   sdfgi      global light: off everywhere. At 250 km/h its cascades re-voxelise the town around the car all the time
##              and lag behind; the sunlit ground in the sky's light and ssil give most of it for less.
##   mirrors    the streets in the paint and the shop windows: 13 small cube maps, each drawn once when it first comes in sight
##   plants     share of the filling plants (grass, scrub, bushes); trees off the map data are always there
##   plant_near / plant_far    m: up to here a tree is the full model / the light model; beyond, a picture of it
##   grass      m: grass blades up to this far from the camera (0 = none)
##   fall       share of the raindrops and flakes
##   veil       (v8.2) steps of the full-screen pass for mist, low cloud, blowing sand and the shadows of clouds (0 = none);
##              ten steps are about 30 texture reads a pixel, 0.5-0.8 ms
const QUALITY := {
	"ultra": {"scale": 1.0, "bloom": true, "shadow": 8192, "shadow_dist": 420.0, "splits": 4, "scenery": 1.0, "tufts": true,
		"scenery_shadows": true, "sparks": 1.0, "msaa": 4, "ssao": true, "lamp_lights": true,
		"terrain_shadows": true,
		"real": {"shadow": 8192, "shadow_dist": 700.0, "splits": 4, "filter": 4, "contact": true, "msaa": 4, "glow": true, "ssao": 3, "ssil": true,
			"ssr": true, "sdfgi": false, "mirrors": true, "plants": 1.0, "plant_near": 60.0, "plant_far": 190.0, "grass": 60.0, "fall": 1.0, "veil": 14}},
	"high": {"scale": 1.0, "bloom": true, "shadow": 4096, "shadow_dist": 320.0, "splits": 4, "scenery": 1.0, "tufts": true,
		"scenery_shadows": true, "sparks": 1.0, "msaa": 2, "ssao": true, "lamp_lights": true,
		"terrain_shadows": true,
		"real": {"shadow": 4096, "shadow_dist": 420.0, "splits": 4, "filter": 3, "contact": false, "msaa": 4, "glow": true, "ssao": 2, "ssil": false,
			"ssr": false, "sdfgi": false, "mirrors": true, "plants": 1.0, "plant_near": 40.0, "plant_far": 130.0, "grass": 35.0, "fall": 1.0, "veil": 10}},
	"medium": {"scale": 1.0, "bloom": false, "shadow": 2048, "shadow_dist": 200.0, "splits": 2, "scenery": 0.75, "tufts": true,
		"scenery_shadows": true, "sparks": 0.65, "msaa": 2, "ssao": false, "lamp_lights": false,
		"terrain_shadows": false,
		"real": {"shadow": 3072, "shadow_dist": 260.0, "splits": 2, "filter": 2, "contact": false, "msaa": 2, "glow": true, "ssao": 1, "ssil": false,
			"ssr": false, "sdfgi": false, "mirrors": false, "plants": 0.6, "plant_near": 25.0, "plant_far": 90.0, "grass": 0.0, "fall": 0.6, "veil": 6}},
	"low": {"scale": 0.85, "bloom": false, "shadow": 1024, "shadow_dist": 110.0, "splits": 1, "scenery": 0.4, "tufts": false,
		"scenery_shadows": false, "sparks": 0.3, "msaa": 0, "ssao": false, "lamp_lights": false,
		"terrain_shadows": false,
		"real": {"shadow": 2048, "shadow_dist": 130.0, "splits": 1, "filter": 0, "contact": false, "msaa": 0, "glow": false, "ssao": 0, "ssil": false,
			"ssr": false, "sdfgi": false, "mirrors": false, "plants": 0.3, "plant_near": 0.0, "plant_far": 60.0, "grass": 0.0, "fall": 0.35, "veil": 0}},
}
const QUALITY_ORDER := ["ultra", "high", "medium", "low"]


static func get_theme(theme_name: String) -> Dictionary:
	return THEMES.get(theme_name, THEMES["meadow"])


static func get_quality(level: String) -> Dictionary:
	return QUALITY.get(level, QUALITY["high"])


## sRGB Color from a 0xRRGGBB integer.
static func col(hex: int) -> Color:
	return Color.hex((hex << 8) | 0xff)


## Linear Color from a 0xRRGGBB integer (Three.js Color.setHex).
static func lin(hex: int) -> Color:
	return col(hex).srgb_to_linear()


## Unit vector pointing at the sun of a theme.
static func sun_direction(theme: Dictionary) -> Vector3:
	var el := deg_to_rad(float(theme["sun"]["elevation"]))
	var az := deg_to_rad(float(theme["sun"]["azimuth"]))
	return Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az))
