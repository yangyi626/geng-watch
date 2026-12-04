shader_type canvas_item;
render_mode unshaded;
uniform float progress = 0.0;
void fragment() {
	float edge = 1.0-smoothstep(-0.05,0.12+progress*1.3,UV.x);
	COLOR = vec4(.88,.88,.80,edge*progress*.42);
}
