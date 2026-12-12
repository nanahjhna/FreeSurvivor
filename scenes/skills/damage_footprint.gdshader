shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.65, 0.25, 1.0);
uniform vec2 footprint_size = vec2(1.0);
uniform bool round_footprint = false;
// 0: dash, 1: rotating kick, 2: expanding kick, 3: burst, 4: punches, 5: elbow.
uniform int stacks = 0;
uniform int motif = 0;
uniform float age = 0.0;
uniform sampler2D flow_map : repeat_enable, filter_linear_mipmap;

varying vec2 strike_pos;

void vertex() {
	// Local -Z is the attack direction, independent of PlaneMesh UV orientation.
	strike_pos = vec2(VERTEX.x, -VERTEX.z) * 2.0;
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
	if (motif == 3) {
		float edge = mix(0.16, 0.90, smoothstep(0.0, 0.34, age));
		float lead = stroke(radius - edge, 0.055);
		float echo = stroke(radius - edge + 0.19, 0.075) * smoothstep(0.05, 0.14, age);
		return vec2(lead + echo * 0.52, 0.0);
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
	float boundary = round_footprint ? length(p) : max(abs(p.x), abs(p.y));
	vec2 scale = clamp(footprint_size * 0.17, vec2(0.48), vec2(2.4));
	vec2 soil = texture(flow_map, p * scale + vec2(0.0, -age * 0.22)).rg;
	vec2 wake = round_footprint ? radial_wake(p + (soil - 0.5) * 0.09) : directional_wake(p + (soil - 0.5) * 0.13);
	float feather = 1.0 - smoothstep(0.77, 0.99, boundary);
	float dust = feather * wake.y * smoothstep(0.19, 0.81, soil.r);
	float contact = wake.x * feather * soil.g;
	float rim = stroke(boundary - 0.92 + (soil.r - 0.5) * 0.075, 0.052);
	float fade = 1.0 - smoothstep(0.32, 0.62, age);
	float rim_power = 0.16 + min(float(stacks), 4.0) * 0.037;
	ALBEDO = mix(tint.rgb * 0.33, tint.rgb, clamp(contact + soil.r * 0.45, 0.0, 1.0));
	EMISSION = ALBEDO * contact * 0.42;
	ALPHA = clamp((contact * 0.39 + dust * 0.22) * fade + rim * soil.g * rim_power, 0.0, 0.57);
}
