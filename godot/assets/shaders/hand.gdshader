shader_type canvas_item;
// ONE HAND, ENGRAVED: an ink outline, flat skin in the lamp, flat skin in shadow, and
// parallel cuts between the two that thicken as the light goes. Its bones come in from
// Table._shape_hand(), so a gesture bends the drawing and there is no picture to redraw.
//
// The palm and each finger are kept apart: a finger has its own edge, its own light and
// its own dark side, and its two lines run a little way down into the back of the hand
// and thin out, the way an engraver leaves a knuckle.
const int PALM = 6;        // forearm, four bones of the back, the root of the thumb
const int DIGITS = 5;      // index, middle, ring, little, thumb
const int JOINTS = 3;
const int N = 21;          // PALM + DIGITS * JOINTS
uniform vec4 bone[N];      // from.xy, to.xy, in pixels of this quad
uniform vec2 body[N];      // radius at each end, in pixels
uniform vec4 nail[5];      // where, and which way it points
uniform float nail_r[5];
uniform vec4 axis;         // the middle of the hand and the way up it
uniform vec4 sleeve;       // the cuff's edge, and the way up the arm
uniform float sleeve_r = 40.0;
uniform vec2 quad = vec2(100.0);
uniform float unit = 100.0;
uniform float dark_side = -1.0;   // which way is away from the lamp, across the hand
uniform vec4 ink : source_color = vec4(0.071, 0.043, 0.078, 1.0);
uniform vec4 flesh : source_color = vec4(0.941, 0.780, 0.573, 1.0);
uniform vec4 blush : source_color = vec4(0.898, 0.643, 0.443, 1.0);
uniform vec4 dusk : source_color = vec4(0.416, 0.184, 0.235, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.831, 0.541, 1.0);
uniform vec4 pearl : source_color = vec4(1.0, 0.902, 0.722, 1.0);
uniform vec4 cloth : source_color = vec4(0.227, 0.094, 0.212, 1.0);
uniform vec4 thread : source_color = vec4(0.878, 0.635, 0.227, 1.0);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float melt(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1.0 - h); }

// How far outside one bone (x), how far along it (y), how far across it in radii (z).
vec3 off(int i, vec2 p) {
	vec2 a = bone[i].xy; vec2 ab = bone[i].zw - a; vec2 v = p - a;
	float l = max(length(ab), 0.001); vec2 d = ab / l;
	float t = dot(v, d) / l; float c = clamp(t, 0.0, 1.0);
	float r = mix(body[i].x, body[i].y, c);
	return vec3(length(v - ab * c) - r, t, dot(v, vec2(-d.y, d.x)) / max(r, 0.001));
}

void fragment() {
	vec2 at = UV * quad;
	// Most of the quad is table. Nothing of a hand is further than this from its middle,
	// but the arm, which leaves downward.
	vec2 mid = at - axis.xy; vec2 along_ = normalize(axis.zw);
	if (dot(mid, mid) > unit * unit * 1.10 || (abs(dot(mid, vec2(-along_.y, along_.x))) > unit * 0.62 && dot(mid, along_) < -unit * 0.25)) { discard; }
	// The hand that cut it was not a machine.
	vec2 p = at + (vec2(noise(at / unit * 15.0), noise(at / unit * 15.0 + 31.0)) - 0.5) * unit * 0.011;
	float px = 0.7;
	float w = max(unit * 0.0150, 2.2);                       // the outline
	vec2 up = normalize(axis.zw); vec2 side = vec2(-up.y, up.x);

	float palm = 1e5;
	for (int i = 0; i < PALM; i++) { palm = melt(palm, off(i, p).x, unit * (i == 0 ? 0.001 : 0.055)); }

	float whole = palm;
	float lines = 0.0;        // ink inside the outline
	vec2 q = p - axis.xy;
	// The back of the hand, from the lamp's side (-1) to the dark one (1), as one round thing.
	float across = dot(q, side) * dark_side / (unit * 0.225);
	float shade = across + 0.16 * sin(dot(q, up) / unit * 5.0 + 0.6);
	float far = across;       // where the last light catches the far edge
	float red = 0.0;
	float mine = -1.0;
	for (int f = 0; f < DIGITS; f++) {
		float d = 1e5; float along = 0.0; float turn = 0.0; float near = 1e5;
		// A finger is worked out only round itself: three joints, their wrinkles and two
		// edges, for every pixel of the quad, was most of what a hand cost.
		vec2 foot = bone[PALM + f * JOINTS].xy; vec2 reach_ = bone[PALM + f * JOINTS + 2].zw - foot;
		vec2 apart = p - foot - reach_ * clamp(dot(p - foot, reach_) / max(dot(reach_, reach_), 1.0), 0.0, 1.0);
		if (dot(apart, apart) > unit * unit * 0.045) { continue; }
		for (int j = 0; j < JOINTS; j++) {
			vec3 o = off(PALM + f * JOINTS + j, p);
			d = melt(d, o.x, unit * 0.012);
			if (o.x < near) { near = o.x; along = float(j) + clamp(o.y, j == 0 ? -1.0 : 0.0, 1.0); turn = o.z * dark_side; }
			// Where a joint wrinkles: two short cuts across it, bowed.
			if (j > 0) {
				vec4 b = bone[PALM + f * JOINTS + j]; vec2 dir = normalize(b.zw - b.xy); float r = body[PALM + f * JOINTS + j].x;
				vec2 v = p - b.xy; float x = dot(v, vec2(-dir.y, dir.x)) / r; float y = dot(v, dir) / r;
				float taper = 1.0 - smoothstep(0.15, 0.62, abs(x));
				for (float e = -1.0; e < 2.0; e += 2.0) {
					float arc = abs(y - e * (0.17 + 0.14 * (1.0 - x * x)) + 0.05) * r;
					lines = max(lines, step(0.01, taper) * (1.0 - smoothstep(unit * 0.0052 * taper - px, unit * 0.0052 * taper + px, arc)) * step(o.x, 0.0) * (j == 1 ? 1.0 : 0.75));
				}
				red = max(red, 1.0 - smoothstep(0.62, 0.66, length(vec2(x * 0.95, y * 0.85))));
			}
		}
		whole = melt(whole, d, unit * (f == 4 ? 0.050 : 0.022));
		// This finger over what is behind it: its light, and its own two edges.
		float on = smoothstep(px, -px, d);
		float own = on * smoothstep(0.02, f == 4 ? 0.75 : 0.42, along);
		shade = mix(shade, turn * 0.92 + (f == 3 ? 0.62 : (f == 2 ? 0.12 : -0.10)), own);
		far = mix(far, f == 3 ? turn + 0.25 : 0.0, own);
		float thin = smoothstep(f == 4 ? 0.30 : 0.02, f == 4 ? 1.0 : 0.50, along);
		float edge = 1.0 - smoothstep(w * 0.78 * thin - px, w * 0.78 * thin + px, abs(d + w * 0.35));
		lines = max(lines, edge * step(0.02, thin));
	}
	// The bones of the back, from each knuckle toward the wrist.
	for (int i = 1; i < 5; i++) {
		vec4 b = bone[i]; vec2 v = p - b.zw; vec2 dir = normalize(b.xy - b.zw); float l = length(b.xy - b.zw);
		float t = dot(v, dir) / l; float x = abs(dot(v, vec2(-dir.y, dir.x)) + unit * 0.010 * sin(t * 6.0));
		float thick = unit * 0.0050 * smoothstep(0.12, 0.24, t) * (1.0 - smoothstep(0.34, 0.62, t));
		lines = max(lines, step(unit * 0.0006, thick) * (1.0 - smoothstep(thick - px, thick + px, x)));
	}

	vec4 o = vec4(0.0);
	vec2 arm = normalize(sleeve.zw); vec2 s = p - sleeve.xy;
	float v = dot(s, arm); float u = dot(s, vec2(-arm.y, arm.x));
	if (whole < 2.0) {
		// Light, cuts, dark. The cuts are at one angle everywhere and swell toward the dark.
		float cut = abs(fract(dot(at, vec2(0.6157, 0.7880)) / (unit * 0.026)) - 0.5) * 2.0;
		float fine = 2.0 * px / (unit * 0.026);
		float swell = smoothstep(0.06, 0.52, shade) * 0.62;
		vec3 c = mix(flesh.rgb, blush.rgb, red * 0.55);
		float dim = smoothstep(0.0, 0.02, shade - 0.46);
		c = mix(c, dusk.rgb, dim);
		c = mix(c, ink.rgb, smoothstep(-fine, fine, swell - cut) * step(0.06, shade) * (1.0 - 0.55 * smoothstep(0.60, 1.0, shade)) * (1.0 - smoothstep(0.86, 0.90, shade) ));
		// The far edge, where the candle comes round.
		float lick = smoothstep(-w * 2.3 - px, -w * 2.3 + px, whole) * smoothstep(0.62, 0.70, far);
		c = mix(c, rim.rgb, lick);
		c = mix(c, ink.rgb, lines);
		for (int i = 0; i < 5; i++) {
			vec2 n = p - nail[i].xy; vec2 dir = nail[i].zw; float r = nail_r[i];
			vec2 l = vec2(dot(n, vec2(-dir.y, dir.x)), dot(n, dir));
			// Almond: narrower toward the tip.
			float a = (length(l / vec2(r * (0.72 - 0.16 * l.y / r), r * 1.16)) - 1.0) * r * 0.8;
			c = mix(c, ink.rgb, smoothstep(w * 0.42 + px, w * 0.42 - px, a));
			c = mix(c, pearl.rgb, smoothstep(px, -px, a));
		}
		c = mix(c, ink.rgb, smoothstep(-w - px, -w + px, whole));
		o = vec4(c, smoothstep(px, -px, whole - w * 0.35));
	}
	// The cuff.
	float hem = -v + u * u / (sleeve_r * 7.0);
	float sd = max(abs(u) - sleeve_r * (1.0 + 0.10 * clamp(v / unit, 0.0, 2.0)), hem);
	if (sd < 2.0) {
		float cut = abs(fract(dot(at, vec2(0.6157, 0.7880)) / (unit * 0.026)) - 0.5) * 2.0;
		vec3 c = mix(cloth.rgb, ink.rgb, step(cut, 0.6 * smoothstep(-0.1, 0.8, u * dark_side / sleeve_r)));
		float band = -hem - unit * 0.045;
		c = mix(c, thread.rgb, smoothstep(unit * 0.011 + px, unit * 0.011 - px, abs(band)));
		c = mix(c, ink.rgb, smoothstep(-w - px, -w + px, sd));
		float a = smoothstep(px, -px, sd - w * 0.35);
		o = vec4(mix(o.rgb, c, a), max(o.a, a));
	}
	COLOR = o;
}
