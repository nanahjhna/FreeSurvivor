shader_type spatial;

varying vec2 ground_position;

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float seed = dot(cell, vec2(31.773, 63.428));
	vec4 corners = fract(fract((seed + vec4(0.0, 31.773, 63.428, 95.201)) * 0.1031)
		* fract((seed + vec4(0.0, 31.773, 63.428, 95.201)) * 0.11369) * 437.13);
	return mix(mix(corners.x, corners.y, f.x), mix(corners.z, corners.w, f.x), f.y);
}

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = ground_position;
	float field_patches = patches(p * 0.17);
	float worn_patches = patches(p * 0.61);
	float grain = patches(p * 3.4);
	float grass_mix = smoothstep(0.22, 0.78, field_patches * 0.76 + worn_patches * 0.24);
	vec3 field = mix(vec3(0.133, 0.185, 0.063), vec3(0.296, 0.317, 0.109), grass_mix);

	float road_center = 4.4 * sin(p.y * 0.085) + p.y * 0.16 - 1.0;
	float road_offset = abs(p.x - road_center);
	float branch_center = road_center + min(p.y + 12.0, 0.0) * 0.57;
	float branch_offset = abs(p.x - branch_center);
	float edge_variation = (worn_patches - 0.5) * 1.4 + (grain - 0.5) * 0.6;
	float road = 1.0 - smoothstep(2.25, 4.05, road_offset + edge_variation);
	float branch = (1.0 - smoothstep(1.1, 2.45, branch_offset + edge_variation))
		* (1.0 - smoothstep(-14.0, -9.0, p.y));

	vec3 dirt = mix(vec3(0.30, 0.217, 0.129), vec3(0.433, 0.329, 0.209), worn_patches);
	float rut = (1.0 - smoothstep(0.08, 0.40, abs(road_offset - 1.07 + edge_variation * 0.15)))
		* smoothstep(0.34, 0.71, worn_patches);
	dirt *= 1.0 - rut * 0.16;
	ALBEDO = mix(field, dirt, max(road, branch * 0.92)) * (0.88 + grain * 0.22);
	ROUGHNESS = 0.96;
}
