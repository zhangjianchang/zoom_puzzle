shader_type canvas_item;

uniform sampler2D region_mask : filter_nearest, hint_default_black;
uniform float progress[8];
uniform vec2 origins[8];
uniform float radii[8];
uniform float feather = 0.08;
uniform float jitter = 0.06;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	int idx = int(round(texture(region_mask, UV).r * 255.0 / 32.0));
	float reveal = 1.0;
	if (idx > 0 && idx < 8) {
		float p = progress[idx];
		vec2 aspect = vec2(1.6, 1.0);
		float d = distance(UV * aspect, origins[idx] * aspect) / radii[idx];
		d = clamp(d, 0.0, 1.0);
		float n = (vnoise(UV * aspect * 12.0) + 0.5 * vnoise(UV * aspect * 31.0)) / 1.5;
		float front = p * (1.0 + feather + jitter);
		reveal = 1.0 - smoothstep(front - feather, front, d + n * jitter);
		reveal = p >= 1.0 ? 1.0 : (p <= 0.0 ? 0.0 : reveal);
	}
	COLOR = vec4(c.rgb, c.a * reveal);
}
