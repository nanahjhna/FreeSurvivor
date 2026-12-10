shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float phase : hint_range(0.0,1.0) = 0.0;
void vertex() {
	float open = smoothstep(UV.x * 0.70, UV.x * 0.70 + 0.23, phase);
	VERTEX *= mix(0.68, 1.0, open);
	VERTEX.y += 0.13 * phase;
	// Release moves independently after the initial hit has drawn its trail.
	if (UV.y > 0.5) {
		float release = smoothstep(0.12, 0.80, phase);
		VERTEX.xz *= 0.64 + 0.56 * release;
		if (UV.y > 1.5) {
			float angle = 1.55 * release;
			VERTEX.xz = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xz;
		} else {
			VERTEX.y += 0.65 * release;
		}
	}
}
void fragment() {
	float edge = phase - UV.x * 0.70;
	float flash = 1.0 - smoothstep(0.04, 0.19, edge);
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.98, 0.85), flash * 0.58);
	EMISSION = ALBEDO * (0.55 + flash);
	ALPHA = smoothstep(0.0, 0.07, edge) * (1.0 - smoothstep(0.58 + UV.x*0.26, 1.0, phase));
}
