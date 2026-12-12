shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D flow_map : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color;
uniform vec2 reach = vec2(2.0);
uniform float lift = 1.0;
uniform float phase = 0.0;
varying flat float kind;
varying flat float seed;
varying float face_light;
varying float life;

float random_at(float s) { return fract(sin(s * 27.17 + 0.37) * 417.71); }

void vertex() {
	seed = UV2.x;
	kind = UV2.y;
	float spread = random_at(seed);
	float t = clamp((phase - 0.085 * random_at(seed + 4.0)) * 1.10, 0.0, 1.0);
	float angle = seed * 2.39996 + spread * 0.82;
	vec2 heading = vec2(cos(angle), sin(angle));
	float horizontal = mix(0.27, 0.94, spread) * (1.0 - pow(1.0 - t, 2.5));
	float up = 4.0 * t * (1.0 - t) * lift;
	vec3 spot = vec3(heading.x * reach.x, 0.0, heading.y * reach.y) * horizontal;
	float span = clamp(min(reach.x, reach.y), 0.7, 5.5);
	life = smoothstep(0.0, 0.085, t) * (1.0 - smoothstep(0.55, 1.0, t));
	if (kind < 0.5) {
		// Rolling dust rolls out near the floor as the stone fragments rise.
		float size = span * mix(0.13, 0.24, spread) * (0.43 + 1.25 * t);
		spot.y = size * 0.62 + up * (0.08 + 0.12 * spread);
		vec3 eye = (MODELVIEW_MATRIX * vec4(spot, 1.0)).xyz;
		eye.xy += VERTEX.xy * size * vec2(1.38, 1.0);
		POSITION = PROJECTION_MATRIX * vec4(eye, 1.0);
	} else if (kind < 1.5) {
		float tilt = angle + t * (3.1 + 4.1 * spread);
		mat2 turn = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt)));
		vec3 rock = VERTEX;
		rock.xy = turn * rock.xy;
		vec3 normal = NORMAL;
		normal.xy = turn * normal.xy;
		face_light = dot(normal, normalize(vec3(-0.4, 0.8, 0.37))) * 0.5 + 0.5;
		spot.y = up * (0.36 + 0.67 * spread);
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(spot + rock * span * mix(0.032, 0.11, spread), 1.0);
	} else {
		spot.y = up * (0.5 + 0.88 * spread);
		vec3 eye = (MODELVIEW_MATRIX * vec4(spot, 1.0)).xyz;
		vec3 tangent = vec3(heading.x * reach.x, lift * (2.0 - 4.0 * t), heading.y * reach.y);
		vec2 dir = normalize((MODELVIEW_MATRIX * vec4(tangent, 0.0)).xy + vec2(0.0001));
		eye.xy += (dir * VERTEX.y * 0.15 + vec2(-dir.y, dir.x) * VERTEX.x * 0.018) * span;
		POSITION = PROJECTION_MATRIX * vec4(eye, 1.0);
	}
}

void fragment() {
	vec3 col;
	float alpha = life;
	float emissive = 0.0;
	if (kind < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		vec2 uv = p * 0.37 + vec2(seed * 0.39, phase * -0.22);
		vec2 curl = texture(flow_map, uv).rg;
		float billow = texture(flow_map, uv * 1.63 + curl * 0.34).g;
		float mass = 1.0 - smoothstep(0.22, 0.97, length(p) + (billow - 0.50) * 0.77);
		col = mix(vec3(0.23, 0.16, 0.13), vec3(0.81, 0.69, 0.55), clamp(0.50 - p.y * 0.33 + curl.g * 0.58, 0.0, 1.0));
		col = mix(col, tint.rgb, 0.16 * (1.0 - phase));
		alpha *= mass * (0.33 + 0.55 * billow);
	} else if (kind < 1.5) {
		col = mix(vec3(0.105, 0.075, 0.07), vec3(0.65, 0.51, 0.38), face_light);
		col += tint.rgb * pow(face_light, 5.0) * (1.0 - phase) * 0.65;
	} else {
		col = mix(tint.rgb, vec3(1.0, 0.94, 0.78), 0.68);
		alpha *= max(0.0, 1.0 - length(UV * 2.0 - 1.0));
		emissive = 1.55;
	}
	ALBEDO = col;
	EMISSION = col * emissive;
	ALPHA = alpha;
}
