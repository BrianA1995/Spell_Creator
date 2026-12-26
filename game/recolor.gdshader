shader_type canvas_item;
// swaps the exact colours of the drawn sheet for a chosen ramp (skin, hair, dyes)
uniform vec3 src[48];
uniform vec3 dst[48];
uniform int n = 0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
varying vec4 tint; // COLOR in fragment() already holds the texture, so keep the plain tint from here
void vertex() { tint = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	for (int i = 0; i < n; i++) { if (distance(c.rgb, src[i]) < 0.006) { c.rgb = dst[i]; break; } }
	COLOR = vec4(mix(c.rgb, flash.rgb, flash.a), c.a) * tint;
}
