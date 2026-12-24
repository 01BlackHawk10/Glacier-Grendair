shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert;

uniform vec4 shallow_color : source_color = vec4(0.04, 0.44, 0.68, 1.0);
uniform vec4 deep_color : source_color = vec4(0.01, 0.14, 0.34, 1.0);
uniform vec4 foam_color : source_color = vec4(0.84, 0.96, 1.0, 1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength = 0.0;
uniform sampler2D caustics_tex : source_color, repeat_enable, filter_linear_mipmap;

varying float v_depth_t;
varying float v_wave;
varying vec2 v_uv1;
varying vec2 v_uv2;
varying vec2 v_world_xz;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.8;
	float w = sin(wp.x * 0.24 + t) * cos(wp.z * 0.22 + t * 0.78) * 0.30;
	VERTEX.y += w;
	v_wave = w;
	v_depth_t = clamp((-wp.z - 2.0) / 62.0, 0.0, 1.0);
	v_world_xz = wp.xz;
	v_uv1 = wp.xz * 0.042 + vec2(TIME * 0.024, -TIME * 0.038);
	v_uv2 = wp.xz * 0.072 + vec2(-TIME * 0.028, TIME * 0.018);
}

void fragment() {
	vec3 base_col = mix(shallow_color.rgb, deep_color.rgb, v_depth_t);

	float c1 = texture(caustics_tex, v_uv1).r;
	float caustic = smoothstep(0.56, 0.88, c1);
	float ridge = smoothstep(0.18, 0.29, v_wave);

	float ledge_foam = 0.0;
	float ledge_dist = abs(v_world_xz.y + 3.15);
	if (ledge_dist < 1.9 && abs(v_world_xz.x) < 16.0) {
		ledge_foam = 1.0 - smoothstep(0.35, 1.85, ledge_dist);
	}

	float highlight = clamp(caustic * 0.36 + ridge * 0.22 + ledge_foam * 0.78, 0.0, 1.0);
	ALBEDO = mix(base_col, foam_color.rgb, highlight);
	EMISSION = emission_color.rgb * emission_strength * (0.18 + highlight * 0.90);
	ROUGHNESS = 0.38;
	SPECULAR = 0.30;
}
