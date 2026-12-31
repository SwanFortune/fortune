shader_type canvas_item;
// THE CANDLE'S FLAME, cut out of paper: an ink line, two flats, and round it the one
// soft thing in the picture. Drawn with the rest of the world, twelve times a second,
// so it moves the way a drawing does. Set up by scenes/Room.gd; the wick is the middle of the quad.
render_mode blend_premul_alpha;

uniform float clock = 0.0;
// How tall the flame is, in parts of the quad.
uniform float tall = 0.15;
uniform float lit = 0.0;
uniform float draught = 1.0;   // what the door lets in leans it over

float sway(float t) { return sin(t * 2.1) * 0.5 + sin(t * 5.3 + 1.7) * 0.3 + sin(t * 11.0 + 0.4) * 0.2; }

// Below zero inside a drop whose foot is the origin and whose point leans.
float drop(vec2 p, float high, float fat, float lean) {
	float h = clamp(p.y / high, -0.25, 1.0);
	float w = fat * sqrt(clamp(h + 0.13, 0.0, 1.0)) * pow(clamp(1.0 - h, 0.0, 1.0), 0.72) * 1.62;
	return max(abs(p.x - lean * h * h) - w, max(p.y - high, -p.y - high * 0.13));
}

void fragment() {
	float t = clock;
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) / tall;
	float high = 1.0 + 0.09 * sway(t * 1.3 + 9.0) + 0.14 * lit;
	float lean = 0.15 * sway(t) * (0.7 + 0.3 * draught) - 0.16 * max(0.0, draught - 1.0);
	float px = fwidth(p.x) * 0.8;
	float body = drop(p, high, 0.27, lean);
	vec3 fire = mix(vec3(0.863, 0.525, 0.212), vec3(1.0, 0.94, 0.72), smoothstep(px, -px, drop(p - vec2(0.0, 0.10), high * 0.80, 0.18, lean * 0.8)));
	float ink = max(smoothstep(px, -px, drop(p + vec2(0.0, 0.045), high * 1.13 + 0.04, 0.345, lean * 1.1)), smoothstep(px, -px, body));
	vec3 col = mix(vec3(0.071, 0.043, 0.078), fire, smoothstep(px, -px, body));
	float far = length(p - vec2(0.0, 0.42)) * tall * 2.0;
	float halo = pow(clamp(1.0 - far * (1.0 - 0.03 * sway(clock * 1.7)) / (0.62 + 0.38 * lit), 0.0, 1.0), 2.0) * (0.52 + 0.04 * sway(clock * 1.1));
	COLOR = vec4(mix(vec3(1.0, 0.60, 0.24) * halo, col, ink), ink);
}
