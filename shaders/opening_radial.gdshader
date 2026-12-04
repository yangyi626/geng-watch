shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec4 tint : source_color = vec4(1.0,0.65,0.3,1.0);
uniform float strength = 0.2;
void fragment(){
	float d=length((UV-vec2(.5))*2.0);
	COLOR=vec4(tint.rgb,pow(max(0.0,1.0-d),2.5)*strength);
}
