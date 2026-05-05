shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 color_a : source_color = vec3(0.06, 0.08, 0.10);
uniform vec3 color_b : source_color = vec3(0.12, 0.16, 0.18);
uniform float scale = 1.9;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.92;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// UV-based pattern (works reliably in GL Compatibility).
	vec2 p = UV * scale;
	float n = noise2(p);
	float tiles = step(0.94, fract(p.x * 0.25) + fract(p.y * 0.25));
	vec3 base = mix(color_a, color_b, n);
	base += tiles * 0.03;
	ALBEDO = base;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}
