extends RefCounted
## THE ANIMATION ALGORITHM. The spell algorithm says what a skill does, the art algorithm gives it parts and colours; this one makes it move.
## It knows no spell and no picture, only the lists in animation/ and art-motions.txt: it takes one piece of every kind, the ones that suit the
## words of the spell most often, and lays them over each other. A drawn part, a picture of yours and a sheet of frames all move the same way.
const DIR := "res://spell-creator/animation/"
const EVENTS := ["gathers", "releases", "impacts", "accents", "marks"]
const LISTS := ["moves", "entrances", "exits", "rhythms", "paths", "formations"] + EVENTS
## what a spell gets: which list each piece comes from
const NEEDS := {"move": "moves", "move_2": "moves", "enter": "entrances", "exit": "exits", "rhythm": "rhythms", "path": "paths", "path_2": "paths", "formation": "formations", "gather": "gathers", "release": "releases", "release_2": "releases", "impact": "impacts", "accent": "accents", "accent_2": "accents", "mark": "marks"}
const USUAL := {"out": 0.0, "pace": "fast"}
var lists := {} # list -> { name -> piece }
var used := {} # "moves/Spin" -> how many spells use it
var strange: Array = [] # lines that could not be read, for the check

func _init() -> void:
	for l in LISTS: lists[l] = {}
	for l in LISTS:
		for t in FileAccess.get_file_as_string("res://spell-creator/art-motions.txt" if l == "moves" else DIR + l + ".txt").split("\n"):
			t = t.strip_edges(); var i := t.find(":"); if t == "" or t.begins_with("#"): continue
			var n := t if i < 0 else t.left(i).strip_edges(); lists[l][n] = _piece(l, n, "" if i < 0 else t.substr(i + 1))
func _piece(l: String, n: String, text: String) -> Dictionary:
	var p := {"suits": [], "ch": {}, "ev": [], "pts": PackedVector2Array(), "o": {}}
	for q in text.split(";", false):
		var w := q.strip_edges().split(" ", false); if w.is_empty(): continue
		if w[0] == "suits": p.suits = Array(q.strip_edges().substr(6).split(",")).map(func(x): return x.strip_edges().to_lower()); continue
		match l:
			"moves": p.ch[w[0]] = [w[1] if w.size() > 1 else "wave", _f(w, 2, 0.1), _f(w, 3, 1.0)]; if not w[0] in CHANNELS or not w[1] in CURVES: strange.append("%s: %s" % [l, q])
			"entrances", "exits": p.ch[w[0]] = [_f(w, 1, 1.0), w[2] if w.size() > 2 else "ease"]; if not w[0] in CHANNELS or not p.ch[w[0]][1] in WAYS: strange.append("%s: %s" % [l, q])
			"rhythms": for x in q.split(",", false): p.pts.append(Vector2(float(x.get_slice(">", 0)), float(x.get_slice(">", 1))))
			"paths": p.o = {"curve": w[0], "bends": _f(w, 1, 1), "amp": _f(w, 2, 1), "flow": _f(w, 3, 0)}; if not w[0] in CURVES: strange.append("%s: %s" % [l, q])
			"formations": p.o[w[0]] = Vector2(float(w[1].get_slice(">", 0)), float(w[1].get_slice(">", 1))) if w[0] == "out" else float(w[1]) if w.size() > 1 and w[1].is_valid_float() else w[1] if w.size() > 1 else "yes"
			_: p.ev.append(_event(l, w))
	return p
static func _f(w: PackedStringArray, i: int, other: float) -> float: return float(w[i]) if i < w.size() and w[i].is_valid_float() else other
func _event(l: String, w: PackedStringArray) -> Dictionary:
	var e := {"what": w[0], "n": 1, "a": 0.2, "b": 1.0, "turn": 0.0, "line": 1.3, "size": 0.16, "wait": 0.0, "for": 1.0, "wide": 0.3, "two": false, "hot": false, "pace": "ease" if l == "gathers" else "even" if l in ["accents", "marks"] else "fast", "fade": "in" if l == "gathers" else "hold" if l == "marks" else "both" if l == "accents" else "out"}; var i := 1
	if not w[0] in WHAT: strange.append("%s: %s" % [l, w[0]])
	while i < w.size():
		if w[i] == "two" or w[i] == "hot": e[w[i]] = true
		elif ">" in w[i]: e.a = float(w[i].get_slice(">", 0)); e.b = float(w[i].get_slice(">", 1))
		elif w[i].is_valid_float(): e.n = int(w[i])
		elif e.has(w[i]) and i + 1 < w.size(): e[w[i]] = float(w[i + 1]) if w[i + 1].is_valid_float() else w[i + 1]; i += 1
		else: strange.append("%s: %s" % [l, w[i]])
		i += 1
	return e

# ------------------------------------------------------------------ choosing
## one piece of every kind. `wish`: words of the spell and how much each matters, the same the pictures are chosen by
func plan(wish: Dictionary, rng: RandomNumberGenerator, own := {}) -> Dictionary:
	var a := {}
	for k in NEEDS: var n: String = own.get(k, ""); a[k] = n if lists[NEEDS[k]].has(n) else pick(NEEDS[k], wish, rng, a.values())
	if rng.randf() < 0.45 and lists.accents.has("Nothing"): a.accent_2 = "Nothing" # room to breathe
	a.mix = snappedf(rng.randf_range(0.2, 0.6), 0.01); a.pace = snappedf(rng.randf_range(0.8, 1.25), 0.01); a.wide = snappedf(rng.randf_range(0.75, 1.3), 0.01); a.loose = snappedf(rng.randf_range(0.3, 1.0), 0.01); return a
func pick(l: String, wish: Dictionary, rng: RandomNumberGenerator, not_these := []) -> String:
	var names: Array = lists[l].keys(); var w := []; var sum := 0.0
	for n in names:
		var fit := 0.0; for t in lists[l][n].suits: fit += wish.get(t, 0.0)
		var x: float = 0.0 if n in not_these else (0.4 + minf(fit, 8.0)) / (1.0 + 0.2 * used.get(l + "/" + n, 0)); w.append(x); sum += x
	var r := rng.randf() * sum
	for i in names.size(): r -= w[i]; if r <= 0 and w[i] > 0: return names[i]
	return names[0] if names.size() else ""
func count(a: Dictionary, by := 1) -> void: for k in NEEDS: if a.has(k): var u: String = NEEDS[k] + "/" + a[k]; used[u] = used.get(u, 0) + by
## the pieces themselves, for drawing; a piece that was deleted from its list is simply missing
func pieces(a: Dictionary) -> Dictionary:
	var o := {"mix": a.get("mix", 0.4), "pace": a.get("pace", 1.0), "wide": a.get("wide", 1.0), "loose": a.get("loose", 0.6)}
	for k in NEEDS: o[k] = lists[NEEDS[k]].get(a.get(k, ""), EMPTY)
	return o
const EMPTY := {"suits": [], "ch": {}, "ev": [], "pts": [], "o": {}}
## in words, for the screen
func tell(a: Dictionary) -> String: return "arrives: %s · moves: %s + %s · leaves: %s · rhythm: %s\ngathers: %s · lets go: %s + %s · strikes: %s\naround it: %s + %s · stands as: %s · lines: %s + %s · on the ground: %s" % ["enter", "move", "move_2", "exit", "rhythm", "gather", "release", "release_2", "impact", "accent", "accent_2", "formation", "path", "path_2", "mark"].map(func(k): return str(a.get(k, "-")).to_lower())
## how many different animations the lists can make
func ways() -> float:
	var n := 1.0; for k in NEEDS: n *= lists[NEEDS[k]].size()
	return n

# ------------------------------------------------------------------ moving. Everything below is only numbers and may run on many threads
const CHANNELS := ["x", "y", "turn", "size", "stretch", "gone", "round", "far"]
const CURVES := ["wave", "line", "saw", "tri", "beat", "pop", "noise", "jitter", "hop", "swing", "step", "drop", "flip", "once"]
const WAYS := ["ease", "fast", "slow", "pop", "bounce", "snap", "steps", "elastic", "swirl"]
const WHAT := ["hoop", "ripples", "dots", "shape", "star", "rays", "arcs", "spiral", "arms", "cracks", "streaks", "bits", "motifs", "bodies", "glints", "motes", "flare", "glow", "ball", "band", "smoke", "rose", "web", "cog", "lash", "chevrons", "orbit"]
static func _rnd(i: float, z: float) -> float: return fposmod(sin(i * 127.1 + z * 311.7) * 43758.5453, 1.0)
static func ease_(q: float) -> float: q = clampf(q, 0, 1); return q * q * (3 - 2 * q)
## z counts turns of the curve; most run between -1 and 1
static func curve(kind: String, z: float, seed_ := 0.0) -> float:
	match kind:
		"wave": return sin(z * TAU)
		"line": return z
		"saw": var f := fposmod(z, 1); return f / 0.8 * 2 - 1 if f < 0.8 else 1 - (f - 0.8) / 0.2 * 2
		"tri": return absf(fposmod(z, 1) * 4 - 2) - 1
		"beat": var f := fposmod(z, 1); return exp(-pow((f - 0.15) * 14, 2)) + 0.6 * exp(-pow((f - 0.38) * 12, 2))
		"pop": return pow(absf(sin(z * PI)), 10)
		"noise": var i := floorf(z); return lerpf(_rnd(i, seed_), _rnd(i + 1, seed_), ease_(z - i)) * 2 - 1
		"jitter": return _rnd(floorf(z * 14), seed_) * 2 - 1
		"hop": return absf(sin(z * PI))
		"swing": return sin(sin(z * TAU) * 1.4) / 0.985
		"step": var i := floorf(z); return i + ease_((z - i) * 4)
		"drop": var f := fposmod(z, 1); return f * f if f < 0.85 else 0.7225 * (1 - (f - 0.85) / 0.15)
		"flip": return clampf(sin(z * TAU) * 4, -1, 1)
		"once": return 1 - ease_(z)
	return 0.0
## from 0 to 1, in its own way
static func way(kind: String, q: float) -> float:
	q = clampf(q, 0, 1)
	match kind:
		"fast": return 1 - pow(1 - q, 3)
		"slow": return q * q * q
		"even": return q
		"pop": return 1 + 2.7 * pow(q - 1, 3) + 1.7 * pow(q - 1, 2)
		"snap": return ease_((q - 0.35) * 3.4)
		"steps": return floorf(q * 5) / 5 if q < 1 else 1.0
		"elastic": return 1 - pow(2, -9 * q) * cos(q * 14) if q < 1 else 1.0
		"bounce": var b := 1 - absf(cos(q * PI * 2.5)) * pow(1 - q, 1.6); return b if q < 1 else 1.0
		"swirl": return sin(q * PI / 2)
	return ease_(q)
## when the moment `t` of a spell comes, by its rhythm; and back
static func warp(p, t: float) -> float:
	for i in range(1, p.size()): if t <= p[i].x: return lerpf(p[i - 1].y, p[i].y, (t - p[i - 1].x) / maxf(p[i].x - p[i - 1].x, 0.001))
	return t
static func unwarp(p, t: float) -> float:
	for i in range(1, p.size()): if t <= p[i].y: return lerpf(p[i - 1].x, p[i].x, (t - p[i - 1].y) / maxf(p[i].y - p[i - 1].y, 0.001))
	return t
## what one part does at this instant → x, y (in its own size), turn (radians), size, stretch, gone.
## s: seconds; q: 0-1 arriving; o: 0-1 leaving; i: which copy, so that no two move alike
static func part(a: Dictionary, s: float, q: float, o: float, i: int, seed_: float, speed: float, side: int) -> Array:
	var v := {"x": 0.0, "y": 0.0, "turn": 0.0, "size": 0.0, "stretch": 0.0, "gone": 0.0, "round": 0.0, "far": 0.0}
	for k in 2:
		var m: Dictionary = a.move if (k + i) % 2 == 0 else a.move_2; var much: float = 1.0 if k == 0 else a.mix
		for c in m.ch: var d: Array = m.ch[c]; v[c] += much * d[1] * curve(d[0], s * d[2] * a.pace * speed * (0.85 + 0.3 * _rnd(i, seed_)) + (0.0 if d[0] in ["once", "line"] else _rnd(i, seed_ + 5) * a.loose), seed_ + i + k * 9)
	if q < 1: for c in a.enter.ch: var d: Array = a.enter.ch[c]; v[c] += d[0] * (1 - way(d[1], q))
	if o > 0: for c in a.exit.ch: var d: Array = a.exit.ch[c]; v[c] += d[0] * way(d[1], o)
	# nothing alive is ever quite still or quite even
	var life := s * 0.7 + i * 3.7; var x: float = v.x + 0.03 * curve("noise", life, seed_ + 31); var y: float = v.y + 0.03 * curve("noise", life, seed_ + 37)
	if v.round or v.far: var r: float = 0.24 * minf(1, absf(v.round) * 3) + v.far * 0.45; var w: float = v.round * TAU * side + i * 2.4; x += cos(w) * r; y += sin(w) * r
	return [clampf(x, -2.5, 2.5), clampf(y, -2.5, 2.5), v.turn * TAU * side, clampf((1 + v.size) * (1 + 0.025 * curve("noise", life, seed_ + 41)) * (0.92 + 0.16 * _rnd(i, seed_ + 43)), 0.05, 2.6), clampf(1 + v.stretch, 0.12, 2.2), clampf(v.gone, 0, 1.0)]
## where piece i of m stands: x and y from -1 to 1, and which way it looks
static func place(f: Dictionary, i: int, m: int, from: float, seed_: float) -> Array:
	var o: Dictionary = f.o; var u := float(i) / maxi(m - 1, 1) if m > 1 else 0.5; var mess: float = o.get("mess", 0.0); var j := Vector2(_rnd(i, seed_ + 51) - 0.5, _rnd(i, seed_ + 53) - 0.5) * mess; var p: Vector2
	if o.has("line"): var x := u * 2 - 1; p = (Vector2(x * 1.05, o.get("bow", 0.0) * (x * x - 0.5)) + j).rotated(from)
	else:
		var out: Vector2 = o.get("out", Vector2.ONE); var span: float = o.get("span", 1.0); var w: float = from + TAU * (fposmod(i * o.step, 1.0) * span if o.has("step") else float(i) / maxi(m, 1) if span >= 1 else (u - 0.5) * span); p = Vector2.from_angle(w) * lerpf(out.x, out.y, u) + j
	return [p, {"in": p.angle() + PI, "along": p.angle() + PI / 2, "free": from + _rnd(i, seed_ + 57) * mess * 2}.get(o.get("face", "out"), p.angle())]
