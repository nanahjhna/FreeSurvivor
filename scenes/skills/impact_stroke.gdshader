shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec4 tint : source_color;
uniform int form;
uniform float half_angle;
uniform float phase;
uniform float power;
uniform float beat;
uniform float hole;
// Additional force changes the existing edge. Flow points toward healing or out with knockback.
uniform float amplify;
uniform float flow;
uniform float core_radius;

float hash(float n) {
	return fract(sin(n * 23.17 + 3.1) * 473.7);
}

float stroke(float d, float w) {
	return 1.0 - smoothstep(w * 0.25, w, abs(d));
}

void fragment() {
	bool radial = form == 3 || form == 5 || form >= 8;
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	if (radial) { p.y = p.y * 2.0 - 1.0; }
	float t = phase;
	float drive = 1.0 - pow(1.0 - t, 4.0);
	float hot = 0.0;
	float body = 0.0;
	float edge = 0.0;
	float weight = 1.0 + 0.36 * power + 0.5 * amplify;
	if (form >= 9) {
		float r = length(p);
		float a = atan(p.x, p.y + 0.00001);
		float gap = 0.36 * drive;
		if (form >= 11) {
			// Shards break apart along two axes. Kicks rise in a curve, fists cut across.
			vec2 q = p;
			if (form == 12) { q.y += 0.42 * q.x * q.x; }
			float taper = max(0.0, 1.0 - abs(q.x) - t * 0.18);
			float trail = q.y - q.x * (0.16 - drive * 0.23);
			float spine = stroke(trail, 0.012 + 0.115 * taper * weight) * taper;
			hot = spine * 1.65;
			body = stroke(trail, 0.018 + 0.32 * taper) * taper;
			edge = stroke(abs(trail) - 0.19 * taper, 0.026) * taper;
			if (form == 11) {
				float split = abs(q.x + q.y * 0.39) - gap * abs(q.y);
				hot += stroke(split, 0.066) * stroke(q.y, 0.86);
				body += stroke(split, 0.16) * stroke(q.y, 0.78);
			}
			float ray = a * ((form == 11 ? 7.0 : 5.0) / TAU);
			float k = hash(floor(ray) + beat * 17.0 + 4.0);
			float tip = stroke(r - gap - k * 0.28, 0.27);
			hot += stroke(fract(ray) - 0.5, 0.005 + 0.14 * tip) * tip;
			body += stroke(r - gap, 0.18) * (1.0 - t);
		} else if (form == 9) {
			vec2 q = abs(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p);
			float weight_x = max(0.0, 1.0 - q.x);
			hot = stroke(q.y, 0.09 * weight_x + 0.001) * weight_x + stroke(q.x, 0.028) * stroke(q.y, 0.53);
			body = stroke(q.y, 0.21) * weight_x;
			edge = stroke(q.y - 0.11, 0.019) * stroke(q.x - 0.47, 0.31);
		} else {
			float ray = a * (9.0 / TAU);
			float k = hash(floor(ray) + 4.0);
			float tip = stroke(r - gap - k * 0.22, 0.28);
			hot = stroke(fract(ray) - 0.5, 0.003 + tip * 0.22) * tip;
			body = stroke(r - gap, 0.19) * 0.69;
			edge = stroke(r - gap, 0.028) * (0.55 + 0.45 * sin(3.0 * a));
		}
		edge += amplify * stroke(r - gap - 0.18, 0.052) * pow(abs(cos(a * 3.0)), 4.0);
		hot += stroke(r, 0.34) * (1.0 - drive);
		body += stroke(r, 0.54) * (1.0 - drive);
	} else if (form == 0 || form == 2 || form == 4) {
		// A wide pushing face, a straight sword point, or curling slipstream.
		float y = p.y;
		float x = abs(p.x);
		float taper = max(0.01, 4.0 * y * (1.0 - y));
		float lane = floor(p.x * 15.0);
		float speed = hash(lane);
		float streak = stroke(fract(p.x * 15.0) - 0.5, 0.16)
			* stroke(y - fract(speed + t * 1.3), 0.24);
		if (form == 0) {
			float d = y + x * x * 0.23 - 0.73 - 0.26 * drive;
			hot = stroke(d, 0.042 * weight) + stroke(x, 0.065) * taper;
			body = stroke(d + 0.09, 0.24) + taper * (0.48 + streak);
			edge = stroke(d + 0.13, 0.012);
		} else if (form == 2) {
			float d = x + y * 0.21 - 0.22;
			hot = stroke(x, (0.03 + 0.13 * (1.0 - y)) * weight);
			body = stroke(d, 0.28) + stroke(y + x * 0.52 - 0.94, 0.115);
			edge = stroke(d, 0.02) + streak * taper + stroke(y + x * 0.52 - 0.94, 0.023);
		} else {
			float d = x - (0.18 + 0.78 * sin(y * PI)) * (1.0 - 0.35 * drive);
			hot = stroke(d, 0.06) * taper + stroke(x, 0.075) * taper;
			body = stroke(d, 0.22) + stroke(x, 0.43) * taper;
			edge = stroke(d + 0.18, 0.022) + streak * taper;
		}
		float mask = smoothstep(0.0, 0.08, y) * (1.0 - smoothstep(0.91, 1.0, x));
		hot *= mask;
		body *= mask;
		edge *= mask;
	} else {
		float r = length(p);
		float a = atan(p.x, p.y + 0.00001);
		float u = a / max(0.01, half_angle);
		if (form == 3) {
			// Irregular radial fractures remain as the short impact front cools.
			float ray = a * ((11.0 + floor(amplify * 9.0)) / TAU);
			float id = floor(ray);
			float k = hash(id + 17.0);
			float z = r * (4.0 + 4.0 * k) + 3.0 * k;
			float zig = abs(fract(z) - 0.5) - 0.25;
			float split = fract(ray) - 0.31 - k * 0.36 + zig * 0.48
				+ (abs(fract(z * 2.4 + k) - 0.5) - 0.25) * 0.15;
			float crack = stroke(split, 0.023 + 0.13 * max(0.0, 1.0 - r)) * (1.0 - smoothstep(0.31 + k * 0.55, 0.94, r));
			float fork = stroke(split + (r - 0.22 - k * 0.21) * 0.92, 0.037) * stroke(r - 0.47 - k * 0.2, 0.22);
			float d = r - mix(hole, 0.98, 0.48 + 0.52 * drive) + 0.025 * sin(13.0 * a);
			hot = 0.76 * crack + 0.4 * fork + stroke(d, 0.016) * (1.0 - drive);
			body = crack + fork + stroke(d, 0.11) * (1.0 - t) + stroke(r, 0.58) * (1.0 - drive);
			edge = stroke(split + 0.15, 0.035) * stroke(r - k * 0.7, 0.18);
			if (r < hole) { discard; }
		} else if (form == 5) {
			float spiral = fract(a * (3.0 / TAU) + beat * 0.37 + t * (1.42 + amplify * 0.62));
			float d = r - (0.99 - 0.72 * spiral);
			float tail = (1.0 - spiral) * smoothstep(0.0, 0.12, spiral);
			hot = stroke(d, 0.048 * weight) * tail;
			body = stroke(d + 0.075, 0.19) * tail;
			edge = stroke(d - 0.08, 0.014) * tail + stroke(r - 0.96, 0.016) * tail;
		} else if (form == 1 || form == 6) {
			float swing = (mod(beat, 2.0) < 1.0 ? u : -u);
			float s = 0.5 + swing * 0.5;
			float arc = max(0.0, 1.0 - u * u);
			float bend = form == 1 ? 0.18 * s : 0.65 * s * s;
			// Sweep across the sector from the blade or instep, then shed the tail.
			float head = smoothstep(-0.12, 0.18, drive * 2.5 - s);
			float trail = smoothstep(0.16, 0.82, t - s * 0.35);
			float d = r - (0.97 - bend - (1.0 - drive) * 0.16);
			float blade = 0.17 * arc * weight;
			float teeth = fract((r + bend) * 23.0 + t * 0.45);
			hot = stroke(d, 0.012 + 0.043 * arc * weight);
			body = stroke(d + blade * 0.55, blade + 0.01) + stroke(d + 0.22, 0.34) * arc * 0.37;
			edge = stroke(d + blade * 1.62, 0.014) + stroke(teeth - 0.5, 0.16) * stroke(d + 0.2, 0.2) * 0.44;
			if (form == 6) {
				edge += stroke(d + 0.32 * arc, 0.022) * arc;
			}
			hot *= head * (1.0 - trail);
			body *= head * (1.0 - trail);
			edge *= head * (1.0 - trail);
		} else {
			float ray = a * (26.0 / TAU);
			float jet = hash(floor(ray) + 9.0);
			float len = 0.2 + 0.46 * jet;
			float v = (r - 0.16 - 0.27 * drive) / len;
			float taper = max(0.0, 1.0 - abs(2.0 * v - 1.0));
			float spike = stroke(fract(ray) - 0.28 - 0.4 * jet, 0.002 + 0.17 * taper) * smoothstep(0.0, 0.18, taper);
			float curl = sin(a * 5.0 + 7.0 * t);
			float d = r - (0.55 + drive * 0.39) + 0.06 * curl + 0.018 * sin(14.0 * a);
			hot = stroke(d, 0.022 * weight) * (0.63 + 0.37 * curl) + spike;
			body = stroke(d + 0.085, 0.19) * (0.77 + 0.23 * curl) + spike + stroke(r, 0.69) * (1.0 - drive);
			edge = stroke(d + 0.13 - curl * 0.06, 0.013) * max(0.0, curl);
		}
		if (core_radius > 0.0) {
			hot += stroke(r - core_radius, 0.032) * (1.0 - t);
			body += (1.0 - smoothstep(core_radius - 0.06, core_radius, r)) * 0.72;
		}
		if (flow != 0.0) {
			float front = flow > 0.0 ? drive : 1.0 - drive;
			float rays = pow(max(0.0, cos(a * 12.0 - r * 3.5)), 5.0);
			edge += abs(flow) * stroke(r - front, 0.28) * rays;
			body += abs(flow) * stroke(r - front, 0.13) * 0.32;
		}
		float mask = 1.0 - smoothstep(0.96, 1.0, r);
		if (!radial) { mask *= 1.0 - smoothstep(0.87, 1.0, abs(u)); }
		hot *= mask;
		body *= mask;
		edge *= mask;
	}
	float flash = 1.0 - smoothstep(0.0, 0.25, t);
	vec3 base = mix(tint.rgb, vec3(1.0, 0.24, 0.035), min(0.77, amplify * 0.8) * min(1.0, body));
	vec3 color = mix(base, vec3(1.0), clamp(hot + 0.27 * edge + flash * 0.35, 0.0, 1.0));
	ALBEDO = color * (1.0 + hot * 0.65);
	ALPHA = min(1.0, hot + body * (0.59 + 0.09 * power) + edge * 0.82)
		* (1.0 - smoothstep(0.22, 1.0, t));
}
