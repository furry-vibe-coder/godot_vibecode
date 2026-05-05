shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.09, 0.08, 0.075);
uniform vec3 bar_color : source_color = vec3(0.19, 0.17, 0.15);
uniform float bar_density = 12.0;
uniform float bar_width = 0.22;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.88;

void fragment() {
	vec2 uv = UV * bar_density;
	float sx = step(fract(uv.x), bar_width);
	float sy = step(fract(uv.y), bar_width);
	float bars = max(sx, sy);
	vec3 col = mix(base_color, bar_color, bars * 0.95);

	ALBEDO = col;
	ROUGHNESS = roughness_value;
	METALLIC = 0.08;
}
