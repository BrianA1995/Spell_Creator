extends Node2D
const Show := preload("res://spell-creator/show.gd")
## Matter that flows: fire, water, smoke, light, ice, stone, leaves … A skill pours it in (blob, shape, line, fan) and it goes on by itself.
## Two small pictures take turns: each is painted from the one before, a little later. No finished picture is ever moved around.
const KINDS := {"flame": 0, "liquid": 1, "smoke": 2, "void": 3, "light": 4, "wind": 5, "crystal": 6, "earth": 7, "vine": 8, "runes": 9, "links": 10, "bolt": 11}
## how each kind moves: swirl, scale, eat, fade, spread, soft, damp
const MOVES := {"flame": [60, 80, 1.25, 1.2, 14, 0.07, 1.9], "liquid": [26, 120, 0.85, 1.2, 22, 0.12, 2.0], "smoke": [44, 120, 0.7, 0.9, 12, 0.10, 1.5], "void": [62, 100, 0.95, 1.1, 8, 0.08, 1.5], "light": [40, 130, 1.0, 1.5, 9, 0.08, 1.5], "wind": [70, 160, 0.9, 1.0, 10, 0.08, 0.9],
	"crystal": [30, 110, 1.0, 1.0, 10, 0.06, 2.2], "earth": [34, 100, 1.0, 1.0, 12, 0.08, 2.6], "vine": [46, 120, 0.9, 1.0, 9, 0.06, 1.6], "runes": [50, 110, 0.95, 1.0, 9, 0.06, 1.6], "links": [24, 120, 1.1, 1.1, 8, 0.05, 1.8], "bolt": [70, 60, 2.6, 2.4, 6, 0.04, 3.0]}
## how each kind looks: threads (long, wide, torn, solid from), veil
const LOOKS := {"flame": [46, 9, 1.0, 0.72, 0.3], "liquid": [80, 13, 0.8, 9.0, 0.42], "smoke": [70, 15, 0.9, 9.0, 0.34], "void": [90, 9, 1.2, 9.0, 0.0], "light": [130, 7, 1.15, 1.0, 0.14], "wind": [92, 11, 1.25, 9.0, 0.12], "crystal": [34, 5, 1.3, 9.0, 0.12], "earth": [40, 9, 1.15, 9.0, 0.28], "vine": [70, 7, 1.2, 9.0, 0.14], "runes": [60, 6, 1.3, 9.0, 0.12], "links": [100, 6, 1.3, 9.0, 0.08], "bolt": [24, 6, 1.1, 0.6, 0.1]}
const FASTEST := 600.0
static var _noise: ImageTexture; static var _puffs: ImageTexture; static var _soft: ImageTexture
class Ink extends Node2D:
	var jobs: Array = []
	func _draw() -> void:
		for j in jobs:
			match j[0]:
				"tex": draw_set_transform_matrix(j[1]); draw_texture_rect_region(j[2], j[3], j[4], j[5])
				"poly": draw_set_transform_matrix(Transform2D.IDENTITY); draw_polygon(j[1], j[2])
var views: Array[SubViewport] = []; var flows: Array[ShaderMaterial] = []; var inks: Array[Ink] = []; var turn := 0; var pour: Array = []; var kind: String; var rect: Rect2; var body: ColorRect; var look := ShaderMaterial.new(); var time := 0.0; var idle := 0.0; var shine: Sprite2D; var shine_mat: ShaderMaterial; var shine_view: SubViewport; var made_from := {}
static func noise() -> ImageTexture:
	if _noise == null:
		var f := FastNoiseLite.new(); f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; f.frequency = 0.022; f.fractal_octaves = 3; f.seed = 4
		_noise = ImageTexture.create_from_image(f.get_seamless_image(256, 256)); f.noise_type = FastNoiseLite.TYPE_CELLULAR; f.frequency = 0.03; f.fractal_type = FastNoiseLite.FRACTAL_NONE; f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE; _puffs = ImageTexture.create_from_image(f.get_seamless_image(256, 256, true)); var im := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48: for x in 48: var d := Vector2(x - 23.5, y - 23.5).length() / 23.5; im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1 - d, 0, 1), 1.4)))
		_soft = ImageTexture.create_from_image(im)
	return _noise
## `m`: what the skill says about its matter: { ramp, ramp_2, flow … }
func setup(kind_: String, where: Rect2, m: Dictionary, strong := 1.0, slower := 1.0, light := 1.0) -> void:
	kind = kind_ if KINDS.has(kind_) else "light"; rect = Rect2(where.position.floor(), where.size.ceil()); var v: Array = MOVES[kind]; var own: float = m.get("own", 0.5); noise()
	for i in 2:
		var s := SubViewport.new(); s.size = Vector2i(rect.size); s.use_hdr_2d = true; s.disable_3d = true; s.render_target_update_mode = SubViewport.UPDATE_DISABLED; s.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR; add_child(s); views.append(s)
		var r := ColorRect.new(); r.size = rect.size; var f := ShaderMaterial.new(); f.shader = preload("res://spell-creator/fx/flow.gdshader"); r.material = f; s.add_child(r); flows.append(f)
		var k := Ink.new(); var im := ShaderMaterial.new(); im.shader = preload("res://spell-creator/fx/ink.gdshader"); im.set_shader_parameter("fastest", FASTEST); k.material = im; s.add_child(k); inks.append(k)
	for i in 2:
		for q in [["noise", _noise], ["size", rect.size], ["swirl", v[0] * lerpf(0.65, 1.5, own)], ["scale", v[1] * lerpf(1.35, 0.7, fposmod(own * 7, 1))], ["eat", v[2] / slower], ["fade", v[3] / slower], ["spread", v[4]], ["soft", v[5]], ["damp", v[6]], ["before", views[1 - i].get_texture()]]: flows[i].set_shader_parameter(q[0], q[1])
	body = ColorRect.new(); body.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.position = rect.position; body.size = rect.size; look.shader = preload("res://spell-creator/fx/matter.gdshader"); body.material = look; add_child(body)
	for q in [["noise", _noise], ["size", rect.size], ["puffs", _puffs], ["ramp", Show.hot(m.ramp, kind in ["earth", "smoke", "links"])], ["ramp_2", Show.hot(m.get("ramp_2", m.ramp))], ["kind", KINDS[kind]], ["strong", strong], ["threads", Vector4(LOOKS[kind][0], LOOKS[kind][1], LOOKS[kind][2], LOOKS[kind][3])], ["veil", LOOKS[kind][4]], ["grain", lerpf(0.75, 1.4, fposmod(own * 3, 1))], ["cell", lerpf(7.5, 12.0, fposmod(own * 5, 1))], ["look", own], ["sign_", m.get("sign", _soft)]]: look.set_shader_parameter(q[0], q[1])
	if light > 0:
		shine_view = SubViewport.new(); shine_view.size = Vector2i(rect.size / 8); shine_view.disable_3d = true; shine_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(shine_view); var r := ColorRect.new(); r.size = rect.size / 8; shine_mat = ShaderMaterial.new(); shine_mat.shader = preload("res://spell-creator/fx/shine.gdshader"); r.material = shine_mat; shine_view.add_child(r)
		var c: Color = Show.hot(m.ramp)[2]; shine_mat.set_shader_parameter("color", c); shine_mat.set_shader_parameter("far", Vector2(54, 54) / rect.size)
		shine = Sprite2D.new(); shine.texture = shine_view.get_texture(); shine.centered = false; shine.position = rect.position; shine.scale = rect.size / Vector2(shine_view.size); shine.texture_filter = TEXTURE_FILTER_LINEAR; var add := CanvasItemMaterial.new(); add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; shine.material = add; shine.modulate = Color(1, 1, 1) * light * strong; shine.modulate.a = 1
static func _colors(l: Array) -> PackedColorArray: return PackedColorArray(l.map(func(c): return Color(c)))
static func _way(v: Vector2, d: float) -> Color: v = v.limit_length(FASTEST * 0.95) / FASTEST; return Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, 0, d)
# ------------------------------------------------------------------ pouring in; everything in the skill's own coordinates
func blob(p: Vector2, r: float, dense: float, v := Vector2.ZERO) -> void: pour.append(["tex", Transform2D(0, p - rect.position), _soft, Rect2(-r, -r, r * 2, r * 2), Rect2(0, 0, 48, 48), _way(v, dense)])
## the shape of a picture, made of this matter
func shape(tex: Texture2D, part: Rect2, at: Transform2D, dense: float, v := Vector2.ZERO) -> void: at.origin -= rect.position; pour.append(["tex", at, tex, Rect2(-part.size / 2, part.size), part, _way(v, dense)])
func line(p: PackedVector2Array, wide: float, dense: float, v := Vector2.ZERO, thin_end := false) -> void:
	for i in p.size() - 1:
		var n := maxi(1, int(p[i].distance_to(p[i + 1]) / maxf(wide * 0.45, 2.0)))
		for j in n: var u := (i + j / float(n)) / (p.size() - 1); var w := wide * (sin(u * PI) * 0.8 + 0.2 if thin_end else 1.0); blob(p[i].lerp(p[i + 1], j / float(n)), w, dense, v)
## the sweep of a blow between two angles: thin at the start, thick and bright at the outer edge
func fan(c: Vector2, a: float, b: float, near_: float, far_: float, dense: float, speed: float) -> void:
	c -= rect.position; var n := clampi(int(absf(b - a) / 0.09), 2, 24)
	for i in n:
		var u := i / float(n); var w := (i + 1) / float(n); var x := Vector2.from_angle(lerpf(a, b, u)); var y := Vector2.from_angle(lerpf(a, b, w)); var v := y.orthogonal() * -signf(b - a) * speed; var mid := lerpf(near_, far_, 0.62)
		var none := _way(v, 0.0); pour.append(["poly", PackedVector2Array([c + x * near_, c + x * mid, c + y * mid, c + y * near_]), PackedColorArray([none, _way(v, dense * 0.35), _way(v, dense * 0.35), none])]); pour.append(["poly", PackedVector2Array([c + x * mid, c + x * far_, c + y * far_, c + y * mid]), PackedColorArray([_way(v, dense * 0.35), _way(v, dense), _way(v, dense), _way(v, dense * 0.35)])])
# ------------------------------------------------------------------ time
func tick(dt: float) -> void:
	idle = 0.0 if pour.size() else idle + dt; time += dt
	turn = 1 - turn; var f := flows[turn]; f.set_shader_parameter("dt", dt); f.set_shader_parameter("time", time); inks[turn].jobs = pour; pour = []; inks[turn].queue_redraw(); views[turn].render_target_update_mode = SubViewport.UPDATE_ONCE
	look.set_shader_parameter("matter", views[turn].get_texture()); look.set_shader_parameter("time", time)
	if shine_mat: shine_mat.set_shader_parameter("matter", views[turn].get_texture())
