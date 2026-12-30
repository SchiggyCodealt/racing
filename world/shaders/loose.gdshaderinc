// loose.gdshaderinc (v8.2)
// ------------------------------------------------------------------
// Dust, sand, snow and water in the air behind the wheels (car_effects.gd Spray), one MultiMesh instance a puff. Nothing is
// simulated: a puff is written once when it leaves the wheel and flies by itself here, from its age: slowed down by the air,
// carried off by the wind (real_wind), sinking or rising, growing and dissolving. Packed into the instance:
//   transform  x: speed at the start (m/s);  y: (time of birth, life, size at birth);  z: (size at the end, sinking m/s2, seed);  origin
//   colour     rgb, density;  custom.x: the ground's height there;  custom.y: how fast the air slows it (1/s)
// Its look is a small cloud computed beforehand (puffs.png: how much light passes from the right, the left and above, and its density),
// so the sun lights the right side of it, shines through its thin edges and leaves its body in its own shade; it takes the
// shadows of cars and trees. LOOSE_SOFT: it fades where it meets the ground and cars (reads the depth).
global uniform vec4 real_wind;

uniform sampler2D puffs : filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
#ifdef LOOSE_SOFT
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
#endif

varying flat vec4 v_color;
varying flat vec2 v_turn;   // (cos, sin) of the picture's turn
varying flat vec2 v_tile;
varying flat float v_fade;  // 0 young .. 1 gone
varying flat float v_size;
varying flat float v_there;   // 0..1: it has only just left the wheel
varying vec2 v_uv;
varying vec3 v_sprite;      // the light passing from right, left, above (for light())
varying float v_dense;

void vertex() {
	vec3 go = MODEL_MATRIX[0].xyz;
	vec3 a = MODEL_MATRIX[1].xyz;
	vec3 b = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	float age = now - a.x;
	float f = age / max(a.y, 0.01);
	if (f < 0.0 || f >= 1.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float k = max(INSTANCE_CUSTOM.y, 0.1);
		float e = (1.0 - exp(-k * age)) / k;
		vec3 wind = vec3(real_wind.x, 0.0, real_wind.y) * real_wind.z * 2.4;
		float size = mix(a.z, b.x, 1.0 - exp(-3.2 * f)) * (0.8 + 0.4 * f);
		vec3 p = at + go * e + wind * (age - e);
		p.y += -0.5 * b.y * age * age / (1.0 + 0.6 * age);
		p.y = max(p.y, INSTANCE_CUSTOM.x + size * 0.18);
		float an = b.z * 40.0 + (fract(b.z * 7.0) - 0.5) * 0.9 * age;
		v_turn = vec2(cos(an), sin(an));
		v_tile = vec2(mod(floor(b.z * 8.0), 4.0), floor(b.z * 2.0)) * vec2(0.25, 0.5);
		v_fade = f;
		v_size = size;
		v_there = min(1.0, age * 22.0);
		v_color = COLOR;
		v_uv = VERTEX.xy + 0.5;
		vec4 mv = VIEW_MATRIX * vec4(p, 1.0);
		vec2 q = VERTEX.xy * size;
		// a little wider than high once it has settled
		q = vec2(q.x * v_turn.x - q.y * v_turn.y, q.x * v_turn.y + q.y * v_turn.x) * vec2(1.0 + 0.25 * f, 1.0 - 0.12 * f);
		// drawn out along its way while it is fast: the clouds of one wheel run together into a trail
		vec2 way = (VIEW_MATRIX * vec4(go, 0.0)).xy;
		way /= max(length(way), length(go) * 0.35 + 0.01);
		q += way * dot(q, way) * 1.7 * exp(-age * 3.5);
		mv.xy += q;
		VERTEX = mv.xyz;
		POSITION = PROJECTION_MATRIX * mv; // (written in one case, it has to be in the other)
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.6));
	}
}

void fragment() {
	vec2 uv = vec2(v_uv.x, 1.0 - v_uv.y);
	vec4 s = texture(puffs, v_tile + clamp(uv, 0.004, 0.996) * vec2(0.25, 0.5));
	// it frays from the edges inwards as it thins out
	float ero = v_fade * 0.45;
	float a = smoothstep(ero, ero + 0.90, s.a);
	a *= v_color.a * v_there * pow(1.0 - v_fade, 1.4);
	a *= smoothstep(0.9, 3.0, length(VERTEX)); // (none inside the car round a driver's eyes)
#ifdef LOOSE_SOFT
	float z = textureLod(depth_map, SCREEN_UV, 0.0).r;
	vec4 b = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	a *= clamp((-b.z / b.w + VERTEX.z) / (0.22 * v_size + 0.05), 0.0, 1.0);
#endif
	if (a < 0.004) discard;
	v_sprite = mix(s.rgb, vec3(0.5), 0.30 + 0.25 * v_fade); // (dust has soft relief, not a cauliflower's)
	v_dense = s.a * (1.0 - 0.6 * v_fade);
	ALBEDO = v_color.rgb;
	AO = mix(0.55, 1.0, s.b);
	ALPHA = a;
}

void light() {
	// the light's direction in the turned picture: x right, y up, z towards the eye
	vec3 l = vec3(LIGHT.x * v_turn.x + LIGHT.y * v_turn.y, -LIGHT.x * v_turn.y + LIGHT.y * v_turn.x, LIGHT.z);
	vec3 w = l * l;
	float under = 0.30 * (v_sprite.x + v_sprite.y) + 0.08;
	float side = (l.x > 0.0 ? v_sprite.x : v_sprite.y) * w.x + (l.y > 0.0 ? v_sprite.z : under) * w.y;
	float front = 0.45 + 0.45 * v_sprite.z;
	float back = mix(1.35, 0.25, v_dense); // (through its thin edges, bright against the sun)
	DIFFUSE_LIGHT += (side + (l.z > 0.0 ? front : back) * w.z) * ATTENUATION * LIGHT_COLOR / PI;
}
