shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 spark_color : source_color = vec4(1.0, 0.64, 0.23, 1.0);

void fragment() {
	float lengthwise = 1.0 - abs(UV.y * 2.0 - 1.0);
	float taper = pow(max(lengthwise, 0.0), 0.68);
	float across = abs(UV.x * 2.0 - 1.0) / max(taper, 0.03);
	float halo = 1.0 - smoothstep(0.20, 1.0, across);
	float core = 1.0 - smoothstep(0.01, 0.40, across);
	float flare = 0.5 + 0.5 * sin(UV.y * 26.0 + UV.x * 11.0);
	vec3 tint = mix(spark_color.rgb * COLOR.rgb * (0.82 + flare * 0.26), vec3(1.0, 0.95, 0.80), core * 0.96);
	ALBEDO = tint;
	EMISSION = tint * (0.72 + core * 2.60 + flare * 0.35);
	ALPHA = taper * halo * COLOR.a * (0.82 + core * 0.18);
}
