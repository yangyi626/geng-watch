shader_type canvas_item;
render_mode unshaded;
uniform float age = -1.0;
void fragment(){
	float d=length((UV-vec2(.5))*2.0);
	float t=clamp(age/.3,0.0,1.0);
	float ring=exp(-pow((d-t)/.035,2.0))*(1.0-t);
	COLOR=vec4(.88,.69,.39,ring*.6*step(0.0,age));
}
