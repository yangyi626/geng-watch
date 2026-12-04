shader_type canvas_item;
render_mode unshaded;

uniform float aspect = 1.77778;
uniform float clock = 0.0;
uniform float gate_age = -1.0;
uniform float touch_age = -1.0;
uniform bool reduced_motion = false;
uniform vec2 reveal_origin = vec2(0.12, 0.86);

void fragment() {
	vec3 amber = vec3(0.90, 0.60, 0.27);
	vec3 light = vec3(0.0);
	float opacity = 1.0;
	if (gate_age >= 0.0 && touch_age < 0.3) {
		float breath = reduced_motion ? 0.5 : 0.5 - 0.5 * cos(gate_age * 3.14159265);
		float radius = 0.02 * mix(1.0, 1.08, breath);
		float d = length((UV - vec2(0.5)) * vec2(1.0, 1.0 / aspect));
		float appear = smoothstep(0.0, 1.5, gate_age);
		if (touch_age < 0.0) {
			float core = 1.0 - smoothstep(radius * 0.88, radius, d);
			float haze = exp(-pow(d / (radius * 2.8), 2.0)) * 0.17;
			float rings = 0.0;
			for (int i = 0; i < 3; i++) {
				float n = float(i);
				float ring_d = abs(d - radius * (1.85 + n * 0.9));
				rings += exp(-pow(ring_d / (0.0012 + n * 0.0004), 2.0)) * (0.10 - n * 0.035);
			}
			light = amber * (core * 0.86 + haze + rings) * appear * mix(0.86, 1.0, breath);
		} else {
			float spread = touch_age / 0.3;
			float ring_d = abs(d - radius * mix(1.8, 7.0, spread));
			light = amber * exp(-pow(ring_d / 0.0025, 2.0)) * (1.0 - spread) * 0.45;
		}
	}
	if (touch_age >= 0.5) {
		float reveal = clamp((touch_age - 0.5) / 1.5, 0.0, 1.0);
		float d = length((UV - reveal_origin) * vec2(aspect, 1.0));
		float radius = mix(0.025, length(vec2(aspect, 1.0)) + 0.3, reveal * reveal);
		float opening = (1.0 - smoothstep(radius * 0.25, radius, d)) * reveal;
		opacity = (1.0 - opening) * (1.0 - smoothstep(0.80, 1.0, reveal));
		light += amber * exp(-d / max(radius * 0.5, 0.001)) * reveal * (1.0 - reveal) * 0.24;
	}
	COLOR = vec4(light, opacity);
}
