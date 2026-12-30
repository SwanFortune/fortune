shader_type canvas_item;
// ONE HAND, as a solid. Its bones come in as tapered capsules (Table.hand_bones());
// this melts them into one body — a height above the table at every pixel — and
// lights that from the lamp. So the hand has a back, knuckles and a side in
// shadow whatever a gesture does to it, and there is no drawing to redraw.
const int N = 16;
uniform vec4 bone[N];      // from.xy, to.xy, in pixels of this quad
uniform vec4 body[N];      // radius at each end, height of the axis, how flat
uniform vec4 nail[5];      // where, and which way it points
uniform float nail_r[5];
uniform vec4 crease[10];   // where a joint wrinkles, and across what
uniform vec4 sleeve;       // the cuff's edge, and the way up the arm
uniform float sleeve_r = 40.0;
uniform vec2 quad = vec2(100.0);
uniform float unit = 100.0;
uniform vec3 lamp = vec3(0.4, -0.7, 0.6);
uniform vec3 skin : source_color = vec3(0.74, 0.555, 0.43);
uniform vec3 cloth : source_color = vec3(0.23, 0.17, 0.15);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// How far outside the hand a point is (x), and how high the hand stands there (y).
vec2 solid(vec2 p) {
	float d = 1e5; float top = -1e5; float k = unit * 0.026;
	for (int i = 0; i < N; i++) {
		vec2 a = bone[i].xy; vec2 ab = bone[i].zw - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.001), 0.0, 1.0);
		float r = mix(body[i].x, body[i].y, t);
		if (r < 0.01) { continue; }
		float e = length(p - a - ab * t);
		float s = e - r;
		float h = body[i].z + sqrt(max(r * r - e * e, 0.0)) * body[i].w - max(s, 0.0) * 1.5;
		float m = clamp(0.5 + 0.5 * (d - s) / k, 0.0, 1.0);
		d = mix(d, s, m) - k * m * (1.0 - m);
		float q = clamp(0.5 + 0.5 * (h - top) / (k * 1.3), 0.0, 1.0);
		top = mix(top, h, q) + k * 1.3 * q * (1.0 - q);
	}
	for (int i = 0; i < 10; i++) {
		vec2 v = p - crease[i].xy; vec2 along = crease[i].zw;
		float u = dot(v, along); float w = dot(v, vec2(-along.y, along.x));
		top -= unit * 0.009 * exp(-w * w / (unit * unit * 0.0011)) * (0.5 + 0.5 * cos(u / unit * 150.0)) * exp(-u * u / (unit * unit * 0.00035));
	}
	return vec2(d, top);
}

float fold(vec2 p, vec2 up) {
	vec2 v = p - sleeve.xy; float u = dot(v, up); float w = dot(v, vec2(-up.y, up.x));
	float round_ = sqrt(max(1.0 - (w * w) / (sleeve_r * sleeve_r), 0.0)) * sleeve_r;
	return round_ + unit * 0.018 * (0.35 * abs(sin(w / unit * 62.0)) * abs(sin(u / unit * 48.0 + 0.9 * sin(w / unit * 62.0))) + noise(vec2(w / unit * 9.0, u / unit * 4.0)) + 0.6 * sin(u / unit * 26.0 + w / unit * 7.0));
}

vec3 lit(vec3 n, vec3 base, float gloss, float soft) {
	vec3 L = normalize(lamp);
	float w = dot(n, L);
	// Light goes a little way into skin and comes out red at the edge of shadow.
	vec3 key = vec3(1.0, 0.80, 0.58) * 1.55 * smoothstep(vec3(-0.42, -0.20, -0.14) * soft - vec3(0.02), vec3(1.0), vec3(w));
	vec3 sky = vec3(0.09, 0.14, 0.18) * (0.5 + 0.5 * dot(n, normalize(vec3(-lamp.x, 0.4, 0.4))));
	vec3 back = vec3(0.16, 0.10, 0.06) * (0.6 + 0.4 * n.z);
	float s = pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 26.0) * gloss;
	return base * (key + sky + back) + vec3(1.0, 0.86, 0.68) * s;
}

void fragment() {
	vec2 p = UV * quad;
	vec2 up = normalize(sleeve.zw);
	vec2 q = p - sleeve.xy;
	float arm = dot(q, up);
	float across = dot(q, vec2(-up.y, up.x));
	float hem = arm - unit * 0.006 * sin(across / unit * 20.0) + across * across / (sleeve_r * 5.0);
	float sd = max(abs(across) - sleeve_r * (1.0 + 0.10 * clamp(arm / unit, 0.0, 2.0)), -hem);
	vec2 s = solid(p);
	vec4 o = vec4(0.0);
	// A shadow on whatever the hand is in front of.
	float shade = solid(p - vec2(-lamp.x, 1.0) * unit * 0.035).x;
	o = vec4(0.0, 0.0, 0.0, 0.42 * (1.0 - smoothstep(-unit * 0.03, unit * 0.045, shade)));
	if (s.x < 1.0) {
		float e = 1.0;
		vec3 n = normalize(vec3(s.y - solid(p + vec2(e, 0.0)).y, s.y - solid(p + vec2(0.0, e)).y, e * 1.25));
		vec3 base = pow(skin, vec3(2.2));
		// Warmer at the tips and the joints, as a hand is.
		float warm = 0.0; float nl = 0.0; float rim = 0.0;
		for (int i = 0; i < 5; i++) {
			vec2 v = p - nail[i].xy; vec2 dir = nail[i].zw; float r = nail_r[i];
			vec2 l = vec2(dot(v, vec2(-dir.y, dir.x)), dot(v, dir));
			warm += exp(-dot(v, v) / (r * r * 7.0));
			float a = length(l / vec2(r * 0.74, r * 1.02));
			nl = max(nl, 1.0 - smoothstep(0.86, 1.0, a));
			rim = max(rim, smoothstep(0.72, 0.98, a) * (1.0 - smoothstep(0.98, 1.16, a)));
		}
		for (int i = 0; i < 10; i++) { vec2 v = p - crease[i].xy; warm += 0.55 * exp(-dot(v, v) / (unit * unit * 0.0016)); }
		base = mix(base, base * vec3(0.98, 0.70, 0.60), clamp(warm * 0.7, 0.0, 0.8));
		// Hands that have been in the garden and the ash: the joints and round the
		// nails keep some of it, and the skin is not one colour.
		float grime = clamp(warm * 0.45, 0.0, 0.6) * smoothstep(0.35, 0.75, noise(p / unit * 24.0 + 7.0));
		base *= mix(vec3(1.0), vec3(0.52, 0.46, 0.38), grime);
		base *= 0.86 + 0.24 * noise(p / unit * 9.0);
		base *= 0.95 + 0.10 * noise(p / unit * 38.0);
		vec3 col = lit(n, base, 0.10, 1.0);
		col = mix(col, lit(normalize(n + vec3(0.0, 0.0, 0.4)), pow(vec3(0.90, 0.70, 0.60), vec3(2.2)), 0.42, 0.5), nl * 0.8);
		col *= 1.0 - 0.55 * rim;
		// Where two parts meet, less of the room gets in.
		col *= mix(0.50, 1.0, smoothstep(-unit * 0.004, -unit * 0.030, s.x));
		col *= mix(1.0, 0.35, 1.0 - smoothstep(0.0, unit * 0.10, -hem));
		col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
		float a = 1.0 - smoothstep(-0.6, 0.6, s.x);
		o = vec4(mix(o.rgb, col, a), max(o.a, a));
	}
	if (sd < 1.0) {
		float h = fold(p, up);
		vec3 n = normalize(vec3(h - fold(p + vec2(1.0, 0.0), up), h - fold(p + vec2(0.0, 1.0), up), 1.3));
		vec3 col = lit(n, pow(cloth, vec3(2.2)) * (0.85 + 0.3 * noise(p * 0.9)), 0.03, 0.3);
		// A shirt cuff showing under it, and the thread along the hem.
		col = mix(col, lit(n, vec3(0.62, 0.55, 0.42), 0.05, 0.4), 1.0 - smoothstep(unit * 0.034, unit * 0.040, hem));
		col *= mix(0.55, 1.0, smoothstep(0.0, unit * 0.016, abs(hem - unit * 0.040)));
		col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
		float a = 1.0 - smoothstep(-0.6, 0.6, sd);
		o = vec4(mix(o.rgb, col, a), max(o.a, a));
	}
	COLOR = o;
}
