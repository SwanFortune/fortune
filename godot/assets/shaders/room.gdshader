shader_type canvas_item;
// THE PARLOUR, PRINTED, AND ALIVE. The drawing comes in passes (art/ink/room.py): what
// the lamp shows, with holes where the night is, and two more that are added over it at
// a strength of their own. Behind the holes this cuts THE GREAT GLOW: flat rings with a
// torn edge, a disc, and the rays between them, round whoever is sitting there. It is
// cut here and not in the picture because it moves: every tooth of every ring burns a
// little higher or lower by itself, the rays go round like a slow clock, and all of it
// opens as the person in front of it mends.
// The door can stand open, and what comes in moves what hangs from the beam; a reading
// that lands goes out through the glow as a ring; the caps on the Minitel take turns;
// the cat, where there is one, blinks.
// Set up by scenes/Room.gd, which has it drawn twelve times a second and not once a
// frame. With `clock` standing still, everything in it does.
uniform sampler2D lamp : filter_linear_mipmap, hint_default_black;
uniform sampler2D cold : filter_linear_mipmap, hint_default_black;
uniform sampler2D glow : filter_linear_mipmap, hint_default_black;
uniform vec2 uv_from = vec2(0.0);   // the part of the picture this screen shows
uniform vec2 uv_size = vec2(1.0);
// All of these in the units the picture was drawn in: the frame's 1280 by 720.
uniform vec2 from = vec2(-224.0, -240.0);
uniform vec2 whole = vec2(1728.0, 960.0);
uniform vec4 door = vec4(0.0);
uniform vec4 window_ = vec4(0.0);
uniform vec4 tube = vec4(0.0);
uniform vec2 heart = vec2(640.0, 190.0);  // the middle of the glow
uniform float wide = 1.0;                 // its size
uniform float awake = 1.0;                // 0: nobody there, and it is an ember
uniform float mended = 0.0;               // 0..1, how much of them is
uniform float lamp_on = 1.0;
uniform float cold_on = 1.0;
uniform float glow_on = 1.0;
uniform float knock = 0.0;
uniform float clock = 0.0;                // seconds
uniform vec4 leaf = vec4(0.0);            // the part of the door that opens
uniform float open = 0.0;                 // 0..1, how far
uniform float draught = 0.0;              // how hard what hangs is blown, 1 on a quiet night
uniform vec4 still[3];                    // what stands in front of the herbs, and does not
uniform float answer = 1000.0;            // seconds since a reading landed
uniform float loud = 0.0;                 // 0..1, how much of one
uniform float shy = 0.0;                  // 0..1, their denial: the glow draws in
uniform vec4 eyes = vec4(0.0);            // the cat's, one and the other
uniform float wink = 0.0;
uniform vec4 knocker = vec4(0.0);         // the pin the brass hand hangs from, and its half width and length

const vec3 INK = vec3(0.071, 0.043, 0.078);
const vec3 NIGHT = vec3(0.106, 0.063, 0.149);
const vec3 PLUM = vec3(0.227, 0.094, 0.212);
const vec3 WINE = vec3(0.420, 0.149, 0.220);
const vec3 RUST = vec3(0.659, 0.267, 0.184);
const vec3 AMBER = vec3(0.863, 0.525, 0.212);
const vec3 PALE = vec3(1.0, 0.863, 0.573);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float wander(float t, float who) { float i = floor(t); float f = smoothstep(0.0, 1.0, fract(t)); return mix(hash(vec2(i, who)), hash(vec2(i + 1.0, who)), f); }
float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
bool within(vec2 p, vec4 r) { return r.z > 0.0 && p.x > r.x && p.y > r.y && p.x < r.x + r.z && p.y < r.y + r.w; }

// How far inside a ring with `n` teeth this is, in the drawing's units.
float ring(float r, float turn, float radius, float n, float spin, float who) {
	float x = turn * n + spin;
	float tooth = abs(fract(x) * 2.0 - 1.0);
	float id = mod(floor(x + 0.5), n);
	float burn = wander(clock * 0.55 + id * 0.37, id + who) - 0.35;
	// The ring a reading sends out: every tooth it goes through leaps.
	float wave = (radius - 150.0 - answer * 520.0) / 70.0;
	float leap = loud * 46.0 * exp(-wave * wave);
	return radius - 10.0 + tooth * (26.0 + 15.0 * burn + 8.0 * mended + leap) + leap * 0.35 - r;
}

vec3 night(vec2 q, float px) {
	// The same tremble the drawing's own lines have.
	vec2 d = q - heart + 2.4 * (vec2(cloud(q * 0.07), cloud(q * 0.07 + 31.0)) - 0.5);
	float size = wide * (0.95 + 0.09 * mended) * (1.0 + 0.006 * sin(clock * 0.9) + 0.004 * sin(clock * 2.3 + 1.0) + 0.05 * knock) * (1.0 - 0.07 * shy) * (1.0 + 0.05 * loud * max(0.0, 1.0 - answer * 0.9));
	d /= size;
	px /= size;
	float r = length(d);
	float turn = atan(d.y, d.x) / TAU + 0.5;
	vec3 c = mix(NIGHT, PLUM, smoothstep(-px, px, 520.0 + 5.0 * sin(clock * 0.5) - r));
	c = mix(c, WINE, smoothstep(-px, px, ring(r, turn, 400.0, 64.0, clock * 0.020, 3.0)));
	c = mix(c, RUST, smoothstep(-px, px, ring(r, turn, 300.0, 56.0, -clock * 0.026, 5.0)));
	c = mix(c, AMBER, smoothstep(-px, px, ring(r, turn, 222.0, 48.0, clock * 0.034, 7.0)));
	// The rays: one long, one short, going round.
	float x = turn * 72.0 - clock * 0.05;
	float id = mod(floor(x + 0.5), 72.0);
	float off = abs(fract(x + 0.5) - 0.5) * TAU / 72.0 * r;
	float far = (mod(id, 2.0) < 0.5 ? 226.0 : 206.0) + 9.0 * (wander(clock * 0.8 + id * 0.61, id) - 0.5) + 5.0 * mended;
	float ray = smoothstep(px, -px, off - 1.1) * smoothstep(-px, px, r - 188.0) * smoothstep(-px, px, far - r);
	ray = max(ray, smoothstep(px, -px, abs(r - 178.0) - 0.7));
	c = mix(c, INK, ray * mix(0.45, 1.0, awake));
	c = mix(c, PALE, smoothstep(-px, px, 168.0 - r));
	// And its front, a cut line of light going outward.
	float front = 168.0 + answer * 520.0;
	c = mix(c, PALE, loud * smoothstep(px, -px, abs(r - front) - 5.0 * max(0.0, 1.0 - answer * 1.1)) * step(front, 640.0) * step(172.0, r));
	c = mix(c, INK, smoothstep(px, -px, abs(r - 168.0) - 1.6));
	// With nobody in front of it, what is left is embers.
	return mix(mix(NIGHT, c * vec3(0.86, 0.62, 0.72), 0.44), c, awake);
}

// Rain on the light over the door, as a gouge would cut it.
float rain(vec2 q) {
	q.x += q.y * 0.28;
	float col = floor(q.x / 5.0);
	float y = q.y / 26.0 - clock * (1.5 + hash(vec2(col, 2.0))) + hash(vec2(col, 9.0)) * 7.0;
	return step(abs(fract(q.x / 5.0) - 0.5), 0.13) * step(fract(y), 0.42) * step(0.35, hash(vec2(col, floor(y))));
}

// What the doorway shows: the lamp in the hall, in flats.
vec3 hall(vec2 q, float px) {
	vec2 d = q - vec2(leaf.x + leaf.z * 0.62, leaf.y + leaf.w * 0.62);
	float r = length(d * vec2(1.0, 0.62)) + 5.0 * abs(fract(atan(d.y, d.x) / TAU * 22.0) * 2.0 - 1.0);
	return mix(mix(RUST, AMBER, smoothstep(px, -px, r - 64.0)), PALE, smoothstep(px, -px, r - 38.0));
}

void fragment() {
	vec2 p = uv_from + UV * uv_size;
	vec2 q = from + p * whole;
	float px = max(length(dFdx(q)), length(dFdy(q))) * 0.75;
	if (knock > 0.001 && within(q, door)) { vec2 jolt = vec2(-3.4, 1.6) * knock; q -= jolt; p -= jolt / whole; }
	vec2 look = p;       // where in the picture this is taken from
	bool out_ = false;
	float edge = 0.0;
	if (open > 0.001 && within(q, leaf)) {
		// A paper door on a pin: it gets narrower, and what is behind it is there.
		float left = mix(1.0, 0.20, open);
		float u = (q.x - leaf.x) / leaf.z;
		out_ = u > left;
		edge = smoothstep(px, -px, abs(u - left) * leaf.z - 1.7);
		look.x = (leaf.x + min(u / left, 1.0) * leaf.z - from.x) / whole.x;
	} else if (draught > 0.001 && q.y < 312.0) {
		// Pinned to the beam, and swinging further the longer the string.
		float hold = 1.0;
		for (int i = 0; i < 3; i++) {
			vec2 far = max(max(still[i].xy - q, q - still[i].xy - still[i].zw), vec2(0.0));
			hold *= smoothstep(0.0, 26.0, length(far));
		}
		float deep = clamp((q.y + 200.0) / 480.0, 0.0, 1.0);
		float who = q.x * 0.011;
		float swing = sin(clock * 0.9 + who * 2.1) + 0.5 * sin(clock * 2.1 + who * 3.7 + deep * 1.6);
		look.x += swing * deep * deep * 2.6 * draught * hold * smoothstep(312.0, 296.0, q.y) / whole.x;
	}
	if (knocker.z > 0.0 && knock > 0.001) {
		// The brass hand swings on its pin as the fist lands, and settles with the door.
		vec2 h = q - knocker.xy;
		float on = smoothstep(knocker.z, knocker.z * 0.72, abs(h.x)) * step(-14.0, h.y) * smoothstep(knocker.w, knocker.w * 0.93, h.y);
		look.x += 0.22 * knock * max(h.y, 0.0) * on / whole.x;
		look.y -= 0.05 * knock * max(h.y, 0.0) * on / whole.y;
	}
	if (eyes.x > 0.0) {
		// Its tail hangs off the end of the bench, and has thoughts of its own.
		vec2 t = q - eyes.xy - vec2(-127.0, 36.0);
		float on = smoothstep(16.0, 8.0, abs(t.x)) * step(0.0, t.y) * smoothstep(66.0, 56.0, t.y);
		look.x += 5.0 * sin(clock * 1.1) * max(0.0, sin(clock * 0.37)) * on * t.y / 56.0 / whole.x;
	}
	vec4 l = texture(lamp, look);
	vec3 c = texture(cold, p).rgb;
	vec3 g = texture(glow, p).rgb;
	vec3 col = l.rgb * lamp_on * (1.0 + 0.035 * (wander(clock * 1.7, 1.0) - 0.5) + 0.02 * (wander(clock * 6.3, 2.0) - 0.5));
	if (l.a < 0.996) { col = mix(night(q, px), col, l.a); }
	if (out_) { col = hall(q, px); c = vec3(0.0); }
	col = mix(col, INK, edge);
	if (eyes.x > 0.0 && wink > 0.0) {
		vec2 e = min(abs(q - eyes.xy), abs(q - eyes.zw));
		col = mix(col, INK * 0.9, wink * smoothstep(7.5, 6.5, e.x) * smoothstep(5.0, 4.0, e.y));
	}
	if (within(q, window_)) { c += vec3(0.20, 0.27, 0.32) * rain(q) * smoothstep(0.10, 0.16, c.b); }
	else { c *= 0.70 + 0.45 * wander(clock * 0.7 + hash(floor(q / 46.0)) * 9.0, hash(floor(q / 46.0) + 3.0) * 40.0); }
	// The sap goes round it, and the caps take turns.
	float hum = 0.86 + 0.24 * wander(clock * 0.9, 4.0) + 0.16 * sin(q.x * 0.045 - clock * 1.6 + q.y * 0.02);
	if (within(q, tube)) {
		// The line the tube draws with, going down it.
		float at = (q.y - tube.y) / tube.w;
		hum = (0.94 + 0.12 * wander(clock * 0.9, 4.0)) * (0.93 + 0.07 * sin(at * 160.0) + 0.45 * smoothstep(0.10, 0.0, fract(clock * 0.23) * 1.3 - at) * step(at, fract(clock * 0.23) * 1.3));
	}
	col += c * (cold_on + knock * 1.6 + open * 0.7) + g * glow_on * hum;
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 0.36;
	// The paper it is printed on.
	col *= 0.965 + 0.05 * cloud(q * 0.9) + 0.03 * hash(floor(q * 1.5));
	COLOR = vec4(col, 1.0);
}
