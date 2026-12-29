shader_type canvas_item;
// THE PARLOUR, PUT BACK TOGETHER FROM ITS LIGHTS. Each view of the room was
// rendered once per light (art/blender/room.py); this adds them up, which is
// what light does, and so can move each one: the lamp breathes, rain runs down
// the window, the tube hums, and a knock shifts the door and lets the cold in.
// Set up by scenes/Room.gd. All rects are in this picture's own UV.
uniform sampler2D lamp : filter_linear, hint_default_black;
uniform sampler2D cold : filter_linear, hint_default_black;
uniform sampler2D glow : filter_linear, hint_default_black;
uniform vec2 uv_from = vec2(0.0);   // the part of the picture this screen shows
uniform vec2 uv_size = vec2(1.0);
uniform vec4 door = vec4(0.0);
uniform vec4 window_ = vec4(0.0);
uniform vec4 tube = vec4(0.0);
uniform float lamp_on = 1.0;
uniform float cold_on = 1.0;
uniform float glow_on = 1.0;
uniform float knock = 0.0;
uniform float dim = 1.0;
uniform float clock = 0.0;          // seconds; stands still when motion is off
uniform float aspect = 1.7778;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float wander(float t) { float i = floor(t); float f = smoothstep(0.0, 1.0, fract(t)); return mix(hash(vec2(i, 1.7)), hash(vec2(i + 1.0, 1.7)), f); }
bool within(vec2 p, vec4 r) { return r.z > 0.0 && p.x > r.x && p.y > r.y && p.x < r.x + r.z && p.y < r.y + r.w; }
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }

// One layer of drops sliding down a pane: xy bends what is behind, z lights it.
vec3 drops(vec2 p, float t, float scale) {
	p *= scale * vec2(2.2, 1.0);
	float col = floor(p.x);
	p.y -= t * (0.35 + hash(vec2(col, 3.0)) * 0.5);
	vec2 cell = vec2(col, floor(p.y));
	vec2 q = fract(p) - 0.5;
	float n = hash(cell);
	q.x += (n - 0.5) * 0.5 + 0.06 * sin(p.y * 6.0);
	float drop = smoothstep(0.16, 0.02, length(q * vec2(1.0, 0.55))) * step(0.45, n);
	float trail = smoothstep(0.07, 0.0, abs(q.x)) * smoothstep(-0.05, 0.5, -q.y) * step(0.45, n);
	return vec3(q * drop, drop + trail * 0.25);
}

void fragment() {
	vec2 p = uv_from + UV * uv_size;
	if (knock > 0.001 && within(p, door)) { p += vec2(-0.0022, 0.0014) * knock; }
	vec3 rain = vec3(0.0);
	bool pane = within(p, window_);
	if (pane) {
		vec2 w = (p - window_.xy) / window_.w * vec2(aspect, 1.0);
		rain = drops(w, clock, 7.0) + drops(w + 3.1, clock * 1.3, 12.0) * 0.6;
	}
	vec3 l = lin(texture(lamp, p).rgb);
	vec3 c = lin(texture(cold, p + rain.xy * 0.02).rgb);
	vec3 g = lin(texture(glow, p).rgb);
	float breath = 1.0 + 0.045 * (wander(clock * 1.7) - 0.5) + 0.03 * (wander(clock * 6.3 + 9.0) - 0.5);
	float hum = 1.0 + 0.05 * (wander(clock * 11.0 + 4.0) - 0.5);
	if (within(p, tube)) { hum *= 0.94 + 0.06 * sin((p.y - tube.y) / tube.w * 260.0 - clock * 5.0); }
	if (pane) {
		// Only the glass is wet: the sash and the curtain are not blue.
		float wet = smoothstep(0.02, 0.10, c.b - c.r);
		c += vec3(0.10, 0.17, 0.24) * rain.z * wet;
	}
	vec3 col = l * lamp_on * breath + c * (cold_on + knock * 1.4) + g * glow_on * hum;
	col *= dim;
	col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
	col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 0.55;
	// A grain finer than one step of an 8-bit screen, so the dark does not band.
	col += (hash(FRAGCOORD.xy + fract(clock) * 7.0) - 0.5) * 0.012;
	COLOR = vec4(col, 1.0);
}
