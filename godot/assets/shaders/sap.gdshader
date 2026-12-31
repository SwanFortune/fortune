shader_type canvas_item;
// THE LIGHT IN THE MINITEL: room/minitel_glow, added over the machine. The picture is one
// light, and this is what makes a sap of it: it climbs from the roots to the top in slow
// bands, each cap opens in its turn, and a page coming in sends one bright band up through
// all of it. Set up by scenes/MinitelScreen.gd; with `clock` standing still so does this.
render_mode blend_add;

uniform float clock = 0.0;
uniform float since = -100.0;   // when the last page came in, on `clock`
uniform float rest = 0.20;
uniform float full = 0.46;

varying vec4 tint;

void vertex() { tint = COLOR; }

void fragment() {
	// How far it is up from the ends of the roots: out along them, and up the case.
	float far = (1.0 - UV.y) + abs(UV.x - 0.5) * 0.5;
	float band = 0.5 + 0.5 * sin(far * 11.0 - clock * 1.5);
	float cap = smoothstep(0.24, 0.17, UV.y) * (0.5 + 0.5 * sin(clock * 0.9 + UV.x * 27.0));
	float light = mix(rest, full, max(band * band, cap));
	float news = (clock - since) * 0.95 - far;
	light += 0.55 * smoothstep(0.22, 0.0, abs(news));
	COLOR = vec4(texture(TEXTURE, UV).rgb, light * tint.a);
}
