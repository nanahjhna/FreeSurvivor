shader_type canvas_item;

uniform float motion_amount : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float soft_particle(vec2 uv, vec2 center, float size, float pulse) {
	vec2 offset = uv - center;
	offset.x *= 0.72;
	return (1.0 - smoothstep(0.0, size, length(offset))) * pulse;
}

void fragment() {
	float time = TIME * motion_amount;
	vec2 centered_uv = UV - vec2(0.5);
	float breathing = sin(time * 0.16) * 0.006;
	vec2 camera_drift = vec2(sin(time * 0.11) * 0.006, cos(time * 0.09) * 0.004);
	vec2 sample_uv = vec2(0.5) + centered_uv * (1.035 + breathing) + camera_drift;
	vec4 base = texture(TEXTURE, clamp(sample_uv, vec2(0.0), vec2(1.0)));

	float cloud_a = sin((UV.x * 5.4) + time * 0.045 + UV.y * 2.1) * 0.5 + 0.5;
	float cloud_b = sin((UV.x * 11.0) - time * 0.031 + UV.y * 4.0) * 0.5 + 0.5;
	float cloud_mask = smoothstep(0.48, 0.82, cloud_a * 0.68 + cloud_b * 0.32) * (1.0 - smoothstep(0.25, 0.72, UV.y));
	base.rgb += vec3(0.060, 0.045, 0.032) * cloud_mask;

	float left_fire = soft_particle(UV, vec2(0.54, 0.67), 0.12, 0.5 + sin(time * 1.7) * 0.16);
	float right_fire = soft_particle(UV, vec2(0.89, 0.66), 0.11, 0.5 + sin(time * 1.45 + 1.3) * 0.16);
	base.rgb += vec3(0.18, 0.055, 0.012) * (left_fire + right_fire);

	vec2 ember_grid = floor(UV * vec2(18.0, 12.0));
	float ember_seed = hash21(ember_grid);
	float ember_time = fract(time * (0.045 + ember_seed * 0.035) + ember_seed);
	vec2 ember_uv = fract(UV * vec2(18.0, 12.0));
	float ember_x = abs(ember_uv.x - (0.2 + ember_seed * 0.6 + sin(time * 0.4 + ember_seed * 7.0) * 0.08));
	float ember_y = abs(ember_uv.y - ember_time);
	float ember = (1.0 - smoothstep(0.0, 0.025, ember_x)) * (1.0 - smoothstep(0.0, 0.08, ember_y));
	ember *= step(0.45, ember_seed) * step(0.48, UV.y) * step(UV.y, 0.76);
	base.rgb += vec3(0.75, 0.24, 0.035) * ember * 0.22;

	COLOR = base;
}
