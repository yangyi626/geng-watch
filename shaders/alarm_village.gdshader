shader_type canvas_item;
render_mode unshaded;

uniform float response_age = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;

float pane(vec2 uv, vec2 center, vec2 half_size) {
	vec2 edge = abs(uv - center);
	return (1.0 - smoothstep(half_size.x, half_size.x + 0.002, edge.x))
		* (1.0 - smoothstep(half_size.y, half_size.y + 0.002, edge.y));
}

void fragment() {
	vec3 painting = texture(TEXTURE, UV).rgb;
	vec3 night = painting * vec3(0.11, 0.15, 0.24);
	float sleeping = 1.0 - smoothstep(11.0, 14.0, response_age);
	float lamps = pane(UV, vec2(0.166, 0.638), vec2(0.009, 0.027))
		* smoothstep(3.0, 4.2, response_age);
	lamps += pane(UV, vec2(0.244, 0.593), vec2(0.008, 0.023))
		* smoothstep(4.0, 5.2, response_age);
	lamps += pane(UV, vec2(0.301, 0.505), vec2(0.008, 0.020))
		* smoothstep(5.0, 6.2, response_age);
	night = mix(night, vec3(0.72, 0.46, 0.18), clamp(lamps * sleeping, 0.0, 0.8));
	COLOR = vec4(night, opacity);
}
