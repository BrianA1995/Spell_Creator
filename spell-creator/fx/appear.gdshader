// A picture grows out of light and falls apart into it: never simply there, never simply gone.
shader_type canvas_item;
uniform float here = 1.0;
uniform float k = 0.0;
uniform vec4 edge : source_color = vec4(1.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + k) * 43758.5453); }
float soft(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	vec4 t = texture(TEXTURE, UV); vec2 p = floor(UV / TEXTURE_PIXEL_SIZE); float n = soft(p / 5.0) * 0.65 + soft(p / 2.0) * 0.35; float x = here * 1.3 - 0.15 - n;
	if (x < 0.0) t.a = 0.0; else if (x < 0.13) t.rgb = mix(vec3(1.0), edge.rgb, x / 0.13);
	COLOR = t * COLOR;
}
