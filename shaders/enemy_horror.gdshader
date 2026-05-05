shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 dark_color : source_color = vec3(0.06, 0.06, 0.07);
uniform vec3 base_color : source_color = vec3(0.20, 0.20, 0.22);
uniform vec3 pulse_color : source_color = vec3(0.30, 0.06, 0.08);
uniform float pulse_speed : hint_range(0.0, 5.0) = 1.4;
uniform float pulse_intensity : hint_range(0.0, 1.0) = 0.28;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.88;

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
	vec2 uv = UV * 6.0;
	float n = noise2(uv);
	float micro = noise2(uv * 3.0 + vec2(TIME * 0.1, -TIME * 0.12));
	float pulse = 0.5 + 0.5 * sin(TIME * pulse_speed + n * 8.0);

	vec3 col = mix(dark_color, base_color, n * 0.8 + micro * 0.2);
	col *= 0.75;
	col += pulse_color * (pulse * pulse_intensity * smoothstep(0.45, 0.9, n));

	ALBEDO = col;
	EMISSION = pulse_color * (pulse * pulse_intensity * 0.55);
	EMISSION_ENERGY_MULTIPLIER = 0.7;
	ROUGHNESS = roughness_value;
	METALLIC = 0.02;
}
