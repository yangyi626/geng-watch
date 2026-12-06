shader_type canvas_item;
render_mode unshaded;

varying vec4 brush;
void vertex() {
	brush = COLOR;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	// The white sheet backing survives in partially covered outline pixels.
	// Remove its contribution without darkening opaque clothing or street art.
	float paper = smoothstep(0.48, 0.83, min(ink.r, min(ink.g, ink.b)));
	ink.rgb = max(vec3(0.0), ink.rgb - vec3((1.0 - ink.a) * paper * 0.70));
	COLOR = ink * brush;
}
