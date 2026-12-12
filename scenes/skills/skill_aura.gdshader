shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D flow_map : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color;
uniform bool barrier = true;
uniform float drift = 0.0;
uniform float opacity = 1.0;
varying vec3 shell;

void vertex() {
	shell = VERTEX;
}

void fragment() {
	float grazing = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.3);
	// Sample around the circumference without a longitude seam.
	vec2 uv = shell.xz * 0.57 + vec2(shell.y * 0.35, -drift * 0.11);
	vec2 grain = texture(flow_map, uv).rg;
	float ripple = texture(flow_map, uv * 1.8 + grain * 0.39 + drift * 0.04).g;
	float current = 1.0 - smoothstep(0.015, 0.112, abs(ripple - 0.52));
	float height_fade = smoothstep(-0.03, 0.16, shell.y);
	float crest = grazing * (0.39 + grain.g * 0.77);
	if (!barrier) {
		float band = shell.y - 0.47 - 0.17 * shell.x + (grain.r - 0.5) * 0.7;
		crest = (1.0 - smoothstep(0.02, 0.28, abs(band))) * (0.22 + ripple);
	}
	vec3 color = mix(tint.rgb * 0.63, tint.rgb, ripple);
	color = mix(color, vec3(0.97, 1.0, 0.96), clamp(crest * (0.48 + current * 0.54), 0.0, 0.84));
	ALBEDO = color;
	EMISSION = color * (0.18 + crest);
	ALPHA = height_fade * opacity * clamp(crest * 0.78 + current * (barrier ? 0.17 : 0.08), 0.0, 0.87);
}
