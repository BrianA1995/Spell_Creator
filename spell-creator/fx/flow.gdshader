// One moment of the matter: it is carried along by its own speed and by a slowly turning swirl, spreads, and is eaten away unevenly.
// red: how much there is; green, blue: its speed times how much there is
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D before : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 size = vec2(560.0, 320.0);
uniform float dt = 0.016;
uniform float time = 0.0;
uniform float swirl = 40.0;   // pixels a second
uniform float scale = 90.0;   // how big the eddies are
uniform float eat = 1.2;      // how fast it is eaten away
uniform float fade = 0.6;
uniform float spread = 14.0;  // pushes apart where it is thick
uniform float soft = 0.05;
uniform float damp = 2.5;
uniform vec2 drift = vec2(0.0);
void fragment() {
	vec2 px = 1.0 / size; vec2 w = UV * size;
	vec2 q = w / scale * 0.25 + vec2(time * 0.05, -time * 0.037); float e = 0.012;
	float a = texture(noise, q + vec2(0.0, e)).r - texture(noise, q - vec2(0.0, e)).r; float b = texture(noise, q + vec2(e, 0.0)).r - texture(noise, q - vec2(e, 0.0)).r;
	vec2 q2 = w / scale * 0.7 - vec2(time * 0.09, time * 0.06); float a2 = texture(noise, q2 + vec2(0.0, e)).r - texture(noise, q2 - vec2(0.0, e)).r; float b2 = texture(noise, q2 + vec2(e, 0.0)).r - texture(noise, q2 - vec2(e, 0.0)).r;
	vec2 curl = (vec2(a, -b) * 9.0 + vec2(a2, -b2) * 4.0);
	// what arrives here comes from the neighbourhood, so its speed counts too, also where nothing is yet
	vec4 c = texture(before, UV) * 2.0; for (int i = 0; i < 12; i++) { float r = i < 6 ? 3.5 : 7.5; float an = float(i) * 1.0472 + (i < 6 ? 0.0 : 0.52); c += texture(before, UV + vec2(cos(an), sin(an)) * r * px); }
	vec2 v = c.gb / max(c.r, 0.05);
	vec2 g = vec2(texture(before, UV + vec2(px.x * 2.0, 0.0)).r - texture(before, UV - vec2(px.x * 2.0, 0.0)).r, texture(before, UV + vec2(0.0, px.y * 2.0)).r - texture(before, UV - vec2(0.0, px.y * 2.0)).r);
	vec2 go = v + curl * swirl + drift - g * spread * 4.0;
	vec2 at = UV - go * dt * px; vec4 n = texture(before, at);
	vec4 m = (texture(before, at + vec2(px.x, 0.0)) + texture(before, at - vec2(px.x, 0.0)) + texture(before, at + vec2(0.0, px.y)) + texture(before, at - vec2(0.0, px.y))) * 0.25;
	n = mix(n, m, soft);
	float hungry = texture(noise, w / 70.0 + vec2(time * 0.13, time * 0.31)).r;
	float left = min(max(n.r - eat * dt * (0.25 + 1.5 * hungry * hungry * 2.0), 0.0) * (1.0 - fade * dt), 1.5);
	vec2 s = n.gb * (left / max(n.r, 0.001)) * max(0.0, 1.0 - damp * dt);
	if (UV.x < px.x * 2.0 || UV.y < px.y * 2.0 || UV.x > 1.0 - px.x * 2.0 || UV.y > 1.0 - px.y * 2.0) left = 0.0;
	COLOR = vec4(left, s, 1.0);
}
