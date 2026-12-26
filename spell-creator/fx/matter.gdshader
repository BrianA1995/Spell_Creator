// How the matter looks. Every element has its own body; the colours are the six of the skill, dark to bright.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D matter : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform sampler2D puffs : filter_linear, repeat_enable;
uniform sampler2D sign_ : filter_nearest, repeat_disable;
uniform vec4 ramp[6];
uniform vec4 ramp_2[6];
uniform int kind = 0;
uniform vec2 size = vec2(560.0, 320.0);
uniform float time = 0.0;
uniform float grain = 1.0;
// threads: how long, how wide, how torn, from which density on it is solid
uniform vec4 threads = vec4(90.0, 10.0, 1.2, 0.9);
uniform float veil = 0.15; // the soft body between the threads
uniform float cell = 9.0;
uniform float strong = 1.0;
uniform float look = 0.0; // 0 … 1, another one in every skill
vec2 hash(vec2 p) { p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float much(vec2 w) { return texture(matter, w / size).r; }
vec4 tint(float i) { return ramp[int(clamp(i, 0.0, 5.0))]; }
vec4 tint_2(float i) { return ramp_2[int(clamp(i, 0.0, 5.0))]; }
float bayer(vec2 w) { ivec2 p = ivec2(w) % 4; int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5); return (float(m[p.y * 4 + p.x]) + 0.5) / 16.0; }
void fragment() {
	vec2 w = floor(UV * size) + 0.5; vec4 c = texture(matter, w / size); float d = c.r; vec4 o = vec4(0.0); if (d < 0.02) discard;
	vec2 g = vec2(much(w + vec2(1.5, 0.0)) - much(w - vec2(1.5, 0.0)), much(w + vec2(0.0, 1.5)) - much(w - vec2(0.0, 1.5)));
	vec2 v = c.gb / max(c.r, 0.05); float fast = length(v);
	// threads run along the movement; where it is still, they curl around the edges
	vec2 f = fast > 9.0 ? v / fast : length(g) > 0.004 ? normalize(vec2(-g.y, g.x)) : vec2(0.92, 0.38);
	float along = dot(w, f); float side = dot(w, vec2(-f.y, f.x));
	float n = texture(noise, vec2(along / (threads.x * 2.3) - time * 0.9, side / (threads.y * 2.2 * grain))).r; float n2 = texture(noise, vec2(along / (threads.x * 1.3) - time * 1.3, side / threads.y + 0.3)).r; float slow = texture(noise, w / 75.0 + vec2(time * 0.06, -time * 0.09)).r;
	float t = n * 0.62 + n2 * 0.38; // 0 … 1, the middle is most frequent
	float h = d * 0.95 + (t - 0.5) * threads.z * 1.7 + (slow - 0.5) * 0.35;
	if (h > 0.5 && d > 0.05) {
		float i = (h - 0.5) * 4.6 + d * 1.1; o = ramp[int(clamp(1.0 + i, 1.0, 5.0))]; o.a = clamp(0.35 + (h - 0.5) * 3.2, 0.0, 1.0);
	} else if (d > 0.16) { o = ramp[d > 0.6 ? 2 : 1]; o.a = veil * clamp(d * 1.5, 0.0, 1.0) * (0.5 + slow); }
	if (kind == 1) { // water shows its skin: lines of equal height, and light on the crests
		float q = d + (slow - 0.5) * 0.22; float e = fwidth(q) * 0.9 + 0.012; if (abs(q - 0.2) < e || abs(q - 0.52) < e * 0.8 && n > 0.42 || abs(q - 0.85) < e * 0.7 && n > 0.5) { o = ramp[q < 0.3 ? 3 : 4]; o.a = 0.95; } if (dot(g, vec2(0.5, 0.8)) > 0.05 && n2 > 0.6) { o = ramp[5]; o.a = 1.0; }
	} else if (kind == 3) { // darkness: it swallows the light, only its threads burn
		if (d > 0.3 && h < 0.62) { o = vec4(0.012, 0.0, 0.03, clamp(d * 1.5, 0.0, 0.92)); } if (abs(d - 0.24) < 0.035 && n > 0.45) { o = ramp[4]; o.a = 1.0; }
	} else if (d > threads.w + (n - 0.5) * 0.5) { float k = d - threads.w - (n - 0.5) * 0.5; o = ramp[k > 0.22 ? 5 : k > 0.08 ? 4 : 3]; o.a = 1.0; }
	COLOR = vec4(o.rgb, o.a * strong);
}
