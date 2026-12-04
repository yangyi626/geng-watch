shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock = 0.0;
uniform float morning = 0.0;
varying vec3 position;
void vertex(){position=VERTEX;}
void fragment(){
	float wave=sin(position.x*2.5+clock*.6+sin(position.z*3.0+clock*.25))*sin(position.z*4.0-clock*.7);
	float sheen=pow(max(0.0,wave),12.0)*exp(-abs(position.x-5.0)*.11);
	vec3 color=mix(vec3(.015,.045,.072),vec3(.20,.29,.33),morning);
	ALBEDO=color+vec3(.27,.36,.40)*sheen*.6;
}
