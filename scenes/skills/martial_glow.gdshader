shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.62, 0.24, 1.0);
uniform bool radial = false;
uniform float intensity = 1.0;
uniform float phase = 0.0;

void fragment() {
	float distance_to_core = abs(UV.y * 2.0 - 1.0);
	if (radial) {
		distance_to_core = length(UV * 2.0 - 1.0) / mix(0.58, 1.0, phase);
	}
	float halo = 1.0 - smoothstep(0.12, 1.0, distance_to_core);
	float core = 1.0 - smoothstep(0.04, 0.37, distance_to_core);
	vec3 color = tint.rgb * COLOR.rgb;
	vec3 light = mix(color, vec3(1.0, 0.97, 0.89), core * 0.94);
	ALBEDO = light * (0.85 + core * 0.65);
	EMISSION = light * (0.32 + core * 1.4);
	float falloff = radial ? 1.0 - phase : 1.0;
	ALPHA = COLOR.a * tint.a * intensity * falloff * (0.32 * halo + 0.64 * core);
}
