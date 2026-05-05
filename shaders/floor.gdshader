shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 color_a : source_color = vec3(0.06, 0.075, 0.09);
uniform vec3 color_b : source_color = vec3(0.11, 0.13, 0.15);
uniform vec3 damp_color : source_color = vec3(0.045, 0.055, 0.065);
uniform float bump_strength : hint_range(0.0, 2.5) = 1.35;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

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

float floor_height(vec2 uv) {
	// Organic layered height: no tile/grid stripes.
	float macro = noise2(uv * 3.2) * 0.35;
	float mid = noise2(uv * 14.0) * 0.24;
	float micro = noise2(uv * 70.0) * 0.08;
	return 0.25 + macro + mid + micro;
}

void fragment() {
	float n1 = noise2(UV * 3.0);
	float n2 = noise2(UV * 11.0);
	float n3 = noise2(UV * 55.0);
	float blend = clamp(n1 * 0.55 + n2 * 0.35 + n3 * 0.1, 0.0, 1.0);
	vec3 base = mix(color_a, color_b, blend);

	// Damp blotches and dirt variation for horror mood.
	float damp = smoothstep(0.52, 0.86, noise2(UV * 2.4 + vec2(3.1, -2.3)));
	base = mix(base, damp_color, damp * 0.45);
	base *= 0.9 + noise2(UV * 90.0) * 0.12;

	float eps = 0.0015;
	float h = floor_height(UV);
	float hx = floor_height(UV + vec2(eps, 0.0));
	float hy = floor_height(UV + vec2(0.0, eps));
	vec3 tnorm = normalize(vec3((h - hx) * bump_strength, (h - hy) * bump_strength, 1.0));
	NORMAL_MAP = tnorm * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;

	ALBEDO = base;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}
