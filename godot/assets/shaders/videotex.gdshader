shader_type canvas_item;
// A picture on the Minitel's tube: any picture, drawn in square cells of the
// tube's own light at four strengths, the ones between made by dithering. Used by
// scenes/MinitelScreen.gd, so a drawing needs nothing done to it beforehand.
uniform vec4 light : source_color = vec4(0.62, 0.95, 0.78, 1.0);
uniform float cell_size = 3.0;  // in the glass's own pixels
uniform float height = 170.0;   // of the picture's box
uniform float shown = 1.0;      // how far down it has arrived
uniform float gain = 1.5;

float bayer(vec2 c) {
	ivec2 p = ivec2(mod(c, 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[p.y * 4 + p.x]) + 0.5) / 16.0;
}

varying vec2 across;

void vertex() { across = VERTEX; }

void fragment() {
	// The rect is the picture's box; UV may be a crop of it (KEEP_ASPECT_COVERED),
	// so the cells are counted in the box's own pixels.
	vec2 px = fwidth(UV) / max(fwidth(across), vec2(1e-5));
	vec2 cell = floor(across / cell_size);
	vec2 at = UV + ((cell + 0.5) * cell_size - across) * px;
	vec4 c = textureLod(TEXTURE, at, 1.0);
	float l = dot(c.rgb, vec3(0.30, 0.59, 0.11)) * c.a;
	l = clamp((pow(l, 0.85) - 0.10) * gain, 0.0, 1.0);  // the dark is off, not faint
	float q = floor(l * 3.0 + bayer(cell)) / 3.0;
	float row = cell.y * cell_size / height;
	float in_ = step(row, shown);
	float head = smoothstep(0.05, 0.0, abs(row - shown)) * step(shown, 0.999);
	vec2 gap = step(vec2(0.12), fract(across / cell_size));
	COLOR = vec4(light.rgb, (q * in_ + head * 0.35) * (0.75 + 0.25 * gap.x * gap.y));
}
