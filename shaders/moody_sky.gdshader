shader_type sky;

uniform vec3 top_color : source_color = vec3(0.08, 0.07, 0.07);
uniform vec3 horizon_color : source_color = vec3(0.22, 0.17, 0.14);
uniform vec3 bottom_color : source_color = vec3(0.08, 0.065, 0.06);

uniform float cloud_scale = 3.4;
uniform float cloud_speed = 0.015;
uniform float cloud_density : hint_range(0.0, 1.0) = 0.44;
uniform vec3 cloud_color : source_color = vec3(0.26, 0.20, 0.17);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += noise(p) * a;
		p *= 2.0;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);

	vec3 grad = mix(bottom_color, horizon_color, smoothstep(0.0, 0.45, h));
	grad = mix(grad, top_color, smoothstep(0.45, 1.0, h));

	vec2 uv = dir.xz / max(0.12, 1.0 - abs(dir.y));
	float t = TIME * cloud_speed;
	float n = fbm(uv * cloud_scale + vec2(t, -t * 0.35));
	float cloud = smoothstep(cloud_density, cloud_density + 0.26, n);

	vec3 sky_col = mix(grad, cloud_color, cloud * 0.52);
	COLOR = sky_col;
}
