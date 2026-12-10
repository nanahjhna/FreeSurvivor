shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.65, 0.25, 1.0);
uniform vec2 footprint_size = vec2(1.0);
uniform bool round_footprint = false;
// 0: dash, 1: rotating kick, 2: expanding kick, 3: burst, 4: punches, 5: elbow.
uniform int stacks = 0;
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

float strike_marks(vec2 p, float boundary, float cell, float n) {
	float zig = abs(cell*2.0 - 1.0);
	float band = stroke(boundary - 0.85, 0.09);
	if (motif == 0 || motif == 9) {
		// Twin lanes carry the kick or sword thrust forward.
		float dash = fract((p.y - age*2.8)*(2.0+n*0.35));
		return band * smoothstep(0.22,0.42,dash) * smoothstep(0.35,0.70,abs(p.x));
	}
	if (motif == 2 || motif == 10) {
		float arc = 0.77 + 0.15*sin(cell*PI);
		return stroke(boundary-arc,0.04) * smoothstep(0.0,0.14,cell);
	}
	if (motif == 3 || motif == 6) {
		float tooth = 0.92 - 0.22*pow(1.0-zig,3.0);
		return stroke(boundary-tooth,0.038);
	}
	if (motif == 4) {
		float beat = sin(age*24.0 + (p.x<0.0 ? PI : 0.0));
		return band * smoothstep(-0.6,0.4,beat) * smoothstep(0.25,0.45,cell);
	}
	if (motif == 5 || motif == 8) {
		float diagonal = 0.73 + 0.20*cell;
		float line = stroke(boundary-diagonal,0.036);
		if (motif == 8) { line = max(line,stroke(boundary-(1.66-diagonal),0.034)); }
		return line;
	}
	return stroke(boundary-(0.81+0.095*zig),0.037);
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
	// A closed band follows the normalized collision boundary, including box corners.
	float coord = atan(p.y, p.x + 0.00001) / TAU;
	float n = float(min(stacks, 6));
	float rim = stroke(boundary - 0.96, 0.025);
	float marks = 0.0;
	if (stacks > 0) {
		float cell = fract(coord * (8.0 + 2.0*n) - age * (1.1 + 0.24*n));
		marks = strike_marks(p, boundary, cell, n);
		rim = max(rim, stroke(boundary - 0.952, 0.047));
		if (stacks >= 2) {
			float reverse = abs(fract(coord*(8.0 + 2.0*n) + age*1.8)*2.0 - 1.0);
			marks = max(marks, stroke(boundary - (0.73 + 0.09*reverse), 0.028));
			float pulse = fract(age*(2.1 + 0.26*n));
			marks = max(marks, stroke(boundary - mix(0.32,0.92,pulse),0.032)*(1.0-pulse));
		}
	}
	float ink = max(rim, marks) * (1.0 - smoothstep(0.98,1.0,boundary));
	vec3 border = mix(tint.rgb, vec3(1.0,0.97,0.75), rim*0.67);
	ALBEDO = mix(color, border, ink);
	EMISSION = mix(color * (0.24 + 1.52*hot + grit*1.3), border*(1.2+0.18*n), ink);
	ALPHA = max(ink * (stacks > 0 ? 0.94 : 0.52), soft_edge * fade * clamp(wake.x * 0.90 + wake.y * 0.23 + grit * 0.8, 0.0, 1.0));
}
