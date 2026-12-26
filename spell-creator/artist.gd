extends RefCounted
## THE ART GENERATOR. It knows no picture by name: it reads whatever PNGs are in art/, finds the ones whose words suit a skill, and joins,
## bends, colours and moves them. Only the skill's `look` and words go in; the spell algorithm never hears from it, so either can change alone.
##   wish (words of the skill) → recipe (parts and numbers) → compare with every other spell → frames
## A recipe is plain data and is kept in art.json, so a spell looks the same tomorrow even when new parts are added.
const Painter := preload("res://spell-creator/painter.gd")
const Staging := preload("res://spell-creator/staging.gd")
const Forge := preload("res://spell-creator/forge.gd")
const Style := preload("res://spell-creator/style.gd")
const Animator := preload("res://spell-creator/animator.gd")
const Behaviours := preload("res://spell-creator/behaviours.gd")
const DETAIL := {"Fine": 128, "Medium": 96, "Chunky": 64, "Very chunky": 48}
const MADE := 3 # recipes of an older art generator are thrown away and made again
const DIR := "res://spell-creator/art/"
const ROLES := ["bodies", "weapons", "motifs", "bits", "surfaces"]
const SIZE := 128
const FRAMES := 48
const ICON := 64
const CLOSE := 0.16 # how different two spells must look at least: 0 the same, 1 nothing in common
## ways to put the crest's motif together with the body
const JOINS := ["inside", "satellites", "tail", "alternate", "under", "turns into", "tip", "mirrored"]
var L: RefCounted; var path: String; var acts := Behaviours.new()
var parts := {} # role -> { name -> { w, h, tone, alpha, words } }
var palettes := {} # name -> [Color]
var layouts := {}
var elements := {} # damage type -> { strokes, loose, glow }
var recipes := {} # skill id -> recipe
var prints := {} # skill id -> how it looks, for comparing
var used := {} # "bodies/sword" -> how many spells use it
var rng := RandomNumberGenerator.new()
var style := {}; var style_path := ""; var neutral := Style.usual() # the sliders; and what spells are compared with, whatever the sliders say
var made := {} # parts made for one spell, as long as they are needed
var moves := Animator.new() # the animation algorithm: it gets the finished recipe and makes it move
var fits := {} # shape, weapon type or look word -> how to make a part for it

func _init(lists: RefCounted, keep := "res://spell-creator/art.json") -> void:
	Painter.prepare(); L = lists; path = keep; var words := {}; style_path = Style.PLACE if keep == "res://spell-creator/art.json" else ""; style = Style.load_(style_path)
	for l in _text("made-parts.txt"): var i: int = l.find(":"); fits[l.left(i).to_lower()] = l.substr(i + 1).strip_edges()
	for l in _text("tags.txt") + _text("made-tags.txt"): var i: int = l.find(":"); var n: String = l.left(i); words[n] = words.get(n, []) + _words(l.substr(i + 1))
	for l in _text("palettes.txt"): var i: int = l.find(":"); palettes[l.left(i).to_lower()] = Array(l.substr(i + 1).split(" ", false)).map(func(h): return Color(h))
	for l in _text("layouts.txt"): var i: int = l.find(":"); layouts[l.left(i)] = _words(l.substr(i + 1))
	for l in _text("elements.txt"):
		var i: int = l.find(":"); var d := {}
		for q in l.substr(i + 1).split(";", false): var w: String = q.strip_edges(); var k: int = w.find(" "); d[w.left(k)] = _words(w.substr(k + 1))
		elements[l.left(i).to_lower()] = d
	for r in ROLES:
		parts[r] = {}
		for f in DirAccess.get_files_at(DIR + r):
			if f.get_extension().to_lower() != "png": continue
			var im := Image.new(); if im.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + r + "/" + f)) != OK: push_warning("Could not read " + f); continue
			parts[r][f.get_basename()] = _part(im, r, f.get_basename().to_lower().replace("_", "-"), words)
	if path != "" and FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary: for id in d: if d[id].recipe.get("made", 1) == MADE: _keep(id, d[id].recipe, Marshalls.base64_to_raw(d[id].print))
func _text(f: String) -> Array: return Array(FileAccess.get_file_as_string(DIR + f).split("\n")).map(func(l): return l.strip_edges()).filter(func(l): return ":" in l and not l.begins_with("#"))
func _words(t: String) -> Array: return Array(t.to_lower().split(",", false)).map(func(w): return w.strip_edges())
## a picture made ready. Its name may end in the frames of a sheet, "flame_8x1" (across x down), and hold the word "color" to keep its own colours
func _part(im: Image, role: String, n: String, words: Dictionary) -> Dictionary:
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8); var about: Array = words.get(n, []) + Array(n.split("-")); var grid := n.get_slice("-", n.get_slice_count("-") - 1).split("x")
	if role != "surfaces" and grid.size() == 2 and grid[0].is_valid_int() and grid[1].is_valid_int() and int(grid[0]) * int(grid[1]) > 1 and int(grid[0]) * int(grid[1]) <= 256:
		var w := im.get_width() / int(grid[0]); var h := im.get_height() / int(grid[1])
		if w >= 4 and h >= 4:
			var all := []; var last := 0
			for i in int(grid[0]) * int(grid[1]): var f := im.get_region(Rect2i(i % int(grid[0]) * w, i / int(grid[0]) * h, w, h)); all.append(_one_part(f, role, "color" in about)); if not f.is_invisible(): last = i
			var p: Dictionary = all[last / 3].duplicate(); p.words = about; p.frames = all.slice(0, last + 1); return p
	var p := _one_part(im, role, "color" in about); p.words = about; return p
func _one_part(im: Image, role: String, own: bool) -> Dictionary:
	var most := 64 if role == "surfaces" else 128
	if role == "surfaces": im.resize(64, 64, Image.INTERPOLATE_NEAREST)
	elif maxi(im.get_width(), im.get_height()) > most: var k := float(most) / maxi(im.get_width(), im.get_height()); im.resize(maxi(1, int(im.get_width() * k)), maxi(1, int(im.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var p := _pixels(im, own); if role == "surfaces": return p
	p.small = [] # smaller copies, averaged, so that a small picture is as clean as a large one
	var s: Image = im.duplicate(); s.premultiply_alpha()
	while maxi(s.get_width(), s.get_height()) > 14:
		s = s.duplicate(); s.resize(maxi(1, s.get_width() / 2), maxi(1, s.get_height() / 2), Image.INTERPOLATE_BILINEAR); var d := s.get_data()
		for i in range(0, d.size(), 4): if d[i + 3]: for z in 3: d[i + z] = mini(255, d[i + z] * 255 / d[i + 3])
		p.small.append(_pixels(Image.create_from_data(s.get_width(), s.get_height(), false, Image.FORMAT_RGBA8, d), own))
	return p
func _pixels(im: Image, own: bool) -> Dictionary:
	var d := im.get_data(); var tone := PackedByteArray(); var alpha := PackedByteArray(); tone.resize(d.size() / 4); alpha.resize(d.size() / 4)
	for i in tone.size(): tone[i] = (d[i * 4] * 77 + d[i * 4 + 1] * 151 + d[i * 4 + 2] * 28) >> 8; alpha[i] = d[i * 4 + 3]
	var p := {"w": im.get_width(), "h": im.get_height(), "tone": tone, "alpha": alpha}
	if own: p.rgb = d
	return p
func store() -> void:
	if path == "": return
	var d := {}
	for id in recipes: d[id] = {"recipe": recipes[id], "print": Marshalls.raw_to_base64(prints[id])}
	var f := FileAccess.open(path, FileAccess.WRITE); if f: f.store_string(JSON.stringify(d, "", false))
func _keep(id: String, r: Dictionary, p: PackedByteArray) -> void:
	forget(id); recipes[id] = r; prints[id] = p
	for k in ROLES: var u: String = k + "/" + r[k]; used[u] = used.get(u, 0) + 1
	moves.count(r.anim)
func forget(id: String) -> void:
	if not recipes.has(id): return
	for k in ROLES: used[k + "/" + recipes[id][k]] -= 1
	moves.count(recipes[id].anim, -1); recipes.erase(id); prints.erase(id)
func reset() -> void:
	if path != "" and FileAccess.file_exists(path): DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path.get_basename() + "-before-reset.json"))
	recipes.clear(); prints.clear(); used.clear(); moves.used.clear(); store()

# ------------------------------------------------------------------ what the skill asks for
## words and how much each matters, for one kind of part
func _wish(s: Dictionary, look: Dictionary, role: String, M: RefCounted) -> Dictionary:
	var w := {}; var add := func(t: String, k: float): var q := t.to_lower(); w[q] = maxf(w.get(q, 0.0), k)
	var body := role == "bodies"; var from: Array = s.get("crest_from", []); var type: String = s.stats.get("Damage type", "")
	add.call(look.shape, 9.0 if body else 0.0); add.call(look.shape_2, 2.0 if body else 0.0)
	for i in look.words.size(): add.call(look.words[i], [2.0, 1.2][mini(i, 1)] * (2.0 if role == "surfaces" else 1.0))
	add.call(s.crest_name, 6.0); add.call(type, 3.0 if role in ["bits", "surfaces"] else 1.5)
	for n in [s.crest_name] + from:
		add.call(n, 5.0); var ideas: Array = M.trait_(n, "ideas"); for i in ideas.size(): add.call(ideas[i], 3.5 / (1 + i * 0.5))
	for e in s.effects: add.call(e.name, 1.5)
	if role == "weapons": add.call(s.get("weapon", ""), 40.0)
	add.call(s.stone, 1.0); return w
func _choose(role: String, wish: Dictionary) -> String:
	var names: Array = parts[role].keys().filter(func(q): return not q.begins_with("~")); if names.is_empty(): return ""
	var w := []
	for n in names:
		var sum := 0.0
		for t in parts[role][n].words: sum += wish.get(t, 0.0)
		w.append(pow(sum + 0.25, 2.0) / (1.0 + 0.15 * used.get(role + "/" + n, 0)))
	var r: float = rng.randf() * w.reduce(func(a, b): return a + b, 0.0)
	for i in names.size(): r -= w[i]; if r <= 0: return names[i]
	return names[-1]
func _any(a: Array): return a[rng.randi() % a.size()]
func _palette(n: String, type: String, M: RefCounted) -> String:
	if palettes.has(n.to_lower()): return n.to_lower()
	var t: Array = M.trait_(n, "type"); return t[0].to_lower() if t.size() and palettes.has(t[0].to_lower()) else type.to_lower() if palettes.has(type.to_lower()) else L.kind("damage-types", type).to_lower() if palettes.has(L.kind("damage-types", type).to_lower()) else palettes.keys()[hash(n) % palettes.size()]
func _recipe(s: Dictionary, look: Dictionary, delivery: String, M: RefCounted, turn: int) -> Dictionary:
	rng.seed = hash("%d art %d" % [look.seed, turn]); var r := {}; for k in ROLES: r[k] = _choose(k, _wish(s, look, k, M))
	if not r.has("weapons"): r.weapons = ""
	var type: String = s.stats.get("Damage type", M.trait_(s.crest_name, "type")[0] if M.trait_(s.crest_name, "type").size() else ""); r.color = _palette(type if type else s.crest_name, type, M); r.color_2 = _palette(look.color_2 if rng.randf() < 0.6 else s.crest_name, type, M)
	var scene: PackedStringArray = _any(layouts.get(delivery, layouts.get(L.kind("deliveries", delivery), ["burst"]))).split(" ", false); r.layout = scene[0]; r.crowd = "many" if "many" in scene else "one" if "one" in scene else ""; r.zoom = 1.3 if "big" in scene else 0.75 if "small" in scene else 1.0
	var shots := str(s.stats.get("Number of projectiles", "0")).to_int()
	r.motion = look.motion; r.motion_2 = look.motion_2; r.join = _any(JOINS); r.copies = 1 if r.crowd == "one" else maxi(int(look.copies), 3) if r.crowd == "many" else shots if shots > 0 else int(look.copies); # as many as the skill really has
	r.bend = look.bend; r.stretch = clampf(look.stretch, 0.75, 1.45); r.wind_up = look.wind_up; r.peak = look.peak; r.fade = 0.3 + 0.5 * look.fade; r.made = MADE
	var own: Dictionary = elements.get(type.to_lower(), elements.get(L.kind("damage-types", type).to_lower(), elements.get(r.color, {}))); var other: Dictionary = elements.get(r.color_2, own); r.stroke = _any(own.get("strokes", ["light"])); r.stroke_2 = _any(other.get("strokes", ["light"]) + ["light", "wind"]); r.loose = own.get("loose", ["spark"]).duplicate(); if rng.randf() < 0.5: r.loose.append(_any(other.get("loose", ["star"])))
	r.glow = float(own.get("glow", ["1"])[0]) * rng.randf_range(0.8, 1.2); r.fill = _any([0.65, 0.8, 0.95]); if look.words[0] in ["Metallic", "Heavy", "Crystal", "Frozen", "Sharp", "Spiked"]: r.fill = 0.9
	r.hue = rng.randf_range(-0.035, 0.035); r.spin = _any([-1, 1]); r.phase = rng.randf(); r.pattern = rng.randf(); r.bits_n = rng.randi_range(4, 16); r.scroll = [rng.randf_range(-1, 1), rng.randf_range(-1, 1)]; r.seed = rng.randi() % 100000; if r.layout in ["enchant", "conjure"]: r.shows = "weapons"
	r.made_for = {}; var role: String = "weapons" if r.has("shows") else "bodies"; var plan := _plan(_about(s, look, role), look, role); var wanted := _about(s, look, role).to_lower(); if s.has("creature"): wanted = "a creature is always drawn"
	var lucky: bool = rng.randf() < style.fresh or not has_word(role, wanted); var no := rng.randi() % 1000000
	if lucky and plan.size(): r.made_for[role] = {"kind": plan.kind, "seed": no, "options": plan.options}; r[role] = "~" + look_name(r.made_for[role])
	# the weapon in the picture is always the weapon of the skill, whatever the layout
	var arm: String = s.get("weapon", "").to_lower()
	if arm and role != "weapons" and not arm in parts.weapons.get(r.weapons, {}).get("words", []):
		var q := _plan(s.weapon, look, "weapons"); if q.size(): r.made_for.weapons = {"kind": q.kind, "seed": no + 1, "options": q.options}; r.weapons = "~" + look_name(r.made_for.weapons)
	for k in {"ripple":
		0.1, "grain": 0.3, "speed": 1.0, "size": 1.0, "teeth": 0.0, "hollow": 0.0, "holes": 0.0, "hot": 0.0}: # the look words, the first counting most
		var usual: float = {"grain": 0.3, "speed": 1.0, "size": 1.0, "ripple": 0.1}.get(k, 0.0); var a := float(L.get_("look-words", look.words[0], k, str(usual))); var b := float(L.get_("look-words", look.words[1], k, str(usual))); r[k] = lerpf(usual, a, look.word_strength[0]) * 0.7 + lerpf(usual, b, look.word_strength[1]) * 0.3
	r.edge = L.get_("look-words", look.words[0], "edge", "dark"); r.drift = L.get_("look-words", look.words[0], "drift", "out"); r.faint = s.get("always", false)
	var w := _wish(s, look, "moves", M); for t in [r.stroke, r.stroke_2, s.get("group", ""), delivery]: w[t.to_lower()] = 3.0
	r.anim = moves.plan(w, rng, {"move": look.motion, "move_2": look.motion_2}); return r

## what the picture in the middle has to be: the creature, the weapon, or the shape the skill was given
func _about(s: Dictionary, look: Dictionary, role: String) -> String: return s.get("weapon", "") if role == "weapons" else L.get_("creatures", s.creature, "body", "Beast") + " body" if s.has("creature") else look.shape
## how to make a part for a shape or weapon, changed by the look words; empty when it only has pictures
func _plan(want: String, look: Dictionary, role: String) -> Dictionary:
	var o := style.duplicate(); if role == "weapons" and not fits.has(want.to_lower()) and not want in Style.WEAPONS: want = L.kind("weapons", want)
	var t: String = fits.get(want.to_lower(), "Shapes; drawn " + want if Forge.plans().has(want) else ""); var kind := t.get_slice(";", 0).strip_edges(); var i := t.find("; drawn ")
	if i >= 0: o.creature = t.substr(i + 8).get_slice(";", 0).strip_edges()
	if role == "weapons" and want in Style.WEAPONS: kind = "Weapons"; o.weapon = want
	elif not kind in Forge.KINDS: return {}
	else: Style.apply(o, t.substr(kind.length()))
	for w in look.words: Style.apply(o, fits.get(w.to_lower(), ""))
	for k in o.keys(): if k.begins_with("fx_") or k == "fresh": o.erase(k)
	return {"kind": kind, "options": o}
## whether any picture is about this
func has_word(role: String, w: String) -> bool: return parts[role].keys().any(func(n): return not n.begins_with("~") and w in parts[role][n].words)
func look_name(m: Dictionary) -> String: return "%s %d" % [m.kind.to_lower().trim_suffix("s"), int(m.seed)]
## everything one drawing needs, as its own copy, so that threads never read what the screen is changing
func with_(r: Dictionary, st := style) -> Dictionary:
	var p := {"bits": parts.bits, "surfaces": parts.surfaces}
	for k in ["bodies", "weapons", "motifs"]: var n: String = r.get(k, ""); p[k] = {n: parts[k].get(n, {})}
	var m: Dictionary = r.get("made_for", {})
	for k in m:
		if not made.has(r[k]): var d := Forge.make(m[k].kind, int(m[k].seed), Style.usual().merged(m[k].options, true)); made[r[k]] = _part(d.image, k, "", {}).merged({"words": d.words}, true)
		p[k][r[k]] = made[r[k]]
	if made.size() > 80: made.clear()
	return {"parts": p, "anim": moves.pieces(r.anim), "style": st.duplicate(), "a": _ramp(r.color, r.hue + st.fx_hue, st.fx_color), "b": _ramp(r.color_2, r.hue + st.fx_hue, st.fx_color)}
## the recipe of a skill; made once, compared with every other spell, then kept. `again` asks for another one.
## Several versions are drawn small, side by side on all cores. Of those that are different enough, the judge keeps the best looking one.
func recipe(id: String, s: Dictionary, look: Dictionary, delivery: String, M: RefCounted, again := false) -> Dictionary:
	if recipes.has(id) and not again: return recipes[id]
	var turn: int = recipes.get(id, {}).get("turn", 0) + (100 if again else 0); forget(id); var best := {}; var many := clampi(int(style.fx_care), 1, 16)
	for round_ in 3:
		var tries := []
		for k in many: var r := _recipe(s, look, delivery, M, turn + round_ * many + k); tries.append({"r": r, "w": with_(r, neutral)})
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k): tries[k].merge(_study(tries[k].r, tries[k].w)); tries[k].far = nearest(tries[k].print), many))
		for x in tries:
			x.worth = x.score + (1.0 if x.far >= CLOSE else x.far)
			if best.is_empty() or x.worth > best.worth: best = x
		if best.worth >= 1.45: break
	var r: Dictionary = best.r; r.turn = turn; r.apart = snappedf(best.far, 0.001); r.score = snappedf(best.score, 0.01); _keep(id, r, best.print); return r
## how a spell looks, small: four moments of 12 × 12, where it is and which colour; and how good it looks, 0-1
func print_of(r: Dictionary) -> PackedByteArray: return _study(r, with_(r, neutral)).print
func _study(r: Dictionary, w: Dictionary) -> Dictionary:
	var o := PackedByteArray()
	if r.layout == "none":
		# nothing but an icon to compare
		var im := icon(r, w); im.resize(24, 24, Image.INTERPOLATE_BILINEAR); var d := im.get_data()
		for z in 4: for y in 12: for x in 12: var i := ((y * 2 + z / 2) * 24 + x * 2 + z % 2) * 4; o.append(d[i]); o.append(d[i + 1]); o.append(d[i + 2])
		return {"print": o, "score": 0.7}
	var shots := [0.3, 0.45, 0.6, 0.78, 0.985].map(func(t): return draw(r, t, 48, w))
	for d in shots.slice(0, 4):
		for y in 12: for x in 12:
			var c := [0, 0, 0]
			for q in 16: var i: int = ((y * 4 + q / 4) * 48 + x * 4 + q % 4) * 4; for z in 3: c[z] += d[i + z]
			for z in 3: o.append(c[z] / 16)
	return {"print": o, "score": judge(shots, 0.4 if r.faint else 1.0)}
## THE JUDGE. What makes an effect good to look at, measured: it fills its room but not all of it, has light and shade and some
## clear shape, does not burn out, is not cut off at the border, moves, and is gone at the end.
static func judge(shots: Array, strong := 1.0) -> float:
	var full := 0.0; var shade := 0.0; var white := 0.0; var cut := 0.0; var moves_ := 0.0; var crisp := 0.0; var last: PackedByteArray; var end := 0.0
	for k in shots.size():
		var d: PackedByteArray = shots[k]; var n := 0; var sum := 0.0; var sq := 0.0; var hot := 0; var rim := 0; var turn := 0.0; var edges := 0
		for i in 2304:
			var q := i * 4; var top := maxi(d[q], maxi(d[q + 1], d[q + 2])) / 255.0 / strong; if k and k < 4: turn += absf(top - last[q + 1] / 255.0 / strong)
			if top < 0.16: continue
			n += 1; sum += top; sq += top * top; if mini(d[q], mini(d[q + 1], d[q + 2])) > 225: hot += 1
			var x := i % 48; if x == 0 or x == 47 or i < 48 or i >= 2256: rim += 1
			elif absf(d[q + 1] - d[q - 3]) + absf(d[q + 1] - d[q - 191]) > 60: edges += 1
		if k == 4: end = n / 2304.0; break
		last = d; if n == 0: continue
		full = maxf(full, n / 2304.0); shade = maxf(shade, sqrt(maxf(0, sq / n - pow(sum / n, 2)))); white = maxf(white, float(hot) / n); cut = maxf(cut, rim / 188.0); moves_ += turn / n / 3; crisp = maxf(crisp, float(edges) / n)
	return clampf(0.3 * clampf(full / 0.22, 0, 1) * clampf((0.85 - full) / 0.3, 0, 1) + 0.25 * clampf(shade / 0.3, 0, 1) + 0.2 * clampf(moves_ / 0.8, 0, 1) + 0.25 * clampf(crisp / 0.6, 0, 1) - 0.5 * maxf(0, white - 0.25) - 0.9 * maxf(0, cut - 0.1) - 0.8 * maxf(0, end - 0.03), 0, 1)
func nearest(p: PackedByteArray) -> float:
	var best := 1.0
	for q in prints.values():
		var sum := 0; var all := 1
		for i in range(0, p.size(), 5): sum += absi(p[i] - q[i]); all += maxi(p[i], q[i])
		best = minf(best, float(sum) / all)
	return best

# ------------------------------------------------------------------ drawing
## six colours, dark to bright, from a palette of any length
func _ramp(n: String, hue: float, strong := 1.0) -> Array:
	var c: Array = palettes.get(n, [Color("202030"), Color.WHITE]); return range(6).map(func(i): var q: float = i / 5.0 * (c.size() - 1); var k: Color = c[int(q)].lerp(c[mini(int(q) + 1, c.size() - 1)], q - int(q)); return Color.from_hsv(fposmod(k.h + hue, 1), minf(1, k.s * strong), k.v))
func _staging(r: Dictionary, t: float, size: int, w: Dictionary) -> Staging: return Staging.new(Painter.new(size, 1.0 if size == ICON else 0.88), r, w, t)
## one moment of a spell as RGBA pixels with premultiplied alpha, `size` wide
func draw(r: Dictionary, t: float, size := SIZE, w := with_(r)) -> PackedByteArray:
	var s := _staging(r, t, size, w); s.play(); var d := s.P.bytes(); if r.faint: for i in d.size(): d[i] = int(d[i] * 0.4)
	return d
## the icon, on a dark plate in the spell's colours
func icon(r: Dictionary, w := with_(r)) -> Image:
	var s := _staging(r, 0.5, ICON, w); s.still(); var d := s.P.bytes(); var im := Image.create(ICON, ICON, false, Image.FORMAT_RGBA8); var back: Color = s.A[0].darkened(0.5)
	for y in ICON: for x in ICON:
		var far := maxi(absi(x * 2 - 63), absi(y * 2 - 63)); var i := (y * ICON + x) * 4; var a := 1 - d[i + 3] / 255.0; var c := Color(back.r * a + d[i] / 255.0, back.g * a + d[i + 1] / 255.0, back.b * a + d[i + 2] / 255.0)
		if far >= 61: c = Color("07060d")
		elif far >= 59: c = s.A[3]
		im.set_pixel(x, y, c)
	return im
## all frames at once, on every free core; ask `ready` until it answers
class Job extends RefCounted:
	var r: Dictionary; var artist: RefCounted; var frames: Array = []; var icon: Image; var task := -1; var w: Dictionary; var size := SIZE
	func start() -> void: frames.resize(FRAMES); task = WorkerThreadPool.add_group_task(_one, FRAMES + 1)
	func _one(i: int) -> void:
		if i == FRAMES: icon = artist.icon(r, w)
		else: frames[i] = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, artist.draw(r, (i + 0.5) / FRAMES, size, w))
	func ready() -> bool: return task < 0 or WorkerThreadPool.is_group_task_completed(task)
	func finish() -> void: if task >= 0: WorkerThreadPool.wait_for_group_task_completion(task); task = -1
func bake(r: Dictionary) -> Job: var j := Job.new(); j.r = r; j.artist = self; j.w = with_(r); j.size = DETAIL.get(style.fx_detail, SIZE); j.start(); return j

# ------------------------------------------------------------------ parts you keep
## saves a made part as a PNG among the others, so every spell may use it from now on
func keep_part(kind: String, d: Dictionary, no: int) -> String:
	var role := "weapons" if kind == "Weapons" else "bodies"; var n: String = "%s-made-%d" % [d.name, no]; var file := DIR + role + "/" + n + ".png"; if parts[role].has(n): return n
	if d.image.save_png(ProjectSettings.globalize_path(file)) != OK: return ""
	_tag(n, d.words); parts[role][n] = _part(d.image, role, n, {n: d.words}); return n
## a picture of your own: kept as a PNG among the others, `across` × `down` frames when it is a sheet; own: it keeps its colours
func add_picture(im: Image, role: String, name_: String, about: Array, across := 1, down := 1, own := false) -> String:
	var n := name_ + ("-%dx%d" % [across, down] if across * down > 1 else ""); var no := 2
	while parts[role].has(n): n = "%s-%d" % [name_, no] + ("-%dx%d" % [across, down] if across * down > 1 else ""); no += 1
	if im.save_png(ProjectSettings.globalize_path(DIR + role + "/" + n + ".png")) != OK: return ""
	var w := about + (["color"] if own else []); _tag(n, w); parts[role][n] = _part(im.duplicate(), role, n, {n: w}); return n
func _tag(n: String, about: Array) -> void:
	var t := FileAccess.get_file_as_string(DIR + "made-tags.txt") if FileAccess.file_exists(DIR + "made-tags.txt") else "# Words of the parts you kept from the Art tuning screen. To throw one out, delete its PNG and its line here.\n"
	var f := FileAccess.open(DIR + "made-tags.txt", FileAccess.WRITE); if f: f.store_string(t + "%s: %s\n" % [n, ", ".join(about)]); f.close()
