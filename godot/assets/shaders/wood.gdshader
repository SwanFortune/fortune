shader_type canvas_item;
// PANELS ARE WOOD AND THE GOLD BUTTON IS BRASS. Laid over whatever a StyleBoxFlat has
// drawn, so hover, focus and every colour stay the interface's own (scenes/UIKit.gd,
// wood()). It works on the dark of a panel and on the gold of a button and leaves the
// words, which are light, alone: a button draws its words in the same breath.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float plank = 620.0;   // how many units one repeat of the grain covers
varying vec2 at;
varying float shift;

void vertex() {
	at = VERTEX;
	// Each panel from another part of the plank.
	shift = fract(sin(dot(MODEL_MATRIX[3].xy, vec2(0.0129, 0.0782))) * 43.7);
}

void fragment() {
	vec4 c = COLOR;
	float light = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float gold = smoothstep(0.25, 0.40, c.r - c.b) * smoothstep(0.40, 0.55, light);
	float dark = 1.0 - smoothstep(0.22, 0.42, light);
	float g = texture(grain, at / vec2(plank, plank * 0.5) + shift).r * 2.0 - 1.0;
	// Wood: warmer than the panel's grey, lit from above, the grain in it.
	vec3 wood = c.rgb * vec3(1.30, 0.95, 0.74) * (1.0 + 1.05 * g) * mix(1.16, 0.88, UV.y);
	// Brass: brushed along, a band of light across the top.
	float brushed = texture(grain, at * vec2(0.0012, 0.045) + shift).r * 2.0 - 1.0;
	vec3 brass = c.rgb * (1.0 + 0.35 * brushed) * mix(1.14, 0.84, UV.y);
	c.rgb = mix(c.rgb, wood, dark);
	COLOR = vec4(mix(c.rgb, brass, gold), c.a);
}
