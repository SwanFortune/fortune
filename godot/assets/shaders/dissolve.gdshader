// A card coming apart: melting into steam, or burning from its edges. Used by
// autoload/Feel.gd on the card itself — its panel, its words, its drawing,
// every child drawing with this one material — so it works on whatever the
// card looks like.
//
// `progress` runs 0 (whole) to 1 (gone). A value-noise field decides which
// part goes first; `bias` leans it — positive melts from the top down, like
// something softening — and `edge_color` is the rim left along the line as it
// goes: warm white for steam, orange for fire, with a line of ink outside it, as
// everything here is cut and not faded. The cut moves on the world's drawings
// while the card itself glides (Feel._track()).
//
// The noise is laid over the CARD, not over each part of it: every child has
// its own UVs (a letter's are a corner of the font's atlas), so the pattern is
// taken from where a pixel is inside `card` — the card's top-left and size on
// screen, kept up to date by Feel as the card moves and shrinks.
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(1.0, 0.92, 0.78, 1.0);
uniform vec4 ink : source_color = vec4(0.071, 0.043, 0.078, 1.0);
uniform float edge = 0.11;
uniform float grain = 9.0;
uniform float bias = 0.55;
uniform vec4 card = vec4(0.0, 0.0, 100.0, 140.0);

varying vec2 on_card;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	// Straight between its points and not eased: that is what makes it a cut.
	vec2 u = f;
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	vec2 world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	on_card = (world - card.xy) / max(card.zw, vec2(1.0));
}

void fragment() {
	// What is drawn there already, drawing and tint. Multiplied by the drawing once more, every
	// card went dark in the frame it was let go of.
	vec4 c = COLOR;
	vec2 p = clamp(on_card, vec2(0.0), vec2(1.0));
	float n = noise(p * grain) * 0.65 + noise(p * grain * 2.7) * 0.35;
	// Lean the order: with bias > 0 the top of the card goes first.
	n = mix(n, 1.0 - p.y, clamp(bias, 0.0, 1.0) * 0.6);
	float cut = progress * (1.0 + edge);
	if (n < cut - edge) {
		c.a = 0.0;
	} else if (n < cut - edge * 0.62) {
		c = vec4(ink.rgb, c.a);
	} else if (n < cut) {
		c = vec4(edge_color.rgb, c.a * edge_color.a);
	}
	COLOR = c;
}
