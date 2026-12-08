shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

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

// Offsets and widths vary across each stroke so the edges read as grit and air.
float grain(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 113.5))) * 4375.3);
}

float stroke(float distance_to_spine, float width) {
	return 1.0 - smoothstep(width * 0.17, width, abs(distance_to_spine));
}

vec2 directional_wake(vec2 p) {
	float along = p.y * 0.5 + 0.5;
	float x = p.x;
	float coverage = smoothstep(0.0, 0.19, along) * (1.0 - smoothstep(0.88, 1.0, along));
	float tip = 0.67 - x * x * 0.55;
	float ribbons = 0.0;
	if (motif == 5) {
		// Off-center hooked elbow with a broken, thinner echo.
		float hook = 0.49 - 1.16 * (x - 0.19) * (x - 0.19);
		ribbons = stroke(along - hook, 0.16) * smoothstep(-0.84, -0.02, x);
		ribbons += stroke(along - hook + 0.23, 0.083) * smoothstep(-0.52, 0.24, x) * 0.43;
	} else if (motif == 4) {
		float lane = mod(floor(age * 21.0), 2.0) < 1.0 ? -0.14 : 0.14;
		float punch = stroke(x - lane + sin(along * 15.0) * 0.05, 0.28 * (1.0 - along) + 0.06);
		ribbons = punch * exp(-abs(along - 0.56) * 3.4);
		ribbons += stroke(x + lane, 0.13) * stroke(along - 0.37, 0.31) * 0.48;
	} else {
		float spread = motif == 2 ? 0.70 : 0.33;
		float taper = spread * (1.0 - along) + 0.06;
		float bend = sin(along * 7.0 - age * 12.0) * 0.055;
		float main = stroke(x + bend, taper);
		float outer = stroke(abs(x) - (0.64 - along * 0.49), 0.14 * (1.0 - along) + 0.028);
		float nose = stroke(along - tip, 0.22) * (1.0 - smoothstep(0.25, 0.92, abs(x)));
		ribbons = max(main * smoothstep(0.14, 0.76, along), nose * 0.82) + outer * 0.53;
	}
	float torn = 0.70 + 0.30 * sin(along * 28.0 + x * 12.0 - age * 40.0);
	float dust = stroke(x - sin(along * 12.0) * 0.13, 0.62 - along * 0.32);
	return vec2(ribbons * coverage * torn, dust * coverage);
}

vec2 radial_wake(vec2 p) {
	float radius = length(p);
	float angle = atan(p.y, p.x + 0.00001);
	float rim_fade = 1.0 - smoothstep(0.88, 1.0, radius);
	if (motif == 1) {
		float spin = angle * 3.0 - age * 27.0;
		float sweep = fract(spin / 6.2831853 + radius * 1.45);
		float gap = smoothstep(0.18, 0.93, sweep) * (1.0 - smoothstep(0.94, 1.0, sweep));
		float ragged_rim = 0.69 + sin(spin + radius * 9.0) * 0.13 + sin(angle * 7.0) * 0.038;
		float wind = stroke(radius - ragged_rim, 0.17 * gap + 0.035) * gap;
		float echo = stroke(radius - ragged_rim + 0.21, 0.073) * gap * 0.46;
		return vec2((wind + echo) * rim_fade, gap * stroke(radius - 0.59, 0.34) * rim_fade);
	}
	float front = mix(0.13, 0.92, smoothstep(0.0, 0.29, age));
	float spikes = pow(max(0.0, cos(angle * 7.0 + radius * 3.3)), 10.0);
	float stagger = sin(angle * 3.0 + 0.7) * 0.11 + sin(angle * 13.0) * 0.045;
	float pressure = stroke(radius - front - stagger, 0.15) * (0.31 + 0.69 * spikes);
	float splinters = spikes * smoothstep(0.09, front + 0.01, radius)
		* (1.0 - smoothstep(front - 0.07, front + 0.13, radius));
	return vec2((pressure + splinters * 0.80) * rim_fade,
		stroke(radius - front + 0.15, 0.32) * rim_fade);
}

void fragment() {
	vec2 p = strike_pos;
	float boundary = round_footprint ? length(p) : max(abs(p.x), abs(p.y));
	float soft_edge = 1.0 - smoothstep(0.87, 1.0, boundary);
	vec2 wake = round_footprint ? radial_wake(p) : directional_wake(p);
	float flecks = grain(floor((p - vec2(0.0, age * 0.24)) * clamp(footprint_size * 9.0, vec2(12.0), vec2(100.0))));
	float sharp = clamp(wake.x * (0.80 + 0.20 * flecks), 0.0, 1.0);
	float lingering = 1.0 - 0.47 * smoothstep(0.12, 0.47, age);
	float core = smoothstep(0.32, 0.96, sharp);
	vec3 hot = mix(tint.rgb, vec3(1.0, 0.97, 0.88), core);
	ALBEDO = hot * (1.0 + core * 0.36);
	EMISSION = hot * core * 0.72;
	ALPHA = soft_edge * lingering * clamp(sharp * 0.91 + wake.y * (0.09 + 0.22 * step(0.86, flecks)), 0.0, 1.0);
}
