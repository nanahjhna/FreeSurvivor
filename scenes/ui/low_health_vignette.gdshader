shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 centered = abs(UV * 2.0 - 1.0);
	float edge = smoothstep(0.36, 0.99, length(centered * 0.85));
	float phase = fract(TIME / 1.15);
	float first_beat = 1.0 - smoothstep(0.0, 0.15, abs(phase - 0.20));
	float second_beat = 1.0 - smoothstep(0.0, 0.12, abs(phase - 0.43));
	float heartbeat = first_beat + second_beat * 0.65;
	float screen_tint = 0.10 + heartbeat * 0.12;
	float edge_tint = edge * (0.24 + heartbeat * 0.19);
	COLOR = vec4(0.77, 0.025, 0.045, screen_tint + edge_tint);
}
