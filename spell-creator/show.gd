extends Node2D
## The drawn part of a skill: thin white-hot lines, clear shapes in two or three flat colours, and the light they throw. Everything here is
## drawn anew each moment from a few numbers, no picture is used. Every skill has its own set of drawings (see `choose`): how it is called up, what
## flies, what it leaves behind it, how it cuts, what joins two places, what happens where it hits and what stays on the ground.
const TWO := TAU
## which drawings suit which element; "any" suits all
const HITS := {"any": ["flare", "rings", "cut", "cuts", "spray", "implode", "rays", "stars", "diamonds", "sign", "swirl", "eye"], "flame": ["boil", "tongues", "rays", "flare", "cracks", "swirl"], "liquid": ["crown", "ripples", "drops", "swirl", "ripples"], "smoke": ["puffs", "eye", "jaws", "swirl", "claws"], "void": ["implode", "eye", "jaws", "hole", "claws", "web"], "light": ["rays", "pillar", "glyph", "diamonds", "stars", "petals", "flare"],
	"wind": ["cuts", "swirl", "waves", "crescents", "petals"], "crystal": ["crystals", "diamonds", "shell", "shatter", "crystals"], "earth": ["cracks", "crystals", "shatter", "rings", "cracks"], "vine": ["petals", "vines", "web", "petals", "jaws"], "runes": ["glyph", "clock", "shell", "diamonds", "stars", "glyph"], "links": ["chains", "cuts", "shell", "clock", "shatter"], "bolt": ["forks", "forks", "web", "flare", "shell"]}
const FLYERS := {"any": ["comet", "orb", "blades", "lance", "star", "wave", "chevrons", "sign"], "flame": ["comet", "meteor", "serpent", "wisp", "meteor"], "liquid": ["bubble", "serpent", "drop", "drop"], "smoke": ["wisp", "skull", "swarm", "serpent"], "void": ["hole", "orb", "swarm", "wisp"], "light": ["star", "orb", "lance", "helix", "wheel"], "wind": ["wave", "blades", "whirl", "swarm"], "crystal": ["shards", "lance", "shards", "wheel"], "earth": ["rock", "shards", "rock"], "vine": ["leaves", "serpent", "seed", "leaves"], "runes": ["glyph", "wheel", "atom", "helix"], "links": ["saw", "blades", "chain", "saw"], "bolt": ["ball", "atom", "ball", "lance"]}
const TAILS := {"any": ["ribbon", "twin", "dots", "streaks", "echo"], "flame": ["ribbon", "streaks", "none", "helix"], "liquid": ["ribbon", "bubbles", "none", "beads"], "smoke": ["none", "none", "twin"], "void": ["ribbon", "helix", "dots", "none"], "light": ["ribbon", "helix", "stars", "echo", "twin"], "wind": ["twin", "streaks", "curls", "curls"], "crystal": ["frost", "dots", "stars", "frost"], "earth": ["stones", "dots", "stones"], "vine": ["vine", "vine", "beads"], "runes": ["marks", "helix", "dots", "marks"], "links": ["streaks", "beads", "twin"], "bolt": ["zig", "zig", "twin"]}
const CUTS := {"any": ["moon", "twomoons", "claws", "dashes", "fan"], "flame": ["burning", "moon", "burning"], "liquid": ["moon", "drip", "drip"], "smoke": ["claws", "burning", "twomoons"], "void": ["claws", "moon", "thorns"], "light": ["moon", "twomoons", "fan", "stars"], "wind": ["dashes", "twomoons", "claws"], "crystal": ["thorns", "stars", "thorns"], "earth": ["heavy", "thorns", "heavy"], "vine": ["petals", "thorns", "petals"], "runes": ["stars", "fan", "marks"], "links": ["heavy", "fan", "twomoons"], "bolt": ["zig", "zig", "claws"]}
const TIES := {"any": ["beam", "threads", "beads"], "flame": ["beam", "threads"], "liquid": ["hose", "beads", "hose"], "smoke": ["threads", "hose"], "void": ["threads", "beam", "hose"], "light": ["beam", "helix", "beads"], "wind": ["helix", "threads"], "crystal": ["spikes", "beam"], "earth": ["spikes", "beads"], "vine": ["vine"], "runes": ["marks", "helix", "beam"], "links": ["chain"], "bolt": ["zig"]}
const FLOORS := {"any": ["glow", "ring"], "flame": ["embers", "cracks", "embers"], "liquid": ["pool"], "smoke": ["mist", "ring"], "void": ["hole", "web", "hole"], "light": ["glyph", "motes", "ring"], "wind": ["curls"], "crystal": ["frost", "spikes", "frost"], "earth": ["cracks", "stones", "spikes"], "vine": ["roots", "flowers", "flowers"], "runes": ["glyph", "marks", "glyph"], "links": ["web", "spikes"], "bolt": ["sparks", "web", "sparks"]}
const CALLS := ["gather", "ring", "spin", "ticks", "rise", "cross", "glyph", "petals", "none"]
static var _soft: ImageTexture; static var _light: CanvasItemMaterial
var C: PackedColorArray; var C2: PackedColorArray; var kind := "light"; var own := {}; var acts: Array = []; var bits: Array = []; var time := 0.0; var cv: RID; var ink: RID; var lit_: RID; var low: RID; var low_lit: RID; var faint := 1.0; var sign_: Texture2D; var k0 := 0.0; var beat := 0.0; var nodes: Array = []; var sides := 5; var many := 5; var hand := 1.0
## light colours out of the colours of the skill: the darkest stays dark, the middle is full of colour, the top is white
static func hot(ramp: Array, dull := false) -> PackedColorArray:
	var c := Color(ramp[3]); var h := c.h; var s := clampf(c.s * 1.15 + 0.08, 0.16 if dull else 0.34, 0.8); if Color(ramp[2]).s < 0.12 and c.s < 0.15: s = 0.22; h = 0.62
	var warm := h < 0.17 or h > 0.93; var up := 0.012 if h < 0.035 or h > 0.93 else 0.045 if warm else -0.03
	if dull: return PackedColorArray([Color.from_hsv(h, s, 0.2), Color.from_hsv(h, s, 0.4), Color.from_hsv(h, s, 0.64), Color.from_hsv(h, s * 0.8, 0.82), Color.from_hsv(h, s * 0.45, 0.95), Color(1, 1, 1)])
	return PackedColorArray([Color.from_hsv(fposmod(h - up, 1), minf(1, s * 1.15), 0.26), Color.from_hsv(fposmod(h - up * 0.7, 1), minf(1, s * 1.15), 0.58), Color.from_hsv(h, minf(1, s * 1.05), 0.95), Color.from_hsv(fposmod(h + up * 0.5, 1), s * 0.72, 1), Color.from_hsv(fposmod(h + up, 1), s * 0.36, 1), Color(1, 1, 1)])
func setup(m: Dictionary, name_: String, below: Node2D, faint_: float) -> void:
	kind = m.kind; faint = faint_; sign_ = m.get("sign"); var dull: bool = kind in ["earth", "smoke", "links"]; C = hot(m.ramp, dull); C2 = hot(m.get("ramp_2", m.ramp), dull); k0 = float(hash(name_) % 1000) + 0.5; choose(m, name_)
	if _soft == null:
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64: for x in 64: var d := minf(Vector2(x - 31.5, y - 31.5).length() / 31.5, 1); im.set_pixel(x, y, Color(1, 1, 1, pow(1 - d, 2.2)))
		_soft = ImageTexture.create_from_image(im); _light = CanvasItemMaterial.new(); _light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in 4:
		var n := Node2D.new(); (below if i < 2 else self).add_child(n); nodes.append(n); if i % 2: n.material = _light; n.texture_filter = TEXTURE_FILTER_LINEAR
	low = nodes[0].get_canvas_item(); low_lit = nodes[1].get_canvas_item(); ink = nodes[2].get_canvas_item(); lit_ = nodes[3].get_canvas_item()
## each skill draws its own set. The same name always gives the same set.
func choose(m: Dictionary, name_: String) -> void:
	var r := RandomNumberGenerator.new(); r.seed = hash("drawn " + name_); sides = r.randi_range(3, 8); many = r.randi_range(3, 8); hand = 1.0 if r.randf() < 0.5 else -1.0
	for q in [["hit", HITS], ["hit_2", HITS], ["flyer", FLYERS], ["small", FLYERS], ["tail", TAILS], ["cut", CUTS], ["tie", TIES], ["floor", FLOORS]]:
		var l: Array = q[1].get(kind, []) + q[1].get(kind, []) + q[1].any; own[q[0]] = l[r.randi() % l.size()]
		while q[0] == "hit_2" and own.hit_2 == own.hit: own.hit_2 = l[r.randi() % l.size()]
	own.call = CALLS[r.randi() % CALLS.size()]; own.merge(m.get("drawn", {}), true)
# ------------------------------------------------------------------ the pencils
## how many arms something that turns has. Never four: that could look like a hooked cross
func arms() -> int: return [3, 5, 6][many % 3]
func h(k: float, i: float) -> float: return fposmod(sin(k * 127.1 + i * 311.7 + k0) * 43758.5453, 1.0)
func at(a: float, r: float) -> Vector2: return Vector2(cos(a), sin(a)) * r
func out(u: float) -> float: return 1 - pow(1 - clampf(u, 0, 1), 3)
func cool(u: float, top := 5.0) -> Color: return C[clampi(int(top - u * 4.6 + 0.5), 0, 5)]
func dot(p: Vector2, c: Color, s := 1.0) -> void: RenderingServer.canvas_item_add_rect(cv, Rect2((p - Vector2(s, s) * 0.5).round(), Vector2(s, s)), c)
func line(a: Vector2, b: Vector2, c: Color, w := 1.0) -> void: RenderingServer.canvas_item_add_line(cv, a.floor() + Vector2(0.5, 0.5), b.floor() + Vector2(0.5, 0.5), c, w)
func path(p: PackedVector2Array, c: Color, w := 1.0) -> void: for i in p.size() - 1: line(p[i], p[i + 1], c, w)
func disc(p: Vector2, r: float, c: Color) -> void: if r > 0.6: RenderingServer.canvas_item_add_circle(cv, p, r, c)
func poly(p: PackedVector2Array, c: Color) -> void:
	for i in range(1, p.size() - 1): RenderingServer.canvas_item_add_primitive(cv, PackedVector2Array([p[0], p[i], p[i + 1]]), PackedColorArray([c, c, c]), PackedVector2Array(), RID())
func glow(p: Vector2, r: float, much: float, c := Color.TRANSPARENT) -> void:
	if c.a == 0: c = C[2]
	RenderingServer.canvas_item_add_texture_rect(low_lit if cv == low else lit_, Rect2(p - Vector2(r, r), Vector2(r, r) * 2), _soft.get_rid(), false, Color(c.r, c.g, c.b, clampf(much * faint, 0, 1)))
## part of a ring; `broken` 0…1: how much of it has already gone
func ring(p: Vector2, r: float, a0: float, a1: float, c: Color, w := 1.0, broken := 0.0, k := 0.0, flat := 1.0) -> void:
	if r < 1: return
	var n := clampi(int(absf(a1 - a0) * r / 3.5), 3, 90); var q := p + at(a0, r) * Vector2(1, flat)
	for i in n:
		var a := lerpf(a0, a1, (i + 1) / float(n)); var e := p + at(a, r) * Vector2(1, flat); if h(k, i / 2) >= broken: line(q, e, c, w)
		q = e
## a blade of light from a to b: thickest near the front, a coloured rim and a white heart
func lens(a: Vector2, b: Vector2, w: float, c: Color, heart: Color, front := 0.6) -> void:
	var s := (b - a).normalized().orthogonal(); var m := a.lerp(b, front); var n := a.lerp(b, front * 0.45)
	if w < 0.8: line(a, b, c); return
	poly(PackedVector2Array([a, n + s * w * 0.62, m + s * w, b, m - s * w, n - s * w * 0.62]), c)
	if w > 1.6: poly(PackedVector2Array([a.lerp(b, 0.12), m + s * w * 0.5, b.lerp(a, 0.06), m - s * w * 0.5]), heart)
	else: line(a.lerp(b, 0.15), b, heart)
func jag(a: Vector2, b: Vector2, wild: float, k: float) -> PackedVector2Array:
	var n := clampi(int(a.distance_to(b) / 7), 2, 26); var s := (b - a).normalized().orthogonal(); var o := PackedVector2Array(); var drift := 0.0
	for i in n + 1: drift = lerpf(drift, (h(k, i) - 0.5) * 2, 0.75); o.append(a.lerp(b, i / float(n)) + s * drift * wild * sin(PI * i / n) if i and i < n else a.lerp(b, i / float(n)))
	return o
func fork(a: Vector2, b: Vector2, wild: float, k: float, u := 0.0, arms := 2) -> void:
	var p := jag(a, b, wild, k); if u < 0.55: path(p, C[2 if u < 0.3 else 1], 3.0)
	path(p, C[5] if u < 0.5 else C[4] if u < 0.75 else C[2])
	for i in arms: var j := 1 + int(h(k, 50 + i) * (p.size() - 2)); var d := (b - a).normalized().rotated((h(k, 60 + i) - 0.5) * 2.4); path(jag(p[j], p[j] + d * a.distance_to(b) * (0.18 + 0.25 * h(k, 70 + i)), wild * 0.6, k + i + 3), C[4] if u < 0.4 else C[2])
	for i in range(0, p.size(), 4): glow(p[i], 20, 0.28 * (1 - u))
## a crystal: lit side, dark side, white ridge
func crystal(p: Vector2, a: float, l: float, w: float, u := 0.0) -> void:
	if l < 2: return
	var x := at(a, l); var y := at(a + PI / 2, w); poly(PackedVector2Array([p - y * 0.6, p + x * 0.72 - y, p + x, p]), C[2 if u < 0.6 else 1]); poly(PackedVector2Array([p, p + x, p + x * 0.72 + y, p + y * 0.6]), C[1 if u < 0.6 else 0]); line(p, p + x, C[5] if u < 0.45 else C[4]); line(p + x * 0.72 - y, p + x, C[4 if u < 0.6 else 3])
func leaf(p: Vector2, a: float, l: float, c := 3, two := false) -> void:
	if l < 1.5: return
	var K := C2 if two else C; var x := at(a, l); var y := at(a + PI / 2, l * 0.3); poly(PackedVector2Array([p, p + x * 0.4 - y, p + x]), K[c]); poly(PackedVector2Array([p, p + x, p + x * 0.4 + y]), K[maxi(c - 1, 0)]); if l > 5: line(p, p + x * 0.85, K[mini(c + 1, 5)])
func ngon(p: Vector2, n: int, r: float, a: float, c: Color, jump := 1, w := 1.0) -> void: for i in n: line(p + at(a + i * TWO / n, r), p + at(a + (i + jump) * TWO / n, r), c, w)
func glyph(p: Vector2, r: float, a: float, u: float, c: Color, dim: Color) -> void:
	var g := clampf(u * 5, 0, 1); var b := clampf((u - 0.65) / 0.35, 0, 1); ring(p, r * out(g), a, a + TWO, c, 1, b, 1); ring(p, r * 0.8 * out(g), -a, -a + TWO, dim, 1, b, 2); if g > 0.4: ngon(p, sides, r * 0.78, -a * 1.4, c if b < 0.4 else dim, 2 if sides > 4 else 1)
	for i in many * 2: var q := a + i * PI / many; if h(3, i) >= b: var t := p + at(q, r * 0.9); dot(t, c, 1 + i % 2); if i % 3 == 0: line(p + at(q, r), p + at(q, r * 1.13), dim)
func rune(p: Vector2, k: float, c: Color, s := 1.0) -> void: for i in 3: var a := Vector2(int(h(k, i) * 3) - 1, i - 1) * 2.0 * s; line(p + a, p + Vector2(int(h(k, i + 5) * 3) - 1, i - (1 if i == 2 else 0)) * 2.0 * s, c); line(p - Vector2(0, 2 * s), p + Vector2(0, 2 * s), c)
func curl(p: Vector2, a: float, r: float, turn_: float, c: Color, w := 1.0, from := 0.0, to := 1.0) -> void:
	var q := PackedVector2Array(); for i in 13: var v := lerpf(from, to, i / 12.0); q.append(p + at(a + v * turn_, r * v))
	path(q, c, w)
func star(p: Vector2, r: float, c: Color) -> void: line(p - Vector2(r, 0), p + Vector2(r, 0), c); line(p - Vector2(0, r), p + Vector2(0, r), c); dot(p, C[5], 1 if r < 3 else 3)
# ------------------------------------------------------------------ what happens where it hits
func strike(p: Vector2, a: float, r: float, second := false) -> void:
	var s: String = own.hit_2 if second else own.hit; add("hit", s, p, a, r, {"flare": 0.32, "cut": 0.34, "spray": 0.3, "glyph": 0.75, "crystals": 0.7, "vines": 0.8, "cracks": 0.95, "petals": 0.7, "clock": 0.7, "puffs": 0.5, "chains": 0.6, "stars": 0.65, "boil": 0.5, "hole": 0.6, "web": 0.55}.get(s, 0.48))
func add(w: String, s: String, p: Vector2, a: float, r: float, T: float, more := {}) -> void: if acts.size() < 70: acts.append({"w": w, "s": s, "p": p, "a": a, "r": r, "T": T, "t": 0.0, "k": randf() * 99, "began": false}.merged(more))
func _hit(s: String, p: Vector2, a: float, r: float, u: float, k: float, t: float) -> void:
	var o := out(u); var v := 1 - u; var c := cool(u); if u < 0.5: glow(p, r * 2.6, 0.42 * (1 - u * 2)); glow(p, r * 0.8, 0.32 * (1 - u * 2), C[3])
	match s:
		"flare": var l := r * 1.7 * (1 - u * u); for i in 4: var b := a + i * PI / 2; lens(p, p + at(b, l * (1.0 if i % 2 == 0 else 0.6)), 3.2 * v, c, C[5], 0.12); line(p, p + at(b + PI / 4, l * 0.45), cool(u, 4))
		"rings": for i in 3: var g := clampf(u * 1.5 - i * 0.2, 0, 1); if g > 0 and g < 1: ring(p, r * 1.5 * out(g) * (1 - i * 0.22), a + i, a + i + TWO, cool(g), 2 if g < 0.35 else 1, g * g, k + i)
		"cut":
			var x := at(a + 0.8 * hand, r * 2.1); var y := x.normalized().orthogonal() * r * 0.35 * out((u - 0.25) / 0.75); if u < 0.4: lens(p - x * out(u * 5), p + x * out(u * 5), 4.5 * (1 - u * 2.2), C[3], C[5], 0.5)
			else: for i in [-1, 1]: line(p + y * i - x * v, p + y * i + x * v * 0.8, c)
		"cuts": for i in 3 + int(many % 3): var g := (u - i * 0.13) / 0.42; if g > 0 and g < 1: var x := at(a + (h(k, i) - 0.5) * 2.6 + PI * (i % 2), r * 1.6); var q := p + Vector2(h(k, i + 9) - 0.5, h(k, i + 19) - 0.5) * r * 0.7; lens(q - x * (1 - g * g), q + x * out(g * 3), 3.4 * (1 - g), cool(g), C[5])
		"spray": for i in 15: var b := a + (h(k, i) - 0.5) * 1.5; var l := r * (0.8 + 2.0 * h(k, i + 20)); var q := out(u * 1.2) * l; line(p + at(b, q), p + at(b, maxf(q - l * 0.4 * v, 0)), cool(u + h(k, i + 40) * 0.3), 2 if u < 0.25 and i % 3 == 0 else 1)
		"implode":
			if u < 0.42: var g := u / 0.42; for i in 16: var b := h(k, i) * TWO; var q := r * 2 * (1 - g) * (0.5 + h(k, i + 9)); line(p + at(b, q), p + at(b, q + 9 * g), cool(0.5 - g * 0.4))
			else: var g := (u - 0.42) / 0.58; ring(p, r * 1.7 * out(g), 0, TWO, cool(g), 3 if g < 0.25 else 1, g * g, k); disc(p, r * 0.75 * (1 - g * 2.5), C[5]); glow(p, r * 2.5, 0.7 * (1 - g))
		"rays": for i in many + 7: var b := i * TWO / (many + 7) + u * 0.5 * hand; var l := r * (1.0 + h(k, i)) * out(u * 2.5); var n := l * u * u * 0.9; poly(PackedVector2Array([p + at(b, n), p + at(b - 0.07 * v, l), p + at(b + 0.07 * v, l)]), cool(u, 5 if i % 2 else 3))
		"stars":
			var last := p
			for i in many + 3:
				var q := p + at(i * 2.4 + k, r * (0.5 + h(k, i)) * o); if u < 0.7 and i: line(last, q, C[1] if u > 0.35 else C[2])
				star(q, 4 * sin(PI * clampf(u * 1.4 - h(k, i) * 0.3, 0, 1)), cool(u)); last = q
		"diamonds": for i in 4: var g := clampf(u * 1.5 - i * 0.12, 0, 1); var q := p + at(a + i * PI / 2, r * 0.9 * out(g)); var l := r * 0.42 * sin(PI * minf(g * 1.1, 1)); if l > 1: _diamond(q, l, C[2], g); ngon(q, 4, l, 0, C[5])
		"sign": 
			var l := r * (0.7 + o * 0.7); if sign_: RenderingServer.canvas_item_add_texture_rect(cv, Rect2(p - Vector2(l, l), Vector2(l, l) * 2), sign_.get_rid(), false, Color(3, 3, 3, 1) if u < 0.2 else Color(1.3, 1.3, 1.3, v))
			ring(p, l * 1.25, 0, TWO, c, 1, u, k); ring(p, l * 1.4, 0, TWO, cool(u, 3), 1, 0.4 + u * 0.6, k + 1)
		"swirl": for i in arms(): curl(p, i * TWO / arms() + u * 3 * hand, r * 1.6 * o, 2.6 * hand, cool(u, 5 if i % 2 else 4), 2 if u < 0.4 else 1, u * 0.8, 1); 
		"eye":
			var g := sin(PI * minf(u * 1.15, 1)); var x := at(a + PI / 2, r * 1.3); var y := at(a, r * 0.75 * g)
			for q in [-1, 1]:
				var z := PackedVector2Array(); for i in 11: var b := i / 10.0; z.append(p - x + x * 2 * b + y * q * sin(PI * b))
				path(z, c, 2 if u < 0.5 else 1)
			disc(p, r * 0.42 * g, C[2]); disc(p, r * 0.27 * g, C[0]); line(p - y * 0.42, p + y * 0.42, C[5], 2)
		"boil": 
			for pass_ in 3: for i in 11: var g := clampf(u * 1.35 - h(k, i) * 0.3, 0, 1); var b := h(k, i + 9) * TWO; var q := p + at(b, r * 1.1 * out(g) * h(k, i + 3)); disc(q + Vector2(0, pass_ * -1), r * 0.55 * sin(PI * pow(g, 0.55)) * (0.6 + 0.5 * h(k, i + 5)) * [1.0, 0.72, 0.42][pass_], [C[1], C[3], C[5]][pass_] if u < 0.55 else [C[0], C[1], C[2]][pass_])
		"tongues": for i in many + 5: var b := a + (h(k, i) - 0.5) * 3.4; var l := r * (0.8 + h(k, i + 4)) * sin(PI * pow(u, 0.6)); var q := p + at(b, r * 0.5 * o); lens(q, q + at(b + sin(t * 18 + i) * 0.25, l), l * 0.24, C[1] if i % 3 == 0 else C[2], C[4] if u < 0.6 else C[3], 0.3)
		"crown": 
			var q := r * 1.1 * o; for i in 18: var b := i * TWO / 18; var l := r * 0.45 * (0.5 + h(k, i)) * sin(PI * u); if i % 2: disc(p + at(b, q + l), 2.6 * v + 0.4, C[2]); dot(p + at(b, q + l) - Vector2(1, 1), C[5]); line(p + at(b, q), p + at(b, q + l), C[3], 2)
			ring(p, q, 0, TWO, C[3], 3 * v + 0.6, u * u, k); ring(p, q - 2, 0, TWO, C[5], 1, 0.35 + u * 0.6, k + 2); ring(p, q * 0.55, 0, TWO, C[1], 1, u, k)
		"ripples": for i in 4: var g := clampf(u * 1.4 - i * 0.13, 0, 1); if g > 0 and g < 1: ring(p, r * 1.7 * g, 0, TWO, C[4] if i % 2 else C[2], 1 if g > 0.3 else 2, g * 0.7, k + i)
		"drops": for i in 9: var b := h(k, i) * TWO; var q := p + at(b, r * 1.6 * o * (0.4 + h(k, i + 5))) - Vector2(0, sin(PI * u) * r * 0.5); var z := (3.6 * h(k, i + 7) + 1.6) * v; disc(q, z + 1, C[1]); disc(q, z, C[2]); dot(q - Vector2(1, 1), C[5], 2 if z > 2 else 1)
		"puffs": for pass_ in 2: for i in 9: var b := h(k, i) * TWO; var q := p + at(b, r * 1.2 * o * (0.35 + 0.65 * h(k, i + 5))); var z := r * 0.42 * (0.5 + h(k, i + 8)) * sin(PI * pow(u, 0.4)); disc(q - Vector2(1, 2) * pass_, z * (1 - 0.28 * pass_), C[1 + pass_] if u < 0.6 else C[pass_])
		"jaws":
			var g := 1 - pow(1 - clampf(u * 2.6, 0, 1), 4) if u < 0.6 else 1.0; var x := at(a + PI / 2, r * 1.1); var y := at(a, r * (0.62 + 1.1 * (1 - g))); for q in [-1, 1]: for i in 6: var b: Vector2 = p - x + x * 2 * ((i + 0.5) / 6) + y * q; var l: float = r * (0.75 if i in [1, 4] else 0.5) * (1 if u < 0.6 else (1 - u) / 0.4); poly(PackedVector2Array([b - x * 0.15 + at(a, r * 0.1 * q), b + x * 0.15 + at(a, r * 0.1 * q), b - at(a, l * q)]), C[4] if u < 0.45 else C[2]); line(b - x * 0.1, b - at(a, l * q), C[5])
		"claws":
			for i in 3 + many % 2:
				var g := (u - i * 0.07) / 0.6; if g <= 0 or g >= 1: continue
				var s_ := at(a + PI / 2, (i - 1.0) * r * 0.42); var x := at(a + 0.5 * hand, r * 1.3); var q := PackedVector2Array()
				for j in 9: var b := j / 8.0; if b >= g * g and b <= out(g * 3): q.append(p + s_ + x * (b * 2 - 1) + at(a + PI / 2, sin(PI * b) * r * 0.3))
				path(q, C[2], 4 * (1 - g) + 1); path(q, C[5] if g < 0.6 else C[3])
		"hole": 
			var q := r * 0.8 * sin(PI * pow(u, 0.5)); for i in 26: var b := h(k, i) * TWO + t * 7 * hand; var l := q + r * 1.1 * fposmod(h(k, i + 9) - u * 1.6, 1.0) + 1; ring(p, l, b, b + 0.55, C[3 if i % 3 else 5]); 
			disc(p, q + 2, C[3]); disc(p, q + 1, C[5]); disc(p, q, Color(0.01, 0.0, 0.03))
		"web": var n := sides + 3; for i in n: var b := i * TWO / n + k; line(p + at(b, r * 1.4 * o * u * u), p + at(b, r * 1.4 * o), c); for j in 3: if h(k, i * 3 + j) > u * u: line(p + at(b, r * 0.45 * (j + 1) * o), p + at(b + TWO / n, r * 0.45 * (j + 1) * o), cool(u + j * 0.12, 4))
		"pillar": var q := r * 0.95 * (1 - pow(u, 2.5)); disc(p, q, C[2]); disc(p, q * 0.8, C[4]); disc(p, q * 0.6, C[5]); ring(p, r * (1 + 0.8 * o), 0, TWO, c, 1, u, k); for i in 4: var b := i * PI / 2 + PI / 4; line(p + at(b, q), p + at(b, q + r * v), C[4])
		"glyph": glyph(p, r * 1.35, t * 1.6 * hand + k, u, cool(maxf(0, u - 0.35), 5), C[2]); if u < 0.25: disc(p, r * 0.5 * (1 - u * 4), C[5])
		"clock":
			var q := r * 1.3; ring(p, q, 0, TWO, c, 1, maxf(0, u * 2 - 1), k); for i in 12: if h(k, i) > u * 1.6 - 0.8: line(p + at(i * TWO / 12, q * 0.82), p + at(i * TWO / 12, q * 0.95), C[4] if i % 3 == 0 else C[2])
			var b := k + out(u * 1.5) * 9 * hand; lens(p, p + at(b, q * 0.8), 1.8, C[3], C[5]); lens(p, p + at(b * 0.35, q * 0.5), 2.2, C[3], C[5]); dot(p, C[5], 3)
		"shell": var z := r * 0.38; for y in range(-3, 4): for x in range(-3, 4): var q := Vector2((x + (0.5 if y % 2 else 0.0)) * z * 1.75, y * z * 1.5); var l := q.length() / (r * 1.5); if l < 1: var g := u * 1.7 - l * 0.6; if g > 0 and g < 1: ngon(p + q, 6, z * 0.95, PI / 6, cool(g), 1); if g < 0.25: disc(p + q, z * 0.7, C[2])
		"crystals": for i in many + 6: var b: float = h(k, i) * TWO; var g := clampf(u * 7 - h(k, i + 4) * 0.8, 0, 1); var l: float = r * (0.6 + 0.9 * h(k, i + 8)) * out(g) * (1 if u < 0.72 else (1 - u) / 0.28); crystal(p + at(b, r * 0.25), b, l, 1.5 + l * 0.13, u)
		"shatter": for i in 12: var b := h(k, i) * TWO; var q := p + at(b, r * 1.8 * o * (0.3 + 0.7 * h(k, i + 3))); var z := (2.5 + 5 * h(k, i + 6)) * v; var w := t * 9 * (h(k, i + 8) - 0.5) + i; poly(PackedVector2Array([q + at(w, z), q + at(w + 2.3, z * 0.8), q + at(w + 4.1, z)]), C[2 + i % 2]); line(q + at(w, z), q + at(w + 2.3, z * 0.8), C[5])
		"cracks":
			for i in many + 2:
				var b := i * TWO / (many + 2) + h(k, i) * 0.7; var q := jag(p, p + at(b, r * (1.0 + 0.9 * h(k, i + 6)) * out(u * 5)), r * 0.22, k + i); if u < 0.4: path(q, C[2], 3)
				path(q, cool(u * 1.15), 1)
				if u < 0.7: var m := q[q.size() / 2]; path(jag(m, m + at(b + 0.8 * (1 if i % 2 else -1), r * 0.5 * out(u * 4)), 3, k + i + 20), cool(u * 1.3, 4))
		"petals":
			for j in 2: for i in sides + 2: var b := (i + j * 0.5) * TWO / (sides + 2) + o * 1.4 * hand; leaf(p + at(b, r * (0.12 + 0.75 * o * (0.6 if j else 1.0))), b + 0.5 * hand * o, r * (0.75 if j == 0 else 0.5) * sin(PI * pow(u, 0.55)), 4 if j else 3, j == 1)
			disc(p, r * 0.2 * v, C[5])
		"vines": for i in arms(): var b := i * TWO / arms() + k; var g := out(u * 2.2); var f := maxf(0, u * 2 - 1); curl(p, b, r * 1.7, 2.9 * hand, C[1], 3, f, g); curl(p, b, r * 1.7, 2.9 * hand, C[3], 1, f, g); for j in 4: var z := (j + 1) / 5.0; if z < g and z > f: leaf(p + at(b + z * 2.9 * hand, r * 1.7 * z), b + z * 2.9 * hand + (1.2 if j % 2 else -1.2), 6.5 * minf(1, (g - z) * 5), 3 + j % 2, j == 2)
		"waves": for i in 5: var g := clampf(u * 1.7 - i * 0.14, 0, 1); if g > 0 and g < 1: ring(p, r * 2.1 * g, a - 0.75, a + 0.75, cool(g), 2 if g < 0.4 else 1, g * 0.5, k + i)
		"crescents": for i in 3: var g := clampf(u * 1.5 - i * 0.18, 0, 1); if g > 0 and g < 1: moon(p + at(a + (i - 1) * 0.9, r * 0.7 * out(g)), r * 0.8, a + (i - 1) * 0.9 - 1.1, a + (i - 1) * 0.9 + 1.1, 5 * (1 - g), g)
		"chains": for i in 14: var b := i * TWO / 14 + u * 2 * hand; var q := p + at(b, r * (1.7 - 0.75 * out(u * 2))); if u < 0.7 or h(k, i) > (u - 0.7) * 3: _link(q, b + PI / 2, i % 2 == 0, 5, u)
		"forks":
			var n := int(t * 22); for i in many + 1: var b := h(k + n, i) * TWO; fork(p, p + at(b, r * (0.9 + 1.0 * h(k + n, i + 9)) * minf(1, u * 6 + 0.3)), r * 0.22, k + i + n * 3, u, 1); 
			disc(p, r * 0.35 * v, C[5])
func _diamond(q: Vector2, l: float, c: Color, g: float) -> void: poly(PackedVector2Array([q + Vector2(-l, 0), q + Vector2(0, l), q + Vector2(l, 0), q + Vector2(0, lerpf(-l, l * 0.7, clampf(g * 1.6 - 0.4, 0, 1)))]), C[5] if g < 0.4 else c)
func _link(q: Vector2, a: float, open_: bool, l: float, u := 0.0) -> void:
	if open_: var x := at(a, l * 0.75); var y := at(a + PI / 2, l * 0.42); for s in [-1, 1]: line(q - x + y * s * 0.6, q + y * s, C[3], 1); line(q + y * s, q + x + y * s * 0.6, C[5] if u < 0.6 and s < 0 else C[2], 1)
	else: line(q - at(a, l * 0.8), q + at(a, l * 0.8), C[4] if u < 0.6 else C[2], 2)
# ------------------------------------------------------------------ the sweep of a blow
## a crescent: thin at both ends, white at the outer edge, cooling inwards
func moon(p: Vector2, r: float, a0: float, a1: float, w: float, age: float, edge := "") -> void:
	var n := clampi(int(absf(a1 - a0) * r / 5), 3, 34); if w < 0.7 or absf(a1 - a0) < 0.03: return
	for i in n:
		var v0 := i / float(n); var v1 := (i + 1) / float(n); var w0 := w * pow(sin(PI * pow(v0, 1.9)), 0.7) if v0 > 0 else 0.0; var w1 := w * pow(maxf(0, sin(PI * pow(v1, 1.9))), 0.7) if v1 < 1 else 0.0; var x := at(lerpf(a0, a1, v0), 1); var y := at(lerpf(a0, a1, v1), 1); var r0 := r; var r1 := r
		if edge == "flame": r0 += w * 0.7 * h(floorf(time * 20), i) * v0; r1 += w * 0.7 * h(floorf(time * 20), i + 1) * v1
		if edge == "saw": r0 += r * 0.16 * h(7, i) * h(8, i) * v0 * 2; r1 += r * 0.16 * h(7, i + 1) * h(8, i + 1) * v1 * 2
		for b in 4:
			# bands from the rim inwards
			var q0 := b / 4.0; var q1 := (b + 1) / 4.0; var c := cool(age * 0.9 + (1 - v1) * 0.25 + [0.0, 0.3, 0.52, 0.74][b]); poly(PackedVector2Array([p + x * (r0 - w0 * q0), p + y * (r1 - w1 * q0), p + y * (r1 - w1 * q1), p + x * (r0 - w0 * q1)]), c)
func sweep(p: Vector2, a0: float, a1: float, r: float, who: Object, T := 0.42) -> void: add("cut", own.cut, p, a0, r, T, {"b": a1, "who": who})
func _cut(x: Dictionary) -> void:
	if is_instance_valid(x.who): x.p = x.who.position
	var p: Vector2 = x.p; var r: float = x.r; var a: float = x.a; var b: float = x.b; var t: float = x.t; var head := out(t / 0.085); var tail := clampf((t - 0.11) / (x.T - 0.13), 0, 1); tail *= tail * (3 - 2 * tail); var age: float = t / x.T; var z := lerpf(a, b, tail); var e := lerpf(a, b, head); var w := r * 0.3 * (1 - tail * 0.6); var k: float = x.k
	var tip := p + at(e, r); if t < 0.2: glow(tip, 52, 0.75 * (1 - t / 0.2)); 
	for i in 5: glow(p + at(lerpf(z, e, i / 4.0), r * 0.9), 26, 0.22 * (1 - age))
	match x.s:
		"moon": moon(p, r, z, e, w, age)
		"twomoons": moon(p, r, z, e, w * 0.8, age); moon(p, r * 0.7, lerpf(z, e, 0.12), lerpf(z, e, 0.93), w * 0.4, age + 0.15); moon(p, r * 1.13, lerpf(z, e, 0.3), e, 2, age)
		"claws": for i in 4: moon(p, r * (1.04 - i * 0.15), lerpf(z, e, 0.05 * i), lerpf(z, e, 1 - 0.05 * (i % 2)), w * 0.3, age + 0.04 * i)
		"dashes":
			for i in 9: var q := r * (0.55 + 0.055 * i); var s := h(k, i) * 0.5; ring(p, q, lerpf(z, e, s), lerpf(z, e, minf(1, s + 0.35 + 0.4 * h(k, i + 9))), cool(age + 0.3 * h(k, i + 20)), 2 if i == 7 else 1)
			moon(p, r, z, e, w * 0.35, age)
		"fan":
			for i in 9: var g := i / 8.0; if g <= head and g >= tail: var y := at(lerpf(a, b, g), 1); lens(p + y * r * 0.35, p + y * r * (1.0 + 0.1 * (i % 2)), 2.6 * (1 - age), cool(age + (1 - g) * 0.2), C[5], 0.75)
			ring(p, r, z, e, C[5] if age < 0.4 else C[3])
		"burning": moon(p, r, z, e, w * 1.15, age, "flame"); moon(p, r * 0.97, z, e, w * 0.3, age * 0.5)
		"drip": moon(p, r, z, e, w * 0.85, age); for i in 9: var g := (i + 0.5) / 9; if g < head: var q := p + at(lerpf(a, b, g), r + 16 * out(age * 1.3) * h(k, i)); disc(q, 2.8 * (1 - age) + 0.4, C[2]); dot(q - Vector2(1, 1), C[5])
		"thorns": moon(p, r * 0.92, z, e, w * 0.4, age); for i in 11: var g := (i + 0.5) / 11; if g < head and g > tail - 0.1: var y := lerpf(a, b, g); crystal(p + at(y, r * 0.86), y + 0.5 * signf(b - a), r * (0.18 + 0.26 * h(k, i)) * minf(1, (head - g) * 5) * (1 - age * 0.7), 2.4, age)
		"stars": moon(p, r, z, e, w * 0.5, age); for i in 7: var g := (i + 0.5) / 7; if g < head: star(p + at(lerpf(a, b, g), r * (1.05 + 0.15 * h(k, i))), 5 * sin(PI * clampf(age * 1.6 - g * 0.5, 0, 1)), cool(age))
		"heavy": moon(p, r, z, e, w * 1.5, age, "saw"); ring(p, r * 0.6, lerpf(z, e, 0.3), e, C[3])
		"petals": moon(p, r * 0.95, z, e, w * 0.45, age); for i in 12: var g := (i + 0.5) / 12; if g < head: var y := lerpf(a, b, g); leaf(p + at(y, r * (0.8 + 0.4 * out(age) * h(k, i))), y + PI / 2 * signf(b - a) + (h(k, i + 4) - 0.5) * 2 + age * 3, 9 * (1 - age * 0.9), 3 + i % 2, i % 4 == 0)
		"marks": ring(p, r, z, e, C[5] if age < 0.5 else C[3]); ring(p, r * 0.72, z, e, C[3]); for i in 7: var g := (i + 0.5) / 7; if g < head and g > tail: rune(p + at(lerpf(a, b, g), r * 0.86), k + i, C[5] if age < 0.4 else C[3])
		"zig": var n := int(t * 24); for j in 2: var last := p + at(z, r * (1 - j * 0.2)); for i in 11: var y := lerpf(z, e, (i + 1) / 11.0); var q := p + at(y, r * (1 - j * 0.2) + (h(k + n + j * 7, i) - 0.5) * 15); line(last, q, C[2], 3 if age < 0.4 else 1); line(last, q, C[5] if age < 0.6 else C[4]); last = q
	# a dotted trace stays where the edge went, and the point glints
	if tail > 0.02: ring(p, r, a, z, C[1], 1, 0.35 + 0.65 * age, k)
	if t > 0.05 and t < 0.24: star(tip, 11 * (1 - (t - 0.05) / 0.19), C[4])
# ------------------------------------------------------------------ what flies
func fly(s: String, p: Vector2, a: float, r: float, k: float, speed: float) -> void:
	cv = ink; var x := at(a, 1); var y := x.orthogonal(); var t := time + k; glow(p, r * 4.2, 0.34); glow(p, r * 1.8, 0.4, C[3])
	match s:
		"comet": lens(p - x * r * 2.6, p + x * r * 0.9, r * 0.8, C[2], C[4], 0.72); disc(p, r * 0.6, C[5]); for i in 3: var q := sin(t * 21 + i * 2) * r * 0.6; line(p - x * r * (1.2 + i * 0.7) + y * q, p - x * r * (2.3 + i) + y * q * 1.4, C[3])
		"orb": disc(p, r * 0.62, C[1]); disc(p, r * 0.42, C[3]); disc(p + Vector2(-1, -1), r * 0.24, C[5]); ring(p, r * 0.95, 0, TWO, C[4], 1, 0.15, floorf(t * 9)); for i in 2 + many % 3: var b := t * 6 * hand + i * TWO / (2 + many % 3); var q := p + at(b, r * 1.45); ring(p, r * 1.45, b - 0.9 * hand, b, C[2]); dot(q, C[5], 2)
		"blades":
			for i in arms(): var b := t * 17 * hand + i * TWO / arms(); moon(p + at(b, r * 0.25), r * 1.25, b, b + 1.5 * hand, r * 0.55, 0.1)
			disc(p, r * 0.25, C[5])
		"lance": lens(p - x * r * 2.5, p + x * r * 1.6, r * 0.42, C[2], C[5], 0.8); for i in [-1, 1]: line(p - x * r * 0.3, p - x * r * 1.4 + y * i * r * 0.75, C[4]); line(p - x * r, p - x * r * 2.1 + y * i * r * 0.6, C[2])
		"star":
			var q := PackedVector2Array(); for i in sides * 2 + 1: q.append(p + at(t * 5 * hand + i * PI / sides, r * (1.35 if i % 2 == 0 else 0.5)))
			path(q, C[4]); disc(p, r * 0.5, C[5])
		"wave": moon(p - x * r, r * 1.9, a - 1.0, a, r * 0.9, 0.0); moon(p - x * r, r * 1.9, a + 1.0, a, r * 0.9, 0.0); for i in 2: ring(p - x * r * (1.8 + i * 0.7), r * 1.6, a - 0.7, a + 0.7, C[2 - i])
		"chevrons": for i in 4: var g := fposmod(t * 3 + i * 0.25, 1.0); var q := p - x * r * 2.4 + x * r * 3.6 * g; var l := r * sin(PI * g); line(q + x * l * 0.6, q - y * l, cool(1 - g)); line(q + x * l * 0.6, q + y * l, cool(1 - g), 1); line(q + x * l * 0.6 + x, q - y * l + x, cool(1 - g))
		"sign":
			var l := r * 1.15 * (1 + 0.08 * sin(t * 12)); if sign_: RenderingServer.canvas_item_add_set_transform(cv, Transform2D(sin(t * 3) * 0.3, p)); RenderingServer.canvas_item_add_texture_rect(cv, Rect2(-l, -l, l * 2, l * 2), sign_.get_rid(), false, Color(1.4, 1.4, 1.4)); RenderingServer.canvas_item_add_set_transform(cv, Transform2D.IDENTITY)
			ring(p, r * 1.4, t * 4, t * 4 + 4.4, C[5]); ring(p, r * 1.7, -t * 3, -t * 3 + 2.6, C[3])
		"meteor":
			for i in 9: var g := i / 8.0; var q := p - x * r * 3.0 * g + y * sin(t * 13 + i * 1.7) * r * 0.5 * g; disc(q, r * (1 - g * 0.75), C[1]); 
			for i in 7: var g := i / 8.0; var q := p - x * r * 2.6 * g + y * sin(t * 13 + i * 1.7) * r * 0.5 * g; disc(q, r * 0.7 * (1 - g), C[3])
			disc(p, r * 0.5, C[5])
		"serpent":
			var last := p; for pass_ in 2: for i in 13: var g := i / 13.0; var q := p - x * r * 3.6 * g + y * sin(t * 12 - i * 0.7) * r * 0.75 * minf(1, g * 3); disc(q, r * 0.55 * (1 - g * 0.85) * (1.0 if pass_ == 0 else 0.5) + 0.3, C[1 if pass_ == 0 else 4]); if i > 0 and i % 3 == 0 and pass_: dot(q, C[5]); last = q
			for i in [-1, 1]: line(p, p + x * r * 0.9 + y * i * r * 0.4, C[5])
		"wisp":
			for pass_ in 3: for i in 8: var g := i / 8.0; disc(p - x * r * 2.4 * g + y * sin(t * 9 - g * 6) * r * 0.55 * g, r * (0.95 - g * 0.85) * [1.0, 0.7, 0.4][pass_], C[[1, 2, 4][pass_]])
			for i in [-1, 1]: dot(p + x * r * 0.25 + y * i * r * 0.32, C[0], 2)
		"swarm": for i in 9 + many: var b := t * (3 + 4 * h(k, i)) + i * 2; var q := p + Vector2(cos(b) * 1.3, sin(b * 1.31 + i)) * r * (0.5 + h(k, i + 9)); line(q, q - x * r * 0.7, C[2]); dot(q, C[5] if i % 3 else C[4], 2 if i % 4 == 0 else 1)
		"bubble":
			var n := PackedVector2Array(); for i in 17: n.append(p + at(i * TWO / 16, r * (1.05 + 0.1 * sin(t * 9 + i * PI / 4))))
			disc(p, r, Color(C[1], 0.45)); path(n, C[4]); ring(p, r * 0.72, 3.5, 4.6, C[5], 2); dot(p + Vector2(r, r) * 0.4, C[5])
		"drop":
			for pass_ in 2: for i in 7: var g := i / 7.0; disc(p - x * r * 1.9 * g, r * (0.85 - g * 0.8) * (1.0 if pass_ == 0 else 0.7), C[1 + pass_])
			disc(p + Vector2(-1, -1.5), r * 0.26, C[5]); for i in 2: dot(p - x * r * (2.3 + 0.7 * i) + y * sin(t * 20 + i) * 2, C[3], 2)
		"skull":
			disc(p, r * 0.95, C[2]); disc(p + x * r * 0.55, r * 0.55, C[2]); disc(p - x * 1, r * 0.75, C[4]); for i in [-1, 1]: disc(p + x * r * 0.25 + y * i * r * 0.4, r * 0.28, C[0]); dot(p + x * r * 0.25 + y * i * r * 0.4, C[5]); 
			for i in 3: line(p + x * r * 0.7 + y * (i - 1) * r * 0.3, p + x * r * 1.05 + y * (i - 1) * r * 0.3, C[0]); line(p - x * r + y * (i - 1) * r * 0.7, p - x * r * (2 + sin(t * 15 + i)) + y * (i - 1) * r * 0.5, C[2])
		"hole":
			for i in 12: var b := i * TWO / 12 + t * 8 * hand; ring(p, r * (1.05 + 0.6 * h(k, i)), b, b + 0.7, C[3 if i % 3 else 5])
			disc(p, r * 0.92, C[4]); disc(p, r * 0.78, Color(0.01, 0, 0.03))
		"helix":
			for j in 2: var last := p + x * r * 1.2; for i in 12: var g := i / 11.0; var q := p + x * r * (1.2 - 3.6 * g) + y * sin(t * 14 - g * 8 + j * PI) * r * 0.75 * minf(1, g * 4); line(last, q, cool(g * 0.8, 5 - j), 2 if g < 0.4 else 1); last = q
			disc(p + x * r, r * 0.32, C[5])
		"wheel": ring(p, r * 1.15, 0, TWO, C[5]); ring(p, r * 0.9, 0, TWO, C[2]); for i in sides: line(p, p + at(t * 8 * hand + i * TWO / sides, r * 1.5), C[4]); dot(p + at(t * 8 * hand + i * TWO / sides, r * 1.6), C[5], 2)
		"whirl": for i in 5: curl(p, t * 13 * hand + i * TWO / 5, r * 1.5, 2.2 * hand, C[5 if i % 2 else 3], 1, 0.15)
		"shards": for i in 3: crystal(p + y * (i - 1) * r * 0.55 - x * r * (0.9 if i != 1 else 0.4), a + (i - 1) * 0.16, r * (2.0 if i == 1 else 1.35), r * 0.3)
		"rock":
			var q := PackedVector2Array(); for i in 8: q.append(p + at(t * 6 * hand + i * TWO / 8, r * (0.8 + 0.35 * h(k, i))))
			poly(q, C[1]); for i in 8: line(q[i], q[(i + 1) % 8], C[4] if (q[i] - p).y < 0 else C[0]); poly(PackedVector2Array([p + (q[1] - p) * 0.6, p + (q[3] - p) * 0.55, p + (q[5] - p) * 0.4]), C[2])
		"leaves": for i in 5 + many % 3: var b := t * 9 * hand + i * TWO / (5 + many % 3); leaf(p + at(b, r * 0.65), b + 1.3 * hand, r * 1.15, 3 + i % 2, i == 1)
		"seed": lens(p - x * r * 0.9, p + x * r, r * 0.6, C[1], C[3], 0.6); for i in 5: var b := a + PI + (i - 2) * 0.35 + sin(t * 9) * 0.1; line(p - x * r * 0.7, p - x * r * 0.7 + at(b, r * 1.7), C[3]); star(p - x * r * 0.7 + at(b, r * 1.7), 2, C[4])
		"glyph": glyph(p, r * 1.4, t * 4 * hand, 0.4, C[5], C[2])
		"atom":
			for i in 3: var b := i * PI / 3 + t * 0.8; var o := PackedVector2Array(); for j in 13: var g := j * TWO / 12; o.append(p + (Vector2(cos(g) * 1.5, sin(g) * 0.45) * r).rotated(b)); if j == 12: path(o, C[2])
			for i in 3: dot(p + (Vector2(cos(t * 11 + i * 2) * 1.5, sin(t * 11 + i * 2) * 0.45) * r).rotated(i * PI / 3 + t * 0.8), C[5], 2)
			disc(p, r * 0.35, C[5])
		"saw":
			var q := PackedVector2Array(); for i in 21: q.append(p + at(t * 20 * hand + i * TWO / 20, r * (1.25 if i % 2 else 0.95)))
			disc(p, r * 0.95, C[1]); path(q, C[5]); ring(p, r * 0.5, 0, TWO, C[3]); ring(p, r * 1.5, t * 9, t * 9 + 2.0, C[2])
		"chain":
			for i in 6: _link(p - x * i * r * 0.62 + y * sin(t * 10 - i) * r * 0.3 * i / 5.0, a, i % 2 == 0, r * 0.55)
			disc(p + x * r * 0.4, r * 0.45, C[4])
		"ball": var n := int(t * 20); disc(p, r * 0.55, C[3]); disc(p, r * 0.38, C[5]); for i in 4: fork(p, p + at(h(n, i) * TWO, r * (1.1 + h(n, i + 5))), r * 0.35, n + i, 0.35, 0)
# ------------------------------------------------------------------ what it leaves behind it on its way
func tail(s: String, p: PackedVector2Array, r: float, k: float) -> void:
	var n := p.size(); if n < 3 or s == "none": return
	cv = ink
	for i in range(1, n, 3): glow(p[i], r * 1.7, 0.16 * i / n)
	for i in n - 1:
		var g := i / float(n - 1); var a := p[i]; var b := p[i + 1]; var d := b - a; if d.length() < 0.3 or d.length() > 90: continue
		var y := d.normalized().orthogonal(); var c := cool(1 - g); var big: bool = i % 3 == int(p[0].x + p[0].y) % 3
		match s:
			"ribbon": var w0 := r * 0.7 * g; var w1 := r * 0.7 * (i + 1) / (n - 1); poly(PackedVector2Array([a + y * w0, b + y * w1, b - y * w1, a - y * w0]), C[1] if g < 0.4 else C[2]); if g > 0.35: poly(PackedVector2Array([a + y * w0 * 0.4, b + y * w1 * 0.4, b - y * w1 * 0.4, a - y * w0 * 0.4]), C[4] if g < 0.75 else C[5])
			"twin": for j in [-1, 1]: line(a + y * j * r * 0.6 * g, b + y * j * r * 0.6 * (g + 1.0 / n), c)
			"dots": if i % 2: dot(a, c, 1 + int(g * 2))
			"streaks": for j in 3: if h(k + j, i) > 0.3: var o := y * (h(k, j) - 0.5) * r * 2 * g; line(a + o, b + o, cool(1 - g + j * 0.15))
			"echo": if i % 3 == 0: ring(a, r * (0.35 + 0.5 * g), 0, TWO, c, 1, 0.5 * (1 - g), k + i)
			"helix": for j in 2: line(a + y * sin(i * 0.9 + j * PI - time * 9) * r * 0.75, b + y * sin((i + 1) * 0.9 + j * PI - time * 9) * r * 0.75, cool(1 - g + 0.1 * j))
			"bubbles": if i % 2: ring(a + y * (h(k, i) - 0.5) * r * 1.5, 1.2 + 2.2 * h(k, i + 9), 0, TWO, C[3] if i % 4 else C[5])
			"beads": if i % 2: disc(a, 0.8 + r * 0.32 * g, C[2]); dot(a - Vector2(1, 1), C[5])
			"stars": if i % 3 == 0: star(a + y * (h(k, i) - 0.5) * r, 3.5 * absf(sin(time * 8 + i)) * (0.4 + g), c)
			"curls":
				if i % 4 == 0: curl(a, d.angle() + PI, r * 0.9 * (1.2 - g), 4 * (1 if i % 8 else -1), c)
				if g > 0.4: line(a, b, C[2])
			"frost": line(a, b, c); if i % 2: var l := r * 0.85 * minf(1, (1 - g) * 4); line(a, a + y.rotated(0.6) * l, C[4]); line(a, a - y.rotated(-0.6) * l, C[3]); dot(a + y.rotated(0.6) * l, C[5])
			"stones": if i % 2: var q := a + y * (h(k, i) - 0.5) * r * 1.6; var z := 1.5 + r * 0.3 * h(k, i + 6); disc(q, z, C[1]); dot(q - Vector2(1, 1), C[3], 2 if z > 2 else 1)
			"vine": line(a, b, C[1], 3); line(a, b, C[3]); if i % 3 == 0: leaf(a, y.angle() + (PI if i % 2 else 0.0) + 0.4, r * 0.95 * minf(1, (1 - g) * 5), 3 + i % 2, i % 9 == 0)
			"marks": if i % 4 == 0: rune(a + y * (h(k, i) - 0.5) * r * 0.8, k + i / 4, c)
			"zig":
				var m := floorf(time * 22); var q0 := a + y * (h(m, i) - 0.5) * r * 1.5; var q1 := b + y * (h(m, i + 1) - 0.5) * r * 1.5 * (0.2 if i == n - 2 else 1.0); if g > 0.4: line(q0, q1, C[2], 3)
				line(q0, q1, C[5] if g > 0.3 else C[3])
# ------------------------------------------------------------------ what joins two places
func tie(a: Vector2, b: Vector2, r: float, k := 0.0, u := 0.0) -> void:
	cv = ink; if u > 0: b = a.lerp(b, out(u * 5)); a = a.lerp(b, pow(clampf((u - 0.4) / 0.6, 0, 1), 1.6)) # it shoots out, and at its end it follows itself
	var L := a.distance_to(b); if L < 4: return
	var x := (b - a) / L; var y := x.orthogonal(); var n := clampi(int(L / 9), 2, 40); var t := time * 1.0; var thin := (1 - u); r = maxf(r, 2.0); for i in range(0, n + 1, 2): glow(a + x * L * i / n, r * 4.5, 0.2 * thin)
	match own.tie:
		"beam":
			var w := r * (0.9 + 0.15 * sin(t * 40)) * thin; line(a, b, C[1], w * 2 + 2); line(a, b, C[3], w * 1.4 + 1); line(a, b, C[5], maxf(1, w * 0.7)); for i in 5: var g := fposmod(t * 2.4 + i * 0.2 + h(k, i), 1.0); var o := y * (h(k, i + 5) - 0.5) * r * 3.2; line(a + x * L * g + o, a + x * minf(L, L * g + 13) + o, C[4])
			disc(a, w * 1.1, C[5]); disc(b, w * 1.3, C[4])
		"threads": for j in 3: var last := a; for i in n: var g := (i + 1) / float(n); var q := a + x * L * g + y * sin(g * L / 17 + t * (7 + j * 2) + j * 2.1) * r * 1.5 * sin(PI * g); line(last, q, C[[5, 3, 2][j]], 2 if j == 0 and u < 0.4 else 1); last = q
		"beads": for i in n + 1: var g := fposmod(i / float(n + 1) + t * 0.7, 1.0); var q := a + x * L * g; disc(q, r * 0.55 * sin(PI * minf(g * 1.1 + 0.08, 1)) + 0.7, C[2]); dot(q - Vector2(1, 1), C[5], 2 if i % 3 == 0 else 1)
		"hose": for pass_ in 3: for i in n * 2: var g := i / (n * 2.0); var q := a + x * L * g + y * sin(g * L / 21 - t * 11) * r * 0.7; disc(q - Vector2(1, 1) * (pass_ if pass_ == 2 else 0), r * (0.9 + 0.35 * sin(g * L / 8 - t * 25)) * thin * [1.15, 0.8, 0.28][pass_], C[[1, 2, 5][pass_]])
		"helix":
			for j in 2: var last := a; for i in n: var g := (i + 1) / float(n); var q := a + x * L * g + y * sin(g * L / 11 - t * 12 + j * PI) * r * 1.2 * minf(1, minf(g, 1 - g) * 6); line(last, q, C[5 - j * 2], 2 if u < 0.5 else 1); last = q
			for i in range(1, n, 2): var g := i / float(n); var o := y * sin(g * L / 11 - t * 12) * r * 1.0; line(a + x * L * g + o, a + x * L * g - o, C[1])
		"spikes":
			for i in n + 1: var g := i / float(n); crystal(a + x * L * g, x.angle() + (1.0 if i % 2 else -1.0), r * (1.8 + 1.8 * h(k, i)) * thin, r * 0.4, u)
			line(a, b, C[4])
		"vine": for pass_ in 2: var last := a; for i in n: var g := (i + 1) / float(n); var q := a + x * L * g + y * sin(g * L / 19 + t * 3) * r; line(last, q, C[1 + pass_ * 2], r * 0.8 if pass_ == 0 else 1.0); last = q; if pass_ and i % 2: leaf(q, x.angle() + (1.1 if i % 4 == 1 else -1.1), r * 1.9 * thin, 3 + i % 2, i % 5 == 0)
		"marks": line(a, b, C[2]); for i in range(0, n, 2): rune(a + x * L * fposmod(i / float(n) + t * 0.3, 1.0), k + i, C[5])
		"chain": var m := maxi(2, int(L / 8)); for i in m: _link(a + x * L * (i + 0.5) / m + y * sin(i * 0.8 + t * 9) * 1.5, x.angle(), i % 2 == 0, 5, u)
		"zig": var m := floorf(t * 24); fork(a, b, 11 + r, k + m, u, 2 + int(L / 60)); path(jag(a, b, 16 + r, k + m + 40), C[2] if u < 0.6 else C[1])
## a weapon under an enchantment: the element runs up the blade and lives on its edges
func edge(a: Vector2, b: Vector2, u: float) -> void:
	cv = ink; b = a.lerp(b, out(u)); var L := a.distance_to(b); if u <= 0.02 or L < 4: return
	var x := (b - a) / L; var y := x.orthogonal(); var t := time; for i in 4: glow(a + x * L * (i + 0.5) / 4, 17, 0.3 * u)
	for s in [-1, 1]: line(a + y * s * 3, b + y * s * 1.5, C[3]); 
	line(a.lerp(b, 0.1), b, C[5]); star(b, 3 + 2 * sin(t * 9), C[4])
	for i in 8:
		var g := (i + 0.5) / 8; var s := 1 if i % 2 else -1; var p := a + x * L * g + y * s * 2.5; var w := absf(sin(t * (5 + 3 * h(1, i)) + i * 2)) * u
		match kind:
			"flame": var q := y.angle() * 1.0 + (0.0 if s > 0 else PI) - 0.7 * s; lens(p, p + at(q, 4 + 9 * w), 2.6, C[2], C[4], 0.3)
			"liquid": disc(p + y * s * 5 * fposmod(t * 1.3 + h(2, i), 1.0), 1.8 * (1 - fposmod(t * 1.3 + h(2, i), 1.0)) + 0.5, C[2]); dot(p, C[5])
			"crystal": crystal(p, y.angle() + (0.0 if s > 0 else PI) - 0.6 * s, 6 + 5 * h(3, i), 2.0)
			"vine": leaf(p, y.angle() + (0.0 if s > 0 else PI) - 0.8 * s + w * 0.3, 7, 3 + i % 2, i == 3)
			"earth", "links": poly(PackedVector2Array([p - x * 3, p + y * s * (4 + 3 * h(4, i)), p + x * 3]), C[2 + i % 2])
			"runes": if i % 2: rune(p + y * s * 4, i + floorf(t * 2), C[5])
			"bolt": if h(floorf(t * 18), i) < 0.4: path(jag(p, p + y * s * 11 + x * 6, 4, floorf(t * 18) + i), C[5])
			"smoke", "void": curl(p, y.angle() + (0.0 if s > 0 else PI), 5 + 6 * w, 2.4 * s, C[3 if i % 2 else 1])
			"wind": ring(p, 6 + 4 * w, x.angle() - 0.8, x.angle() + 0.8, C[4])
			_: if i % 2: star(p + y * s * 3, 4 * w, C[4])
func join(a: Vector2, b: Vector2, r: float, T := 0.24) -> void: add("tie", "", a, 0, r, T, {"q": b})
# ------------------------------------------------------------------ what stays on the ground
func stay(p: Vector2, r: float, T: float) -> void: add("floor", own.floor, p, 0, r, T)
func _floor(s: String, p: Vector2, r: float, u: float, k: float, t: float) -> void:
	cv = low; var g := out(t * 4); var v := clampf((1 - u) * 4, 0, 1); r *= g * (0.85 + 0.15 * v); glow(p, r * 1.7, 0.26 * v)
	match s:
		"glow": for i in 3: ring(p, r * (0.4 + 0.3 * i), t * (i - 1), t * (i - 1) + TWO, C[1 + i % 2], 1, 1 - v * 0.7, k + i)
		"ring": ring(p, r, 0, TWO, C[3], 1, 1 - v, k); ring(p, r * 0.85, t * 2, t * 2 + 3.6, C[1]); for i in many: line(p + at(i * TWO / many + t * 0.6, r), p + at(i * TWO / many + t * 0.6, r + 4), C[4])
		"embers": disc(p, r * 0.85, Color(0.05, 0.03, 0.04, 0.45 * v)); for i in 10: var q := p + at(h(k, i) * TWO, r * sqrt(h(k, i + 9))); var l := (3 + 6 * h(k, i + 4)) * absf(sin(t * (3 + 3 * h(k, i)) + i)) * v; lens(q, q - Vector2(sin(t * 9 + i) * 2, l * 1.7), l * 0.4, C[2], C[4], 0.35); dot(q, C[5] if i % 2 else C[3])
		"cracks": for i in 5: var q := jag(p, p + at(i * TWO / 5 + h(k, i), r * (0.7 + 0.5 * h(k, i + 3))), r * 0.25, k + i); path(q, C[0], 3); path(q, C[2] if sin(t * 5 + i) > -0.3 and v > 0.5 else C[1])
		"pool":
			var q := PackedVector2Array(); for i in 15: q.append(p + at(i * TWO / 14, r * (0.9 + 0.16 * sin(i * TWO / 14 * 3 + k) + 0.05 * sin(t * 4 + i * TWO / 14 * 2))))
			poly(q, Color(C[1], 0.75 * v)); path(q, C[3]); ring(p + at(k, r * 0.2), r * fposmod(t * 0.8, 1.0) * 0.8, 0, TWO, C[2]); ring(p - Vector2(r, r) * 0.15, r * 0.55, 3.4, 4.5, C[5])
		"mist": for i in 6: disc(p + at(k + i + t * 0.4, r * 0.5), r * 0.5 * v, Color(C[1], 0.16))
		"hole": disc(p, r * 0.7 * v, Color(0.01, 0, 0.03)); ring(p, r * 0.7 * v, 0, TWO, C[4]); for i in 9: var b := k + i * TWO / 9 + t * 3 * hand; ring(p, r * (0.8 + 0.35 * h(k, i)), b, b + 0.6, C[2 + i % 2])
		"web": for i in 7: var b := i * TWO / 7 + k; line(p, p + at(b, r), C[2]); for j in 2: line(p + at(b, r * (0.45 + 0.35 * j)), p + at(b + TWO / 7, r * (0.45 + 0.35 * j)), C[3 if j else 1])
		"glyph": glyph(p, r, t * 0.8 * hand, 0.3 if v >= 1 else 1 - v * 0.35, C[4], C[2])
		"motes": ring(p, r, 0, TWO, C[2], 1, 0.5, floorf(t * 5)); for i in 8: var b := fposmod(t * 0.7 + h(k, i), 1.0); star(p + at(i * 2.4, r * 0.85) - Vector2(0, b * 12), 2.5 * sin(PI * b) * v, C[4])
		"curls": for i in 3: curl(p, k + i * TWO / 3 + t * 4 * hand, r, 3 * hand, C[3 if i else 5], 1, 0.2)
		"frost":
			for i in 6: var b := i * PI / 3 + k; line(p, p + at(b, r), C[4]); for j in 3: var q := p + at(b, r * (0.35 + 0.22 * j)); for z in [-1, 1]: line(q, q + at(b + z * 0.9, r * (0.32 - 0.07 * j)), C[3 if j else 2])
			dot(p, C[5], 3)
		"spikes": for i in 7: var b := i * TWO / 7 + k; crystal(p + at(b, r * 0.35), b, r * (0.5 + 0.35 * h(k, i)) * v, 2.6, 0.2)
		"stones": for i in 9: var q := p + at(i * 2.4, r * sqrt((i + 1) / 9.0)); var z := (2 + 3 * h(k, i)) * v; disc(q + Vector2(1, 1), z, C[0]); disc(q, z, C[1]); dot(q - Vector2(1, 1), C[3], 2)
		"roots": for i in 5: var b := i * TWO / 5 + k; curl(p, b, r * 1.1, 1.7 * (1 if i % 2 else -1), C[0], 4, 0, v); curl(p, b, r * 1.1, 1.7 * (1 if i % 2 else -1), C[2], 2, 0, v)
		"flowers":
			for i in 6:
				var q := p + at(i * 2.4 + k, r * sqrt((i + 0.6) / 6.0)); var w := v * clampf(t * 5 - i * 0.35, 0, 1) # one after another they come up
				if i % 2: leaf(q, i + sin(t * 2) * 0.2, 7 * w, 3); leaf(q, i + 2.4 + sin(t * 2) * 0.2, 6 * w, 2)
				else:
					for j in 5: leaf(q, j * TWO / 5 + t * 0.3, 4.5 * w, 4, true)
					dot(q, C[5], 2)
		"marks": for i in many + 2: rune(p + at(i * TWO / (many + 2) + t * 0.5 * hand, r * 0.8), k + i, C[4] if int(t * 6 + i) % 4 else C[5])
		"sparks": var m := floorf(t * 14); for i in 3: if h(m, i) < 0.6: var q := p + at(h(m, i + 3) * TWO, r * h(m, i + 6)); path(jag(q, q + at(h(m, i + 9) * TWO, r * 0.7), 6, m + i), C[5] if i else C[3])
# ------------------------------------------------------------------ how it is called up
## what flew comes to its end: it runs on a little, gets smaller and falls to pieces
func leave(s: String, p: Vector2, a: float, r: float, v: Vector2, past: PackedVector2Array, k: float) -> void: add("leave", s, p, a, r, 0.26, {"v": v, "past": past}); acts[-1].k = k
func call_up(p: Vector2, a: float, who: Object) -> void: if own.call != "none": add("call", own.call, p, a, 24, 0.36, {"who": who})
func _call(s: String, p: Vector2, a: float, r: float, u: float, k: float, t: float) -> void:
	var c := cool((1 - u) * 0.7); glow(p, r * 2.2, 0.35 * u)
	match s:
		"gather": for i in 18: var g := clampf(u * 1.3 - h(k, i) * 0.3, 0, 1); var b := h(k, i + 9) * TWO; var q := r * 2.2 * (1 - g * g) + 5; if g > 0 and g < 1: line(p + at(b, q), p + at(b, q + 3 + 9 * g), cool((1 - g) * 0.8))
		"ring": ring(p, r * (2.2 - 1.6 * out(u)), 0, TWO, c, 1 + u, 0.3, k); ring(p, r * (2.6 - 1.9 * out(u)), 0, TWO, C[2], 1, 0.6, k + 2)
		"spin": for i in 3: var b := i * TWO / 3 + out(u) * 6 * hand; ring(p, r * (1.8 - u), b, b + 1.3, c, 2)
		"ticks": for i in 12: if i / 12.0 < u * 1.2: var b := a + i * TWO / 12; line(p + at(b, r), p + at(b, r + 6), C[5] if i / 12.0 > u * 1.2 - 0.3 else C[2])
		"rise": for i in 10: var g := fposmod(u + h(k, i), 1.0); var q := p + at(i * 2.4, r * 0.9) - Vector2(0, g * 16); line(q, q + Vector2(0, 5 * (1 - g)), cool(g))
		"cross": for i in 2: var x := at(a + PI / 4 + i * PI / 2, r * 1.8 * sin(PI * u)); line(p - x, p + x, C[4]); line(p - x * 0.6, p + x * 0.6, C[5])
		"glyph": cv = low; glyph(p, r * 1.2, u * 2 * hand, minf(u * 0.9, 1), C[5], C[2]); cv = ink
		"petals": for i in 8: var b := i * TWO / 8 + u * 3 * hand; leaf(p + at(b, r * (1.9 - 1.3 * u)), b + PI + 0.6, 8 * sin(PI * u), 3 + i % 2)
# ------------------------------------------------------------------ loose things
## kinds: spark, ember, star, flake, chunk, drip, leaf, puff, bubble, mark
func fling(what: String, p: Vector2, v: Vector2, big := 1.0, life := 0.5) -> void:
	if bits.size() < 340: bits.append({"w": what, "p": p, "v": v, "b": big, "l": life * randf_range(0.55, 1.35), "t": 0.0, "k": randf() * 99, "z": 0.0, "up": randf_range(30, 95) if what in ["chunk", "drip"] else 0.0})
func burst(kinds: Array, p: Vector2, a: float, wide: float, n: int, speed: float, big := 1.0) -> void: for i in n: fling(kinds[randi() % kinds.size()], p, at(a + (randf() - 0.5) * wide, speed * randf_range(0.2, 1.2)), big * randf_range(0.7, 1.3))
func _bits(dt: float) -> void:
	cv = ink
	for b in bits:
		b.t += dt; b.p += b.v * dt; var u: float = b.t / b.l; if u >= 1: continue
		var p: Vector2 = b.p; var v: Vector2 = b.v; var k: float = b.k; var slow := 3.0
		match b.w:
			"spark": slow = 5.0; line(p, p - v * 0.04, C[3] if u < 0.4 else C[2] if u < 0.75 else C[1]); dot(p, C[5] if u < 0.65 else C[3], 2 if u < 0.25 else 1); if u < 0.5 and int(k) % 3 == 0: glow(p, 11, 0.4)
			"ember": slow = 2.2; b.v += Vector2(sin(time * 6 + k) * 90, cos(time * 5 + k * 2) * 70 - 25) * dt; dot(p, cool(u), 2 if u < 0.45 else 1); if u < 0.6 and int(k) % 2: glow(p, 9, 0.32)
			"star": slow = 3.0; star(p, 4.5 * b.b * absf(sin(time * 7 + k)) * (1 - u), cool(u, 4)); if u < 0.6: glow(p, 10, 0.25)
			"flake":
				slow = 2.4; b.v += Vector2(sin(time * 3 + k) * 60, 12) * dt; if int(k) % 2: dot(p, C[5]); dot(p + Vector2(1, 0), C[3]); dot(p - Vector2(1, 0), C[3]); dot(p + Vector2(0, 1), C[3]); dot(p - Vector2(0, 1), C[3])
				else: dot(p, C[4] if u < 0.7 else C[2], 2)
			"chunk", "drip":
				slow = 1.6; b.z += b.up * dt; b.up -= 300 * dt; if b.z < 0: b.z = 0; b.up *= -0.4; b.v *= 0.45
				var q := p - Vector2(0, b.z * 0.6); if b.z > 1.5: dot(p, Color(0, 0, 0, 0.35), 2)
				if b.w == "drip": var z: float = 2.3 * b.b * (1 - u * 0.6); disc(q, z, C[2]); dot(q - Vector2(1, 1), C[5])
				else: var z: float = (1.6 + 3 * fposmod(k, 1)) * b.b * (1.0 if u < 0.7 else (1 - u) / 0.3); var w := time * 8 * (1 if b.z > 0 else 0) + k; poly(PackedVector2Array([q + at(w, z * 1.3), q + at(w + 2, z), q + at(w + 4, z)]), C[1 + int(k) % 2]); line(q + at(w, z * 1.3), q + at(w + 2, z), C[4])
			"leaf": slow = 2.0; b.v += Vector2(sin(time * 4 + k) * 90, cos(time * 3 + k) * 50) * dt; leaf(p, time * 5 + k, 7 * b.b * (1 - u * u), 3 + int(k) % 2, int(k) % 4 == 0)
			"puff": slow = 2.8; var z: float = (3 + 5 * fposmod(k, 1)) * b.b * (0.5 + u); disc(p, z, Color(C[1], 0.32 * (1 - u))); disc(p - Vector2(1, 2), z * 0.6, Color(C[2], 0.3 * (1 - u)))
			"bubble": slow = 2.2; b.v += Vector2(sin(time * 6 + k) * 40, -40) * dt; ring(p, (1.5 + 2.5 * fposmod(k, 1)) * b.b, 0, TWO, C[3], 1, 0.0 if u < 0.85 else 0.6, k); dot(p - Vector2(1, 1), C[5])
			"mark": slow = 2.0; rune(p, k, cool(u))
		b.v *= 1 - minf(1, dt * slow)
	bits = bits.filter(func(b): return b.t < b.l)
func randf_() -> float: return randf()
func quiet() -> bool: return acts.is_empty() and bits.is_empty()
## first `begin`, then whatever is drawn this moment, then `tick`
func begin(dt: float) -> void: time += dt; for n in nodes: RenderingServer.canvas_item_clear(n.get_canvas_item()); n.modulate.a = faint
func tick(dt: float) -> void:
	for x in acts:
		x.t += dt; var u: float = x.t / x.T; if u >= 1: continue
		cv = low if x.w == "hit" and x.s in ["cracks", "glyph", "web", "hole", "vines", "ripples"] else ink
		if x.has("who") and x.w == "call" and is_instance_valid(x.who): x.p = x.who.position
		match x.w:
			"hit": _hit(x.s, x.p, x.a, x.r, u, x.k, x.t)
			"cut": _cut(x)
			"tie": tie(x.p, x.q, x.r, x.k, u)
			"leave":
				x.p += x.v * dt; x.v *= 1 - minf(1, dt * 7); var z := pow(1 - u, 0.8); var q: PackedVector2Array = x.past; q = q.slice(int(q.size() * u * 1.2)); if q.size() > 2: tail(own.tail, q, x.r * z, x.k)
				if x.s != "": fly(x.s, x.p, x.a, x.r * z, x.k, 0)
			"floor": _floor(x.s, x.p, x.r, u, x.k, x.t)
			"call": _call(x.s, x.p, x.a, x.r, u, x.k, x.t)
	acts = acts.filter(func(x): return x.t < x.T); _bits(dt)
