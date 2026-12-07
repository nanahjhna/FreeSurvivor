shader_type spatial;

uniform vec3 mesh_min;
uniform vec3 mesh_size = vec3(1.0);
varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 normalized_position = (local_position - mesh_min) / max(mesh_size, vec3(0.0001));
	bool front_is_z = mesh_size.x >= mesh_size.z;
	vec2 p = vec2(front_is_z ? normalized_position.x : normalized_position.z, normalized_position.y);
	float front = abs(front_is_z ? local_normal.z : local_normal.x);

	float stem = step(0.23, p.y) * step(p.y, 0.77) * (1.0 - smoothstep(0.011, 0.023, abs(p.x - 0.5)));
	float branch_height = 0.48 + abs(p.x - 0.5) * 1.1;
	float branches = step(abs(p.x - 0.5), 0.19)
		* (1.0 - smoothstep(0.013, 0.024, abs(p.y - branch_height)));
	float diamond = abs(p.x - 0.5) + abs(p.y - 0.73) * 0.86;
	float tip = 1.0 - smoothstep(0.01, 0.024, abs(diamond - 0.098));
	float carving = max(max(stem, branches), tip) * smoothstep(0.48, 0.80, front);
	ALBEDO = mix(vec3(0.27, 0.30, 0.29), vec3(0.09, 0.11, 0.105), carving * 0.86);
	ROUGHNESS = 0.94;
}
