shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.018, 0.058, 0.072);
uniform vec3 foam_color : source_color = vec3(0.17, 0.30, 0.31);
uniform float clock = 0.0;
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
uniform float motion : hint_range(0.0, 1.0) = 1.0;
varying vec3 world;

float waves(vec2 p, float t) {
	return sin(p.x * 0.37 + p.y * 0.18 + t * 0.71) * 0.17
		+ sin(p.x * 0.17 - p.y * 0.28 + t * 0.47) * 0.12
		+ sin(p.x * 0.73 + p.y * 0.54 - t * 0.82) * 0.045;
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += waves(world.xz, clock * motion);
}
void fragment() {
	float t = clock * motion;
	float h = waves(world.xz, t);
	float hx = waves(world.xz + vec2(0.1, 0.0), t);
	float hz = waves(world.xz + vec2(0.0, 0.1), t);
	NORMAL_MAP = normalize(vec3((h-hx)*4.0, (h-hz)*4.0, 1.0)) * 0.5 + 0.5;
	float crest = smoothstep(0.19, 0.31, h) * 0.25;
	float ripples = sin(world.x * 5.6 + sin(world.z * 2.0) + t) * sin(world.z * 3.7 - t * 0.7);
	vec3 base = mix(deep_color, vec3(0.14, 0.22, 0.23), dawn * 0.8);
	ALBEDO = mix(base, foam_color, crest) + ripples * 0.005;
	METALLIC = 0.34;
	ROUGHNESS = 0.26 + (ripples + 1.0) * 0.06;
	// Moon path broken into moving glints, placed in world space.
	float path = exp(-pow((world.x + 29.0) / (5.0 + abs(world.z) * 0.05), 2.0));
	float glitter = pow(max(0.0, sin(world.z * 9.0 + sin(world.x * 7.0 + t * 0.7) * 2.0)), 12.0);
	EMISSION = vec3(0.23, 0.32, 0.32) * path * glitter * (0.18 + 0.1 * dawn);
}
