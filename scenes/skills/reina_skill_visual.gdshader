shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.66, 0.21, 1.0);
uniform int pattern = 0;
uniform float phase = 0.0;
uniform float half_angle = 1.04;
uniform float strength = 1.0;
uniform bool pull_inward = false;
uniform float inner_radius = 0.0;

float band(float offset, float width) {
	return 1.0 - smoothstep(width * 0.22, width, abs(offset));
}

// A thin contact shadow anchors the volume. Keep just enough light on the
// terrain to read the damaging arc, the annulus, and the active status.
uniform sampler2D flow_map : repeat_enable, filter_linear_mipmap;
uniform float drift = 0.0;
uniform float stacks = 0.0;
uniform bool extended = false;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float r = length(p);
	float a = atan(p.x, p.y + 0.00001);
	vec2 grain = texture(flow_map, p * 0.68).rg;
	bool anchored = pattern == 3 || pattern == 5 || pattern == 7;
	vec2 advection = anchored ? vec2(0.0) : vec2(0.14, -0.09) * (phase + drift);
	vec3 flow = texture(flow_map, p * 0.86 + (grain - 0.5) * 0.23 + advection).rgb;
	float relief = grain.r - 0.5;
	float core = 0.0;
	float haze = 0.0;
	float soot = 0.0;
	float fade = 1.0 - smoothstep(0.50, 1.0, phase);

	if (pattern == 0) {
		float tail = smoothstep(-1.0, -0.64, p.y) * (1.0 - smoothstep(0.78, 1.0, p.y));
		float width = mix(0.67, 0.045, smoothstep(-0.7, 0.98, p.y));
		float lane = abs(p.x + sin(p.y * 2.8) * width * 0.24 + relief * width * 0.85);
		haze = band(lane, width + 0.09) * tail * (0.28 + flow.g * 0.6);
		core = band(lane - width * 0.6, 0.065) * tail * flow.g;
	} else if (pattern == 1) {
		float twist = pull_inward ? -phase : phase;
		vec2 curl = vec2(cos(a + r * 3.4 - twist * 4.0), sin(a + r * 3.4 - twist * 4.0));
		float vapor = texture(flow_map, curl * (r * 0.62) + vec2(r * 0.4)).r;
		float rim = r - 0.94 + relief * 0.045;
		core = band(rim, 0.032) * (0.13 + 0.58 * smoothstep(0.26, 0.75, grain.g));
		haze = band(r - 0.71, 0.32) * smoothstep(0.27, 0.80, vapor) * 0.68;
		fade = 1.0 - smoothstep(0.70, 1.0, phase);
	} else if (pattern == 2) {
		float span = 1.0 - smoothstep(half_angle * 0.75, half_angle, abs(a));
		float crest = mix(0.69, 0.92, smoothstep(0.0, 0.48, phase)) - pow(min(abs(a) / max(0.01, half_angle), 1.0), 2.0) * 0.13;
		core = span * band(r - crest + relief * 0.028, 0.037) * (0.25 + flow.r * 0.48);
		haze = span * band(r - crest + 0.064 + relief * 0.10, 0.14) * flow.g;
	} else if (pattern == 3 || pattern == 6 || pattern == 7) {
		float front = pattern == 3 ? mix(0.12, 0.94, 1.0 - pow(1.0 - phase, 4.4)) : mix(max(0.13, inner_radius), 0.95, phase);
		float annulus = smoothstep(inner_radius - 0.012, inner_radius + 0.025, r);
		float cracks = 1.0 - smoothstep(0.007, 0.12, flow.b);
		float ash = 1.0 - smoothstep(0.035, 0.29, flow.b);
		float rim = r - front + relief * 0.12;
		float plume = smoothstep(0.23, 0.78, grain.g * 0.45 + flow.r * 0.55);
		if (pattern == 7) {
			float field = (1.0 - smoothstep(0.56, 0.94, r));
			core = cracks * field * (0.37 + flow.g * 0.68);
			soot = ash * field;
			haze = band(r - 0.93 + relief * 0.045, 0.044) * (0.26 + grain.g * 0.62);
			fade = 1.0 - smoothstep(0.86, 1.0, phase);
		} else {
			float inside = pattern == 6 ? 0.0 : (1.0 - smoothstep(front - 0.09, front, r));
			core = (cracks * inside * (0.44 + flow.r * 0.68) + band(rim, 0.026) * (0.13 + plume * 0.72)) * annulus;
			soot = ash * inside * (0.43 + grain.r * 0.58);
			haze = band(rim + 0.048, 0.115) * (0.09 + plume * 0.72) * annulus;
			haze += band(r, 0.29) * (1.0 - smoothstep(0.03, 0.27, phase)) * inside;
		}
	} else if (pattern == 5) {
		float ends = 1.0 - smoothstep(0.74, 1.0, abs(p.y));
		float seam = p.x + (grain.g - 0.5) * 0.88;
		float splinter = (1.0 - smoothstep(0.02, 0.16, flow.b)) * band(seam, 0.83);
		core = (band(seam, 0.096) + splinter * 0.74) * ends;
		soot = band(seam, 0.40) * ends;
		haze = band(seam, 0.29) * ends * (0.4 + flow.r);
	} else if (pattern == 4 || pattern == 9) {
		float foot = r - 0.86 + relief * 0.068;
		core = band(foot, 0.039) * smoothstep(0.36, 0.80, flow.g) * 0.85;
		haze = band(foot, 0.135) * flow.r * 0.64;
	} else if (pattern == 8) {
		float claw = cos(a * 3.0 + r * 4.6 + drift);
		core = band(r - 0.62 + relief * 0.12, 0.095) * smoothstep(-0.18, 0.48, claw);
		haze = band(r - 0.56, 0.23) * smoothstep(-0.42, 0.83, claw) * flow.r;
	} else if (pattern == 10) {
		float cross_mark = band(min(abs(p.x), abs(p.y)), 0.15) * (1.0 - smoothstep(0.41, 0.70, max(abs(p.x), abs(p.y))));
		core = cross_mark;
		haze = band(r, 0.88) * (0.38 + flow.g * 0.42);
	} else if (pattern == 12) {
		float braid = sin(a * 2.0 - drift * 2.6) * 0.11;
		core = max(band(r - 0.64 + braid, 0.08), band(r - 0.64 - braid, 0.05));
		haze = band(r - 0.65, 0.24) * flow.g;
	} else if (pattern == 13) {
		float rim = r - 0.72;
		float crest = pow(max(0.0, cos((a - drift * strength) * max(1.0, stacks))), 6.0);
		core = band(rim, 0.052 + 0.055 * crest) * (0.52 + 0.48 * crest);
		haze = band(rim, 0.17) * (extended ? 0.71 : 0.38);
	} else if (pattern == 14) {
		float sparks = pow(0.5 + 0.5 * cos(3.0 * a - phase * 6.0 - drift * 2.2 + r * 4.0), 3.0);
		core = band(r - mix(0.88, 0.14, phase), 0.17) * sparks;
		haze = core * 0.72;
	} else if (pattern == 15) {
		float front = mix(0.14, 0.95, 1.0 - pow(1.0 - phase, 3.0));
		float reverse = front - 0.19 - 0.05 * sin(a * 5.0 + phase * 5.0);
		core = band(r - front, 0.04) * (0.63 + flow.g * 0.37);
		core += band(r - reverse, 0.035) * 0.52 * smoothstep(0.04, 0.22, phase);
		haze = band(r - front + 0.085 + relief * 0.04, 0.14) * grain.g;
	} else if (pattern == 16) {
		float core_size = mix(0.58, 0.20, phase);
		float flash = 1.0 - smoothstep(0.02, core_size, r);
		float ring = band(r - mix(0.26, 0.87, phase), 0.075);
		float spokes = pow(abs(cos(a * 4.0 + phase)), 7.0);
		core = flash + ring * 0.70;
		haze = (1.0 - smoothstep(0.18, 0.98, r)) * (0.25 + spokes * 0.62);
	} else {
		float sparks = pow(0.5 + 0.5 * cos(a * 3.0 + drift * 4.0), 9.0);
		core = band(r - 0.71 + relief * 0.07, 0.15) * sparks;
		haze = band(r - 0.71, 0.22) * sparks * flow.r;
	}
	float energy = clamp(core + haze * 0.6, 0.0, 1.0);
	vec3 lit = mix(tint.rgb * 0.52, tint.rgb, energy);
	if (pattern == 3 || pattern == 6) {
		// Dust catches the hit color at its leading edge and cools as it settles.
		lit = mix(lit, vec3(0.64, 0.48, 0.32), clamp(haze * (1.0 - core) * 1.7, 0.0, 0.76));
	}
	lit = mix(lit, vec3(1.0, 0.97, 0.87), clamp(core * core * 0.77, 0.0, 1.0));
	ALBEDO = mix(lit, vec3(0.115, 0.075, 0.070), clamp(soot - core, 0.0, 1.0));
	EMISSION = lit * energy * (0.34 + 0.58 * core);
	ALPHA = clamp(max(soot * 0.80, core + haze * 0.67) * tint.a * strength, 0.0, 0.94) * fade;
}
