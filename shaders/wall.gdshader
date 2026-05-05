shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 brick_dark : source_color = vec3(0.30, 0.24, 0.20);
uniform vec3 brick_light : source_color = vec3(0.45, 0.36, 0.30);
uniform vec3 mortar_color : source_color = vec3(0.14, 0.12, 0.11);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.82;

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
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float mortar = 1.0 - smoothstep(0.03, 0.09, edge);

	float n = noise2(UV * 8.0);
	float stains = noise2(UV * 20.0);
	vec3 brick_col = mix(brick_dark, brick_light, n);
	brick_col *= 0.92 + stains * 0.16;

	ALBEDO = mix(brick_col, mortar_color, mortar * 0.95);
	ROUGHNESS = roughness_value;
	METALLIC = 0.01;
}
