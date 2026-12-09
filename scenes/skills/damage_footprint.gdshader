shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.65, 0.25, 1.0);
uniform vec2 footprint_size = vec2(1.0);
uniform bool round_footprint = false;
// 0: dash, 1: rotating kick, 2: expanding kick, 3: burst, 4: punches, 5: elbow.
uniform int motif = 0;
uniform float age = 0.0;

varying vec2 strike_pos;

void vertex() {
	// Local -Z is the attack direction, independent of PlaneMesh UV orientation.
	strike_pos = vec2(VERTEX.x, -VERTEX.z) * 2.0;
}

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(39.73, 74.13))) * 43827.2);
}

float stroke(float distance_to_spine, float width) {
	return 1.0 - smoothstep(width * 0.14, width, abs(distance_to_spine));
}

vec2 directional_wake(vec2 p) {
	float x = p.x;
	float along = p.y * 0.5 + 0.5;
	float arc = 0.79 - x * x * 0.71;
	float envelope = 1.0 - smoothstep(0.64, 0.98, abs(x));
	float ribbons;
	if (motif == 2 || motif == 5) {
		float skew = motif == 5 ? 0.24 : -0.12;
		arc += skew * x;
		ribbons = stroke(along - arc, 0.19 * envelope + 0.021);
		ribbons += stroke(along - arc + 0.23, 0.105 * envelope + 0.018) * 0.75;
		if (motif == 2) {
			ribbons += stroke(along - arc + 0.43, 0.13 * envelope + 0.015) * 0.47;
		}
	} else if (motif == 4) {
		float alternating = step(0.5, fract(age * 18.0));
		float lane = mix(-0.34, 0.34, alternating);
		float lead = stroke(x - lane, 0.19) * stroke(along - 0.74, 0.50);
		float echo = stroke(x + lane, 0.16) * stroke(along - 0.47, 0.44);
		ribbons = lead + echo * 0.79 + stroke(along - arc, 0.17);
	} else {
		float plume = stroke(abs(x) - (0.50 - along * 0.34), 0.15);
		ribbons = stroke(along - arc, 0.19) + plume * smoothstep(0.09, 0.84, along) * 0.81;
	}
	return vec2(ribbons * envelope, envelope * stroke(along - 0.53, 0.52));
}

vec2 radial_wake(vec2 p) {
	float radius = length(p);
	float angle = atan(p.y, p.x + 0.00001);
	if (motif == 1) {
		float spiral = fract(angle * (3.0 / TAU) - age * 3.6 + radius * 1.15);
		float taper = smoothstep(0.04, 0.47, spiral) * (1.0 - smoothstep(0.87, 1.0, spiral));
		float rim = 0.89 - spiral * 0.25;
		float outer = stroke(radius - rim, 0.14 * taper + 0.02) * taper;
		float inner = stroke(radius - rim + 0.23, 0.10) * taper;
		return vec2(outer * 1.3 + inner * 0.89, stroke(radius - 0.66, 0.40) * taper);
	}
	float ragged = sin(angle * 15.0) * 0.021 + sin(angle * 7.0 + 0.6) * 0.034;
	float front = mix(0.12, 0.87, smoothstep(0.0, 0.27, age));
	float echo_front = mix(0.07, 0.68, smoothstep(0.065, 0.31, age));
	float lead = stroke(radius - front - ragged, 0.13);
	float echo = stroke(radius - echo_front + ragged, 0.10) * smoothstep(0.06, 0.18, age);
	float cracks = pow(max(0.0, cos(angle * 12.0 + radius * 4.2 + sin(radius * 27.0) * 0.62)), 18.0);
	cracks *= (1.0 - smoothstep(front - 0.13, front + 0.03, radius)) * smoothstep(0.04, 0.17, radius);
	return vec2(lead * 1.44 + echo + cracks * 0.76, stroke(radius - front * 0.65, 0.48));
}

void fragment() {
	vec2 p = strike_pos;
	// The plane already matches the live shape. Mask corners on radial casts
	// and fade all motifs just inside their projected collision boundary.
	float boundary = round_footprint ? length(p) : max(abs(p.x), abs(p.y));
	float soft_edge = 1.0 - smoothstep(0.80, 0.985, boundary);
	vec2 wake = round_footprint ? radial_wake(p) : directional_wake(p);
	vec2 grid = floor((p + vec2(0.0, age * 0.4)) * clamp(footprint_size * 11.0, vec2(14.0), vec2(100.0)));
	float grit = wake.y * smoothstep(0.947, 0.997, grain(grid));
	float hot = smoothstep(0.34, 1.23, wake.x);
	vec3 color = mix(tint.rgb * 0.83, vec3(1.0, 0.98, 0.84), hot * (motif == 3 ? 0.66 : 0.94));
	float fade = 1.0 - smoothstep(0.31, 0.58, age);
	ALBEDO = color;
	EMISSION = color * (0.24 + 1.52 * hot + grit * 1.3);
	ALPHA = soft_edge * fade * clamp(wake.x * 0.90 + wake.y * 0.23 + grit * 0.8, 0.0, 1.0);
}
