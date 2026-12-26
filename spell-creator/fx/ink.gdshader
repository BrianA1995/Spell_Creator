// What is poured in: the picture says how much, the colour says how fast it goes (red, green; 0.5 is standing still) and how dense it is (alpha)
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float fastest = 600.0;
uniform float hdr = 1.0;
varying vec4 way;
void vertex() { way = COLOR; }
vec3 back(vec3 c) { return mix(12.92 * c, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
void fragment() {
	vec4 t = texture(TEXTURE, UV); float a = t.a * way.a; float much = (0.45 + 0.7 * max(t.r, max(t.g, t.b))) * a;
	vec3 w = hdr > 0.5 ? back(way.rgb) : way.rgb; vec2 v = (w.rg - 0.5) * 2.0 * fastest;
	COLOR = vec4(much, v * much, a);
}
