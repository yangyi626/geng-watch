shader_type sky;
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform vec3 moon_direction = vec3(-0.39, 0.32, -0.86);

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 36.42))) * 43758.5453); }
void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 night = mix(vec3(0.075, 0.13, 0.155), vec3(0.012, 0.034, 0.058), pow(h, 0.38));
	vec3 morning = mix(vec3(0.54, 0.46, 0.35), vec3(0.19, 0.29, 0.34), pow(h, 0.48));
	vec3 col = mix(night, morning, dawn);
	float moon = dot(EYEDIR, normalize(moon_direction));
	col += vec3(0.37, 0.48, 0.48) * pow(max(moon, 0.0), 90.0) * (1.0 - dawn * 0.85);
	float disc = smoothstep(0.99979, 0.99983, moon);
	float detail = sin(EYEDIR.x*2700.0)*sin(EYEDIR.y*3000.0)*0.04;
	col = mix(col, vec3(0.84, 0.86, 0.74) + detail, disc * (1.0 - dawn * 0.92));
	vec3 grid = floor(EYEDIR * 580.0);
	float stars = step(0.9988, hash(grid)) * smoothstep(0.999, 1.0, hash(grid * 1.31));
	col += vec3(stars) * smoothstep(0.05, 0.35, h) * (1.0 - dawn);
	float cloud = sin(EYEDIR.x*11.0+EYEDIR.z*7.0+clock*0.0009) * sin(EYEDIR.z*17.0-EYEDIR.y*31.0);
	col += vec3(0.022, 0.031, 0.033) * smoothstep(0.2, 0.9, cloud) * (1.0 - h);
	COLOR = col;
}
