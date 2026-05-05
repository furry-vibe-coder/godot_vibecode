shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.62;
uniform float grain_strength : hint_range(0.0, 1.0) = 0.08;
uniform float aberration : hint_range(0.0, 0.02) = 0.003;
uniform float desaturate : hint_range(0.0, 1.0) = 0.18;
uniform vec3 tint_cold : source_color = vec3(0.90, 0.96, 1.06);
uniform vec3 tint_warm : source_color = vec3(1.04, 0.90, 0.80);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 center = uv - vec2(0.5);
	float dist = length(center);

	vec2 shift = normalize(center + vec2(0.0001)) * aberration;
	float r = texture(screen_tex, uv + shift).r;
	float g = texture(screen_tex, uv).g;
	float b = texture(screen_tex, uv - shift).b;
	vec3 col = vec3(r, g, b);

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma), desaturate);

	// Blend between cold shadows and warm highlights for a horror-grade look.
	vec3 mood_tint = mix(tint_cold, tint_warm, smoothstep(0.30, 0.85, luma));
	col *= mood_tint;

	float v = smoothstep(0.95, 0.22, dist);
	col *= mix(1.0 - vignette_strength, 1.0, v);

	float grain = hash(uv * vec2(1280.0, 720.0) + TIME * 30.0) - 0.5;
	col += grain * grain_strength;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
