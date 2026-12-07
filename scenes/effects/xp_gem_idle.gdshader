shader_type spatial;
render_mode world_vertex_coords;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = fract(dot(origin.xz, vec2(0.172, 0.391))) * TAU;
	float spin = TIME * 3.0 + phase;
	float c = cos(spin);
	float s = sin(spin);
	mat2 rotation = mat2(vec2(c, -s), vec2(s, c));
	VERTEX.xz = origin.xz + rotation * (VERTEX.xz - origin.xz);
	VERTEX.y += sin(TIME * 5.0 + phase) * 0.15;
	NORMAL.xz = rotation * NORMAL.xz;
}

void fragment() {
	ALBEDO = vec3(0.04, 0.70, 0.13);
	EMISSION = vec3(0.10, 0.62, 0.16);
	ROUGHNESS = 0.2;
}
