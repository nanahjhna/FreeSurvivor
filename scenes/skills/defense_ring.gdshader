shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform float strength = 0.0;
uniform float opacity = 1.0;
uniform float age = 0.0;
varying vec2 circle;
void vertex() { circle = VERTEX.xz; }
void fragment() {
	float a = atan(circle.y, circle.x + 0.00001) / TAU;
	float r = length(circle);
	float cells = 6.0 + 2.0 * min(strength, 6.0);
	float beat = abs(fract(a*cells - age*0.75)*2.0 - 1.0);
	float mark = (1.0-smoothstep(0.015,0.055,abs(r-(0.75+0.19*beat)))) * step(1.0,strength);
	float counter = abs(fract(a*cells + age*0.75)*2.0 - 1.0);
	mark = max(mark,(1.0-smoothstep(0.015,0.05,abs(r-(0.75+0.19*counter))))*step(2.0,strength));
	ALBEDO = mix(vec3(0.72,0.045,0.055),vec3(1.0,0.73,0.34),mark);
	EMISSION = ALBEDO*(0.7+1.3*mark);
	ALPHA = (0.62+0.38*mark)*opacity;
}
