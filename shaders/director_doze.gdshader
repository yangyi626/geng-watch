shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float drowsy = 0.0;
uniform float vignette = 0.0;
void fragment() {
    vec3 image = textureLod(screen_tex, SCREEN_UV, drowsy * 3.5).rgb;
    float edge = smoothstep(.12, .70, length(UV - vec2(.5)));
    float eyelid = smoothstep(.12, .5, abs(UV.y - .5));
    image *= 1.0 - edge * (vignette + .50 * drowsy);
    image *= 1.0 - eyelid * .44 * drowsy;
    COLOR = vec4(image, 1.0);
}
