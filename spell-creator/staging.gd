extends RefCounted
## One spell on stage: it gathers, lets go in a flash, spreads and dies away. Seen from straight above. Made anew for every moment, from the
## recipe alone. A layout is only an order of events; what its lines are made of comes from the element, what is in the middle from the parts.
const Painter := preload("res://spell-creator/painter.gd")
const Animator := preload("res://spell-creator/animator.gd")
const LENGTH := 1.9 # seconds
var P: Painter; var r: Dictionary; var parts: Dictionary
var A: Array; var B: Array # the two colour ramps, six each, dark to white-hot
var t := 0.0; var s := 0.0; var f := 0; var sd := 0.0 # moment 0-1, in seconds, jitter step, seed
var go := 0.0; var g := 0.0; var e := 0.0; var out := 1.0 # when it lets go; how far it has gathered; 0-1 after letting go; fading at the end
var K: int; var N: int; var Z := 1.0; var crowd: bool = false # Z: "big" or "small" pieces; crowd: "many"
var v := 0.0; var ph := 0.0; var glow := 1.0

var M: Dictionary # the pieces of the animation: animator.gd
var focus := Vector2.ZERO; var reach := 34.0; var born := 0.0 # where the small things around it go on; when its parts arrive
var line := 1.0; var many := 1.0 # line thickness and how many sparks, from the sliders
func _init(painter: Painter, recipe: Dictionary, w: Dictionary, moment: float) -> void:
	var y: Dictionary = w.style; P = painter; P.steps = y.fx_steps; P.rims = y.fx_rim; P.bloom = y.fx_glow; line = y.fx_line; many = y.fx_sparks; r = recipe.duplicate(); r.fill = clampf(r.fill * y.fx_fill * 2, 0, 1); r.glow *= y.fx_glow
	parts = w.parts; A = w.a; B = w.b; M = w.anim; t = Animator.warp(M.rhythm.pts, moment); s = moment * LENGTH; f = int(s * 15); sd = float(int(r.seed) % 997); go = clampf(r.wind_up, 0.14, 0.3); g = _s(t / go); e = clampf((t - go) / (1 - go), 0, 1); out = 1 - _s((t - 1 + r.fade * 0.7) / (r.fade * 0.7)); K = int(r.spin); N = int(r.copies); Z = r.get("zoom", 1.0); crowd = r.get("crowd", "") == "many"; v = r.pattern; ph = r.phase * TAU; glow = r.glow; born = -1.0 if r.layout in ["fall", "rain", "lob", "travel", "strike"] else 0.0 if r.layout in EARLY else go - 0.03
const EARLY := ["totem", "wall", "trap", "form", "orbit", "returning", "link", "brand", "blink", "chain", "cage", "mirror"]
static func _s(q: float) -> float: q = clampf(q, 0, 1); return q * q * (3 - 2 * q)
static func _fast(q: float) -> float: q = clampf(q, 0, 1); return 1 - pow(1 - q, 3)
static func _pop(q: float) -> float: q = clampf(q, 0, 1); return 1 + 2.7 * pow(q - 1, 3) + 1.7 * pow(q - 1, 2)
func _rnd(i: float, z := 0.0) -> float: return Painter.rnd(i, sd + z)
func at(a: float, q: float) -> Vector2: return Vector2(cos(a), sin(a)) * q
## the picture for a role; a sheet of several frames is played once, from letting go to the end
func _part(role: String) -> Dictionary:
	var p: Dictionary = parts[role].get(r.get(role, ""), {}); if p.has("frames"): return p.frames[clampi(int(e * p.frames.size()), 0, p.frames.size() - 1)]
	return p

# ------------------------------------------------------------------ lines, made of what the element is made of
## w is the half width; taper 0: thin at both ends, 1: thick at the last point (a trail), 2: even
func stroke(p: PackedVector2Array, w: float, style: String, C: Array, a := 1.0, taper := 0, z := 0.0) -> void:
	var m := p.size(); if m < 2 or a <= 0.02: return
	w *= line
	var sz := sd + z; var each := maxi(1, int(5 / maxf((p[m - 1] - p[0]).length() / m, 0.8)))
	for i in range(0, m, each * 2): P.glow(p[i].x, p[i].y, 5 + w * 2.6, C[3], 0.12 * a * glow)
	match style:
		"flame", "liquid", "void": volume_path(p, w * 1.25 + 0.6, style, C, a, taper, (1 - a) * 0.5)
		"bolt":
			var last := p[0]; var step := maxi(1, int(m / maxf(3, m / 5.0)))
			for i in range(step, m + step - 1, step):
				var j := mini(i, m - 1); var o := _n(p, j) * (_rnd(j + f * 7, z) - 0.5) * (w * 3.2 + 3) * (0.3 if j == m - 1 else 1.0); var q := p[j] + o; P.line(last.x, last.y + 1, q.x, q.y + 1, C[3], a * 0.7); P.line(last.x + 1, last.y, q.x + 1, q.y, C[3], a * 0.7); P.line(last.x, last.y, q.x, q.y, C[5], a)
				if _rnd(j + f * 3, z + 4) < 0.35: var d := (q - last).rotated((_rnd(j + f, z) - 0.5) * 2.4) * 0.9; P.line(q.x, q.y, q.x + d.x, q.y + d.y, C[4], a, 0.1)
				P.glow(q.x, q.y, 6 + w, C[4], 0.22 * a * glow); last = q
		"crystal":
			for i in range(0, m, maxi(1, each)):
				var u := float(i) / (m - 1); var l := w * (1.4 + 1.9 * _rnd(i, z)) * _w(u, taper if taper else 2); var side := 1 if i / each % 2 else -1; var d := (_n(p, i) * side + _dir(p, i) * 0.7).angle(); P.shard(p[i].x, p[i].y, d, l, maxf(1.0, w * 0.42), C, a)
				if _rnd(i + int(s * 6), z) < 0.12: P.cross(p[i].x, p[i].y, 3, C[4], C[5], a)
		"smoke": volume_path(p, w * 1.6 + 2, style, C, a, taper, (1 - a) * 0.5); _thin(p, C[4], a * 0.8, w * 0.5, z)
		"light":
			for i in m: var u := float(i) / (m - 1); var b := _w(u, taper) * w; P.disc(p[i].x, p[i].y, b, C[3], a * 0.22); var o := _n(p, i) * b; P.px(p[i].x + o.x, p[i].y + o.y, C[4], a); P.px(p[i].x - o.x, p[i].y - o.y, C[4], a); P.disc(p[i].x, p[i].y, b * 0.22, C[5], a)
			for i in range(0, m, each * 3): if _rnd(i + int(s * 7), z) < 0.25: P.cross(p[i].x, p[i].y, 2, C[4], C[5], a)
		"wind":
			for q in 4:
				var o_ := (q - 1.5) * 0.66
				for i in m: var u := float(i) / (m - 1); if fposmod(u * (2.0 + q % 2) - s * (2.2 + 0.4 * q) + _rnd(q, z), 1.0) < 0.62: var o := _n(p, i) * o_ * w * (0.5 + _w(u, taper)); P.px(p[i].x + o.x, p[i].y + o.y, C[5 if q == 1 else 4 if q == 2 else 3], a)
		"earth":
			for i in range(0, m, each): var u := float(i) / (m - 1); var o := _n(p, i) * (_rnd(i, z) - 0.5) * w * 1.8; var b := maxf(1.2, w * (0.5 + 0.6 * _rnd(i, z + 2)) * _w(u, taper)); P.puff(p[i].x + o.x * 1.5, p[i].y + o.y * 1.5, b * 1.9, C[1], C[2], 0.3 * a); P.part(parts.bits.get("chip", _part("bits")), p[i].x + o.x, p[i].y + o.y, _rnd(i, 7) * TAU, b * 1.3, b * 1.3, C, {"fill": 1.0, "rim": 0.7, "a": a})
		"vine":
			for i in m: var u := float(i) / (m - 1); var o := _n(p, i) * sin(u * 16 + z) * w * 0.6; var b := maxf(0.7, w * 0.3 * _w(u, taper)); P.disc(p[i].x + o.x, p[i].y + o.y, b + 0.6, C[1], a); P.disc(p[i].x + o.x, p[i].y + o.y, b * 0.6, C[4], a)
			for i in range(each, m, each): var u := float(i) / (m - 1); var side := 1 if i / each % 2 else -1; var o := _n(p, i) * (sin(u * 16 + z) * w * 0.6 + side * w * 0.7); P.part(_part("bits"), p[i].x + o.x, p[i].y + o.y, (_n(p, i) * side + _dir(p, i)).angle() + 0.2 * sin(s * 5 + i), w * 0.8 + 1, w * 0.8 + 1, C, {"fill": 0.9, "a": a})
		"runes":
			for i in m: if i % 3 != 2: P.px(p[i].x, p[i].y, C[4], a * 0.8)
			for i in range(0, m, each * 2): var o := _n(p, i) * (w + 1) * (1 if i / each % 4 else -1); var on := 0.5 + 0.5 * sin(s * 9 - i * 0.5); P.part(_part("bits"), p[i].x + o.x, p[i].y + o.y, _dir(p, i).angle(), w * 0.75 + 1.5, w * 0.75 + 1.5, C, {"fill": 0.3 + 0.6 * on, "a": a * (0.55 + 0.45 * on)}); P.glow(p[i].x + o.x, p[i].y + o.y, w * 2 + 3, C[4], 0.2 * on * a * glow)
		"links": for i in range(0, m, maxi(1, each)): var q := i / each % 2; P.part(parts.bits.get("link", _part("bits")), p[i].x, p[i].y, _dir(p, i).angle(), w * 0.9 + 2.2, (w * 0.9 + 2.2) * (1.0 if q else 0.45), C, {"fill": 0.9, "a": a})
		_: _thin(p, C[4], a, w, z)
func _w(u: float, taper: int) -> float: return sin(clampf(u, 0.02, 0.98) * PI) if taper == 0 else pow(u, 0.7) if taper == 1 else 1.0
func _dir(p: PackedVector2Array, i: int) -> Vector2: return (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
func _n(p: PackedVector2Array, i: int) -> Vector2: return _dir(p, i).orthogonal()
func _thin(p: PackedVector2Array, c: Color, a: float, w: float, z: float) -> void: for i in p.size(): var o := _n(p, i) * Painter.noise(i * 0.12 + s * 3, sd + z) * w; P.px(p[i].x + o.x, p[i].y + o.y, c, a)
# paths
func seg(a: Vector2, b: Vector2, sway := 0.0, twist := 1.0, z := 0.0) -> PackedVector2Array:
	var o := PackedVector2Array(); var m := maxi(3, int(a.distance_to(b))); var q := (b - a).normalized().orthogonal()
	var w: Dictionary = (M.path if int(twist) % 2 == 0 else M.path_2).o; var amp: float = sway * w.get("amp", 1.0); var kind: String = w.get("curve", "wave"); var bends: float = w.get("bends", twist / 2); var flow: float = w.get("flow", 0.5) * s + z / TAU
	for i in m + 1:
		var u := float(i) / m; var x := a.lerp(b, u) + q * (Animator.curve(kind, u * bends + flow, sd) * amp * sqrt(sin(u * PI)) if amp else 0.0)
		if i: var gap := o[-1].distance_to(x); var from := o[-1]; for j in range(1, mini(12, int(gap))): o.append(from.lerp(x, j / gap))
		o.append(x)
	return o
func _front(x: float, q: float, side: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in 61: var y := (i / 60.0 * 2 - 1) * q; o.append(Vector2(x - y * y * 0.009 * side, y))
	return o
func arc(c: Vector2, q: float, a0: float, a1: float, grow := 0.0) -> PackedVector2Array:
	var o := PackedVector2Array(); var m := maxi(4, int(absf(a1 - a0) * maxf(q, 6)))
	for i in m + 1: var u := float(i) / m; o.append(c + at(lerpf(a0, a1, u), q + grow * u))
	return o

# ------------------------------------------------------------------ the parts, and things that happen
## the body of the spell with the crest's motif joined to it. `big` is half its size
const FOLLOWS := ["travel", "fly", "dash", "returning", "chain", "blink", "swing", "cone", "beam", "lob", "fan"]
func focal(p: Vector2, turn: float, big: float, i := 0, a := 1.0) -> void:
	big = minf(big * Z, maxf(big, 40))
	if big < 1 or a <= 0.02: return
	var mv := Animator.part(M, s, (t - born - i * 0.02) / 0.17, 1 - out, i, sd, clampf(r.speed, 0.6, 1.4), K); var z: float = minf(big * mv[3], maxf(big, 44)); var q := p + Vector2(mv[0], mv[1]).rotated(turn) * big; if i == 0 and r.layout in FOLLOWS: focus = q; reach = maxf(18, big * 1.5)
	var st: float = pow(r.stretch, 0.6); var turn2: float = turn + mv[2]; var o := _look(a, mv[5])
	var role := "motifs" if r.join == "alternate" and i % 2 or r.join == "turns into" and e > 0.45 else "bodies"; P.glow(q.x, q.y, big * 1.9, A[3], 0.3 * a * glow)
	match r.join:
		"under": P.part(_part("motifs"), q.x, q.y, -turn2 * 0.3, z * 1.5, z * 1.5, B, {"fill": 0.12, "rim": 0.55, "a": a})
		"tail": for j in [2, 1]: var b := q - at(turn2, big * 0.55 * j); P.part(_part(role), b.x, b.y, turn2, z * st * (1 - j * 0.15), z / st * (1 - j * 0.15), B, {"fill": 0.1, "rim": 0.6 - j * 0.15, "a": a})
		"mirrored": if big > 12: P.part(_part("bodies"), q.x, q.y, turn2 + PI, z * st, z / st, B, _look(a * 0.8, mv[5]))
	P.part(_part(role), q.x, q.y, turn2, z * st * mv[4], z / st, B if role == "motifs" and r.join == "alternate" else A, o)
	match r.join:
		"inside": if big > 8: P.part(_part("motifs"), q.x, q.y, turn2, z * 0.4, z * 0.4, B, {"fill": 0.9, "a": a})
		"satellites": if big > 7: for j in 2: var w := at(s * 5 * K + j * PI + i, z * 1.15); P.part(_part("motifs"), q.x + w.x, q.y + w.y, 0, z * 0.36, z * 0.36, B, {"fill": 0.8, "a": a}); P.glow(q.x + w.x, q.y + w.y, z * 0.7, B[3], 0.25 * a)
		"tip": if big > 8: var w := q + at(turn2, z * 0.9 * st); P.part(_part("motifs"), w.x, w.y, turn2, z * 0.42, z * 0.42, B, {"fill": 0.85, "a": a})
func motif(p: Vector2, big: float, a := 1.0, fill := 0.25, turn := 0.0) -> void: P.part(_part("motifs"), p.x, p.y, turn, big, big, B, {"fill": fill, "a": a}); P.glow(p.x, p.y, big * 1.5, B[3], 0.2 * a * glow)
func _look(a: float, gone := 0.0) -> Dictionary: return {"a": a, "fill": r.fill, "dark": -r.hot * 0.3, "surf": _part("surfaces").get("tone", PackedByteArray()), "grain": r.grain, "ripple": r.ripple, "scroll": int(s * 40 * r.speed) + 64, "gone": gone + r.holes * 0.4 + (1 - out) * 0.75, "bend": r.bend * 0.5, "teeth": r.teeth}
## light gathers to a point before it lets go
func gather(p: Vector2, big := 30.0) -> void:
	if t >= go: return
	P.glow(p.x, p.y, 8 + 16 * g, A[3], 0.6 * g * glow); P.disc(p.x, p.y, 1 + 2.5 * g, A[5], g); events(M.gather.ev, p, t / go, big * M.wide, 1.0)
## the instant it lets go or hits: white-hot, a light that falls away, and a mark that opens
func flash(p: Vector2, when: float, big := 26.0) -> void:
	var u := (t - when) * LENGTH; if u < 0 or u > 0.55: return
	if u < 0.13: P.disc(p.x, p.y, big * 0.16 * (1 - u * 5), Color.WHITE)
	P.glow(p.x, p.y, big * 1.5, A[3], 0.7 * pow(1 - u / 0.55, 2) * glow); events((M.release if when <= go + 0.01 else M.release_2).ev, p, u / 0.45, big * 1.1 * M.wide, 1.0, when * 50)

# ------------------------------------------------------------------ events: the lists gathers, releases, impacts, accents and marks are written in them
## u: how far along, 0-1; big: the reach; live: it goes on and on, so turning may not start again with every round
func events(list: Array, c: Vector2, u: float, big: float, a := 1.0, z := 0.0, live := false) -> void:
	for j in list.size():
		var d: Dictionary = list[j]; var w: float = (u - d.wait) / d.for; if w <= 0 or (w >= 1 and d.fade != "hold"): continue
		w = minf(w, 1); var x: float = a * {"in": Animator.ease_(w * 1.5), "out": 1 - w * w, "both": sin(w * PI), "hold": 1.0 if live else minf(1, w * 5)}.get(d.fade, 1.0)
		if x > 0.03: _act(d, c, w, big * lerpf(d.a, d.b, Animator.way(d.pace, w)), big, x, z + j * 11, d.turn * TAU * K * (s * 0.6 if live else w))
var quiet := false
func _act(d: Dictionary, c: Vector2, w: float, q: float, big: float, a: float, z: float, rot: float) -> void:
	var C := B if d.two else A; var ink: Color = C[5 if d.hot else 3 if quiet else 4]; var n: int = d.n; var b0 := ph + rot; if q < 0.8 and d.what not in ["motifs", "bodies", "rays"]: return
	if d.what in ["arcs", "spiral", "arms", "lash", "rays", "bits", "motifs", "chevrons", "orbit", "cracks"]: n = _arms(n)
	match d.what:
		"hoop": for i in n: hoop(c, q * (1 - i * 0.2), ink, a)
		"ripples": for i in n: var y := clampf(w * 1.5 - i * 0.5 / n, 0, 1); if y > 0 and y < 1: hoop(c, big * lerpf(d.a, d.b, Animator.way(d.pace, y)), ink, a * (1 - y * 0.7))
		"dots": for i in n: var p := c + at(b0 + i * TAU / n, q * (0.9 + 0.2 * _rnd(i, z))); P.px(p.x, p.y, ink, a); if i % 3 == 0: P.px(p.x + 1, p.y, C[3], a)
		"shape": _shape(c, q, n, 1, ink, a, b0)
		"star": _shape(c, q, n, 0.5, ink, a, b0)
		"rays":
			for i in n:
				var b := b0 + i * TAU / n + (_rnd(i, z) - 0.5) * 0.7 / n; var l := q * (0.75 + 0.4 * _rnd(i, z + 1)); var p := c + at(b, l * 0.35 * (1 + w))
				if d.line > 1.6: P.shard(p.x, p.y, b, maxf(2, l * (1 - 0.35 * (1 + w) * 0.7)), d.line * 1.3 * line * (1 - w * 0.5), C, a)
				else: P.line(p.x, p.y, c.x + cos(b) * l, c.y + sin(b) * l, ink, a * 0.35, a)
		"arcs": for i in n: var b := b0 + i * TAU / n; stroke(arc(c, q * (1 - 0.08 * (i % 2)), b, b + d.wide * TAU / (1.0 if n == 1 else maxf(1, n * 0.4)) * K), d.line, "light", C, a, 0, i + z)
		"spiral":
			for i in n:
				var p := PackedVector2Array(); var m := maxi(8, int(q * 1.8)); for k in m + 1: var y := float(k) / m; p.append(c + at(b0 + i * TAU / n + y * 2.6 * K, q * y))
				stroke(p, d.line, r.stroke, C, a, 0, i + z)
		"arms": for i in n: var b := b0 + i * TAU / n + (_rnd(i, z) - 0.5) * 0.5; stroke(seg(c + at(b, q * 0.35), c + at(b, q * (0.8 + 0.35 * _rnd(i, z + 2))), r.bend * 8, 2 + i % 2, i), d.line, r.stroke, C, a, 1, i + z)
		"cracks":
			for i in n:
				var b := b0 + i * TAU / n + (_rnd(i, z) - 0.5) * 0.6; var last := c + at(b, q * 0.12); var m := 4 + i % 3
				for k in range(1, m + 1):
					var p := c + at(b + (_rnd(i * 7 + k, z) - 0.5) * 0.5, q * (0.12 + 0.88 * k / m)); P.line(last.x, last.y, p.x, p.y, ink, a, a * (1 - 0.6 * k / m)); if d.line > 1.4: P.line(last.x + 1, last.y, p.x + 1, p.y, C[3], a * 0.7, 0.1)
					if _rnd(i * 5 + k, z + 3) < 0.4: var e_ := p + at(b + (_rnd(k, z + i) - 0.5) * 2.4, q * 0.18); P.line(p.x, p.y, e_.x, e_.y, C[3], a, 0.05)
					last = p
		"streaks": for i in n: var u := fposmod(_rnd(i, z) + w * 1.3, 1); var b := _rnd(i, z + 3) * TAU + rot * u; var far_ := big * lerpf(d.a, d.b, u * u); var p := c + at(b, far_); var p2 := c + at(b - rot * 0.1, far_ + (big * (d.a - d.b)) * 0.16 * (0.4 + u)); P.line(p2.x, p2.y, p.x, p.y, C[3], 0.1 * a, a * sin(u * PI))
		"bits", "motifs", "bodies":
			var role: String = d.what; var z_: float = d.size * big; var lone: bool = d.size > 0.5; var look := {"fill": 0.1 if lone else 0.85, "rim": 0.8, "a": a}
			for i in n: var b := b0 + i * TAU / n; var p := c + (at(b, q) if q >= 1 else Vector2.ZERO); P.part(_part(role), p.x, p.y, (0.0 if lone and role == "motifs" else b) + (w * 3 if role == "bits" else 0.0), z_, z_, C, look); if not lone and role != "bits": P.glow(p.x, p.y, z_ * 1.6, C[3], 0.2 * a * glow)
		"glints": for i in n: var on := sin(fposmod(w * 1.5 + _rnd(i, z + 4), 1) * PI); var p := c + at(_rnd(i, z) * TAU, q * sqrt(_rnd(i, z + 1))); if on > 0.2: P.cross(p.x, p.y, 1 + int(on * 2.5), C[4], C[5], a * on)
		"motes": for i in n: var u := fposmod(w + _rnd(i, z + 2) * 0.5, 1); var b := _rnd(i, z) * TAU + rot; loose(r.loose[i % r.loose.size()], c + at(b, big * lerpf(d.a, d.b, Animator.ease_(u)) * (0.8 + 0.4 * _rnd(i, z + 1))), b, 14, a * sin(u * PI), i, u)
		"flare": P.flare(c.x, c.y, q * 0.8, C[4], Color.WHITE, a)
		"glow": P.glow(c.x, c.y, q * 1.2, C[3], 0.5 * a * glow)
		"ball": volume(c, 0, q, r.stroke, C, a, 0.1 + 0.6 * w if d.fade == "out" else 0.3, 0, PI, rot)
		"band": volume(c, q * 0.72, q, r.stroke_2 if d.two else r.stroke, C, a, 0.75 * w * w)
		"smoke": volume(c, 0, q, "smoke", C, 0.6 * a, 0.15 + (0.6 * w if d.fade == "out" else 0.0))
		"rose": var m := int(q * 9); for i in m: var b := i * TAU / m; var p := c + at(b0 + b, q * (0.6 + 0.4 * cos(n * b))); P.px(p.x, p.y, ink, a)
		"web":
			for i in n:
				var b := b0 + i * TAU / n; var b2 := b + TAU / n; var p := c + at(b, q); _ink(c, p, C[3], a * 0.8, i)
				for y in [0.45, 0.72, 0.96]: var p1 := c + at(b, q * y); var p2 := c + at((b + b2) / 2, q * y * 0.86); var p3 := c + at(b2, q * y); _ink(p1, p2, ink, a * y, i + y); _ink(p2, p3, ink, a * y, i - y)
		"cog":
			var last := Vector2.ZERO
			for i in n * 4 + 1:
				var high := i % 4 in [1, 2]; var p := c + at(b0 + i * TAU / (n * 4), q * (1.0 if high else 0.85)); if i: _ink(last, p, ink, a, i)
				last = p
		"lash":
			for i in n:
				var p := PackedVector2Array(); var m := maxi(8, int(q * 1.4)); for k in m + 1: var y := float(k) / m; p.append(c + at(b0 + i * TAU / n + sin(y * 3.4 + w * 5) * 0.55 * y * K, q * (0.15 + 0.85 * y)))
				stroke(p, d.line, r.stroke_2 if d.two else r.stroke, C, a, 0, i + z)
		"chevrons": for i in n: var b := b0 + i * TAU / n; var p := c + at(b, q); var l := 2.5 + big * 0.07; for y in [2.5, -2.5]: var p2 := p + at(b + PI + y * 0.32 * signf(d.b - d.a), l); P.line(p.x, p.y, p2.x, p2.y, ink, a); P.line(p.x + 1, p.y, p2.x + 1, p2.y, C[3], a * 0.7)
		"orbit": for i in n: var b := b0 + i * TAU / n; var p := c + at(b, q); P.disc(p.x, p.y, maxf(1, d.size * big * 0.5), C[4], a); P.px(p.x, p.y, C[5], a); P.glow(p.x, p.y, 3 + d.size * big, C[3], 0.4 * a * glow); if d.turn: for k in 7: var y := c + at(b - k * 0.07 * K * signf(d.turn), q); P.px(y.x, y.y, C[3], a * (1 - k / 7.0))
func _shape(p: Vector2, q: float, m: int, inner: float, c: Color, a: float, from: float) -> void:
	var n := m * 2; var last := p + at(from, q); for i in range(1, n + 1): var w := p + at(from + i * TAU / n, q * ((inner if inner < 1 else cos(PI / m)) if i % 2 else 1.0)); _ink(last, w, c, a, i); last = w
## a line as a hand would draw it: it trembles, thins out and breaks off here and there
func _ink(from: Vector2, to: Vector2, c: Color, a: float, z := 0.0) -> void:
	var m := maxi(1, ceili(from.distance_to(to))); var o := (to - from).normalized().orthogonal()
	for i in m: var k := Animator.curve("noise", i * 0.16 + z * 7 + s * 1.3, sd); var p := from.lerp(to, float(i) / m) + o * k * 1.3; if k > -0.5: P.px(p.x, p.y, c, a * (0.55 + 0.45 * k)); if k > 0.55: P.glow(p.x, p.y, 3.5, c, 0.12 * a * glow)
## loose things thrown off: they burst fast, slow down, cool and go out. `to` and `wide` aim them
func burst(p: Vector2, when: float, n: int, speed := 90.0, to := 0.0, wide := TAU, z := 0.0) -> void:
	for i in roundi(n * many):
		var age := (t - when) * LENGTH - _rnd(i, z + 1) * 0.08; var kind: String = r.loose[i % r.loose.size()]; var life: float = (0.35 + 0.55 * _rnd(i, z + 2)) * {"puff": 1.5, "ember": 1.5, "flake": 1.7, "chunk": 1.4, "star": 1.3}.get(kind, 1.0); if age <= 0 or age >= life: continue
		var a := to + (_rnd(i, z + 3) - 0.5) * wide; var sp: float = speed * (0.35 + 0.85 * _rnd(i, z + 4)) * {"puff": 0.45, "ember": 0.7, "flake": 0.6, "star": 0.7}.get(kind, 1.0); var drag := 4.0; var far: float = sp * (1 - exp(-drag * age)) / drag; var q := p + at(a, far); loose(kind, q, a, sp * exp(-drag * age), 1 - age / life, i, age)
## the same, but steadily, from wherever `from` says
func shed(from: Callable, n: int, speed := 22.0, z := 0.0, a := 1.0) -> void:
	for i in roundi(n * many):
		var life := 0.45 + 0.4 * _rnd(i, z); var age := fposmod(s + _rnd(i, z + 1) * life, life); var born := s - age; if born < 0: continue
		var kind: String = r.loose[i % r.loose.size()]; var p: Vector2 = from.call(_rnd(i + floorf(born * 3), z + 2), born / LENGTH); var d := _rnd(i, z + 3) * TAU; loose(kind, p + at(d, speed * age), d, speed, (1 - age / life) * a, i, age)
func loose(kind: String, q: Vector2, a: float, sp: float, left: float, i: int, age: float) -> void:
	var C := B if i % 4 == 3 else A; var hot: Color = C[5 if left > 0.6 else 4 if left > 0.35 else 3 if left > 0.15 else 2]
	match kind:
		"spark": var l := minf(9, 1 + sp * 0.07); var b := q - at(a, l); P.line(b.x, b.y, q.x, q.y, hot, 0.15, 1); P.glow(q.x, q.y, 4, C[4], 0.35 * left)
		"ember":
			q += Vector2(sin(age * 7 + i), cos(age * 6 + i * 2)) * 3 * age * 2; P.px(q.x, q.y, hot); if i % 3 == 0: P.px(q.x + 1, q.y, hot, 0.7)
			P.glow(q.x, q.y, 4, C[3], 0.35 * left)
		"flake": q += Vector2(sin(age * 3 + i) * 3, 0); P.cross(q.x, q.y, 1 + i % 2, C[4], C[5], minf(1, left * 1.6))
		"puff": P.puff(q.x, q.y, 3 + (1 - left) * 8, A[1], A[2], 0.4 * left)
		"star": var on := absf(sin(age * 9 + i)); P.cross(q.x, q.y, 1 + int(on * 3 * left + 0.5), C[4], C[5], on * minf(1, left * 2))
		"drip": P.disc(q.x, q.y, 0.6 + 1.6 * left, C[3]); P.px(q.x, q.y, C[5])
		_: P.part(_part("bits"), q.x, q.y, a + sp * 0.03 + age * 5 * (1 if i % 2 else -1), 1.5 + 3 * _rnd(i, 9), 1.5 + 3 * _rnd(i, 9), C, {"fill": 0.9, "a": minf(1, left * 3)})
# ------------------------------------------------------------------ the layouts, all seen from straight above
## never four arms that turn: that could look like a hooked cross
static func _arms(m: int) -> int: return 5 if m == 4 else m
## where piece i of m stands, by the formation → [x and y from -1 to 1, which way it looks]
func stand(i: int, m: int, turn := 0.0) -> Array: return Animator.place(M.formation, i, m, ph + turn, sd)
func play() -> void:
	_play(); if r.layout == "none": return
	var a := (minf(1, e * 6) if born > 0 else minf(1, t * 5)) * out; if a > 0.05: quiet = true; for k in 2: var u := s / (1.05 + 0.4 * _rnd(k, 71)) + k * 0.5; events((M.accent if k == 0 else M.accent_2).ev, focus, fposmod(u, 1), reach * M.wide, 0.7 * a, floorf(u) * 13 + k * 100, true)
func _play() -> void:
	var S1: String = r.stroke; var S2: String = r.stroke_2; var O := Vector2.ZERO; var few := clampi(N, 1, 3); var w: float = 2.2 + 2.0 * r.phase; var turn := s * 1.6 * K; var sway: float = r.bend * 18; var a := out; var big: float = clampf(r.size, 0.85, 1.15) * lerpf(1, Z, 0.5); w *= Z
	match r.layout:
		"none": pass
		"fly":
			var from := Vector2(-42, 0); var hit := 0.62; gather(from, 22); flash(from, go, 15); var c := Vector2(30, 0)
			if t >= go and t < hit:
				var x := lerpf(-42, 30, pow((t - go) / (hit - go), 1.25))
				for i in few:
					var y := (i - (few - 1) / 2.0) * 23; var hx: float = x - absf(y) * 0.35; var l := minf(54, hx + 46); shadow(Vector2(hx, y), 11 - few)
					var line_ := seg(Vector2(hx - l, y * 0.75), Vector2(hx, y), 3 + absf(sway) * 0.3, 2.5, s * 9 + i); stroke(line_, 10 - few * 1.6, S1, A, 1, 1, i)
					if v > 0.4: stroke(seg(Vector2(hx - l * 0.9, y), Vector2(hx, y), 9, 3, s * 12 + i), 1.6, S2, B, 0.9, 1, 5 + i)
					focal(Vector2(hx, y), 0, 20 - few * 2.5, i)
				shed(func(_u, q): return Vector2(lerpf(-42, 30, clampf((q - go) / (hit - go), 0, 1)) - 6, 0), 18, 18)
			impact(c, hit, 34 * big, 0.0 if v < 0.5 else 1.0, few)
		"beam":
			var p0 := Vector2(-52, 0); gather(p0, 18); flash(p0, go, 18)
			if t >= go:
				var end := p0 + Vector2(98 * _fast(e * 5), 0); var th := (9 + w) * (1 + 0.12 * sin(s * 30)) * (0.15 + 0.85 * a) * minf(1, e * 9); volume_path(seg(p0, end, sway * 0.25, 2, s * 6), th * 1.5, S1, A, 0.55 * a, 2, 0.12); stroke(seg(p0, end, sway * 0.25, 2, s * 6), th * 0.75, S1, A, minf(1, a * 1.5), 2)
				for i in 1 + int(v * 2): stroke(seg(p0, end, 8 + 3 * i, 3 + i, s * 10 * K + i * 2.1), 1.5, S2, B, 0.9 * a, 2, i + 3)
				if crowd: for y in [-17.0, 17.0]: stroke(seg(p0 + Vector2(0, y * 0.4), end + Vector2(0, y), sway * 0.25, 2, s * 6 + y), th * 0.45, S1, A, a, 2, y); if e > 0.16: P.flare(end.x, end.y + y, 6 + 3 * sin(s * 40 + y), A[4], A[5], a)
				focal(p0, turn, 15, 0, a)
				if e > 0.16: volume(end, 0, 15 + 3 * sin(s * 25), S1, A, a, 0.05); P.flare(end.x, end.y, 9 + 4 * sin(s * 40), A[4], A[5], a); shed(func(_u, _q): return end, 26, 60, 1.0, a)
				for i in 3: var u := fposmod(s * 1.8 + i / 3.0, 1.0); if v < 0.6: motif(p0.lerp(end, u), 7, a * sin(u * PI), 0.6)
		"cone":
			var p0 := Vector2(-52, 0); gather(p0, 18); flash(p0, go, 18); var wide := 0.42 + v * 0.35
			if t >= go:
				var far_ := 104 * _fast(e * 2.6); var tail := far_ * 0.8 * _s((e - 0.38) * 1.7); var gone := _s((e - 0.45) * 1.6) * 0.75; volume(p0, tail, far_, S1, A, 1, gone, 0, wide); volume(p0, tail, far_ * 0.7, S1, A, 0.9, gone + 0.1, 0, wide * 0.5)
				for i in 2 + few: var b := (float(i) / (1 + few) - 0.5) * 1.7 * wide; stroke(seg(p0 + at(b, tail), p0 + at(b * 1.05, far_ * 0.96), sway * 0.5 + 4 * sin(i * 2.0), 2, s * 7 + i), 1.8, S2, B, 0.9 * a, 1, i)
				focal(p0 + Vector2(60 * _fast(e * 1.6) + 14 * e, 0), 0, 10 + 9 * _fast(e * 2), 0, a); burst(p0, go, 44, 230, 0, wide * 2.0); burst(p0, go + 0.1, 30, 200, 0, wide * 1.8, 20)
		"field":
			gather(O, 44); var q := 48 * _pop(e * 5) * big if t > go else 0.0; flash(O, go, 36)
			if q > 2:
				ground(O, q * 0.95, a); volume(O, 0, q, S1, A, 0.5 * a, 0.42 - 0.12 * sin(s * 5), 0, PI, 1.4 * K); motif(O, q * 0.62, a * 0.6, 0.1, turn * 0.15); volume(O, q * 0.78, q * 1.04, S1, A, a, 0.12); stroke(arc(O, q * (0.5 + 0.15 * v), ph - turn * 0.6, ph - turn * 0.6 + TAU), 1.3, S2, B, a * 0.8, 2, 4)
				var m := 2 + few; for i in m: var y := stand(i, m, turn * 0.25); focal(y[0] * q * 0.7, y[1], 13 * _pop(e * 6 - i * 0.4), i, a)
				shed(func(u, _q): return at(u * 91, q * sqrt(fposmod(u * 7, 1))), 30, 9, 2, a)
		"ring":
			gather(O, 26); flash(O, go, 38); focal(O, turn * 0.5, 19 * (1 - _s(e * 1.5)) + 2, 0, a); ground(O, 40 * _fast(e * 1.6), 1 - e)
			for i in 1 + mini(few, 2):
				var u := clampf(e * 1.4 - i * 0.17, 0, 1); if u > 0 and u < 1: var q := 8 + 50 * _fast(u); volume(O, q * (0.45 + 0.4 * u), q, S1 if i % 2 == 0 else S2, A if i % 2 == 0 else B, 1, _s(u * 1.15) * 0.9 - 0.12); hoop(O, q, A[5], 1 - u)
			if t > go:
				var m := 5 + N
				for i in m:
					var b := ph + i * TAU / m + e * 0.6 * K; var y := stand(i, m, e * 0.6 * K)
					if v < 0.55: focal(y[0] * (6 + 44 * _fast(e * 1.3)), y[1], 9, i, a * (1 - e * 0.6))
					else: stroke(seg(at(b, 10 + 30 * _fast(e)), at(b + 0.2 * K, 20 + 36 * _fast(e)), sway * 0.4), w * 0.7, S2, B, 1 - e, 0, i)
			burst(O, go, 44, 200)
		"fall":
			var m := 1 if v < 0.5 else 1 + few # it comes straight at the ground: large and faint at first, its shadow gathering under it
			for i in m:
				var hit := 0.4 if m == 1 else 0.3 + 0.36 * i / m; var c: Vector2 = O if m == 1 else stand(i, m)[0] * 27; var z := 1.0 if m == 1 else 0.6
				if t < hit:
					var u := clampf((t - hit + 0.34) / 0.34, 0, 1); if u <= 0: continue
					var high := 1 - u * u; shadow(c, 24 * z * u, 0.25 + 0.4 * u); for j in 14: var b := j * TAU / 14 + _rnd(j, i); var l := 30 * z * (0.5 + high); P.line(c.x + cos(b) * l, c.y + sin(b) * l, c.x + cos(b) * l * (0.55 - 0.2 * u), c.y + sin(b) * l * (0.55 - 0.2 * u), A[4], 0.0, 0.55 * u)
					hoop(c, 30 * z * (1.2 - 0.55 * u), B[4], 0.8 * u); volume(c, 0, 26 * z * (1 + 0.9 * high), S1, A, 0.85 * u, 0.25 + 0.3 * high, 0, PI, 2.0 * K); focal(c, ph + high * 2 * K, 24 * z * (1 + 1.5 * high), i, minf(1, u * 1.6))
				else:
					impact(c, hit, 46 * z * big, 0.0, few, i * 9.0); var y := (t - hit) / (1 - hit); if m == 1: focal(c, ph, 17, 0, 1 - _s(y * 1.6))
		"rise":
			var m := _arms(4 + few); for i in m: var b := ph + i * TAU / m; stroke(seg(at(b, 3), at(b, 4 + 42 * g), 5, 4, i), 1.2, S2, B, (1 - _s(e * 1.2)) * g, 0, i)
			volume(O, 0, 34 * g, S1, A, 0.4 * g * (1 - _s(e * 2)), 0.45); flash(O, go, 38); burst(O, go, 48, 170)
			if t > go:
				ground(O, 46, a); volume(O, 0, 46 * _fast(e * 4), S1, A, 1, _s(e * 1.6) * 0.95)
				for i in m * 2: var b := ph + i * TAU / (m * 2) + 0.1 * sin(i * 3.0); var u := _pop(e * 5 - i * 0.12); var near := (8 if i % 2 else 22) + 5 * v; if u > 0: stroke(seg(at(b, near * 0.5), at(b, near * 0.5 + (32 if i % 2 == 0 else 20) * u), sway * 0.4), w * 1.6, S1, A, a, 1, i)
				focal(O, ph, 23 * _pop(e * 4), 0, a); for i in few + 1: if v > 0.4: var y := stand(i, few + 1); focal(y[0] * 34, y[1], 12 * _pop(e * 5 - 0.6), i + 1, a)
		"dash":
			var p0 := Vector2(-46, 0); gather(p0, 16); flash(p0, go, 18); var x := -46 + 82 * _fast(e * 3.2); var c := Vector2(x, 0)
			if t > go:
				var tail := lerpf(-46, x, _s(e * 1.3)); volume_path(seg(Vector2(tail, 0), c, sway * 0.2, 2), 15, S1, A, 0.9 * a, 1, _s(e * 1.1) * 0.7)
				for i in 1 + few: var y := (i - few / 2.0) * 12; stroke(seg(Vector2(tail, y), Vector2(x - absf(y), y * 0.5), 3 + sway * 0.4, 3, s * 8 + i), 1.6, S2, B, a, 1, i)
				for i in 4: var u := x - i * 21 * (1 - e); if u > -46: focal(Vector2(u, 0), 0, 19 - i, i * 2, a * (1 - i * 0.27))
				var stop := go + 0.28 * (1 - go); flash(c, stop, 26); burst(c, stop, 30, 130, PI, 3.0); shed(func(u, _q): return Vector2(lerpf(tail, x, u), (fposmod(u * 53, 1) - 0.5) * 18), 20, 9, 2, a)
		"blink":
			var L := Vector2(-32, 0); var R := Vector2(29, 0); var mid := 0.4
			if t < mid + 0.05: var u := clampf(t / mid, 0, 1); volume(L, 0, 30 * (1 - u * u) + 3, S1, A, minf(1, u * 3), 0.3 - 0.3 * u, 0, PI, 5 * K * u); focal(L, turn * u, 21 * (1 - u * u) + 2, 0, 1); for i in 2: stroke(arc(L, (32 - i * 9) * (1 - u * u) + 2, ph + i * 3 + u * 7 * K, ph + i * 3 + 2.4 + u * 7 * K), 1.6, S2, B, u, 0, i)
			flash(L, mid, 20); if t > mid: burst(L, mid, 18, 60); volume(L, 6, 12 + 14 * _fast((t - mid) * 4), S2, B, 1, _s((t - mid) * 4)); stroke(seg(L, R, 10 + sway, 1 + 2 * v), 1.6, S2, B, 1 - clampf((t - mid) * 5, 0, 1), 0)
			impact(R, mid + 0.07, 32, 0.0, few)
			if t > mid + 0.07: var u := (t - mid - 0.07) / (1 - mid - 0.07); focal(R, -turn * 0.3, 22 * _pop(u * 5), 0, a); for i in 2: stroke(arc(R, 8 + (18 + i * 6) * _fast(u * 1.6), ph + i * 3 + u * 3 * K, ph + i * 3 + u * 3 * K + 2.6 * (1 - u)), 1.8, S2, B, 1 - u, 0, i)
		"trap":
			var snap := 0.58; var q := 38 * _pop(t * 5) * big; var u := clampf((t - snap) * 9, 0, 1); var m := _arms(4 + few); ground(O, q, a)
			if t < snap: volume(O, 0, q * 0.95, S1, A, 0.4, 0.5 - 0.14 * sin(s * 9), 0, PI, 1.0 * K); motif(O, 19, 0.7 + 0.25 * sin(s * 9), 0.3, turn * 0.2)
			stroke(arc(O, q * (1 - u * 0.5), turn * 0.3, turn * 0.3 + TAU), 1.8, S2, B, 0.9 * a, 2)
			for i in m: var b := ph + i * TAU / m; focal(at(b, q * (1 - 0.6 * _fast(u))), b + PI, 13 + 5 * u, i, (0.65 + 0.35 * u) * a)
			if t > snap: for i in m: var b := ph + (i + 0.5) * TAU / m; stroke(seg(at(b, 46), at(b, 6), sway * 0.5), w * 1.2, S1, A, a, 1, i)
			impact(O, snap, 40, 0.0, few)
		"wall":
			flash(O, go * 0.5, 20); var l := 50 * _fast(t * 2.6); var bow: float = r.bend * 20; ground(O, 20, a * 0.6); volume_path(seg(Vector2(0, -l), Vector2(0, l), bow, 1), 15, S1, A, a, 2, 0.16 + (1 - a) * 0.6); stroke(seg(Vector2(-9, -l), Vector2(-9, l), bow * 1.4, 1), 1.6, S2, B, a, 2, 1); stroke(seg(Vector2(9, -l), Vector2(9, l), bow * 0.8, 1), 1.6, S2, B, a, 2, 2)
			var m := 3 + few; for i in m: var y := (i - (m - 1) / 2.0) * 92 / m; if absf(y) < l: focal(Vector2(bow * cos(y / 50 * PI / 2) - 1, y), 0 if v < 0.5 else PI / 2, 14 * _pop(t * 6 - absf(y) * 0.05), i, a)
			shed(func(u, _q): return Vector2(0, (u * 2 - 1) * l), 30, 22, 2, a)
		"totem":
			flash(O, go * 0.6, 26); burst(O, go * 0.6, 18, 90); shadow(O + Vector2(3, 4), 17 * minf(1, t * 5) * a)
			for i in 3:
				var u := (t - go - i * 0.24) / 0.32; if u <= 0 or u >= 1: continue
				var q := 14 + 40 * _fast(u); volume(O, q * 0.62, q, S1, A, 1, _s(u) * 0.9 - 0.05); hoop(O, q, A[5], 1 - u); for j in 2 + few: var b := ph + i * 1.3 + j * TAU / (2 + few); motif(stand(j, 2 + few, i * 1.3)[0] * q * 0.95, 8 * _pop(u * 4), 1 - u, 0.6)
			volume(O, 0, 24, S1, A, 0.7 * a, 0.3 + 0.1 * sin(s * 7), 0, PI, 1.5 * K); focal(O, 0.12 * sin(s * 3), 21 * _pop(t * 5), 0, a)
		"form":
			gather(O, 50); volume(O, 0, (50 - 14 * g) * minf(1, t * 5), S1, A, a * (0.55 + 0.3 * g), 0.42 - 0.2 * g + (1 - a) * 0.5, 0, PI, 6 * K * (1 - 0.5 * g)); var m := _arms(2 + few)
			for i in m: var b := ph + i * TAU / m + turn * 1.6; stroke(arc(O, 50 - 24 * g, b, b + 1.7 * K, -16 if v < 0.5 else 8), w, S2, B, a * minf(1, t * 6), 0, i)
			flash(O, go, 40); burst(O, go, 30, 120); shadow(O + Vector2(3, 4), 24 * g * a); focal(O, 0, 38 - 10 * g + 1.5 * sin(s * 8), 0, a * (0.35 + 0.65 * minf(1, e * 6))); shed(func(u, _q): return at(u * 77, 26), 26, 26, 3, a)
		"returning":
			var way := func(q: float) -> Vector2: var b := q * TAU; return Vector2(-cos(b) * 38, sin(b) * (16 + 18 * v) * K)
			var p := PackedVector2Array(); for i in 46: var q := t - (45 - i) * 0.0065; if q >= 0: p.append(way.call(q))
			stroke(p, 8 + w * 0.6, S1, A, a, 1); if v > 0.35: stroke(p, 1.4, S2, B, a * 0.9, 1, 6)
			for i in few: var c: Vector2 = way.call(maxf(0, t - i * 0.09)); shadow(c, 13 - i * 2, 0.4 * a); focal(c, s * 14 * K, 20 - i * 3, i, a)
			shed(func(_u, q): return way.call(q), 24, 22, 2, a); flash(way.call(0.5), 0.5, 24); burst(way.call(0.5), 0.5, 26, 120)
		"orbit":
			var m := 2 + clampi(N, 1, 4); var q := 37 * _pop(t * 4); flash(O, go * 0.5, 18); volume(O, 0, 18, S2, B, 0.6 * a, 0.35, 0, PI, 2 * K); motif(O, 11 * _pop(t * 5), a, 0.7, -turn)
			for i in m: var b := ph + i * TAU / m + s * 3.4 * K; var d := q * (1.0 if v < 0.5 or i % 2 else 0.62); stroke(arc(O, d, b - minf(1.4, 4.4 / m) * K, b), 6.5, S1 if i % 2 == 0 else S2, A if i % 2 == 0 else B, a, 1, i); shadow(at(b, d) + Vector2(2, 4), 9, 0.35 * a); focal(at(b, d), b + PI / 2 * K, 15 - m * 0.7, i, a)
			shed(func(u, _q): return at(u * 99, q), 20, 14, 2, a)
		"chain":
			var p := [Vector2(-48, 18 * K), Vector2(-16, -26 * K), Vector2(18, 24 * K), Vector2(46, -14 * K)]
			for i in 3:
				var hit := 0.1 + i * 0.17; var u := (t - hit) / 0.09; if u <= 0: continue
				var fade := 1 - _s((t - hit - 0.12) * 2.6); var line_ := seg(p[i], p[i].lerp(p[i + 1], minf(1, u)), 7 + sway * 0.6, 2, s * 9); volume_path(line_, 7, S1, A, 0.5 * fade, 2, 0.3); stroke(line_, w * 1.1, S1, A, fade, 2, i); if v > 0.4: stroke(seg(p[i], p[i].lerp(p[i + 1], minf(1, u)), -9, 3, s * 7), 1.3, S2, B, fade * 0.9, 2, i + 4)
				if u < 1: focal(p[i].lerp(p[i + 1], u), (p[i + 1] - p[i]).angle(), 15, 0)
				if u > 0.6: focus = p[i + 1]; reach = 20
				impact(p[i + 1], hit + 0.09, 20, 0.0, 1, i * 7.0); if u > 1: motif(p[i + 1], 11 * _pop((u - 1) * 0.8), fade, 0.7)
		"swing":
			var c := Vector2(-26, 0); var m := 1 + (1 if N > 2 else 0); gather(c + at(-1.4 * K, 36), 14)
			for i in m:
				var u := clampf((t - go - i * 0.26) / 0.17, 0, 1); var k := (K if i == 0 else -K); var b := lerpf(-1.45, 1.35, _fast(u)) * k; var a0 := lerpf(-1.45, 1.35, _s((t - go - i * 0.26 - 0.1) / 0.3)) * k; var fade := 1 - _s((t - go - i * 0.26 - 0.16) * 2.6); if u <= 0 or fade <= 0: continue
				volume_path(arc(c, 46, a0, b), 16, S1, A, fade, 1, (1 - fade) * 0.7); stroke(arc(c, 57, a0, b), 2.2, "light", A, fade, 1, i); stroke(arc(c, 37, a0, b), 1.5, S2, B, fade * 0.9, 1, 6 + i)
				focal(c + at(b, 47), b + PI / 2 * k, 18, i, fade); burst(c + at(1.1 * k, 50), go + i * 0.26 + 0.1, 32, 170, 1.1 * k + PI / 2 * k, 1.7, i * 5.0); flash(c + at(0.5 * k, 50), go + i * 0.26 + 0.07, 26)
		"wave":
			var p0 := Vector2(-46, 0); gather(p0, 16); var x := -46 + 90 * _fast(e * 1.5); var side := 1.0 if v < 0.6 else -1.0
			if t > go:
				volume_path(_front(x - 7, 46, side), 15, S1, A, a, 0, 0.05 + (1 - a) * 0.6); stroke(_front(x, 46, side), 2.2, "light", A, a, 0); stroke(_front(x - 16, 42, side), 2.0, S2, B, a * 0.8, 0, 1)
				var m := 2 + few; for i in m: var y := (i - (m - 1) / 2.0) * 80 / m; focal(Vector2(x - y * y * 0.009 * side - 4, y), y * 0.008, 15, i, a)
				shed(func(u, _q): return Vector2(x - 10, (u * 2 - 1) * 42), 30, 26, 2, a)
			flash(p0, go, 22); burst(p0, go, 26, 190, 0, 1.6)
		"link":
			if crowd: for y in [-1.0, 1.0]: var q := Vector2(26, 40 * y); var tip := Vector2(-44, 0).lerp(q, _fast(t * 3 - 0.2)); stroke(seg(Vector2(-44, 0), tip, 8 + absf(sway), 2, s * 6 * K + y), w * 0.8, S1, A, a, 2, y); if t > 0.4: impact(q, 0.4, 17, 0.0, 1, 20 + y); motif(q, 11 * _pop((t - 0.4) * 7), a, 0.7)
			var L := Vector2(-44, 0); var R := Vector2(42, 0); var end := L.lerp(R, _fast(t * 3.4)); volume_path(seg(L, end, 4, 2, s * 5), 8, S1, A, 0.5 * a, 2, 0.32); stroke(seg(L, end, 8 + absf(sway), 2, s * 6 * K), w, S1, A, a, 2); stroke(seg(L, end, -8 - absf(sway), 3, s * 6 * K), 1.6, S2, B, a * 0.9, 2, 5)
			volume(L, 0, 19, S1, A, 0.7 * a, 0.3, 0, PI, 2 * K); focal(L, turn * 0.3, 17 * _pop(t * 6), 0, a); impact(R, 0.3, 24, 0.0, 1); if t > 0.29: motif(R, 16 * _pop((t - 0.29) * 7), a, 0.7); for i in 3: var u := fposmod(s * 1.4 + i / 3.0, 1.0); var b := R.lerp(L, u); P.disc(b.x, b.y, 2, A[5], a); P.glow(b.x, b.y, 10, A[4], 0.6 * a * glow)
		"brand":
			var hit := 0.5
			if t < hit:
				var u := t / hit; volume(O, 0, 30, S1, A, 0.5 * u, 0.5 - 0.25 * absf(sin(s * s * 9)), 0, PI, 3 * K); focal(O, (1 - _s(u * 3)) * 2 * K, 21 + 24 * (1 - _s(u * 3)), 0, minf(1, u * 4)); stroke(arc(O, 30 + 14 * (1 - u), -PI / 2, -PI / 2 + TAU * (1 - u)), 2, S2, B, 1, 2)
				var m := _arms(4 + few); for i in m: var b := ph + i * TAU / m + turn * 0.5; motif(at(b, 48 - 22 * u), 7, 0.5 + 0.5 * u, 0.7, b)
			else:
				var u := (t - hit) / (1 - hit); impact(O, hit, 56 * big, 0.0, 3); focal(O, ph, 22 + 12 * u, 0, 1 - _s(u * 2)); burst(O, hit, 30, 230, 0, TAU, 40)
		"enchant":
			var d := at(-0.78, 1); var a0 := -d * 40; var b0 := d * 42; shadow(Vector2(4, 6), 26, 0.3 * a); var from := a0.lerp(b0, 0.36); var end := from.lerp(b0, _fast(t * 2.6)); volume_path(seg(from, end, 2, 2, s * 6), 13, S1, A, 0.85 * a, 0, 0.18 + (1 - a) * 0.6)
			P.part(_part("weapons"), 0, 0, -0.78, 50, 50, _steel(), {"fill": 1.0, "rim": 0.8, "a": minf(1, t * 8) * a}); stroke(seg(from, end, 9 + sway * 0.3, 3 + int(v * 3), s * 8 * K), 2.2, S1, A, a, 0); stroke(seg(from, end, -9, 3 + int(v * 3), s * 8 * K), 1.6, S2, B, a, 0, 5); shed(func(u, _q): return from.lerp(end, u), 32, 20, 2, a); motif(b0 * 0.6, 9 * _pop(t * 4 - 0.8), a, 0.7); flash(b0, 0.36, 24); if t > 0.36: burst(b0, 0.36, 20, 80)
		"conjure":
			gather(O, 50); var from := -0.78 - 0.6 * K; var u := clampf((t - 0.52) / 0.14, 0, 1); var b := lerpf(-0.78, from, _s((t - 0.34) * 7)) + 2.5 * K * _fast(u); var c := O.lerp(Vector2(-10, 0), g)
			if t < go: volume(O, 0, 48 * (1 - g * 0.6), S1, A, g, 0.4 - 0.3 * g, 0, PI, 6 * K * g)
			else: flash(O, go, 38); burst(O, go, 28, 120); volume(O, 0, 40, S1, A, 0.8, _s(e * 3) * 0.95, 0, PI, 3 * K); if u > 0: volume_path(arc(c, 40, from + 2.5 * K * _s((t - 0.6) * 4), b), 15, S1, A, a * (1 - _s((t - 0.68) * 4)), 1, _s((t - 0.62) * 4) * 0.6); burst(c + at(b, 44), 0.6, 34, 160, b, 2.4, 9); flash(c + at(from + 1.8 * K, 44), 0.62, 26)
			if t >= go and crowd: P.part(_part("weapons"), c.x, c.y, b + PI * 0.55 * K, 42, 42, B, _look(a * 0.9).merged({"fill": 0.8, "bend": 0.0}, true))
			if t >= go: shadow(c + at(b, 14) + Vector2(4, 6), 20, 0.3 * a); P.part(_part("weapons"), c.x, c.y, b, 48, 48, A, _look(a).merged({"fill": 1.0, "bend": 0.0}, true)); shed(func(q, _q): return c + at(b, 10 + 34 * q), 20, 14, 2, a)
		# three short pieces for a game, where the shot flies as far as it needs to: letting go, the shot itself, and what it does where it lands
		"cast": gather(O, 34); flash(O, go, 26); burst(O, go, 22, 130, 0, 2.2)
		"travel":
			var head := Vector2(18, 0); shadow(head + Vector2(0, 2), 12); var line_ := seg(Vector2(-50, 0), head, 3 + absf(sway) * 0.3, 2.5, s * 9); stroke(line_, 9, S1, A, 1, 1)
			if v > 0.4: stroke(seg(Vector2(-42, 0), head, 9, 3, s * 12), 1.6, S2, B, 0.9, 1, 5)
			focal(head, 0, 20, 0); shed(func(_u, _q): return head - Vector2(6, 0), 20, 40)
		"strike": impact(O, 0.03, 50 * big, 0.0, few)
		"lob":
			# thrown high: it grows as it comes up to the eye, its shadow runs along the ground and slides back under it
			var from := Vector2(-44, 0); gather(from, 20); flash(from, go, 14); var m := few if N < 4 else 4
			for i in m:
				var hit := 0.56 + i * 0.075; var c: Vector2 = Vector2(18, 0) + (stand(i, m)[0] * 25 if m > 1 else Vector2.ZERO); var h := (36 if m == 1 else 25) * big
				if t >= go and t < hit:
					var u := (t - go) / (hit - go); var high := sin(u * PI); var p := from.lerp(c, u); hoop(c, h * (0.75 - 0.3 * u), B[4], u); shadow(p + Vector2(5, 9) * high, 12 - 3 * high, 0.55 - 0.3 * high)
					var way := PackedVector2Array(); for j in 16: var y := maxf(0, u - (15 - j) * 0.022); way.append(from.lerp(c, y) - Vector2(0, 9 * sin(y * PI)))
					stroke(way, (4 + 4 * high) * Z, S1, A, 0.9, 1, i); focal(p - Vector2(0, 9 * high), u * 7 * K, 13 + 11 * high - m, i); shed(func(_u, q): return from.lerp(c, clampf((q - go) / (hit - go), 0, 1)), 10, 14, i)
				elif t >= hit: impact(c, hit, h, 0.0, few, i * 9.0)
		"fan":
			var p0 := Vector2(-50, 0); gather(p0, 18); flash(p0, go, 20); var m := 3 + few + (2 if crowd else 0); var wide := 0.42 + 0.17 * v; burst(p0, go, 26, 200, 0, wide * 2)
			if t > go: volume(p0, 0, 34 * _fast(e * 4), S1, A, 1, _s(e * 2.4), 0, wide * 1.2)
			for i in m:
				var b := (float(i) / (m - 1) - 0.5) * 2 * wide; var late := absf(i - (m - 1) / 2.0) * 0.02 * (1 if v < 0.5 else -1) + 0.04; var u := clampf((t - go - late) / 0.42, 0, 1); if u <= 0: continue
				var far_ := (92 - 10 * absf(b)) * (0.25 * u + 0.75 * _fast(u)); var c := p0 + at(b, far_); var x := 1 - _s((t - go - late - 0.42) * 7)
				if x > 0: stroke(seg(p0 + at(b, far_ * _s(u * 0.9)), c, sway * 0.4, 2, s * 7 + i), w * 1.5, S1 if i % 2 == 0 else S2, A if i % 2 == 0 else B, x, 1, i); focal(c, b, 14 - m * 0.4, i, x)
				if u >= 1: impact(c, go + late + 0.42, 16, 0.0, 1, i * 5.0)
		"vortex":
			var q := 50 * _pop(t * 4) * big; var end := 0.74; var x := 1 - _s((t - end) * 9); gather(O, 44)
			if x > 0:
				var eye := (9 + 9 * v) * (0.6 + 0.4 * sin(t * PI)); var tight := lerpf(2.5, 8, r.phase) * (0.5 + t); ground(O, q, x); volume(O, eye, q, S1, A, 0.95 * x, lerpf(0.5, 0.62, v) - 0.1 * g, 0, PI, tight * K); P.radial(0, 0, 0, eye * 1.25, _matter("void", [Color("07060d"), Color("07060d"), Color("0d0a16"), A[0], A[1], A[2]], x, -0.1), 0, PI, -tight * K)
				if v > 0.5: volume(O, q * 0.86, q * 1.02, S2, B, 0.8 * x, 0.35, 0, PI, 2 * K)
				var m := _arms(2 + few); for i in m: var b := ph + i * TAU / m - s * lerpf(2.4, 4.5, v) * K; stroke(arc(O, eye, b, b + lerpf(1.6, 3.4, r.phase) * K, q * 0.98 - eye), w * 1.2, S2 if i % 2 else S1, B if i % 2 else A, x, 1, i)
				for i in 3 + N: var u := fposmod(s * (0.75 + 0.1 * (i % 3)) + i * 0.381, 1.0); var b := ph + i * 2.4 - (s * 2 + u * u * 4) * K; focal(at(b, lerpf(q, eye * 0.6, u)), b - PI / 2 * K, 15 * (1 - u * 0.6), i, sin(u * PI) * x)
				shed(func(u, _q): return at(u * 83, q * (1 - u * 0.5)), 26, 8, 2, x); hoop(O, eye, A[5], 0.5 * x)
			if t > end: impact(O, end, 38 * big, 0.0, few)
		"fissure":
			# the ground splits, the crack runs forward and throws up what is under it
			var p0 := Vector2(-54, 0); gather(p0, 16); flash(p0, go, 20); var rows := [0.0] if not crowd else [-24.0, 24.0, 0.0]
			for k in rows.size():
				var head := 100 * _s(e * 2.2 - k * 0.12); if head < 3 or t < go: continue
				var p := PackedVector2Array(); var m := 27; for i in m + 1: var x := i * 4.0; if x <= head: p.append(p0 + Vector2(x, rows[k] * minf(1, x / 40) + (_rnd(i / 2, k) - 0.5) * 15 * minf(1, x / 14)))
				if p.size() < 2: continue
				var fine := PackedVector2Array(); for i in p.size() - 1: for j in 4: fine.append(p[i].lerp(p[i + 1], j / 4.0))
				volume_path(fine, 13, S1, A, 0.8 * a, 0, 0.25 + _s(e * 1.1) * 0.5); for i in fine.size(): var b := (2.8 + 1.5 * _rnd(i / 5, 3)) * a; P.disc(fine[i].x, fine[i].y, b + 1, A[4], 0.8 * a); 
				for i in fine.size(): P.disc(fine[i].x, fine[i].y, (2 + 1.3 * _rnd(i / 5, 3)) * a, A[0].darkened(0.5), 1)
				for i in 4 + few:
					var x := (i + 0.7) * 104.0 / (4 + few); var since := (head - x) / 40; if since <= 0: continue
					var c: Vector2 = p[mini(int(x / 4), p.size() - 1)]; var u := _pop(since * 2.2); var side := 1 if i % 2 else -1
					for j in [-1, 1]: stroke(seg(c, c + at(-PI / 2 * j + 0.35, (15 + 9 * _rnd(i, j)) * u), sway * 0.3), w * 1.3, S1, A, a, 1, i + j * 3)
					focal(c + Vector2(0, side * 7 * u), -PI / 2 * -side * 0.6, 14 * u, i, a * (1 - _s((since - 0.9) * 1.2) * 0.6)); if since < 0.7: P.glow(c.x, c.y, 24, A[4], 0.7 * (1 - since / 0.7) * glow)
				shed(func(u, _q): return fine[int(u * (fine.size() - 1))], 24, 30, 2 + k, a); if head < 100: focus = fine[-1]; reach = 20; P.glow(focus.x, focus.y, 20, A[5], 0.6 * glow)
			var last := go + (1 - go) * 0.46; if t > last: impact(Vector2(36, 0), last, 25 * big, 0.0, few)
		"rain":
			var q := 47 * big; var m := 9 + 2 * N + (6 if crowd else 0); ground(O, q, minf(1, t * 6) * a); stroke(arc(O, q, ph + turn * 0.2, ph + turn * 0.2 + TAU * minf(1, t * 4)), 1.5, S2, B, a * 0.8, 2, 3); volume(O, 0, q, "smoke", A, 0.45 * a * minf(1, t * 5), 0.35, 0, PI, 0.6 * K)
			for i in m:
				var hit := 0.14 + 0.62 * (i + _rnd(i, 5) * 0.6) / m; var c := at(i * 2.4 + ph, q * 0.9 * sqrt((i * 0.618 + 0.13) - floorf(i * 0.618 + 0.13))); var u := (t - hit + 0.12) / 0.12
				if u > 0 and u < 1: shadow(c, 9 * u, 0.5 * u); for j in 7: var b := j * TAU / 7 + i; P.line(c.x + cos(b) * 15 * (1.3 - u), c.y + sin(b) * 15 * (1.3 - u), c.x + cos(b) * 5, c.y + sin(b) * 5, A[4], 0, 0.6 * u)
				if u > 0 and u < 1: focal(c, ph + i, 11 + 15 * (1 - u), i, minf(1, u * 2))
				elif u >= 1 and u < 5.5: var x := (t - hit) * LENGTH; var y := clampf(x / 0.5, 0, 1); volume(c, 0, 17 * _fast(y * 1.4), S1, A, 1, _s(y) * 1.1 - 0.1); hoop(c, 5 + 13 * _fast(y), A[5], 1 - y); P.glow(c.x, c.y, 22, A[4], 0.6 * (1 - y) * glow); burst(c, hit, 5, 90, 0, TAU, i * 3.0)
		"cage":
			var m := 7 + few; var q := 40 * big * (1.25 - 0.25 * _fast(t * 3)); var hit := 0.36; ground(O, q, a); volume(O, q * 0.72, q * 1.06, S1, A, 0.7 * a, 0.3); volume(O, 0, q * 0.8, S2, B, 0.35 * a, 0.5, 0, PI, 1.5 * K)
			for i in m:
				var b := ph + i * TAU / m; var u := _pop(t * 6 - i * 0.16); if u <= 0: continue
				var foot := at(b, q); var lean := 0.42 * _fast((t - hit + 0.1) * 5); stroke(seg(foot, at(b, q * (1 - lean * u)), sway * 0.3), w * 1.4, S1, A, a, 1, i); shadow(foot, 7, 0.4 * a); focal(foot, b + PI, 11 * u, i, a)
				if t > hit: stroke(seg(foot, at(b + TAU / m, q), 3, 2, s * 6 + i), 1.4, S2, B, a * minf(1, (t - hit) * 8), 2, i)
			flash(O, hit, 32); burst(O, hit, 22, 120); if t > hit: motif(O, 15 * _pop((t - hit) * 6), a * 0.8, 0.45)
			shed(func(u, _q): return at(u * 71, q), 22, 12, 2, a)
		"sweep":
			var p0 := Vector2(-48, 0); gather(p0, 18); flash(p0, go, 18)
			if t >= go:
				var far_ := 91 * _fast(e * 7); var span := 0.42 + 0.17 * v; var b := lerpf(-span, span, _s(e * 1.35)) * K; var b2 := lerpf(-span, span, _s(e * 1.35 - 0.16)) * K; var th := (7 + w) * (0.15 + 0.85 * a) * (1 + 0.12 * sin(s * 30)); var end := p0 + at(b, far_)
				if absf(b - b2) > 0.02: volume(p0, 14, far_, S1, A, 0.75 * a, 0.42, (b + b2) / 2, absf(b - b2) / 2 + 0.05); volume_path(arc(p0, far_ - 3, b2 - 0.35 * K, b), 7, "smoke", A, 0.7 * a, 1, 0.2)
				volume_path(seg(p0, end, sway * 0.2, 2, s * 6), th * 1.4, S1, A, 0.55 * a, 2, 0.12); stroke(seg(p0, end, sway * 0.2, 2, s * 6), th * 0.7, S1, A, minf(1, a * 1.5), 2); stroke(seg(p0, end, 8, 3, s * 10 * K), 1.5, S2, B, 0.9 * a, 2, 3)
				focal(p0, b, 16, 0, a); volume(end, 0, 14 + 3 * sin(s * 25), S1, A, a, 0.05); P.flare(end.x, end.y, 9 + 4 * sin(s * 40), A[4], A[5], a); burst(end, t - 0.05, 8, 130, b, 2.4, f)
				for i in few: motif(p0 + at(b, far_ * fposmod(s * 1.6 + float(i) / few, 1)), 7, a * 0.9, 0.6)
				focus = end; reach = 20
		"mines":
			var m := 3 + few + (2 if crowd else 0); m = _arms(m)
			for i in m:
				var c: Vector2 = stand(i, m)[0] * (36 if m > 2 else 28) * Vector2(1.1, 0.95); var here := 0.05 * i; var hit := 0.46 + 0.36 * _rnd(i, 8) if v < 0.4 else 0.45 + 0.34 * i / m; var u := _pop((t - here) * 8)
				if t < here: continue
				if t < hit:
					var beat := 0.5 + 0.5 * sin(s * (8 + 22 * t) + i); ground(c, 13 * u, 1); volume(c, 0, 13 * u, S1, A, 0.6, 0.45 - 0.2 * beat, 0, PI, 2 * K); hoop(c, 13 * u, B[4], 0.5 + 0.5 * beat); focal(c, ph + i, 11 * u, i); P.disc(c.x, c.y, 1 + 1.5 * beat, A[5]); P.glow(c.x, c.y, 16, A[4], 0.6 * beat * glow)
				else: impact(c, hit, 27 * big, 0.0, 1, i * 7.0); focus = c; reach = 22
		"cloud":
			var m := 4 + few; var x := minf(1, t * 3) * a; ground(O, 44, x)
			for i in m:
				var b := ph + i * 2.4; var c := at(b + 0.25 * sin(s * 0.9 + i) * K, 8 + 21 * sqrt(float(i) / m)) + Vector2(4 * sin(s * 1.3 + i * 2), 3 * cos(s * 1.1 + i)); var q := (25 + 9 * _rnd(i, 4)) * _fast(t * 3 - i * 0.12) * big; if q < 3: continue
				volume(c, 0, q, S1 if i % 3 else "smoke", A if i % 3 != 1 else B, 0.8 * x, 0.2 + 0.1 * sin(s * 3 + i) + (1 - a) * 0.6, 0, PI, 0.7 * K)
				if i < 2 + few: focal(c + at(s + i * 2.0, 6), b + s * 0.6 * K, 11 * _pop(t * 5 - i * 0.3), i, x * (0.55 + 0.35 * sin(s * 4 + i * 1.7)))
				var u := fposmod(s * 0.9 + _rnd(i, 6), 1.0); if u < 0.16: P.glow(c.x, c.y, 34, A[5], 0.7 * x * glow); stroke(seg(c, c + at(_rnd(i + int(s * 0.9), 7) * TAU, 24), 7, 3, i), 1.3, S2, B, x, 0, i)
			shed(func(u, _q): return at(u * 91, 42 * sqrt(fposmod(u * 7, 1))), 34, 9, 2, x)
		"web":
			var m := 7 + few; var q := 50 * _fast(t * 2.6) * big; flash(O, go * 0.5, 22); ground(O, q * 0.8, a); volume(O, 0, q * 0.9, S1, A, 0.4 * a, 0.5); var points_ := []; for i in m: points_.append(ph + (i + 0.6 * (_rnd(i, 3) - 0.5)) * TAU / m)
			for i in m:
				var b: float = points_[i]; var b2: float = points_[(i + 1) % m]; stroke(seg(O, at(b, q), 2, 2, i), 1.6, S1, A, a, 1, i)
				for k in 3: var y: float = [0.36, 0.64, 0.9][k]; var u := clampf(t * 5 - k * 0.6 - 0.4, 0, 1); if u > 0: var one := at(b, q * y); var two := at(b2, q * y); stroke(seg(one, one.lerp(two, u), 0) if two.length() < 1 else _sag(one, two, u), 1.1, S2, B, a * 0.95, 2, i * 3 + k)
				if i % 2 == 0: focal(at(b, q * 0.98), b, 9 * _pop(t * 5 - i * 0.1), i, a)
			focal(O, turn * 0.15, 17 * _pop(t * 5), 0, a); shed(func(u, _q): return at(points_[int(u * m) % m], q * fposmod(u * 13, 1)), 22, 7, 2, a)
		"mirror":
			# one becomes two, face to face; then they trade places and meet
			var far_ := 31 * _s((t - go * 0.6) * 4); var meet := 0.7; var u := _s((t - meet + 0.16) / 0.16); var d := at(0.35 * r.bend + PI * 0.5 * K * _s((t - 0.36) * 3.4), far_ * (1 - u)); gather(O, 34); flash(O, go, 26); burst(O, go, 20, 110, PI / 2, 1.0); burst(O, go, 20, 110, -PI / 2, 1.0, 9)
			if t < meet:
				var n_ := d.normalized().orthogonal(); if far_ > 3: stroke(seg(n_ * 44 * minf(1, e * 5), n_ * -44 * minf(1, e * 5), 3, 2, s * 5), 1.5, "light", B, 0.8, 0); stroke(seg(d, -d, 6 + sway * 0.4, 2, s * 7), 1.4, S2, B, 0.8, 2, 2)
				for y in [1, -1]: var c: Vector2 = d * y; var back := PackedVector2Array(); for j in 9: back.append(c.rotated(-0.09 * (8 - j) * K))
				for y in [1, -1]:
					var c: Vector2 = d * y; volume(c, 0, 23, S1 if y == 1 else S2, A if y == 1 else B, 0.7 * minf(1, t * 6), 0.35, 0, PI, 2.5 * K * y); shadow(c + Vector2(3, 4), 14, 0.35)
					if y == 1: focal(c, d.angle() + PI, 21 * _pop(t * 5), 0)
					else: var C := A; A = B; focal(c, d.angle(), 21 * _pop(t * 5), 0, 0.85); A = C
			else: impact(O, meet, 46 * big, 0.0, few); focal(O, ph, 25 * _pop((t - meet) * 7), 0, 1 - _s((t - meet) * 3.6))
		"whirl":
			var p0 := O; gather(p0, 34); flash(p0, go, 24); var m := [2, 3, 2, 3, 5, 3, 5][clampi(N, 0, 6)] as int; var spin := (e * 13 - 3 * e * e) * K; var q := (22 + 30 * _s(e * (1.4 if v < 0.6 else 0.8))) * _pop(e * 7) * big; volume(O, 0, 14, S2, B, 0.7 * a, 0.3, 0, PI, 6 * K)
			if t > go:
				ground(O, q * 0.9, a); volume(O, q * 0.45, q * 1.1, "smoke", A, 0.6 * a, 0.3, 0, PI, 5 * K)
				for i in m: var b := ph + i * TAU / m + spin; var tail: float = minf(4.6 / m, absf(spin)) * K; volume_path(arc(O, q, b - tail, b), 11 * Z, S1 if i % 2 == 0 else S2, A if i % 2 == 0 else B, a, 1, (1 - a) * 0.6); stroke(arc(O, q * 1.13, b - tail * 0.8, b), 1.8, "light", A, a, 1, i); stroke(arc(O, q * 0.72, b - tail * 0.7, b), 1.5, S2, B, a * 0.9, 1, i + 4); focal(at(b, q), b + PI / 2 * K, 17 - m, i, a)
				shed(func(u, _q): return at(u * 97, q), 30, 34, 2, a); for i in 3: burst(at(ph + i * 2.1, q), go + 0.1 + i * 0.16, 10, 120, ph + i * 2.1 + PI / 2 * K, 1.2, i * 6.0)
		_:
			gather(O, 40); impact(O, go, 54 * big, 0.0, few); if t > go: focal(O, turn * 0.3, 27 * _pop(e * 4), 0, a)

# ------------------------------------------------------------------ what a game has to know about a layout
## where the picture belongs: on the one who casts it, on the target, or along the way between them (from the first point to the second)
const PLACE := {"ring": "caster", "orbit": "caster", "form": "caster", "whirl": "caster", "enchant": "caster", "conjure": "caster", "mirror": "caster", "totem": "target", "fly": "way", "beam": "way", "cone": "way", "dash": "way", "blink": "way", "returning": "way", "chain": "way", "swing": "caster", "wave": "way", "link": "way", "lob": "way", "fan": "way", "fissure": "way", "sweep": "way"}
const WAY := {"fly": [-42, 30], "beam": [-52, 46], "cone": [-52, 48], "dash": [-46, 36], "blink": [-32, 29], "returning": [-38, 38], "chain": [-48, 46], "wave": [-46, 44], "link": [-44, 42], "lob": [-44, 18], "fan": [-50, 42], "fissure": [-54, 36], "sweep": [-48, 43]}
const SHOTS := ["fly", "lob", "fan", "returning", "chain"] # these also get the three short pieces
## the moments at which it touches something, 0-1 of the time that is shown
static func hits(q: Dictionary, rhythm: Array) -> Array:
	var let_go := clampf(q.wind_up, 0.14, 0.3); var few := clampi(int(q.copies), 1, 3); var many_ := int(q.copies); var o := [let_go + 0.06]
	match q.layout:
		"none": return []
		"fly": o = [0.62]
		"fall": o = [0.4] if q.pattern < 0.5 else range(1 + few).map(func(i): return 0.3 + 0.36 * i / (1 + few))
		"dash": o = [let_go + 0.28 * (1 - let_go)]
		"blink": o = [0.47]
		"trap": o = [0.58]
		"returning", "brand": o = [0.5]
		"chain": o = [0.19, 0.36, 0.53]
		"swing": o = [let_go + 0.08] + ([let_go + 0.34] if many_ > 2 else [])
		"link": o = [0.3]
		"conjure": o = [0.62]
		"enchant", "cage": o = [0.36]
		"lob": o = range(few if many_ < 4 else 4).map(func(i): return 0.56 + i * 0.075)
		"fan": o = [let_go + 0.46]
		"vortex": o = [0.74]
		"fissure": o = [let_go + 0.1, let_go + 0.25, let_go + (1 - let_go) * 0.46]
		"rain": o = [0.2, 0.32, 0.44, 0.56, 0.68]
		"mines": o = [0.5, 0.62, 0.74]
		"mirror": o = [0.7]
		"totem": o = [let_go + 0.1, let_go + 0.34, let_go + 0.58]
		"sweep", "whirl", "beam", "cloud", "field", "orbit": o = [let_go + 0.08, let_go + 0.26, let_go + 0.44]
	return o.map(func(x): return snappedf(Animator.unwarp(rhythm, minf(x, 0.95)), 0.001))

# ------------------------------------------------------------------ what the layouts are put together from
## how each kind of line behaves as a volume: texture, along, across, speed, rough, gain, alpha, kind (0 fire 1 liquid 2 smoke 3 void 4 pieces), light
const MATTER := {
	"flame": ["cloud", 1.1, 2.6, 70, 1.5, 1.5, 0.96, 0, 0.12], "bolt": ["vein", 1.0, 1.3, 120, 1.7, 0.85, 0.8, 0, 0.16], "liquid": ["cloud", 0.8, 1.2, 45, 0.7, 1.5, 0.92, 1, 0.05], "crystal": ["cell", 0.8, 0.9, 0, 0.8, 1.05, 0.95, 4, 0.08], "smoke": ["cloud", 0.9, 1.1, 30, 1.2, 1.5, 0.85, 2, 0.03],
	"light": ["cloud", 0.25, 3.2, 60, 1.5, 1.15, 0.7, 0, 0.18], "wind": ["cloud", 0.3, 5.0, 110, 2.2, 1.0, 0.6, 0, 0.05], "earth": ["cell", 1.3, 1.4, 0, 1.1, 1.5, 0.97, 4, 0.02], "vine": ["cell", 1.7, 2.2, 12, 1.4, 1.4, 0.95, 4, 0.05], "runes": ["vein", 0.8, 1.6, 40, 1.5, 1.1, 0.7, 0, 0.14], "void": ["cloud", 1.0, 1.5, 40, 1.2, 1.6, 0.96, 3, 0.06], "links": ["cell", 1.6, 2.0, 25, 1.5, 1.2, 0.9, 4, 0.06]}
func _matter(style: String, C: Array, a: float, gone: float) -> Painter.Matter:
	var d: Array = MATTER.get(style, MATTER.light); var m := Painter.Matter.new(); m.tex = Painter.weave[d[0]]; m.along = d[1]; m.across = d[2]; m.go = s * d[3] * r.speed + sd; m.rough = d[4] * (0.7 + 0.6 * r.ripple); m.gain = d[5]; m.gone = gone; m.alpha = d[6] * minf(1, a); m.kind = d[7]; m.shine = d[8] * glow * a; m.cool = maxf(0, gone) * 2.2; m.C = C; return m
func volume(c: Vector2, r0: float, r1: float, style: String, C: Array, a := 1.0, gone := 0.0, to := 0.0, wide := PI, swirl := 0.0) -> void:
	if a > 0.03 and gone < 1.2: P.radial(c.x, c.y, r0, r1, _matter(style, C, a, gone), to, wide, swirl)
func volume_path(p: PackedVector2Array, w: float, style: String, C: Array, a := 1.0, taper := 0, gone := 0.0) -> void:
	if a > 0.03 and gone < 1.2: P.path(p, w, _matter(style, C, a, gone), taper)
## something hits the ground: white flash, a ball of matter that swells and frays, a front that runs out, smoke, debris, a mark that stays
func impact(c: Vector2, when: float, big: float, half := 0.0, few := 2, z := 0.0) -> void:
	if t < when: return
	var u := (t - when) / maxf(0.34, 1 - when); var x := (t - when) * LENGTH; var wide := PI if half == 0 else 1.9; ground(c, big * 0.62, 1 - _s(u * 1.05 - 0.05)); volume(c, 0, big * (0.35 + 0.6 * _fast(u * 1.6)), "smoke", A, 0.5 * (1 - u), 0.1 + 0.7 * u)
	volume(c, 0, big * (0.3 + 0.55 * _fast(x / 0.3)), r.stroke, A, 1, _s(x / 0.75) * 1.15 - 0.15, 0, wide); var q := big * (0.3 + 0.72 * _fast(x / 0.5)); if x < 0.6: volume(c, q * 0.72, q, r.stroke_2, B, 0.9, _s(x / 0.6) * 0.9); hoop(c, q, A[5], 1 - x / 0.45); events(M.impact.ev, c, x / 0.8, big * M.wide, 1.0, z)
	flash(c, when, big * 0.75); burst(c, when, int(big * 0.75) + 6, big * 3.6, 0, TAU, z)
## the mark it leaves on the ground, and the light on it
func ground(c: Vector2, big: float, a: float) -> void:
	if a <= 0.03 or big < 3: return
	var m := _matter("smoke", [A[0], A[0].darkened(0.45), A[0].darkened(0.3), A[0], A[0], A[0]], 0.6 * a, 0.12); m.go = sd; m.shine = 0; P.radial(c.x, c.y, 0, big, m); P.glow(c.x, c.y, big * 1.3, A[2], 0.3 * a * glow); if big > 14: events(M.mark.ev, c, 0.6, big, 0.4 * a, 3.0, true)
func shadow(c: Vector2, big: float, a := 0.4) -> void: P.puff(c.x + 1, c.y + 3, big, Color(0.02, 0.01, 0.04), Color(0.02, 0.01, 0.04), a)
func hoop(c: Vector2, q: float, ink: Color, a: float) -> void:
	if a <= 0.03: return
	var m := maxi(12, int(q * 5)); for i in m: if _rnd(i / 3, 21) < 0.45 + a * 0.6: var w := at(i * TAU / m, q); P.px(c.x + w.x, c.y + w.y, ink, a)
## a thread between two points that hangs towards the middle, drawn as far as u
func _sag(from: Vector2, to: Vector2, u: float) -> PackedVector2Array:
	var o := PackedVector2Array(); var m := maxi(4, int(from.distance_to(to))); for i in int(m * u) + 1: var x := float(i) / m; o.append(from.lerp(to, x) * (1 - 0.32 * x * (1 - x)))
	return o
func _steel() -> Array: return [Color("14121f"), Color("353349"), Color("5d5f7a"), A[3].lerp(Color("8f96ad"), 0.6), A[4].lerp(Color("c3cad8"), 0.5), A[5]]
## the icon: the same things, large and still
func still() -> void:
	var S1: String = r.stroke; var S2: String = r.stroke_2; var w: float = 5 + 3 * r.phase; var arms: bool = r.get("shows", "") == "weapons"; var steady: bool = "turn" in _part("bodies").get("words", []); var tilt := -0.75 if not steady else ph * 0.1
	glow *= 0.3; P.glow(0, 0, 66, A[2], 0.45)
	match int(v * 5):
		0: stroke(arc(Vector2.ZERO, 40, ph, ph + 4.6), w, S1, A, 0.9, 0); stroke(arc(Vector2.ZERO, 46, ph + 3, ph + 6), 3, S2, B, 0.8, 0, 3)
		1: for i in 7: stroke(seg(at(ph + i * TAU / 7, 20), at(ph + i * TAU / 7, 52), r.bend * 14), w * 0.7, S1 if i % 2 == 0 else S2, A if i % 2 == 0 else B, 0.9, 0, i)
		2: stroke(seg(at(tilt + PI, 52), at(tilt, 46), 10, 2, ph), w * 1.3, S1, A, 0.9, 1); stroke(seg(at(tilt + PI, 50), at(tilt, 46), -14, 3, ph), 3, S2, B, 0.8, 1, 3)
		3: for i in 3: stroke(arc(Vector2.ZERO, 12, ph + i * TAU / 3, ph + i * TAU / 3 + 2.6, 38), w, S1 if i < 2 else S2, A if i < 2 else B, 0.9, 1, i)
		_: stroke(arc(Vector2.ZERO, 43, 0, TAU), w * 0.6, S2, B, 0.9, 2); stroke(seg(Vector2(-40, 30), Vector2(40, -30), 16, 2, ph), w, S1, A, 0.8, 0, 2)
	var L := {"fill": 0.95, "surf": _part("surfaces").get("tone", PackedByteArray()), "grain": r.grain * 0.7, "bend": r.bend * 0.4, "teeth": r.teeth}
	for i in P.light.size(): P.light[i] *= 0.55
	for i in P.col.size(): P.col[i] = Color(P.col[i].r * 0.72, P.col[i].g * 0.72, P.col[i].b * 0.72, P.col[i].a) # what is behind steps back
	if arms: P.part(_part("weapons"), 0, 0, -0.78, 56, 56, _steel() if r.layout == "enchant" else A, L.merged({"bend": 0.0, "teeth": 0.0}, true)); P.part(_part("motifs"), 26, 26, 0, 17, 17, B, {"fill": 0.9}); return
	if r.join in ["under", "tail", "turns into"]: P.part(_part("motifs"), 0, 0, 0, 56, 56, B, {"fill": 0.25, "rim": 0.7})
	var m := clampi(N, 1, 3) if r.join != "mirrored" else 1; var st: float = pow(r.stretch, 0.6)
	if r.join == "mirrored": P.part(_part("bodies"), 0, 0, PI - tilt, 44 * st, 44 / st, B, L)
	for i in m: var x := i - (m - 1) / 2.0; P.part(_part("bodies"), x * 24, absf(x) * 9, tilt + x * 0.35, (46 if m == 1 else 35) * st, (46 if m == 1 else 35) / st, A, L)
	if r.join in ["satellites", "alternate"]: P.part(_part("motifs"), 32, 32, 0, 20, 20, B, {"fill": 0.95}); P.part(_part("motifs"), -34, -32, 0, 14, 14, B, {"fill": 0.95})
	if r.join in ["inside", "tip"]: var q := 26 if r.join == "tip" else 0; P.part(_part("motifs"), q, -q, 0, 21, 21, B, {"fill": 0.95})
	for i in 7: var q := at(_rnd(i) * TAU, 36 + 16 * _rnd(i, 2)); P.cross(q.x, q.y, 1 + i % 3, A[4], A[5])
# ------------------------------------------------------------------ the pieces a skill is played with in the game
## Drawn one by one and without a glow around them: what they do is the player's job (spell_player.gd). 1 unit is 1 pixel; `big` is half the size.
func piece(kind: String, big: float) -> void:
	var S1: String = r.stroke; var S2: String = r.stroke_2; var w := s * TAU / (0.2 * LENGTH); glow *= 0.3; Z = 1.0
	match kind:
		"thing":
			# its element licks backwards from it, so that it is made of something and has a direction
			var m := 2 + int(r.phase * 3)
			for i in m: var y := (i - (m - 1) / 2.0) / m * big * 1.1; stroke(seg(Vector2(-big * 1.25, y * 1.25), Vector2(big * 0.1, y * 0.7), 3, 2, i), 1.6 + big * 0.07, S1 if i % 2 == 0 else S2, A if i % 2 == 0 else B, 0.85, 1, i)
			_body("bodies", big * 0.92, w); if r.join in ["satellites", "inside", "alternate"]: P.part(_part("motifs"), 0, 0, 0, big * 0.34, big * 0.34, B, {"fill": 0.95})
			if r.join == "tip": P.part(_part("motifs"), big * 0.72, 0, 0, big * 0.36, big * 0.36, B, {"fill": 0.9})
		"creature": _body("bodies", big, w)
		"weapon": P.part(_part("weapons"), 0, 0, 0, big, big, _steel(), {"fill": 1.0, "surf": _part("surfaces").get("tone", PackedByteArray()), "grain": r.grain * 0.4}); stroke(seg(Vector2(-big * 0.1, 0), Vector2(big * 0.95, 0), 4, 3, 1), 1.4, S1, A, 0.55, 0, 2)
		"motif": P.part(_part("motifs"), 0, 0, 0, big, big, B, {"fill": 0.9, "surf": _part("surfaces").get("tone", PackedByteArray()), "grain": r.grain * 0.5, "bend": 0.12 * sin(w)})
		"bit":
			match S1:
				"flame", "liquid", "void": volume_path(seg(Vector2(-big, 0), Vector2(big * 0.75, 0), 2, 2, 0), big * 0.75, S1, A, 1, 1)
				"smoke": volume_path(seg(Vector2(-big, 0), Vector2(big, 0), 2, 1, 0), big * 0.9, S1, A, 0.9, 0)
				"bolt": stroke(seg(Vector2(-big, 0), Vector2(big, 0)), 2, S1, A, 1, 2)
				"crystal": P.shard(-big, 0, 0, big * 2, big * 0.5, A)
				"light", "wind": stroke(seg(Vector2(-big * 1.1, 0), Vector2(big, 0), big * 0.5, 2, 0), big * 0.4, S1, A, 1, 1); P.disc(big * 0.8, 0, 1.5, A[5])
				_: P.part(_part("bits"), 0, 0, 0.15 * sin(w), big, big, A, {"fill": 0.95})
		"patch": _patch(big)
		"hit": _spray(big)
func _body(role: String, big: float, w: float) -> void:
	var st: float = pow(r.stretch, 0.5); var look := _look(1.0); look.fill = 0.92; look.gone = r.holes * 0.25; look.bend = r.bend * 0.25 + 0.12 * sin(w); look.teeth = r.teeth * 0.6; P.part(_part(role), 0, 0, 0, big * minf(st, 1.15), big / maxf(st, 0.85), A, look)
## one ribbon of its element, for trails, ropes, beams, nets …; the ends lie outside
func strip(second := false) -> void:
	glow *= 0.3; var C := B if second else A; var y: String = r.stroke_2 if second else r.stroke; stroke(seg(Vector2(-90, 0), Vector2(90, 0), 3 if second else 5, 3, 1), 3.2 if second else 7.0, y, C, 1, 2, 1)
	if not second and y in ["light", "wind", "runes", "smoke"]: stroke(seg(Vector2(-90, 0), Vector2(90, 0), 6, 4, 2), 1.5, r.stroke_2, B, 0.8, 2, 4)
## what its element does to the ground: never a round spot
func _patch(big: float) -> void:
	var S1: String = r.stroke; var C := A; var m := 5 + int(r.phase * 3); var spot := func(i: int) -> Vector2: return at(ph + i * 2.4, big * 0.62 * sqrt((i + 0.3) / m)) * Vector2(1.25, 0.8)
	match S1:
		"crystal": for i in m + 4: var p: Vector2 = spot.call(i % (m + 1)); P.shard(p.x, p.y, ph + i * 1.9, big * (0.3 + 0.35 * _rnd(i)), big * 0.1, C)
		"vine": for i in m: var a := ph + i * 2.1; stroke(seg(at(a, big * 0.9), at(a + 2.2 + _rnd(i), big * (0.5 + 0.4 * _rnd(i, 3))), big * 0.5, 2, i), 2.6, S1, C, 0.95, 0, i)
		"runes": for i in m + 2: var p: Vector2 = spot.call(i); P.part(_part("bits" if i % 3 else "motifs"), p.x, p.y, 0, big * 0.2, big * 0.2, C if i % 3 else B, {"fill": 0.4 + 0.5 * absf(sin(s * 8 + i)), "a": 0.9})
		"links": for i in 4: var a := ph + i * 0.9; stroke(seg(at(a, big), at(a + PI + 0.5, big * 0.9), 5, 2, i), 2.2, S1, C, 0.9, 2, i)
		"bolt": for i in m: stroke(seg(spot.call(i), spot.call((i * 2 + 1) % m)), 1.6, S1, C, 0.9, 2, i)
		"light", "wind": for i in m: var p: Vector2 = spot.call(i); stroke(seg(p - Vector2(big * 0.5, 0), p + Vector2(big * 0.5, 0), big * 0.25, 2, i), 2.0, S1, C, 0.8, 0, i)
		"earth":
			for i in m: var p: Vector2 = spot.call(i); P.part(parts.bits.get("chip", _part("bits")), p.x, p.y, _rnd(i) * TAU, big * 0.34, big * 0.28, C, {"fill": 1.0, "rim": 0.6})
			for i in 4: _ink(Vector2.ZERO, at(ph + i * 1.7, big * 0.95), C[0], 0.9, i)
		_:
			for i in m: var p: Vector2 = spot.call(i); volume(p, 0, big * (0.34 + 0.2 * _rnd(i, 2)), S1, C, 0.92, 0.1)
			if S1 == "flame": for i in 4: var p: Vector2 = spot.call(i + 1); volume_path(seg(p, p + Vector2(big * 0.1, -big * 0.55), 3, 1, i), big * 0.17, S1, C, 1, 0)
## its element splashes on in the direction of a blow
func _spray(big: float) -> void:
	var x := clampf((t - 0.02) / 0.9, 0, 1); var a := 1 - _s((x - 0.45) / 0.55); var far := big * (0.25 + 0.75 * _fast(x * 1.3)); var S1: String = r.stroke; var m := 4 + int(r.pattern * 4)
	if x < 0.25: P.flare(-big * 0.5, 0, big * 0.5 * (1 - x * 3), A[4], Color.WHITE, 1)
	for i in m:
		var b: float = (i / (m - 1.0) - 0.5) * (1.1 + r.phase * 0.9) + (_rnd(i) - 0.5) * 0.25; var l := far * (0.6 + 0.6 * _rnd(i, 1)); var from := Vector2(-big * 0.55, 0); var p := from + at(b, l * 1.25); var q := from + at(b, l * 1.25 * smoothstep(0.15, 1.0, x) * 0.85)
		match int(v * 4):
			0: stroke(seg(q, p, 4, 2, i), 1.5 + big * 0.06, S1, A, a, 1, i)
			1: P.part(_part("bits"), p.x, p.y, b + x * 5, big * 0.2, big * 0.2, A, {"fill": 0.95, "a": a}); P.line(q.x, q.y, p.x, p.y, A[3], 0, 0.6 * a)
			2: P.shard(q.x, q.y, b, q.distance_to(p) + 3, big * 0.09, A if i % 2 else B, a)
			_: stroke(arc(from, l * 1.1, b - 0.16, b + 0.16), 2.0, S1, A if i % 2 else B, a, 0, i); P.line(q.x, q.y, p.x, p.y, A[4], 0, 0.7 * a)
	for i in 8: var b := (_rnd(i, 5) - 0.5) * 2; var p := Vector2(-big * 0.5, 0) + at(b, far * (0.8 + 0.9 * _rnd(i, 6))); loose(r.loose[i % r.loose.size()], p, b, 20 * (1 - x), a, i, x * 0.5)
