shader_type canvas_item;
uniform float clock = 0.0;
uniform float movement = 1.0;
uniform float engaged = 0.0;
uniform bool outdoor = false;
varying vec4 item_tint;
void vertex() { item_tint = COLOR; }
void fragment() {
	vec2 uv = UV;
	float idle = movement * (1.0-engaged);
	// Two restrained skirt positions; the head and feet remain still.
	if (outdoor) uv.x += step(0.5,fract(clock*.7))*.003*idle*smoothstep(.5,.9,uv.y);
	else uv.x += sin(clock*.8)*.0015*idle*smoothstep(.15,.5,uv.y)*(1.0-smoothstep(.7,1.0,uv.y));
	COLOR = texture(TEXTURE,uv) * item_tint;
}
