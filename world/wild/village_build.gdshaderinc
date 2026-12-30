// village_build.gdshaderinc (v8.2): the look of everything made with tools/real/wild_places/ (houses, landmarks, vehicles, fences).
// ------------------------------------------------------------------
// Colour: rgb = tint / 2, a = layer of tr_wildplaces / 255. UV in tiles. UV2: x = how much sky the corner sees, y = 1: takes the
// thing's own paint (instance uniform, or INSTANCE_CUSTOM in a MultiMesh: MANY), on a window the window's own number (1: the dark glass of a vehicle).
// The place's weather is on it: snow on what looks up, dust or mud at the feet, moss, rain, lamps behind the windows.
#include "res://world/real/landmarks.gdshaderinc"

global uniform float real_wet;
uniform float snow = 0.0;                                   // 0..1: how much lies there
uniform vec4 dust : source_color = vec4(0.5, 0.4, 0.3, 0.0); // the ground's colour, thrown up at the feet of walls and lying on ledges
uniform vec4 moss : source_color = vec4(0.16, 0.22, 0.07, 0.0);
uniform float lamps = 0.3;                                  // how many of the windows are lit
uniform float lamp_power = 1.0;

const float WINDOW = 34.0;
const float GRIME_WILD = 33.0;
const float SNOW = 30.0;

varying float over;                                         // m above the thing's zero

#ifndef MANY
instance uniform vec4 own_paint : source_color = vec4(1.0);
#endif

void vertex() {
	layer = slot(COLOR.a);
	if (UV2.y > 0.99) {
#ifdef MANY
		COLOR.rgb *= INSTANCE_CUSTOM.rgb;
#else
		COLOR.rgb *= own_paint.rgb;
#endif
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	over = VERTEX.y;
}

void fragment() {
	vec4 a = texture(albedo_tex, vec3(UV, layer));
	vec4 nr = texture(nr_tex, vec3(UV, layer));
	vec3 tint = COLOR.rgb * 2.0;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 an = abs(wn);
	vec2 wall = an.x > an.z ? wpos.zy : wpos.xy;
	vec3 g = texture(albedo_tex, vec3(an.y > 0.7 ? wpos.xz * 0.045 : wall * vec2(0.055, 0.03), GRIME_WILD)).rgb;
	vec3 g2 = texture(albedo_tex, vec3((an.y > 0.7 ? wpos.xz : wall) * 0.31, GRIME_WILD)).rgb;
	bool window = layer > 33.5 && layer < 34.5;
	bool snowy = layer > 29.5 && layer < 30.5;
	float glass = 0.0;
	Pane w;
	if (window) {
		glass = 1.0 - smoothstep(0.12, 0.40, nr.b);
		if (rooms && UV2.y < 0.99) {
			w = pane(UV, UV2.y, VERTEX, NORMAL, VIEW, a.rgb);
		} else {
			w.alb = vec3(0.04);
			w.lamp = vec3(0.0);
			w.lean = vec3(0.0);
		}
		a.rgb = mix(a.rgb * tint, w.alb, glass) / max(tint, vec3(0.01));
	}
	float ao = clamp(UV2.x, 0.0, 1.0);
	float dirt = mix(1.0, 0.80 + 0.40 * g.r, 0.8) * mix(1.0, 0.86 + 0.26 * g.g, (1.0 - an.y) * 0.9 * smoothstep(0.40, 0.72, g.r));
	vec3 alb = a.rgb * tint * mix(dirt, 1.0, max(glass, snowy ? 0.8 : 0.0)) * mix(vec3(0.78, 0.74, 0.70), vec3(1.0), smoothstep(0.1, 0.75, ao));
	float rough = clamp(nr.b + (g.r - 0.5) * 0.12 * (1.0 - glass), 0.03, 1.0);
	vec3 n = bump(NORMAL, VERTEX, UV, (nr.rg * 2.0 - 1.0) * normal_depth);
	// the ground's colour at the foot of the walls and on ledges
	float splash = (1.0 - smoothstep(0.05, 0.55 + 1.1 * g.g, over)) * (0.35 + 0.65 * g2.r) + max(wn.y, 0.0) * (0.25 + 0.6 * g2.r) * 0.6;
	alb = mix(alb, dust.rgb * (0.75 + 0.5 * g2.b), clamp(splash * dust.a, 0.0, 0.85) * (1.0 - glass) * (snowy ? 0.0 : 1.0));
	float green = moss.a * smoothstep(0.42, 0.75, g.r * 0.6 + g2.r * 0.55 + max(wn.y, 0.0) * 0.28 + (1.0 - ao) * 0.25) * (1.0 - glass) * step(layer, 32.5) * ((layer > 20.5 && layer < 22.5) || (layer > 24.5 && layer < 26.5) ? 0.2 : 1.0);
	alb = mix(alb, moss.rgb * (0.6 + 0.8 * g2.r), green * 0.85);
	rough = mix(rough, 0.95, green);
	// rain
	float wet = real_wet * (1.0 - glass) * (0.6 + 0.4 * max(wn.y, 0.0));
	alb *= 1.0 - 0.38 * wet;
	rough = mix(rough, 0.22 + 0.25 * g2.r, wet * 0.8);
	// snow
	vec3 bn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	float lies = snowy ? 1.0 : smoothstep(0.35, 0.62, wn.y * 0.75 + bn.y * 0.25 + (g2.r - 0.5) * 0.45) * smoothstep(0.05, 0.3, snow) * smoothstep(0.15, 0.5, ao);
	lies = max(lies, snow * 0.8 * smoothstep(0.72, 0.95, g2.r + 0.45 * (1.0 - smoothstep(0.0, 0.7, over))) * step(over, 2.0) * smoothstep(0.2, 0.6, ao));
	lies *= 1.0 - glass;
	if (!snowy) {
		alb = mix(alb, vec3(0.80, 0.84, 0.90) * (0.9 + 0.12 * g2.b), lies);
	}
	rough = mix(rough, 0.68, lies);
	n = normalize(mix(n, NORMAL, lies * 0.7));
	ALBEDO = alb;
	NORMAL = n;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 0.8, glass);
	if (window) {
		NORMAL = normalize(NORMAL + w.lean * glass);
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		mirror(r, wpos, glass, ALBEDO, METALLIC, SPECULAR);
		float lit = step(1.0 - lamps, rnd(floor(UV2.y * 1000.0 + 0.5) * 0.001 + 0.31)) * step(UV2.y, 0.99);
		EMISSION = (w.lamp * 0.4 + vec3(1.0, 0.60, 0.27) * (0.10 + w.alb * 1.9)) * lit * lamp_power * glass;
	}
	if (snowy || lies > 0.5) {
		BACKLIGHT = vec3(0.05, 0.07, 0.09);
	}
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
}
