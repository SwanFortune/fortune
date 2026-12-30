shader_type canvas_item;
// A card that can be said once: its edges are burning away. The sheet is cut along
// a line that creeps, black behind it and an ember on it; what lies on the sheet is
// cut with it (UIKit._sheet() clips its children to what is left of the paper).
// Distances are in the card's own pixels, so it looks the same at any size.

uniform vec2 size = vec2(122.0, 158.0);
uniform float unit = 1.0;    // how big a card's pixel is
uniform float alive = 1.0;   // 0 holds the fire still (animations off)
uniform float phase = 0.0;   // no two cards burn alike
uniform float lit = 1.0;     // embers dim on a card that cannot be paid for

varying vec2 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = at / unit; vec2 s = size / unit;
	float t = TIME * alive;
	float edge = min(min(p.x, s.x - p.x), min(p.y, s.y - p.y));
	// Deep where nothing is written: between the two numbers, and down the sides.
	float mid = 1.0 - smoothstep(0.10, 0.30, abs(p.x / s.x - 0.5));
	float top = (1.0 - smoothstep(6.0, 26.0, p.y)) * mid;
	float side = smoothstep(0.20, 0.42, p.y / s.y) * (1.0 - smoothstep(0.66, 0.80, p.y / s.y));
	float reach = 3.5 + 15.0 * top + 6.5 * side;
	vec2 q = p * 0.085 + phase;
	float n = noise(q + vec2(0.0, t * 0.035)) * 0.62 + noise(q * 2.9 - vec2(t * 0.05, 0.0)) * 0.26 + noise(q * 8.0) * 0.12;
	float left = edge - reach * smoothstep(0.18, 0.80, n) * 1.25;
	vec4 c = COLOR;
	// Scorched first, then black, then gone.
	float scorch = 1.0 - smoothstep(0.0, 9.0, left);
	c.rgb = mix(c.rgb, c.rgb * vec3(0.42, 0.25, 0.14), scorch * 0.9);
	c.rgb = mix(c.rgb, vec3(0.045, 0.028, 0.022), 1.0 - smoothstep(0.6, 3.2, left));
	float flicker = 0.55 + 0.45 * sin(t * 3.1 + n * 40.0) * noise(p * 0.3 + t * 0.6);
	float ember = (1.0 - smoothstep(0.0, 1.5, left)) * lit;
	c.rgb += vec3(1.0, 0.36, 0.06) * ember * (0.55 + 0.75 * flicker);
	c.rgb += vec3(0.9, 0.22, 0.03) * (1.0 - smoothstep(0.0, 5.0, left)) * 0.22 * flicker * lit;
	c.a *= smoothstep(-0.5, 0.4, left);
	COLOR = c;
}
