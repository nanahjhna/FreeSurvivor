shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color;
uniform int shape = 0;
uniform float shape_param = 0.0;
uniform float beat = 0.0;
uniform float phase = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float r = length(p);
	float rim_distance = 1.0 - r;
	float fill = 0.1;
	float accent = 0.0;
	if (shape == 0) {
		rim_distance = 1.0 - max(abs(p.x), abs(p.y));
		float front = mix(-0.85, 0.95, min(phase * 2.8, 1.0));
		accent = (1.0 - smoothstep(0.05, 0.36, abs(p.y - front))) * (1.0 - abs(p.x));
	} else if (shape == 1) {
		float a = atan(p.x, p.y + 0.00001);
		rim_distance = min(rim_distance, (shape_param - abs(a)) * r);
		float sweep = mix(-shape_param, shape_param, min(phase * 2.6, 1.0));
		sweep *= mod(beat, 2.0) == 0.0 ? 1.0 : -1.0;
		accent = (1.0 - smoothstep(0.12, 0.62, abs(a - sweep))) * smoothstep(0.05, 0.95, r);
	} else if (shape == 2) {
		float front = mix(0.2, 0.93, 1.0 - pow(1.0 - phase, 4.0));
		accent = 1.0 - smoothstep(0.02, 0.11, abs(r - front));
		fill = 0.15;
	} else {
		float z = p.y * (1.0 + shape_param);
		rim_distance = 1.0 - length(vec2(p.x, max(0.0, abs(z) - shape_param)));
		float cut = abs(p.x) + 0.18 * p.y;
		accent = (1.0 - smoothstep(0.02, 0.12, abs(cut - 0.68))) * (1.0 - abs(p.y));
		fill = 0.045 + 0.25 * accent;
	}
	float inside = smoothstep(0.0, 0.022, rim_distance);
	float rim = (1.0 - smoothstep(0.026, 0.095, rim_distance)) * 0.74;
	if (shape == 3) { rim *= 0.21; }
	float fade = 1.0 - smoothstep(0.28, 1.0, phase);
	ALBEDO = mix(tint.rgb * 0.80, vec3(1.0, 0.96, 0.86), clamp(rim * 0.60 + accent * 0.22, 0.0, 1.0));
	EMISSION = tint.rgb * (rim * 0.47 + accent * 0.24);
	ALPHA = inside * fade * (fill + rim * 0.58 + accent * 0.24);
}
