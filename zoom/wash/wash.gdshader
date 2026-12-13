shader_type canvas_item;
render_mode blend_mul, unshaded;

// Literals below mirror WashController: 32 = MASK_STEP, 8 = MAX_REGIONS (array sizes and
// the idx bound), vec2(1.6, 1.0) = ASPECT. Keep them in sync.
// Multiply blend: wash art is authored so white/transparent = no tint.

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
	// In Godot 4 COLOR already holds the texture sample times modulate; sampling
	// TEXTURE again would multiply the wash in twice (debug/wash_demo -- --check).
	vec4 c = COLOR;
	int idx = int(round(texture(region_mask, UV).r * 255.0 / 32.0));
	float reveal = 1.0;
	if (idx > 0 && idx < 8) {
		float p = progress[idx];
		if (p <= 0.0) {
			reveal = 0.0;
		} else if (p < 1.0) {
			vec2 aspect = vec2(1.6, 1.0);
			float d = distance(UV * aspect, origins[idx] * aspect) / radii[idx];
			d = clamp(d, 0.0, 1.0);
			float n = (vnoise(UV * aspect * 12.0) + 0.5 * vnoise(UV * aspect * 31.0)) / 1.5;
			float front = p * (1.0 + feather + jitter);
			reveal = 1.0 - smoothstep(front - feather, front, d + n * jitter);
		}
	}
	COLOR = vec4(mix(vec3(1.0), c.rgb, c.a * reveal), 1.0);
}
