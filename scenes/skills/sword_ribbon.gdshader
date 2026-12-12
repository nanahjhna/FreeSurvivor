shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 edge_color : source_color = vec4(1.0, 0.46, 0.08, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.84, 1.0);
uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float clear_edge : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D flow_map : repeat_enable, filter_linear_mipmap;
uniform float vapor = 0.0;
uniform float sweep_angle = 0.0;

void vertex() {
	if (sweep_angle > 0.0) {
		float angle = atan(VERTEX.x, -VERTEX.z) * sweep_angle;
		float radius = length(VERTEX.xz) * mix(0.77, 1.0, smoothstep(0.0, 0.48, phase));
		VERTEX.xz = vec2(sin(angle), -cos(angle)) * radius;
	}
}

void fragment() {
	if (vapor > 0.5 && COLOR.r < 0.5) {
		vec2 shear = vec2(UV.x * 2.0 + UV.y * 0.95 - phase * 0.46, UV.y - phase * 0.51);
		vec2 billow = texture(flow_map, shear).rg;
		float curls = texture(flow_map, shear * vec2(2.0, 2.8) + billow * 0.53).g;
		float mass = smoothstep(0.25, 0.76, billow.r * 0.62 + curls * 0.38);
		float crown = 1.0 - smoothstep(0.57 + billow.g * 0.36, 1.0, UV.y);
		float fibre_light = (1.0 - smoothstep(0.014, 0.14, abs(curls - 0.5))) * mass;
		vec3 vapor_color = mix(edge_color.rgb * vec3(0.33, 0.51, 0.55), core_color.rgb, mass * 0.65 + fibre_light * 0.27);
		ALBEDO = vapor_color;
		EMISSION = vapor_color * (0.15 + fibre_light * 0.56);
		ALPHA = crown * smoothstep(0.0, 0.15, UV.y) * mass * intensity * 0.78;
	} else {
		vec2 drift = vec2(UV.x * 1.35 - phase * 0.94, UV.y * 0.63);
		vec2 eddy = texture(flow_map, drift).rg;
		vec2 fibre = texture(flow_map, drift * vec2(1.65, 3.7) + eddy * 0.37).rg;
		float across = UV.y + (eddy.g - 0.5) * mix(0.26, 0.62, vapor);
		float ends = smoothstep(0.0, 0.11, UV.x) * smoothstep(0.0, 0.09, 1.0 - UV.x);
		float body = smoothstep(0.01, 0.23, across) * (1.0 - smoothstep(0.42, 1.0, across));
		float filament = 1.0 - smoothstep(0.025, 0.23, abs(fibre.g - 0.49));
		float edge = 1.0 - smoothstep(0.018, mix(0.14, 0.078, clear_edge), abs(across - 0.25));
		float density = body * smoothstep(0.14, 0.73, eddy.r * 0.48 + fibre.r * 0.52);
		float light = clamp(edge * (0.47 + 0.57 * eddy.r) + filament * density * 0.82, 0.0, 1.0);
		vec3 deep = edge_color.rgb * vec3(0.38, 0.47, 0.58);
		vec3 color = mix(deep, edge_color.rgb, smoothstep(0.12, 0.65, eddy.g));
		ALBEDO = mix(color, core_color.rgb, light * light);
		EMISSION = ALBEDO * (0.15 + 1.22 * light * light);
		ALPHA = ends * COLOR.a * intensity * clamp(density * 1.42 + edge * (0.52 - vapor * 0.25), 0.0, 0.96)
			* smoothstep(0.0, 0.065, UV.y) * smoothstep(0.0, 0.09, 1.0 - UV.y);
	}
}
