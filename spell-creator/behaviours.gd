extends RefCounted
## Reads behaviours.txt: what every skill and twist does, step by step. The spell algorithm only says which one; this turns the line into plain
## numbers for one skill, so that two skills of the same way still differ in count, angle, timing and size.
const FILE := "res://spell-creator/behaviours.txt"
const STEPS := ["fly", "seek", "hop", "zip", "to", "home", "orbit", "bounce", "crawl", "wander", "gather", "burst", "swing", "thrust", "drop", "rise", "sink", "stay", "wait", "cling", "follow", "guard", "bite", "strike", "shoot", "lash", "pulse", "blink", "hide", "land", "split", "spin", "grow"]
const WHAT := ["thing", "motif", "bit", "weapon", "creature", "patch", "shade", "hero", "none"]
const FOREVER := 1000000.0
var all := {} # name -> the line, unread
var strange: Array = [] # what could not be read, for the check
func _init() -> void:
	for t in FileAccess.get_file_as_string(FILE).split("\n"):
		t = t.strip_edges()
		var i := t.find(":")
		if t == "" or t.begins_with("#") or i < 0: continue
		all[t.left(i)] = t.substr(i + 1).strip_edges()
## one skill's own version → rows of { n, what, at, …, each, x, steps: [{ do, a: [], … }] }
func plan(name_: String, kind: String, seed_: int, know: Dictionary) -> Array:
	var line: String = all.get(name_, all.get(kind, all.get("Projectile", ""))) # a way that is only a name flies, until it gets a line of its own
	var out := []
	if line == "": return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for part in line.split(" & "): out.append(_row(part, rng, know))
	return out
func _row(text: String, rng: RandomNumberGenerator, know: Dictionary) -> Dictionary:
	var bits := text.strip_edges().split(">")
	var head := bits[0].strip_edges()
	var row := {"each": head.begins_with("each:"), "x": 1, "steps": [], "n": 1, "size": 1.0}
	if row.each: head = head.substr(5).strip_edges()
	var w := head.split(" ", false)
	if w.size() < 3 or w[0] != "put": strange.append(text); return row
	var at := 2
	if w[1].begins_with("N="):
		row.n = _num(w[1].substr(2), rng, know)
		if know.get("shots", 0) > 1: row.n = know.shots
	else: row.n = _num(w[1], rng, know)
	row.n = maxi(1, roundi(float(row.n)))
	row.what = w[2]
	if not row.what in WHAT: strange.append(text)
	for q in w.slice(3):
		if q == "at": continue
		if q.length() == 2 and q[0] == "x" and q[1].is_valid_int(): row.x = int(q[1])
		elif "=" in q: row[q.get_slice("=", 0)] = _num(q.get_slice("=", 1), rng, know)
		elif not row.has("at"): row.at = q
		else: row[q] = true
	for b in bits.slice(1):
		var p := b.strip_edges().split(" ", false)
		if p.is_empty(): continue
		var s := {"do": p[0], "a": []}
		if not p[0] in STEPS: strange.append(b)
		for q in p.slice(1):
			if q.length() == 2 and q[0] == "x" and q[1].is_valid_int(): row.x = int(q[1])
			elif "=" in q: s[q.get_slice("=", 0)] = _num(q.get_slice("=", 1), rng, know)
			elif q[0] in "-0123456789" or q.get_slice("*", 0) in ["size", "reach", "last", "always", "said"]: s.a.append(_num(q, rng, know))
			elif s.do in ["to", "zip", "blink"] and s.a.is_empty(): s.a.append(q)
			else: s[q] = true
		row.steps.append(s)
	return row
func _num(t: String, rng: RandomNumberGenerator, know: Dictionary):
	if ":" in t: return [_num(t.get_slice(":", 0), rng, know), _num(t.get_slice(":", 1), rng, know)]
	if "|" in t: var l := t.split("|"); return _num(l[rng.randi() % l.size()], rng, know)
	if "~" in t: return snappedf(rng.randf_range(float(t.get_slice("~", 0)), float(t.get_slice("~", 1))), 0.01)
	var k := t.get_slice("*", 0)
	if k in ["size", "reach", "last", "said"]: return snappedf(float(know.get(k, {"size": 2.0, "reach": 6.0, "last": 3.0, "said": 2.0}[k])) * (float(t.get_slice("*", 1)) if "*" in t else 1.0), 0.01)
	if t == "always": return FOREVER
	return float(t) if t.is_valid_float() else t
