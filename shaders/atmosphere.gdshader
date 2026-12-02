shader_type canvas_item;
uniform float clock = 0.0;
uniform float grain_amount = 0.023;
uniform float vignette_amount = 0.4;
void fragment() {
	vec2 uv = UV * (1.0-UV.yx);
	float vignette = clamp(pow(uv.x*uv.y*15.0, 0.24), 0.0, 1.0);
	float grain = fract(sin(dot(UV*vec2(1600.0,900.0),vec2(12.9898,78.233)) + floor(clock*12.0))*43758.5453)-0.5;
	COLOR = vec4(vec3(0.004,0.012,0.016) + grain * grain_amount, (1.0-vignette)*vignette_amount + 0.025);
}
