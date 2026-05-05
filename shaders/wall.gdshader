shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 brick_dark : source_color = vec3(0.11, 0.105, 0.12);
uniform vec3 brick_light : source_color = vec3(0.23, 0.205, 0.18);
uniform vec3 mortar_color : source_color = vec3(0.07, 0.07, 0.08);
uniform vec2 brick_tiling = vec2(8.4, 4.9);
uniform float mortar_width : hint_range(0.01, 0.25) = 0.08;
uniform float bump_strength : hint_range(0.0, 3.0) = 2.1;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.86;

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

float brick_mask_at(vec2 uv) {
	vec2 p = uv * brick_tiling;
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(p);

	float mx = smoothstep(0.0, mortar_width, f.x) * (1.0 - smoothstep(1.0 - mortar_width, 1.0, f.x));
	float my = smoothstep(0.0, mortar_width, f.y) * (1.0 - smoothstep(1.0 - mortar_width, 1.0, f.y));
	return mx * my;
}

float brick_height(vec2 uv) {
	vec2 p = uv * brick_tiling;
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(p);
	vec2 id = floor(p);

	float mask = brick_mask_at(uv);
	float edge_dist = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float bevel = smoothstep(0.0, 0.18, edge_dist);
	float base = 0.12 + mask * (0.82 + bevel * 0.25);
	float grain = noise2(uv * 44.0 + id * 0.37) * 0.10;
	float micro = noise2(uv * 180.0 + id * 2.13) * 0.045;
	float chips = (1.0 - smoothstep(0.0, 0.16, edge_dist)) * 0.18;
	return base + grain + micro - chips * mask;
}

void fragment() {
	float mask = brick_mask_at(UV);
	float brick_noise = noise2(UV * 8.0);
	float stains = noise2(UV * 34.0);
	float micro_stains = noise2(UV * 120.0);
	vec3 brick_col = mix(brick_dark, brick_light, brick_noise);
	brick_col *= 0.74 + stains * 0.24;
	brick_col *= 0.92 + micro_stains * 0.14;

	float eps = 0.0015;
	float h = brick_height(UV);
	float hx = brick_height(UV + vec2(eps, 0.0));
	float hy = brick_height(UV + vec2(0.0, eps));
	vec3 tnorm = normalize(vec3((h - hx) * bump_strength, (h - hy) * bump_strength, 1.0));
	NORMAL_MAP = tnorm * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;

	// Fake cavity darkening to add depth even without heavy geometry.
	float cavity = clamp((1.0 - mask) * 0.52 + (1.0 - h) * 0.25, 0.0, 0.68);
	vec3 col = mix(mortar_color, brick_col, mask);
	col *= 1.0 - cavity;
	col *= 0.88;
	ALBEDO = col;

	ROUGHNESS = roughness_value;
	METALLIC = 0.01;
}
