shader_type canvas_item;
render_mode blend_mul;
// Static screen-space grain + vignette. Output is near white, so multiplying only darkens slightly.
// Noise is keyed on integer pixel coordinates (no clock input), so it never swims.

uniform float grain_strength : hint_range(0.0, 0.3) = 0.05;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy);
	float grain = hash21(px) * grain_strength;
	vec2 uv = FRAGCOORD.xy * SCREEN_PIXEL_SIZE;
	vec2 d = uv - vec2(0.5);
	float vig = smoothstep(0.35, 0.75, length(d)) * vignette_strength;
	float v = 1.0 - grain - vig;
	COLOR = vec4(vec3(v), 1.0);
}
