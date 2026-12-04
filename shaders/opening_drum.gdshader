shader_type spatial;
render_mode cull_disabled;
uniform float impact=0.0;
void fragment(){
	float d=length(UV-vec2(.5));
	if(d>.5){discard;}
	float grain=sin(UV.x*700.0)*sin(UV.y*540.0)*.018;
	float ripple=sin(d*95.0-impact*30.0)*impact*.12;
	ALBEDO=vec3(.49,.38,.23)+grain+ripple;
	ROUGHNESS=.96;
}
