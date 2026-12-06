shader_type canvas_item;
render_mode unshaded;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	// Isolate the warm light painted into the windows, from near right to far harbor.
	float warm = smoothstep(0.04, 0.24, paint.r - paint.b);
	float depth = clamp((1.0 - UV.y) * 1.20 + (1.0 - UV.x) * 0.18, 0.0, 0.88);
	float lit = smoothstep(depth, depth + 0.12, reveal);
	vec3 night = vec3(0.075, 0.095, 0.14);
	COLOR = vec4(mix(paint.rgb, night, warm * (1.0 - lit)), paint.a) * tint;
}
