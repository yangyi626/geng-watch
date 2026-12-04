shader_type canvas_item;
uniform float clock = 0.0;
uniform float motion = 1.0;
uniform int scene_kind = 0;
uniform float impact = 0.0;
uniform float lamp_wait = 0.0;
uniform float dawn_light = 0.0;
varying vec4 item_tint;

void vertex() { item_tint = COLOR; }

float band(float value, float lo, float hi, float feather) {
	return smoothstep(lo-feather,lo,value)*(1.0-smoothstep(hi,hi+feather,value));
}

void fragment() {
	vec2 uv = UV;
	float boat = scene_kind == 1 ? band(uv.x,.175,.395,.012)*band(uv.y,.53,.945,.012) : 0.0;
	float sea_edge = mix(.74,.60,clamp((uv.x-.12)/.76,0.0,1.0));
	float tower_water = smoothstep(.44,.49,uv.y)*(1.0-smoothstep(sea_edge-.035,sea_edge,uv.y))*band(uv.x,.21,.82,.018);
	float harbor_water = smoothstep(.45,.51,uv.y)*(1.0-smoothstep(.06+.44*uv.y-.025,.06+.44*uv.y,uv.x));
	float water = scene_kind == 0 ? tower_water : (scene_kind == 1 ? harbor_water*(1.0-boat) : 0.0);
	float ripples = sin(uv.y*175.0-clock*1.3) + .35*sin(uv.y*293.0+uv.x*18.0-clock*2.1);
	uv.x += water * ripples * .0014 * motion;
	uv.y += water * sin(uv.x*42.0+clock*.82) * .0007 * motion;
	if (scene_kind == 1) {
		uv.y += boat*sin(clock*1.4)*.0023*motion;
		uv.x += boat*sin(clock*.65)*.001*motion;
	}
	float drum = band(uv.x,.76,.89,.012)*band(uv.y,.55,.74,.015);
	uv.x += scene_kind == 0 ? drum*sin(uv.y*55.0)*impact*.0015 : 0.0;
	vec4 art = texture(TEXTURE,uv);
	float lamp = scene_kind == 0 ? exp(-length((UV-vec2(.182,.269))*vec2(3.8,2.0))*9.0) : 0.0;
	art.rgb += vec3(.11,.065,.018)*lamp*(.75+.15*sin(clock*5.2)*motion);
	art.rgb += water*vec3(.035,.041,.047)*sin(uv.y*225.0-clock*1.8)*.23*motion;
	if (scene_kind == 0) {
		float horizon = (1.0-smoothstep(0.0,.52,abs(UV.y-.46))) * (1.0-.65*UV.x);
		art.rgb += dawn_light * (vec3(.05,.045,.03) + horizon*vec3(.21,.16,.10));
	}
	if (scene_kind == 2) {
		float mist = sin(UV.x*8.0-clock*.055)*.5+.5;
		art.rgb = mix(art.rgb,vec3(.51,.55,.55),mist*.055*motion);
	}
	art.rgb *= 1.0 - lamp_wait * .82 * smoothstep(.04,.33,length((UV-vec2(.182,.269))*vec2(1.8,1.0)));
	COLOR = art * item_tint;
}
