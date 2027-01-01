shader_type canvas_item;
// A card that can be said once: its edge has been burnt back. A cut with corners to it,
// as the rest of the card is cut, and along it a line of ink, an ember and a line of ink.
// The sheet takes the cut (UIKit._sheet() clips its children to what is left of the
// paper); the line is drawn again over everything (UIKit._ember(), `only_the_line`).
// Distances are in the card's own pixels, so it looks the same at any size.

uniform vec2 size = vec2(124.0, 172.0);
uniform float unit = 1.0;    // how big a card's pixel is
global uniform float drawn_at;   // not TIME: see project.godot
uniform float alive = 1.0;   // 0 holds the fire still (animations off)
uniform float phase = 0.0;   // no two cards burn alike
uniform float lit = 1.0;     // the ember is out on a card that cannot be paid for
uniform bool only_the_line = false;
uniform vec4 ink : source_color = vec4(0.071, 0.043, 0.078, 1.0);
uniform vec4 ember : source_color = vec4(0.863, 0.525, 0.212, 1.0);
uniform vec4 bright : source_color = vec4(1.0, 0.863, 0.573, 1.0);
uniform vec4 ash : source_color = vec4(0.416, 0.184, 0.235, 1.0);

varying vec2 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Straight between its points and not eased: that is what makes it a cut.
float torn(vec2 p) {
	vec2 i = floor(p); vec2 u = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = at / unit; vec2 s = size / unit;
	float t = drawn_at * alive;   // held, like the rest of the world
	float edge = min(min(p.x, s.x - p.x), min(p.y, s.y - p.y));
	// Deep where nothing is written: between the two numbers, and down the sides.
	float mid = 1.0 - smoothstep(0.10, 0.28, abs(p.x / s.x - 0.46));
	float top = (1.0 - smoothstep(8.0, 26.0, p.y)) * mid;
	float side = smoothstep(0.16, 0.30, p.y / s.y) * (1.0 - smoothstep(0.62, 0.72, p.y / s.y));
	float foot = smoothstep(s.y - 14.0, s.y - 4.0, p.y) * (0.5 + 0.5 * sin(p.x * 0.11 + phase));
	float reach = 2.0 + 15.0 * top + 9.0 * side + 3.5 * foot;
	vec2 q = p * 0.095 + phase;
	float n = torn(q + vec2(0.0, t * 0.03)) * 0.78 + torn(q * 2.6 - vec2(t * 0.04, 0.0)) * 0.22;
	float left = edge - reach * clamp((n - 0.22) * 1.7, 0.0, 1.15);
	float px = 0.45 / unit;
	vec4 c = COLOR;
	if (only_the_line) {
		// Ink, ember, ink. The ember is two flats, and which is which moves along it.
		float hot = step(0.52, torn(p * 0.16 + vec2(t * 0.35, -t * 0.22) + phase * 3.0));
		vec3 fire = mix(ash.rgb, mix(ember.rgb, bright.rgb, hot), lit);
		c.rgb = mix(ink.rgb, fire, smoothstep(1.5 - px, 1.5 + px, left) * (1.0 - smoothstep(3.7 - px, 3.7 + px, left)));
		c.a = 1.0 - smoothstep(4.8 - px, 4.8 + px, left);
	}
	c.a *= smoothstep(-px, px, left);
	COLOR = c;
}
