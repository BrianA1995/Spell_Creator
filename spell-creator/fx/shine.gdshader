// The light the matter throws on everything around it: drawn very small and enlarged again
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D matter : filter_linear, repeat_disable;
uniform vec4 color : source_color = vec4(1.0);
uniform vec2 far = vec2(0.09, 0.15);
void fragment() {
	float s = 0.0; float all = 0.0;
	for (int i = 0; i < 40; i++) { float r = sqrt((float(i) + 0.5) / 40.0); float a = float(i) * 2.39996; float k = 1.0 - r * 0.85; s += min(texture(matter, UV + vec2(cos(a), sin(a)) * r * far).r, 1.0) * k; all += k; }
	COLOR = vec4(color.rgb * s / all, 1.0);
}
