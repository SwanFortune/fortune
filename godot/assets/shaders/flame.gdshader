// A candle's flame and the light round it, in one quad centred on the wick.
// Added to the room, so it lights what is there. `clock` stands still with motion off.
shader_type canvas_item;
render_mode blend_add;

uniform float clock = 0.0;
// How tall the flame is, in parts of the quad.
uniform float tall = 0.09;

float sway(float t) {
	return sin(t * 2.1) * 0.5 + sin(t * 5.3 + 1.7) * 0.3 + sin(t * 11.0 + 0.4) * 0.2;
}

void fragment() {
	vec2 p = (UV - 0.5) / tall;
	float up = -p.y;
	float breath = 1.0 + 0.10 * sway(clock * 1.3 + 9.0);
	// A drop: round at the wick, drawn out to a point that leans.
	float h = up / breath;
	float lean = sway(clock) * 0.13 * h * h;
	float wide = 0.30 * sqrt(clamp(h + 0.12, 0.0, 1.0)) * pow(clamp(1.0 - h, 0.0, 1.0), 0.75) * 1.5;
	float body = smoothstep(wide, wide * 0.45, abs(p.x - lean)) * step(-0.12, h) * step(h, 1.0);
	vec3 fire = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.93, 0.66), smoothstep(0.0, 1.0, body) * (1.0 - 0.45 * h));
	// Blue where it leaves the wick.
	fire = mix(vec3(0.16, 0.30, 0.80), fire, smoothstep(-0.10, 0.22, h));
	float far = length((UV - vec2(0.5, 0.5 - tall * 0.5)) * 2.0);
	float glow = pow(clamp(1.0 - far, 0.0, 1.0), 2.6) * (0.30 + 0.035 * sway(clock * 1.7));
	COLOR = vec4(fire * body + vec3(1.0, 0.56, 0.20) * glow, 1.0);
}
