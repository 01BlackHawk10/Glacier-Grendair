shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 shallow_color : source_color = vec4(0.04, 0.44, 0.68, 1.0);
uniform vec4 deep_color : source_color = vec4(0.01, 0.14, 0.34, 1.0);
uniform vec4 foam_color : source_color = vec4(0.84, 0.96, 1.0, 1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength = 0.0;
uniform sampler2D caustics_tex : source_color, repeat_enable, filter_linear_mipmap;

varying vec3 v_world_pos;
varying float v_wave;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.8;
	float w = sin(wp.x * 0.24 + t) * cos(wp.z * 0.22 + t * 0.78) * 0.30;
	VERTEX.y += w;
	v_wave = w;
	v_world_pos = wp + vec3(0.0, w, 0.0);
}

void fragment() {
	float depth_t = clamp((-v_world_pos.z - 2.0) / 44.0, 0.0, 1.0);
	vec3 base_col = mix(shallow_color.rgb, deep_color.rgb, depth_t);

	// Dual-scrolling stylized caustic/ripple texture (fast & rich in WebGL2)
	vec2 uv1 = v_world_pos.xz * 0.045 + vec2(TIME * 0.025, -TIME * 0.04);
	vec2 uv2 = v_world_pos.xz * 0.075 + vec2(-TIME * 0.03, TIME * 0.02);
	float c1 = texture(caustics_tex, uv1).r;
	float c2 = texture(caustics_tex, uv2).r;
	float caustic = smoothstep(0.56, 0.86, (c1 + c2) * 0.52);

	float ridge = smoothstep(0.18, 0.29, v_wave);

	// Crisp foam band along the ledge front
	float ledge_dist = abs(v_world_pos.z + 2.65);
	float foam_wave = sin(v_world_pos.x * 1.3 + TIME * 2.6) * 0.30;
	float ledge_foam = (1.0 - smoothstep(0.35, 1.7 + foam_wave, ledge_dist)) * step(abs(v_world_pos.x), 11.2);

	float highlight = clamp(caustic * 0.34 + ridge * 0.20 + ledge_foam * 0.78, 0.0, 1.0);
	ALBEDO = mix(base_col, foam_color.rgb, highlight);
	EMISSION = emission_color.rgb * emission_strength * (0.18 + highlight * 0.95);
	ROUGHNESS = 0.26;
	SPECULAR = 0.55;
}
