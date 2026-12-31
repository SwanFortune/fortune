shader_type canvas_item;
// Whoever sits opposite, breathing. The picture is one still drawing: the chest
// rises and the head rides on it, by a pixel or two, and the light on them is a
// lamp's. Works on any portrait whose head is in the upper half. Twelve drawings a
// second, like the rest of the world (Feel.DRAWINGS).

global uniform float drawn_at;   // not TIME: see project.godot
uniform float alive = 1.0;   // 0 holds them still (animations off)
uniform float phase = 0.0;   // so two people do not breathe together
uniform float sigh = 0.0;    // 0..1, one deep breath: something reached them

varying vec4 tint;       // COLOR in fragment() already has the picture in it

void vertex() {
	tint = COLOR;
}

void fragment() {
	float now = drawn_at;
	float t = now * 1.35 + phase;
	// In faster than out, as people do.
	float breath = (0.5 + 0.5 * sin(t + 0.45 * sin(t))) * (0.010 + 0.014 * sigh) * alive;
	vec2 uv = UV;
	float chest = smoothstep(0.45, 1.0, uv.y);
	uv.y += breath * smoothstep(0.02, 0.30, uv.y);
	uv.x += (0.5 - uv.x) * breath * chest * 1.4;
	vec4 c = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	float lamp = 0.5 * sin(now * 2.3 + phase) + 0.3 * sin(now * 5.1) + 0.2 * sin(now * 11.7);
	c.rgb *= 1.0 + alive * lamp * 0.035 * vec3(1.0, 0.85, 0.6);
	COLOR = c * tint;
}
