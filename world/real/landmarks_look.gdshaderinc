// landmarks_look.gdshaderinc (v8.0): the vertex and fragment stages of landmarks.gdshader and landmarks_boat.gdshader.
void vertex() {
#ifdef AFLOAT
	afloat(VERTEX, NORMAL, MODEL_MATRIX[3].xyz, sway);
#endif
	layer = slot(COLOR.a);
#ifndef AFLOAT
	// things of a MultiMesh: the paint of each
	if (UV2.y > 0.99) {
		COLOR.rgb *= INSTANCE_CUSTOM.rgb;
	}
#endif
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 a = texture(albedo_tex, vec3(UV, layer));
	vec4 nr = texture(nr_tex, vec3(UV, layer));
	vec3 tint = COLOR.rgb * 2.0;
#ifdef AFLOAT
	tint *= UV2.y > 0.75 ? paint.rgb : (UV2.y > 0.25 ? accent.rgb : vec3(1.0));
#endif
	// weather: soft patches everywhere, streaks down the walls
	vec3 wn = abs(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 wall = wn.x > wn.z ? wpos.zy : wpos.xy;
	vec3 g = texture(albedo_tex, vec3(wn.y > 0.7 ? wpos.xz * 0.045 : wall * vec2(0.055, 0.03), GRIME)).rgb;
	float glass = step(nr.b, 0.12);
#ifndef AFLOAT
	bool window = rooms && layer > 8.5 && layer < 12.5;
	Pane w;
	if (window) {
		glass = 1.0 - smoothstep(0.12, 0.40, nr.b);
		w = pane(layer < 9.5 ? UV * vec2(1.0, 0.5) : UV, UV2.y, VERTEX, NORMAL, VIEW, a.rgb);
		a.rgb = mix(a.rgb * tint, w.alb, glass) / max(tint, vec3(0.01));
	}
#endif
	float dirt = mix(1.0, 0.80 + 0.40 * g.r, 0.8) * mix(1.0, 0.86 + 0.26 * g.g, (1.0 - wn.y) * 0.9);
	float ao = clamp(UV2.x, 0.0, 1.0);
#ifdef AFLOAT
	// white all round: light finds its way under the decks
	ao = 0.25 + 0.75 * ao;
#endif
	ALBEDO = a.rgb * tint * mix(dirt, 1.0, glass) * mix(vec3(0.78, 0.74, 0.70), vec3(1.0), smoothstep(0.1, 0.75, ao));
	NORMAL = bump(NORMAL, VERTEX, UV, (nr.rg * 2.0 - 1.0) * normal_depth);
	ROUGHNESS = clamp(nr.b + (g.r - 0.5) * 0.12 * (1.0 - glass), 0.03, 1.0);
	METALLIC = layer == 17.0 ? 0.75 : 0.0;
	SPECULAR = mix(0.5, 0.8, glass);
#ifndef AFLOAT
	if (window) {
		NORMAL = normalize(NORMAL + w.lean * glass);
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		mirror(r, wpos, glass, ALBEDO, METALLIC, SPECULAR);
		EMISSION = w.lamp * glass;
	}
#endif
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
}
