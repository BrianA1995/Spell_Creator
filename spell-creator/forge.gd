extends RefCounted
## THE PART MAKER. Draws brand-new parts by itself: runes, crystals and weapons. A number (the seed) and the options go in, a grey picture
## comes out, pointing right, bright = hot. The same number and options always give the same picture. No pictures are read here.
##   rules of the kind → shapes with random measures → fitted to the frame → pixels, shaded → cracks, outline, shades
const Style := preload("res://spell-creator/style.gd")
const KINDS := ["Runes", "Crystals", "Weapons", "Shapes"]
var o: Dictionary; var seed_ := 0; var rng := RandomNumberGenerator.new(); var layers: Array = []; var words: Array = []; var name_ := ""
var n := 128; var tone: PackedFloat32Array; var solid: PackedByteArray; var far: PackedFloat32Array

## → { image, words (what it is about), name }
static func make(kind: String, seed_no: int, options: Dictionary) -> Dictionary:
	var f = load("res://spell-creator/forge.gd").new(); f.o = options.duplicate(); f.seed_ = seed_no
	f._on("self") # every part has a character of its own, around what the sliders say
	for k in ["complex", "thick", "sharp", "curves", "facets", "lean", "length", "ornament"]: f.o[k] = clampf(f.o[k] + f.rng.randf_range(-0.4, 0.4) * f.o.wild, 0, 1)
	match kind:
		"Runes": f._rune()
		"Crystals": f._crystal()
		"Shapes": f._drawn(f._choice("shape") if options.get("creature", "") == "" else options.creature)
		_: f._weapon()
	var im: Image = f._render()
	if kind == "Runes" and not options.has("thinner"): # so full of lines that it became a blot: once more with finer lines
		var d := im.get_data(); var on := 0; for i in range(3, d.size(), 16): if d[i] > 0: on += 1
		if on > 4096 * 0.44: return make(kind, seed_no, options.merged({"thinner": true, "thick": options.thick * 0.35, "complex": options.complex * 0.7}, true))
	return {"image": im, "words": f.words, "name": f.name_}

# ------------------------------------------------------------------ dice. Every piece has its own, so moving one slider leaves the other pieces alone
func _on(piece: String) -> void: rng.seed = ("%d %s" % [seed_, piece]).md5_text().left(15).hex_to_int()
## between two measures: the middle when wildness is 0, anything when it is 1
func _f(a: float, b: float) -> float: return lerpf((a + b) / 2, rng.randf_range(a, b), o.wild)
func _yes(chance: float) -> bool: return rng.randf() < chance
func _pick(a: Array): return a[rng.randi() % a.size()]
func _choice(k: String, piece := "") -> String:
	_on("choice " + k + piece); var all: Array = Style.ALL[k][3]; return o[k] if o[k] != "Any" else all[1 + rng.randi() % (all.size() - 1)]
static func at(a: float, r: float) -> Vector2: return Vector2(cos(a), sin(a)) * r

# ------------------------------------------------------------------ shapes. Layers with the same `one` melt into one piece
func _poly(p: Array, t: float, more := {}) -> void: layers.append({"p": PackedVector2Array(p), "tone": t, "w": 0.0}.merged(more, true))
func _line(p: Array, w: float, t: float, more := {}) -> void: layers.append({"p": PackedVector2Array(p), "tone": t, "w": w, "w1": w}.merged(more, true))
func _dot(c: Vector2, r: float, t: float, more := {}) -> void: _line([c, c + Vector2(0.001, 0)], r, t, more)
func _circle(c: Vector2, r: float, w: float, t: float, a0 := 0.0, a1 := TAU, more := {}) -> void: _line(range(33).map(func(i): return c + at(lerpf(a0, a1, i / 32.0), r)), w, t, more)
## rounds the corners off, more the less sharp it should be
func _soft(p: Array) -> Array:
	if o.sharp > 0.5: return p
	var q: float = 0.28 * (1 - o.sharp * 2)
	for k in 2:
		var s := []
		for i in p.size(): var a: Vector2 = p[i]; var b: Vector2 = p[(i + 1) % p.size()]; s.append(a.lerp(b, q)); s.append(b.lerp(a, q))
		p = s
	return p
func _curve(a: Vector2, c: Vector2, b: Vector2) -> Array: return range(13).map(func(i): var u: float = i / 12.0; return a.lerp(c, u).lerp(c.lerp(b, u), u))
func _spike(p: Vector2, turn: float, l: float, w: float, t: float, more := {}) -> void: var s := at(turn + PI / 2, w); _poly([p + s, p + at(turn, l), p - s], t, more)

# ------------------------------------------------------------------ runes: lines between the points of a grid
# Every star is mirrored too, thorns included, and a free rune always has a stave and no level lines. Together these make hooked crosses and pinwheels
# impossible, which must never turn up by chance. Keep these rules when changing this; art_check looks for it.
func _rune() -> void:
	var frame := _choice("frame"); var way := _choice("mirror"); var ends := _choice("ends"); var one := {"one": "rune"}; words = ["rune", "magic", "arcane", "ancient", "secret"]; name_ = "rune"
	if o.even >= 0.95 and way == "Free" and o.mirror == "Any": way = "Mirrored"
	_on("grid"); var g := 2 + roundi(o.complex * 2 + _f(-0.4, 0.4)); var turns := int(way.right(1)) if way.begins_with("Star") else 0
	var size: float = 0.98 if frame == "None" else {"Triangle": 0.42, "Diamond": 0.56, "Square": 0.68, "Double circle": 0.6}.get(frame, 0.7); var w: float = lerpf(0.035, 0.12, o.thick) * lerpf(0.8, 1.0, size) * (0.72 if turns else 1.0); var pts: Array = []; var start: Vector2
	if turns:
		# points around the middle, one slice of the cake
		pts.append(Vector2.ZERO); start = Vector2.ZERO; words.append("turn")
		for i in range(1, g + 1): for j in 2: pts.append(at(j * PI / turns - PI / 2, size * i / g))
	else:
		var wide := _f(0.6, 0.95)
		for x in g + 1: for y in g * 2 + 1:
			var p: Vector2 = Vector2((float(x) / g) * wide, float(y) / g - 1) * size
			pts.append(p)
			if way == "Free" and x > 0: pts.append(Vector2(-p.x, p.y))
		if way == "Mirrored twice": pts = pts.filter(func(p): return p.y <= 0.001)
		start = pts.filter(func(p): return absf(p.x) < 0.001)[rng.randi() % (g + 1)]
	var lines := []; var used := [start]; var cell: float = size / g
	if not turns and (way == "Free" or _yes(0.75)): var a := Vector2(0, -size); var b := Vector2(0, 0 if way == "Mirrored twice" else size); lines.append([a, b, 0.0]); used = [a, b, Vector2(0, a.lerp(b, 0.5).y)]
	var want := (2 + roundi(o.complex * 3)) if turns else 3 + roundi(o.complex * 5 + _f(0, 2)); var tries := 0
	while lines.size() < want and tries < 220:
		tries += 1; _on("line %d" % tries); var a: Vector2 = _pick(used); var b: Vector2 = _pick(pts); var d := a.distance_to(b)
		if d < cell * 0.6 or d > cell * 2.3 or (way == "Free" and absf(a.y - b.y) < cell * 0.3): continue
		var clash := false
		for l in lines:
			# no line on top of another, or squeezed against it
			var m := (a + b) / 2; var c := Geometry2D.get_closest_point_to_segment(m, l[0], l[1]); if c.distance_to(m) < maxf(cell * 0.3, w * 2.0) * (1.0 if tries < 90 else 0.6): clash = true
		if clash: continue
		lines.append([a, b, (_f(0.25, 0.5) * (1 if _yes(0.5) else -1)) if _yes(o.curves) else 0.0]); used.append(b)
	var copies := []
	for k in maxi(turns, 1): copies.append(Transform2D(k * TAU / maxi(turns, 1), Vector2.ZERO))
	if turns: for k in turns: copies.append(copies[k] * Transform2D.FLIP_X)
	if way.begins_with("Mirrored"): copies.append(Transform2D.FLIP_X)
	if way == "Mirrored twice": copies.append(Transform2D.FLIP_Y); copies.append(Transform2D.FLIP_X * Transform2D.FLIP_Y)
	for i in lines.size():
		var a: Vector2 = lines[i][0]; var b: Vector2 = lines[i][1]; var c: Vector2 = (a + b) / 2 + (b - a).orthogonal() * lines[i][2]; var loose := true; _on("end %d" % i); var barb: bool = _yes(o.spikes); var side := 1.0 if _yes(0.5) else -1.0
		for k in lines.size(): if k != i and (b.distance_to(lines[k][0]) < 0.02 or b.distance_to(lines[k][1]) < 0.02): loose = false
		for T in copies:
			var A: Vector2 = T * a; var B: Vector2 = T * b; var C: Vector2 = T * c; var turn := (B - C).angle(); _line(_curve(A, C, B), w, 0.95, one.merged({"w1": w * (1 - 0.75 * o.sharp)} if loose and ends == "Points" else {}))
			if loose:
				match ends:
					"Dots": _dot(B, w * 1.9, 0.95, one)
					"Bars" when way != "Free": var s := at(turn + PI / 2, w * 2.6); _line([B - s, B + s], w * 0.8, 0.95, one)
					"Forks":
						for q in [-0.7, 0.7]: _line([B, B + at(turn + q, w * 3.6)], w * 0.8, 0.95, one.merged({"w1": w * 0.35}))
			if barb: for q in [side] if way == "Free" else [-1.0, 1.0]: _spike(C, turn + PI / 2 * q, w * 4, w * 1.1, 0.95, one)
	_on("dots"); for i in 6:
		if not _yes(o.dots * 0.6): continue
		var p: Vector2 = _pick(pts) * 0.999 + Vector2(cell * 0.5, 0) * (0 if turns else 1); var free: bool = p.length() < size * 1.05
		for l in lines: if Geometry2D.get_closest_point_to_segment(p, l[0], l[1]).distance_to(p) < w * 3.2: free = false
		if free: for T in copies: _dot(T * p, w * 1.2, 0.95, one)
	_on("frame"); var later := []; var fw: float = w * _f(0.55, 0.95); var ring := {"one": "frame"}; var sides: int = {"Diamond": 4, "Square": 4, "Hexagon": 6, "Triangle": 3}.get(frame, 0)
	if sides:
		var off := PI / 4 if frame == "Square" else -PI / 2; _line(range(sides + 1).map(func(i): return at(off + i * TAU / sides, 1.0)), fw, 0.75, ring)
		if _yes(0.4 + o.complex * 0.4): for i in sides: later.append(at(off + i * TAU / sides, 1.0))
	elif frame == "Broken circle":
		var m := rng.randi_range(2, 5); var part := _f(0.3, 0.42); for i in m: _circle(Vector2.ZERO, 0.95, fw, 0.75, (i - part) * TAU / m - PI / 2, (i + part) * TAU / m - PI / 2, ring)
	elif frame != "None":
		_circle(Vector2.ZERO, 0.95, fw, 0.75, 0, TAU, ring)
		if frame == "Double circle":
			_circle(Vector2.ZERO, 0.74, fw * 0.6, 0.6, 0, TAU, ring); var m := rng.randi_range(4, 8) * 2
			for i in m: var a := i * TAU / m; if i % 2: _dot(at(a, 0.845), fw * 0.9, 0.95, {"one": "ticks"})
			for i in m: var a := i * TAU / m; if i % 2 == 0: _line([at(a, 0.76), at(a, 0.92)], fw * 0.6, 0.95, {"one": "ticks"})
	if frame != "None" and o.spikes > 0.25:
		var m: int = (sides if sides else 4) * (1 + roundi(o.spikes * 2)); for i in m: var a := i * TAU / m - PI / 2; _spike(at(a, 0.93 * (1.0 if not sides else cos(PI / sides) / cos(fposmod(a + PI / 2 - (PI / 4 if frame == "Square" else 0.0), TAU / sides) - PI / sides))), a, 0.1 + 0.28 * o.spikes, fw * 1.6, 0.85, ring)
	for p in later: _dot(p, fw * 2.1, 0.95, {"one": "corners"})

# ------------------------------------------------------------------ crystals: shards made of flat faces
## one shard; every face catches the light differently
func _shard(p: Vector2, turn: float, l: float, w: float, piece: String, dim := 1.0) -> void:
	_on("shard " + piece); var d := at(turn, 1); var q := d.orthogonal(); var k := 2 + roundi(o.facets * 3); var us := [-1.0]
	for i in range(1, k): us.append(lerpf(-1, 1, (i + _f(-0.32, 0.32)) / k))
	us.append(1.0); var low := w * _f(0.5, 0.9); var sh: float = l * lerpf(0.88, 0.5, o.sharp) * _f(0.88, 1.12); var tip := d * l + q * w * _f(-0.45, 0.45); var cut: float = 0.0 if o.sharp > 0.3 else 0.45; var hull := []
	for u in us: hull.append(p + d * sh * (1 - 0.1 * absf(u)) + q * w * u)
	var full := [p + q * low * -1] + hull + [p + q * low]; if cut == 0: full = [p - q * low] + [hull[0], p + tip, hull[-1]] + [p + q * low]
	_line(full + [full[0]], 0.022 + 0.008 * o.outline, 0.12, {"flat": true})
	for i in k:
		var a: float = us[i]; var b: float = us[i + 1]; var t: float = clampf(lerpf(0.95, 0.35, (a + b + 2) / 4) + _f(-0.14, 0.14), 0.22, 1) * dim; var A: Vector2 = hull[i]; var B: Vector2 = hull[i + 1]
		_poly([p + q * low * a, p + q * low * b, B, A], t, {"flat": true, "from": p, "to": p + tip}); _poly([A, B, p + tip + q * w * cut * b, p + tip + q * w * cut * a], minf(1, t * 1.25 + 0.08), {"flat": true})
	for i in range(1, k): _line([p + q * low * us[i], hull[i], p + tip + q * w * cut * us[i]], 0.007, minf(1, 1.05 * dim), {"flat": true})
func _crystal() -> void:
	var form := _choice("form"); words = ["shard", "crystal", "ice", "frozen", "sharp"]; name_ = "crystal"; var w: float = lerpf(0.09, 0.3, o.thick); var side := func(i: int, m: int) -> int: return mini(i, m - 1 - i) if o.even > 0.6 else i
	_on("form"); var more := roundi(o.complex * 6 + _f(-1, 1))
	match form:
		"Single":
			if more > 1: for i in mini(more, 4): var s := -1.0 if i % 2 else 1.0; _shard(Vector2(-0.75, 0), s * (0.35 + o.lean * 0.7) * (1.0 if i < 2 else 0.6), 0.9 - 0.15 * i, w * 0.6, "small %d" % (i / 2 if o.even > 0.6 else i), 0.7)
			_shard(Vector2(-0.9, 0), 0, 1.85, w * 1.25, "main")
		"Cluster", "Burst", "Ring":
			var m := maxi(3, 4 + more) if form != "Burst" else maxi(4, 5 + more); if form == "Cluster" and m % 2 == 0: m += 1
			var order := range(m); if form == "Cluster": order.sort_custom(func(a, b): return absf(a - (m - 1) / 2.0) > absf(b - (m - 1) / 2.0)); words.append_array(["spike", "growth", "earth"])
			if form != "Cluster": words.append_array(["star", "turn"] if form == "Burst" else ["ring", "turn", "order"])
			for i in order:
				_on("lie %d" % side.call(i, m)); var u: float = (i - (m - 1) / 2.0) / ((m - 1) / 2.0); var long := _f(0.75, 1.15)
				if form == "Cluster": var s := signf(u); _shard(Vector2(-0.85, u * 0.22), u * (0.35 + 1.05 * o.lean) + s * _f(-0.1, 0.1), 1.7 * long * (1 - 0.45 * absf(u)), w * (1 - 0.35 * absf(u)) * 0.85, str(side.call(i, m)), 1 - 0.4 * absf(u))
				elif form == "Burst": var a: float = i * TAU / m + _f(-0.5, 0.5) * (1 - o.even) * 0.7; var big: bool = i % 2 == 0 or m % 2; _shard(at(a, 0.06), a, (0.98 if big else 0.6) * (long if o.even < 0.6 else 1.0), w * (0.75 if big else 0.5), "big" if big and o.even > 0.6 else "low" if o.even > 0.6 else str(i))
				else: var a: float = i * TAU / m; var round_: bool = o.lean > 0.75; _shard(at(a, 0.62 if not round_ else 0.8) - (at(a + PI / 2, 0.2) if round_ else Vector2.ZERO), a + (PI / 2 if round_ else 0.0) + _f(-0.4, 0.4) * (1 - o.even), 0.42 * long, w * 0.6, str(i) if o.even < 0.6 else "same")
			if form == "Burst": _dot(Vector2.ZERO, w * 0.6, 1.0)
		"Splinters":
			words.append_array(["cracked", "ruin", "chaotic"]); var m := maxi(4, 4 + more)
			for i in m: _on("lie %d" % i); var y: float = (i - (m - 1) / 2.0) / ((m - 1) / 2.0) * (0.35 + 0.55 * o.lean); var x := _f(-0.95, 0.1); _shard(Vector2(x, y), y * o.lean + _f(-0.2, 0.2) * (1 - o.even), _f(0.45, 1.1), minf(w * 0.55, 0.6 / m) * _f(0.7, 1.2), str(i))
		_: # a cut gem: a table in the middle and faces around it
			words.append_array(["orb", "luck", "light"]); name_ = "gem"; var m := rng.randi_range(3, 5) + roundi(o.facets * 4); if o.even > 0.6 and m % 2: m += 1
			var long := _f(0.55, 1.0); var out := []; var table := []; var inner := _f(0.4, 0.65)
			for i in m: _on("corner %d" % (mini(i, m - i) if o.even > 0.4 else i)); var a := i * TAU / m; var r := _f(0.84, 1.1) * lerpf(0.92, 1.0, o.sharp); out.append(at(a, r) * Vector2(1, long)); table.append(at(a, inner * r) * Vector2(1, long))
			_line(out + [out[0]], 0.03, 0.12, {"flat": true})
			for i in m:
				var j := (i + 1) % m; var a := (i + 0.5) * TAU / m; var t := 0.52 - 0.33 * sin(a + 0.6); var mid: Vector2 = (out[i] + out[j]) / 2
				_poly([out[i], mid, table[i]], t + 0.1, {"flat": true}); _poly([mid, out[j], table[j]], t - 0.07, {"flat": true}); _poly([mid, table[j], table[i]], t + 0.22, {"flat": true})
			_poly(table, 0.85, {"flat": true, "from": table[0], "to": table[m / 2]}); _line(table + [table[0]], 0.01, 1.0, {"flat": true})
	if o.spikes > 0.3 and form in ["Single", "Cluster"]: _on("thorns"); for i in roundi(o.spikes * 5): var s := -1.0 if i % 2 else 1.0; _spike(Vector2(-0.75 + 0.22 * (i / 2), s * w * 0.8), s * 1.1, 0.16 + 0.2 * o.spikes, 0.04, 0.8)

# ------------------------------------------------------------------ shapes and creatures from the blueprints in art/drawn-shapes.txt
static var _plans := {} # name -> { words, steps }
static func plans() -> Dictionary:
	if _plans.is_empty():
		var all := {}
		for l in FileAccess.get_file_as_string("res://spell-creator/art/drawn-shapes.txt").split("\n"):
			var i: int = l.find(":"); if i < 0 or l.begins_with("#"): continue
			var d := {"words": [], "steps": []}; all[l.left(i)] = d
			for q in l.substr(i + 1).split(";", false):
				var w: PackedStringArray = q.strip_edges().split(" ", false); if w.is_empty(): continue
				if w[0] == "words": d.words = Array(q.strip_edges().substr(6).split(",")).map(func(x): return x.strip_edges())
				else: d.steps.append(w)
		_plans = all
	return _plans
## "0.3~0.5" is anything between, so every drawing has measures of its own
func _num(t: String) -> float:
	if not "~" in t: return float(t)
	return _f(float(t.get_slice("~", 0)), float(t.get_slice("~", 1)))
func _xy(t: String) -> Vector2: return Vector2(_num(t.get_slice(",", 0)), _num(t.get_slice(",", 1)))
## a curve through all the points
func _through(p: Array) -> Array:
	var out := []; for i in p.size() - 1: var a: Vector2 = p[maxi(i - 1, 0)]; var d: Vector2 = p[mini(i + 2, p.size() - 1)]; for j in 8: out.append(p[i].cubic_interpolate(p[i + 1], a, d, j / 8.0))
	out.append(p[-1]); return out
func _round_off(p: Array, times := 3) -> Array:
	for k in times:
		var s := []; for i in p.size(): var a: Vector2 = p[i]; var b: Vector2 = p[(i + 1) % p.size()]; s.append(a.lerp(b, 0.25)); s.append(a.lerp(b, 0.75))
		p = s
	return p
func _drawn(want: String) -> void:
	var d: Dictionary = plans().get(want, {}); if d.is_empty(): d = plans().values()[0]
	name_ = want.to_lower().replace(" ", "-"); words = [want.to_lower()] + d.words; var both := false; var times := 1; var fat: float = lerpf(0.75, 1.3, o.thick); var no := 0
	# its own build: taller or longer, heavier in front or behind, a little bent. Round things stay round.
	_on("build"); var free: bool = not d.steps.any(func(w): return w[0] == "round"); var tall := _f(0.78, 1.28) if free else 1.0; var swell := _f(-0.22, 0.22) if free else 0.0; var bend: float = _f(-0.4, 0.4) * (1 - o.even) if free else 0.0
	if want.ends_with(" tool"): fat *= 1.45; tall *= 1.35; bend *= 0.4 # held in a hand: sturdy and straight
	for w in d.steps:
		no += 1; _on("step %d" % no); var op: String = w[0]
		match op:
			"both": both = true; continue
			"one": both = false; times = 1; continue
			"round": times = maxi(1, roundi(_num(w[1]))); words.append("turn"); continue
		var on: bool = op.begins_with("+"); if on: op = op.substr(1)
		var whole := false; var more := {"on": true, "flat": true} if on else {}; var t := float(w[1]); var made_: Array = [] # [points, width, end width]
		match op:
			"poly", "blob":
				var p := Array(w.slice(2)).map(_xy)
				if both and absf(p[0].y) < 0.01 and absf(p[-1].y) < 0.01: # a half that starts and ends on the middle line: made whole first, or a gap shows
					whole = true; for i in range(p.size() - 2, 0, -1): p.append(p[i] * Vector2(1, -1))
				made_ = [_soft(p) if op == "poly" else _round_off(p), 0.0, 0.0]
			"line": var g := _num(w[2]) * fat; made_ = [Array(w.slice(3)).map(_xy), g, g]
			"vine": made_ = [_through(Array(w.slice(4)).map(_xy)), _num(w[2]) * fat, _num(w[3]) * fat]
			"oval": var c := _xy(w[2]); var r := _xy(w[3]); made_ = [range(28).map(func(i): return c + at(i * TAU / 28, 1) * r), 0.0, 0.0]
			"dot": var c := _xy(w[2]); var g := _num(w[3]); made_ = [[c, c + Vector2(0.001, 0)], g, g]
			"ring": var c := _xy(w[2]); var r := _num(w[3]); var g := _num(w[4]) * fat; var a0 := _num(w[5]) * TAU if w.size() > 5 else 0.0; var a1 := _num(w[6]) * TAU if w.size() > 6 else TAU; made_ = [range(41).map(func(i): return c + at(lerpf(a0, a1, i / 40.0), r)), g, g]
			"thorn": var c := _xy(w[2]); var a := deg_to_rad(_num(w[3])); var g := _num(w[5]); made_ = [[c + at(a + PI / 2, g), c + at(a, _num(w[4])), c - at(a + PI / 2, g)], 0.0, 0.0]
		if made_.is_empty(): continue
		var m := 5 if times == 4 and not both else times # four turned arms could look like a hooked cross
		for k in m:
			var T := Transform2D(k * TAU / m, Vector2.ZERO)
			for F in [T, T * Transform2D.FLIP_Y] if both and not whole else [T]:
				var p: Array = made_[0].map(func(v): v = F * v; return Vector2(v.x * (1 + swell * v.x), v.y * (1 - swell * v.x)) * Vector2(1, tall) + Vector2(0, bend * v.x * v.x))
				if made_[1] > 0: _line(p, made_[1], t, more.merged({"w1": made_[2]}))
				else: _poly(p, t, more)
	if o.spikes > 0.3:
		# thorns on the outside, on both sides
		_on("thorns")
		for i in roundi(o.spikes * 5):
			var a := _f(0.3, 2.8); var far_ := 0.0
			for l in layers:
				for q in l.p:
					if absf(angle_difference(q.angle(), a)) < 0.25: far_ = maxf(far_, q.length())
			if far_ > 0.2:
				for s in [-1.0, 1.0]: _spike(at(a * s, far_ * 0.9), a * s, 0.14 + 0.16 * o.spikes, 0.05, 0.85)

# ------------------------------------------------------------------ weapons: a grip, then what that weapon has
## a blade from x0 to x1, w half wide
func _blade(x0: float, x1: float, w: float, piece := "", shape := "") -> void:
	if shape == "": shape = _choice("blade", piece)
	_on("blade " + piece); var l := x1 - x0; var ts: float = lerpf(0.93, 0.6, o.sharp) + _f(-0.05, 0.05); var bow := _f(0.7, 1.3); var teeth := rng.randi_range(4, 7); var top := []; var mid := []; var bot := []; var stop := 1.0 if shape != "Broken" else _f(0.5, 0.75)
	for i in 41:
		var u := i / 40.0 * stop; var b := 1.0 if u < ts else pow(maxf(0, (1 - u) / (1 - ts)), 0.8 if o.sharp > 0.4 else 0.5); var c := 0.0; var up := b; var dn := b; var k := i / 40.0
		match shape:
			"Tapered": up *= 1.25 - 0.8 * u; dn = up
			"Leaf": up *= 0.55 + 0.7 * sin(PI * pow(u, 1.25)); dn = up
			"Curved": c = -bow * 0.95 * w * (4 * u * (1 - u)) + bow * 0.35 * w; up = b * 0.8 if u < 0.9 else b; dn = 0.85 * b * (1 + 0.5 * u)
			"Wavy": c = sin(u * TAU * 2.5) * w * 0.4 * (1 - u * 0.5); up *= 1 - 0.3 * u; dn = up
			"Toothed": dn *= 1.15 - 0.55 * fposmod(u * teeth * 1.6, 1.0)
			"Hooked": up *= 1 + 0.9 * pow(maxf(0, 1 - absf(u - ts) * 6), 2); c = -0.3 * w * u
			"Forked": up *= 1 + 0.35 * maxf(0, u - 0.6); dn = up
			"Broken": up = 1 - 0.12 * u; dn = up
		mid.append(Vector2(x0 + l * u, c)); top.append(Vector2(x0 + l * u, c - w * up)); bot.append(Vector2(x0 + l * u, c + w * dn))
	if shape == "Broken": for i in 4: var y := lerpf(-0.8, 0.8, i / 3.0); top.append(Vector2(x0 + l * stop + _f(-1.0, 1.4) * w, y * w))
	if shape == "Forked": top = top.slice(0, 36); bot = bot.slice(0, 36); mid = mid.slice(0, 33); top.append(Vector2(x1, -w * 1.5)); top.append(Vector2(x0 + l * 0.72, 0)); top.append(Vector2(x1, w * 1.5))
	var back := bot.duplicate(); back.reverse(); _poly(top + back, 0.9)
	var half := back.duplicate(); half.append_array(mid); _poly(half, 0.5, {"flat": true, "on": true, "from": Vector2(x0, 0), "to": Vector2(x1, 0)}); _line(mid.slice(0, 36), w * 0.05, 1.0, {"flat": true, "on": true})
	_on("marks " + piece)
	if o.engrave > 0.1:
		if _yes(0.5): _line(mid.slice(3, 26), w * (0.12 + 0.14 * o.engrave), 0.22, {"flat": true, "on": true})
		else:
			for i in 2 + roundi(o.engrave * 5): var c: Vector2 = mid[mini(4 + i * 4, mid.size() - 1)]; var s := w * 0.42; var a := Vector2(_f(-1, 1), -1) * s; var b := Vector2(_f(-1, 1), 1) * s; _line([c + a, c + b], w * 0.09, 0.15, {"flat": true, "on": true}); _line([c + a * 0.2, c + Vector2(s, _f(-1, 1) * s)], w * 0.09, 0.15, {"flat": true, "on": true})
	for i in roundi(o.spikes * 5): var u := 0.1 + i * 0.14; var c: Vector2 = mid[mini(int(u * 40), mid.size() - 1)]; for s in [-1.0, 1.0] if o.even > 0.4 else [_pick([-1.0, 1.0])]: _spike(c + Vector2(0, s * w * 0.75), s * 0.9, w * (0.9 + o.spikes), w * 0.32, 0.8)
func _grip(x0: float, x1: float, w: float, piece := "") -> void:
	_on("grip " + piece); var bend: float = _f(-0.05, 0.05) * (1 - o.even); _line(_curve(Vector2(x0, 0), Vector2((x0 + x1) / 2, bend), Vector2(x1, 0)), w, 0.55); var m := roundi((x1 - x0) / 0.09); var kind := rng.randi() % 3
	if kind == 0 and x1 - x0 > 0.8: m = 3 + roundi(o.ornament * 3); for i in m: var x := lerpf(x0, x1, (i + 0.7) / (m + 0.4)); _line([Vector2(x, -w * 1.5), Vector2(x, w * 1.5)], w * 0.35, 0.85)
	else: for i in m: var x := lerpf(x0, x1, (i + 0.5) / m); _line([Vector2(x - w * 0.5, -w), Vector2(x + w * 0.5, w)], 0.012, 0.15, {"flat": true, "on": true})
func _knob(x: float, w: float) -> void:
	_on("knob"); match _pick(["ball", "ring", "gem", "spike", "claw"] if o.ornament > 0.25 else ["ball", "gem"]):
		"ball": _dot(Vector2(x, 0), w * 1.7, 0.85)
		"ring": _circle(Vector2(x - w * 1.4, 0), w * 1.5, w * 0.55, 0.8)
		"gem": _poly(_soft([Vector2(x - w * 2.4, 0), Vector2(x, -w * 1.9), Vector2(x + w * 1.6, 0), Vector2(x, w * 1.9)]), 0.9); _dot(Vector2(x - w * 0.2, 0), w * 0.6, 1.0, {"flat": true})
		"spike": _spike(Vector2(x + w, 0), PI, w * 4.5, w * 1.4, 0.8)
		"claw": for s in [-1.0, 1.0]: _line(_curve(Vector2(x + w, 0), Vector2(x - w, s * w * 3), Vector2(x - w * 3.4, s * w * 0.9)), w * 0.8, 0.8, {"w1": w * 0.2})
func _guard(x: float, r: float) -> void:
	_on("guard"); var w: float = 0.045 + 0.05 * o.thick; var g: String = _pick(["bar", "wings", "horns", "crescent", "disc", "thorns"]); var sides := [-1.0, 1.0]; var other := _f(0.45, 1.0) if o.even < 0.5 else 1.0
	for s in sides:
		var R := r * (other if s > 0 else 1.0)
		match g:
			"bar": _line([Vector2(x, 0), Vector2(x, s * R)], w, 0.8, {"one": "guard"}); if o.ornament > 0.3: _dot(Vector2(x, s * R), w * 1.5, 0.95, {"one": "guard ends"})
			"wings": _poly(_soft([Vector2(x - w, 0), Vector2(x - w * 1.5, s * R * 0.5), Vector2(x + w * 0.5, s * R * 1.1), Vector2(x + w * 1.6, s * R * 0.5), Vector2(x + w * 1.4, 0)]), 0.8)
			"horns": _line(_curve(Vector2(x, 0), Vector2(x - w, s * R * 1.1), Vector2(x + R * 0.75, s * R)), w * 1.2, 0.8, {"w1": w * 0.25})
			"crescent": _line(_curve(Vector2(x, 0), Vector2(x + w, s * R * 1.1), Vector2(x - R * 0.7, s * R)), w * 1.2, 0.8, {"w1": w * 0.3})
			"disc": _line([Vector2(x, 0), Vector2(x, s * R * 0.7)], w * 1.7, 0.75, {"one": "guard"})
			"thorns": for i in 3: _spike(Vector2(x - w + i * w, s * R * 0.1), s * (PI / 2 + (i - 1) * 0.45), R * (1.0 if i == 1 else 0.65), w * 0.9, 0.8)
	if _yes(0.25 + o.ornament * 0.7): _dot(Vector2(x, 0), w * 1.9, 0.6); _dot(Vector2(x, 0), w * 1.15, 1.0)
func _weapon() -> void:
	var kind := _choice("weapon"); name_ = kind.to_lower(); words = [name_, "war", "metal"]; if kind in ["Sword", "Greatsword", "Dagger"]: words.append("blade")
	_on("body"); var L: float = lerpf(0.75, 1.35, o.length) * _f(0.88, 1.12); var w: float = lerpf(0.55, 1.5, o.thick) * _f(0.85, 1.15); var h := 0.032 * lerpf(0.8, 1.3, o.thick); var extra: float = o.ornament
	match kind:
		"Sword", "Greatsword", "Dagger":
			var grip: float = {"Sword": 0.34, "Greatsword": 0.55, "Dagger": 0.36}[kind]; var long: float = {"Sword": 1.5, "Greatsword": 1.75, "Dagger": 0.8}[kind] * L; var wide: float = {"Sword": 0.095, "Greatsword": 0.17, "Dagger": 0.1}[kind] * w
			_blade(0, long, wide); _grip(-grip, 0, h * 1.1); _knob(-grip, h * 1.2); _guard(0, wide + _f(0.12, 0.26) * (1.3 if kind == "Greatsword" else 1.0))
		"Axe":
			_grip(-0.75 * L, 0.42, h * 1.2); _knob(-0.75 * L, h * 1.2); var two := _yes(0.35 + 0.3 * extra)
			for s in [-1.0, 1.0] if two else [-1.0]:
				var r := 0.44 * w; var beard := _f(0.1, 0.4) if o.even < 0.9 else 0.22; var tip := _f(0.18, 0.4); var edge := _curve(Vector2(0.2 + tip, s * r * 1.35), Vector2(0.2 + _f(-0.1, 0.1), s * r * 2.1), Vector2(0.2 - tip - beard, s * r * 1.25))
				_poly([Vector2(0.3, 0)] + _curve(Vector2(0.3, s * 0.05), Vector2(0.3, s * r * 0.6), edge[0]) + edge + _curve(edge[-1], Vector2(0.08, s * r * 0.6), Vector2(0.08, s * 0.05)) + [Vector2(0.08, 0)], 0.8)
				_line(edge, 0.03, 1.0, {"flat": true, "on": true}); if o.engrave > 0.2: _line(edge.map(func(p): return p * Vector2(0.75, 0.68) + Vector2(0.05, 0)), 0.014, 0.18, {"flat": true, "on": true})
			if not two: _spike(Vector2(0.2, 0.02), PI / 2, _f(0.15, 0.35) + o.spikes * 0.15, 0.07, 0.75)
			_line([Vector2(0.06, 0), Vector2(0.34, 0)], h * 1.7, 0.6); if o.spikes > 0.3 or _yes(0.4): _spike(Vector2(0.38, 0), 0, 0.2 + 0.25 * o.spikes, h * 1.3, 0.85)
		"Warhammer":
			_grip(-0.8 * L, 0.3, h * 1.3); _knob(-0.8 * L, h * 1.3); var a := 0.17 * w; var b := 0.4 * w * _f(0.85, 1.15); var beak := _yes(0.4); _poly(_soft([Vector2(0.3 - a, -b), Vector2(0.3 + a, -b), Vector2(0.3 + a * 0.75, 0), Vector2(0.3 + a * 0.75, b * 0.9), Vector2(0.3 - a * 0.75, b * 0.9), Vector2(0.3 - a * 0.75, 0)]), 0.75)
			for s in [-1.0] if beak else [-1.0, 1.0]: _poly(_soft([Vector2(0.3 - a * 1.25, s * b), Vector2(0.3 - a * 1.05, s * (b + 0.13)), Vector2(0.3 + a * 1.05, s * (b + 0.13)), Vector2(0.3 + a * 1.25, s * b)]), 0.95)
			if beak: _spike(Vector2(0.3, b * 0.75), PI / 2, 0.45, a * 0.9, 0.85)
			for i in roundi(o.spikes * 4): for s in [-1.0] if beak else [-1.0, 1.0]: _spike(Vector2(0.3 + a * lerpf(-0.8, 0.8, i / maxf(1, roundi(o.spikes * 4) - 1)), s * (b + 0.11)), s * PI / 2, 0.14, 0.04, 1.0)
			if o.engrave > 0.15: _circle(Vector2(0.3, 0), a * 0.55, 0.018, 0.18, 0, TAU, {"flat": true, "on": true}); _line([Vector2(0.3, -b * 0.8), Vector2(0.3, -b * 0.35)], 0.018, 0.18, {"flat": true, "on": true})
			if _yes(0.4): _spike(Vector2(0.3 + a * 0.7, 0), 0, 0.22, 0.06, 0.85)
		"Spear":
			_grip(-0.95 * L, 0.35, h); _blade(0.35, 1.0 + 0.2 * w, 0.15 * w, "", "" if o.blade != "Any" else _pick(["Leaf", "Tapered", "Wavy", "Forked", "Toothed", "Leaf"])); _on("wings")
			if _yes(0.3 + extra * 0.5): for s in [-1.0, 1.0]: _line(_curve(Vector2(0.33, 0), Vector2(0.3, s * 0.24), Vector2(0.33 + _f(-0.1, 0.35), s * _f(0.2, 0.32))), 0.045, 0.8, {"w1": 0.01})
			_dot(Vector2(0.34, 0), h * 1.8, 0.8); _spike(Vector2(-0.93 * L, 0), PI, 0.16, h, 0.75)
		"Staff":
			_grip(-0.95 * L, 0.45, h * 1.25); var r := 0.19 * w; var c := Vector2(0.52 + r, 0); _on("staff top"); var top: String = _pick(["claw", "ring", "crystal", "moon", "branches", "blades"]); _on("staff parts")
			match top:
				"ring": _circle(c, r * 1.35, 0.045, 0.8); for i in roundi(extra * 6): _spike(c + at(-1.9 + i * 3.8 / maxf(1, roundi(extra * 6) - 1), r * 1.4), -1.9 + i * 3.8 / maxf(1, roundi(extra * 6) - 1), 0.13, 0.04, 0.85)
				"crystal": _shard(Vector2(0.5, 0), 0, 0.62, r * 0.85, "staff"); for s in [-1.0, 1.0]: _line(_curve(Vector2(0.42, 0), Vector2(0.45, s * r * 2), Vector2(0.75, s * r * 1.1)), 0.045, 0.75, {"w1": 0.012})
				"moon": _circle(c, r * 1.5, 0.075, 0.8, 0.7, TAU - 0.7)
				"blades": for s in [-1.0, 1.0]: for i in 2: _spike(c + at(s * (0.5 + i * 0.95), r * 0.6), s * (0.35 + i * 0.75), r * _f(1.6, 2.6) * (1 - i * 0.25), r * 0.42, 0.85)
				"branches": for s in [-1.0, 1.0]: for i in 2: _line(_curve(Vector2(0.4 - i * 0.12, 0), Vector2(0.5, s * r * (2.2 + i)), Vector2(0.95 - i * 0.35, s * r * _f(1.0, 2.2))), 0.05, 0.7, {"w1": 0.012})
				_: for s in [-1.0, 1.0]: _line(_curve(Vector2(0.42, 0), Vector2(0.5, s * r * 2.6), Vector2(0.62 + r * 2.4, s * r * 0.75)), 0.06, 0.75, {"w1": 0.015})
			if top != "crystal": _dot(c, r * 0.72, 1.0)
			_dot(Vector2(0.44, 0), h * 1.7, 0.7)
		"Scythe":
			_on("scythe"); var sway := rng.randf_range(-0.22, 0.22); var haft := _curve(Vector2(-1.05 * L, sway * 0.8), Vector2(-0.3, -sway), Vector2(0.62, 0)); _line(haft, h * 1.25, 0.55); _line([haft[4], haft[4] + Vector2(0, 0.18)], h, 0.6); if _yes(0.5): _line([haft[7], haft[7] + Vector2(0, 0.18)], h, 0.6)
			var far_ := rng.randf_range(0.7, 1.3); var a := Vector2(0.62, 0.04); var tip := Vector2(0.62 - far_, rng.randf_range(-0.95, -0.4)); var belly := rng.randf_range(0.2, 0.42) * w; if _yes(0.25 + extra * 0.3): _poly(_curve(a, Vector2(0.95, 0.3), Vector2(0.62 - far_ * 0.35, 0.5)) + _curve(Vector2(0.62 - far_ * 0.35, 0.5), Vector2(0.72, 0.28), a - Vector2(0.12, 0)), 0.75)
			_poly(_curve(a + Vector2(0.09, 0.05), Vector2(0.75 + belly * 0.4, -0.85), tip) + _curve(tip, Vector2(0.62 - belly * 0.5, -0.72 + belly * 0.4), a - Vector2(0.09, 0)), 0.85); _line(_curve(a + Vector2(0.03, 0), Vector2(0.72, -0.8), tip), 0.02, 0.3, {"flat": true, "on": true})
			for i in roundi(o.spikes * 5): var p: Vector2 = _curve(a + Vector2(0.09, 0.05), Vector2(0.75 + belly * 0.4, -0.85), tip)[2 + i * 2]; _spike(p - at(-0.6 - i * 0.2, 0.03), -0.6 - i * 0.2, 0.17, 0.05, 0.85)
			_dot(a, 0.075, 0.7); _spike(a, 0.2, 0.22, 0.05, 0.8)
		"Bow": _bow(0.35, 0.95, w, L); _line([Vector2(0.3, -0.16), Vector2(0.3, 0.16)].map(func(p): return p + Vector2(0.06, 0)), h * 1.6, 0.6); if _yes(0.5): _line([Vector2(-0.35, 0), Vector2(0.75, 0)], 0.016, 0.7); _spike(Vector2(0.72, 0), 0, 0.17, 0.05, 1.0)
		"Crossbow":
			_poly(_soft([Vector2(-0.95 * L, -0.05), Vector2(-0.95 * L, 0.17), Vector2(-0.6 * L, 0.09), Vector2(0.45, 0.07), Vector2(0.45, -0.07), Vector2(-0.6 * L, -0.06)]), 0.65); _bow(0.42, 0.68, w, 1.0); _line([Vector2(-0.3, 0), Vector2(0.72, 0)], 0.022, 0.95); _spike(Vector2(0.68, 0), 0, 0.17, 0.05, 1.0)
			_line(_curve(Vector2(-0.32, 0.08), Vector2(-0.3, 0.24), Vector2(-0.45, 0.24)), 0.022, 0.7); if extra > 0.4: _circle(Vector2(0.62, 0), 0.12, 0.025, 0.8)
		"Gauntlet":
			var k := 3 if _yes(0.25) else 4; var claw := _yes(0.3 + o.spikes); var W := 0.36 * lerpf(0.85, 1.15, o.thick)
			for i in k: var y := lerpf(-1, 1, i / (k - 1.0)) * W * 0.78; var l: float = _f(0.4, 0.62) * (1 - 0.2 * absf(i - (k - 1) / 2.0) / k); _line([Vector2(0.2, y), Vector2(0.2 + l, y * 1.12)], W * 0.62 / k, 0.75, {"w1": W * (0.12 if claw else 0.55) / k}); _dot(Vector2(0.24, y), W * 0.7 / k, 0.95); if claw: _spike(Vector2(0.15 + l, y * 1.12), y * 0.3, 0.3, W * 0.4 / k, 1.0)
			_poly(_soft([Vector2(-0.4, -W * 0.72), Vector2(0.15, -W), Vector2(0.28, -W * 0.8), Vector2(0.28, W * 0.8), Vector2(0.15, W), Vector2(-0.4, W * 0.72)]), 0.8); _line(_curve(Vector2(-0.25, W * 0.7), Vector2(0.0, W * 1.5), Vector2(0.3, W * 1.35)), W * 0.2, 0.7, {"w1": W * 0.1})
			_poly(_soft([Vector2(-1.0 * L, -W * 0.95), Vector2(-0.38, -W * 0.68), Vector2(-0.38, W * 0.68), Vector2(-1.0 * L, W * 0.95)]), 0.6); for i in 1 + roundi(extra * 3): var x := lerpf(-0.45, -0.9 * L, i / 4.0); _line([Vector2(x, -W * 0.85), Vector2(x, W * 0.85)], 0.03, 0.9, {"on": true})
			if _yes(extra + 0.2): _dot(Vector2(-0.08, 0), W * 0.36, 0.5); _dot(Vector2(-0.08, 0), W * 0.22, 1.0)
			for i in roundi(o.spikes * 3): for s in [-1.0, 1.0]: _spike(Vector2(-0.5 - i * 0.17, s * W * 0.72), s * 1.9, 0.24, 0.05, 0.85)
		"Whip":
			_grip(-1.0, -0.55, h * 1.6); _knob(-1.0, h * 1.5); _on("lash"); var p := []; var a := rng.randf_range(0.15, 0.5); var waves := rng.randf_range(0.7, 2.6); var tails: int = _pick([1, 1, 1, 2, 3]); var links := _yes(0.35); var long: float = 1.7 * L; for i in 41: var u := i / 40.0; p.append(Vector2(-0.55 + long * u, sin(u * TAU * waves) * a * minf(1, u * 3) * (1 - 0.35 * u)))
			for q in range(1, tails): _line(p.map(func(v): return Vector2(v.x * (1 - 0.06 * q), v.y * (-0.8 if q == 1 else 0.25))), 0.045 * w, 0.6, {"w1": 0.012})
			_line(p, 0.06 * w, 0.75, {"w1": 0.012}); if links: for i in range(1, 40, 3): _dot(p[i], 0.075 * w * (1 - i / 60.0), 0.85)
			if extra > 0.3 or o.spikes > 0.2: for i in range(6, 38, maxi(3, 9 - roundi(o.spikes * 6))): var d: Vector2 = p[i + 1] - p[i]; var s := 1.0 if i % 2 else -1.0; _spike(p[i], d.angle() + s * 1.2, 0.1 + 0.08 * o.spikes, 0.025, 0.9)
			_spike(p[-1], (p[-1] - p[-3]).angle(), 0.2, 0.06, 1.0)
func _bow(x: float, tall: float, w: float, L: float) -> void:
	_on("bow"); tall *= lerpf(0.85, 1.1, clampf(L - 0.5, 0, 1)); var back := _f(0.35, 0.7); var curl := _f(-0.1, 0.28); var t := 0.055 * w; var tips := []
	for s in [-1.0, 1.0]:
		var tip := Vector2(x - back, s * tall); _line(_curve(Vector2(x, 0), Vector2(x + _f(0.0, 0.12) - (0.0 if _yes(0.5) else 0.05), s * tall * 0.62), tip), t, 0.8, {"w1": t * 0.5, "one": "limbs"}); _line(_curve(tip, tip + Vector2(-0.05, s * 0.07), tip + Vector2(curl, s * 0.13)), t * 0.5, 0.8, {"w1": t * 0.2, "one": "limbs"}); tips.append(tip)
		for i in roundi(o.spikes * 3): var p: Vector2 = Vector2(x + 0.02 - 0.06 * i, s * (0.22 + i * 0.17)); _spike(p, s * 0.5, 0.17, 0.04, 0.85)
		if o.ornament > 0.4: _dot(Vector2(x - back * 0.12, s * tall * 0.42), t * 1.4, 0.95)
	_line([tips[0], tips[1]], 0.009, 0.6)

# ------------------------------------------------------------------ pixels
func _render() -> Image:
	var px := clampi(int(o.pixels), 1, 4); n = 128 / px; tone.resize(n * n); tone.fill(0); solid.resize(n * n); solid.fill(0); far.resize(n * n); var lo := Vector2(9, 9); var hi := Vector2(-9, -9)
	for l in layers:
		if l.get("on", false): continue
		var g: float = maxf(l.w, l.get("w1", 0.0)); for p in l.p: lo = lo.min(p - Vector2(g, g)); hi = hi.max(p + Vector2(g, g))
	var k := (n - 4) / maxf(0.1, maxf(hi.x - lo.x, hi.y - lo.y)); var off := Vector2(n, n) / 2.0 - (lo + hi) / 2 * k; var i := 0
	while i < layers.size():
		var m := PackedByteArray(); m.resize(n * n); var l: Dictionary = layers[i]; var box := Rect2i(n, n, 0, 0); var first := true
		while true:
			var b := _mask(m, layers[i], k, off); box = b if first else box.merge(b); first = false; i += 1
			if i >= layers.size() or not l.has("one") or layers[i].get("one", "") != l.one: break
		_lay(m, l, box, k, off)
	_wear(); return _finish(px)
## which pixels a shape covers
func _mask(m: PackedByteArray, l: Dictionary, k: float, off: Vector2) -> Rect2i:
	var p := PackedVector2Array(); var lo := Vector2(n, n); var hi := Vector2.ZERO; var line: bool = l.w > 0; var w0: float = maxf(l.w * k, 0.72); var w1: float = maxf(l.get("w1", 0.0) * k, 0.72); var g := maxf(w0, w1) + 1 if line else 1.0
	for q in l.p: var v: Vector2 = q * k + off; p.append(v); lo = lo.min(v); hi = hi.max(v)
	var x0 := clampi(floori(lo.x - g), 0, n); var x1 := clampi(ceili(hi.x + g), 0, n); var y0 := clampi(floori(lo.y - g), 0, n); var y1 := clampi(ceili(hi.y + g), 0, n); var c := p.size()
	if line:
		for i in c - 1:
			var a := p[i]; var d := p[i + 1] - a; var dd := maxf(d.length_squared(), 0.0001); var r0 := lerpf(w0, w1, float(i) / (c - 1)); var r1 := lerpf(w0, w1, float(i + 1) / (c - 1)); var r := maxf(r0, r1); var e := p[i + 1]
			for y in range(maxi(y0, floori(minf(a.y, e.y) - r)), mini(y1, ceili(maxf(a.y, e.y) + r) + 1)):
				for x in range(maxi(x0, floori(minf(a.x, e.x) - r)), mini(x1, ceili(maxf(a.x, e.x) + r) + 1)):
					var q := Vector2(x + 0.5, y + 0.5) - a; var u := clampf(q.dot(d) / dd, 0, 1); var s := lerpf(r0, r1, u); if (q - d * u).length_squared() <= s * s: m[y * n + x] = 1
	else:
		for y in range(y0, y1):
			var cuts := []; var h := y + 0.5
			for i in c:
				var a := p[i]; var b := p[(i + 1) % c]; if (a.y <= h) != (b.y <= h): cuts.append(a.x + (h - a.y) / (b.y - a.y) * (b.x - a.x))
			cuts.sort()
			for i in range(0, cuts.size() - 1, 2): for x in range(clampi(ceili(cuts[i] - 0.5), 0, n), clampi(ceili(cuts[i + 1] - 0.5), 0, n)): m[y * n + x] = 1
	return Rect2i(x0, y0, x1 - x0, y1 - y0)
## how far every pixel lies from the edge of its shape, into `far`; gives back the farthest
func _depth(m: PackedByteArray, b: Rect2i) -> float:
	var most := 0.0
	for y in range(b.position.y, b.end.y):
		for x in range(b.position.x, b.end.x):
			var i := y * n + x; if m[i] == 0: far[i] = 0; continue
			far[i] = 1.0 if x == 0 or y == 0 or x == n - 1 or y == n - 1 else minf(minf(far[i - 1] if x > b.position.x else 0.0, far[i - n] if y > b.position.y else 0.0) + 1, minf(far[i - n - 1] if x > b.position.x and y > b.position.y else 0.0, far[i - n + 1] if y > b.position.y and x < b.end.x - 1 else 0.0) + 1.41)
	for y in range(b.end.y - 1, b.position.y - 1, -1):
		for x in range(b.end.x - 1, b.position.x - 1, -1):
			var i := y * n + x; if m[i] == 0: continue
			if x < n - 1 and y < n - 1 and x > 0: far[i] = minf(far[i], minf(minf(far[i + 1] if x < b.end.x - 1 else 0.0, far[i + n] if y < b.end.y - 1 else 0.0) + 1, minf(far[i + n + 1] if x < b.end.x - 1 and y < b.end.y - 1 else 0.0, far[i + n - 1] if y < b.end.y - 1 and x > b.position.x else 0.0) + 1.41))
			most = maxf(most, far[i])
	return most
## puts a shape on the picture, shaded
func _lay(m: PackedByteArray, l: Dictionary, b: Rect2i, k: float, off: Vector2) -> void:
	var flat: bool = l.get("flat", false); var on: bool = l.get("on", false); var deep := maxf(_depth(m, b) * 0.85, 1.5) if not flat else 1.0; var t: float = l.tone; var run := Vector2.ZERO; var a := Vector2.ZERO
	if l.has("from"): a = l.from * k + off; run = l.to * k + off - a; run /= maxf(run.length_squared(), 1)
	for y in range(b.position.y, b.end.y):
		for x in range(b.position.x, b.end.x):
			var i := y * n + x; if m[i] == 0 or (on and solid[i] == 0): continue
			var v := t
			if flat:
				if run != Vector2.ZERO: v *= 1 + o.round * 0.45 * (clampf(run.dot(Vector2(x, y) - a), 0, 1) - 0.5)
			else:
				var q := minf(far[i] / deep, 1); v = t * (1 - o.round * 0.6 * (1 - q) * (1 - q)) + o.hot * 0.35 * q * q
				if solid[i] and far[i] <= 1.0 and o.outline > 0: v *= 0.35
			tone[i] = clampf(v, 0.04, 1); solid[i] = 1
## cracks run in from the edge, chips break pieces off
func _wear() -> void:
	if o.wear < 0.04: return
	_on("wear"); var edge := []
	for y in range(1, n - 1): for x in range(1, n - 1): var i := y * n + x; if solid[i] and not (solid[i - 1] and solid[i + 1] and solid[i - n] and solid[i + n]): edge.append(Vector2(x, y))
	if edge.is_empty(): return
	var s := n / 128.0
	for c in roundi(o.wear * 9):
		var p: Vector2 = _pick(edge); var a := (Vector2(n, n) / 2 - p).angle() + rng.randf_range(-1, 1)
		if c % 3 == 2:
			# a chip, pointed
			var r := rng.randf_range(2, 3 + 5 * o.wear) * s
			for y in range(int(p.y - r), int(p.y + r) + 1): for x in range(int(p.x - r), int(p.x + r) + 1): if x >= 0 and y >= 0 and x < n and y < n and absf(x - p.x) + absf(y - p.y) * 1.4 < r: solid[y * n + x] = 0
			continue
		for i in int(rng.randf_range(8, 14 + 30 * o.wear) * s):
			var x := int(p.x); var y := int(p.y); if x < 0 or y < 0 or x >= n or y >= n: break
			if solid[y * n + x]: tone[y * n + x] = 0.05
			if i % 4 == 0: a += rng.randf_range(-0.9, 0.9)
			p += at(a, 1)
## whether a shape is deep enough here to spare its edge for an outline; thin lines keep their light
func _thick(i: int, line: int) -> bool:
	var x := i % n; var y := i / n
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var a: int = x + d.x * line; var b: int = y + d.y * line; if a >= 0 and b >= 0 and a < n and b < n and far[b * n + a] > line: return true
	return false
## outline, shades, no stray pixels, and up to 128 × 128
func _finish(px: int) -> Image:
	for y in range(1, n - 1): for x in range(1, n - 1): var i := y * n + x; if solid[i] and not (solid[i - 1] or solid[i + 1] or solid[i - n] or solid[i + n]): solid[i] = 0
	_depth(solid, Rect2i(0, 0, n, n)); var d := PackedByteArray(); d.resize(n * n * 4); var steps: float = maxf(o.shades - 1, 1); var line: float = o.outline
	for i in n * n:
		if solid[i] == 0: continue
		var v := tone[i]; if far[i] <= line and _thick(i, int(line)): v *= 0.3
		var g := int(clampf(roundf(v * steps) / steps, 0.08, 1) * 255); d[i * 4] = g; d[i * 4 + 1] = g; d[i * 4 + 2] = g; d[i * 4 + 3] = 255
	var im := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, d); if px == 1: return im
	im.resize(n * px, n * px, Image.INTERPOLATE_NEAREST); var big := Image.create(128, 128, false, Image.FORMAT_RGBA8); big.blit_rect(im, Rect2i(0, 0, n * px, n * px), Vector2i.ONE * ((128 - n * px) / 2)); return big
## how a part looks, small, to compare it with others: 16 × 16
static func print_of(im: Image) -> PackedByteArray:
	var s: Image = im.duplicate(); s.convert(Image.FORMAT_RGBA8); s.resize(16, 16, Image.INTERPOLATE_BILINEAR); var d := s.get_data(); var p := PackedByteArray()
	for i in 256: p.append(d[i * 4 + 3] * (128 + d[i * 4] / 2) / 255)
	return p
static func apart(a: PackedByteArray, b: PackedByteArray) -> float:
	var sum := 0; var all := 1
	for i in a.size(): sum += absi(a[i] - b[i]); all += maxi(a[i], b[i])
	return float(sum) / all
