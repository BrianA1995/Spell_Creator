extends RefCounted
## Turns a skill into what the game plays: small picture sheets, its icon and spell.json. `make` keeps it in memory (that is what the creator
## shows), `save` writes the same thing into a folder. spell_player.gd plays both. The sheets are ordinary PNG files, so you may paint over them.
const Staging := preload("res://spell-creator/staging.gd")
const Painter := preload("res://spell-creator/painter.gd")
const PLACE := "res://spells/"
const COLUMNS := 8
const LINE := [128, 40] # how long and how high the picture of a ribbon is
## what a trigger waits for, by its kind; all others are shown once when tested, and a game can fire them itself
const EVENTS := {"On cast": "cast", "On hit": "hit", "On critical": "crit", "On kill": "kill", "On the third hit": "third", "When enemies are grouped": "many", "When the target already has an effect": "again", "After another skill": "cast"}
static func slug(t: String) -> String:
	var o := ""
	for c in t.to_lower(): o += c if c in "abcdefghijklmnopqrstuvwxyz0123456789" else "-"
	while "--" in o: o = o.replace("--", "-")
	return o.trim_prefix("-").trim_suffix("-")
## all a skill needs to be played, or saved. Uses every free core.
static func make(art: RefCounted, id: String, s: Dictionary, r: Dictionary, beast: Dictionary = {}) -> Dictionary: return start(art, id, s, r, beast).finish()
static func start(art: RefCounted, id: String, s: Dictionary, r: Dictionary, beast: Dictionary = {}) -> Job: var j := Job.new(); j.start(art, id, s, r, beast); return j
class Job extends RefCounted:
	var art: RefCounted; var task := -1; var jobs: Array = []; var out: Array = []; var d: Dictionary; var icon: Image; var r: Dictionary; var w: Dictionary; var q: Dictionary
	func start(a: RefCounted, id: String, s: Dictionary, recipe: Dictionary, beast: Dictionary) -> void:
		art = a; r = recipe; w = art.with_(r); q = r.duplicate(); q.fade = 0.32; q.wind_up = 0.2; q.layout = "piece"; w = w.duplicate(); w.anim = w.anim.duplicate(); w.anim.rhythm = {"pts": PackedVector2Array([Vector2.ZERO, Vector2.ONE])}
		var seed_ := int(r.seed); var know := {"size": clampf(float(str(s.stats.get("Area size", "2"))), 1.2, 4.5), "reach": clampf(float(str(s.stats.get("Distance", "6"))), 3, 8), "last": clampf(float(str(s.stats.get("Duration", "3"))), 6, 10) if s.get("sort", "") == "Summon" else clampf(float(str(s.stats.get("Duration", "3"))), 1.5, 5), "shots": int(float(str(s.stats.get("Number of projectiles", "0"))))}
		var way: String = s.get("delivery", ""); var kind_: String = art.L.get_("deliveries", way, "sort", "Spell")
		if s.get("always", false) and not kind_ in ["Aura", "Passive", "Weapon enchantment"]: way = "Aura" # from before there were kinds
		if s.has("attacks"): way = "Passive trait"
		var act: Array = art.acts.plan(way, art.L.kind("deliveries", way), seed_, know); var sp := []
		for x in s.get("specials", []):
			var said := RegEx.create_from_string("\\d+").search(x.do_says); var k: Dictionary = know.merged({"said": clampf(float(said.get_string()), 2, 6) if said and not "%" in x.do_says.substr(said.get_end(), 1) else 3.0}, true)
			var kind: String = art.L.kind("triggers", x.when); sp.append(x.merged({"ev": EVENTS.get(x.when, EVENTS.get(kind, "other") if kind != "After another skill" else "other"), "act": art.acts.plan(x.do, art.L.kind("twists", x.do), seed_ + 7, k)}))
		var uses := {}; var big := {}
		for row in act + sp.reduce(func(l, x): return l + x.act, []):
			for k in [row.what] + row.steps.filter(func(st): return st.has("as")).map(func(st): return st["as"]): uses[k] = 1; big[k] = clampf(maxf(big.get(k, 1.0), row.size * (row.steps.reduce(func(m, st): return maxf(m, st.get("big", 1.0)), 1.0))), 1.0, 2.2); if row.size < 0.75: uses[k + "_small"] = 1
		var sheets := {}
		if s.has("attacks"): uses["creature"] = 1; big["creature"] = 1.0 # the companion itself: the game lets it float beside you
		for k in ["thing", "motif", "weapon", "creature"]:
			if not uses.has(k) and k != "motif" and k != "thing": continue
			if k == "weapon" and r.get("weapons", "") == "": continue
			_sheet(sheets, k, k, 28.0 * big.get(k, 1.0), 8, big.get(k, 1.0), beast if k == "creature" else {})
			if uses.has(k + "_small") or k == "motif": _sheet(sheets, k + "_small", k, 14.0, 6, 0.5, beast if k == "creature" else {})
		_sheet(sheets, "bit", "bit", 8.0, 6, 1.0, {}); 
		var c: Array = art._ramp(r.color, r.hue)
		d = {"id": id, "name": s.get("name", id), "text": s.get("text", ""), "kind": s.get("sort", kind_), "group": s.get("group", ""), "crest_from": s.get("crest_from", []), "crest": s.crest_name, "stone": s.stone, "delivery": way, "weapon": s.get("weapon", ""), "creature": s.get("creature", ""), "ranged": s.get("ranged", false), "always": s.get("always", false),
			"stats": s.stats, "numbers": load("res://spell-creator/exporter.gd").numbers(s.stats), "effects": s.effects, "start": s.get("start", {}), "specials": sp, "act": act, "color": c[4].to_html(false), "matter": {"kind": r.stroke, "ramp": c.map(func(x): return x.to_html(false)), "ramp_2": art._ramp(r.color_2, r.hue).map(func(x): return x.to_html(false)), "loose": r.loose, "glow": snappedf(clampf(r.glow, 0.5, 1.6), 0.01), "own": snappedf(r.phase, 0.001)}, "sheets": sheets}
		if s.has("weapon_reach"): d.numbers["Weapon reach"] = s.weapon_reach
		out.resize(jobs.size() + 1); task = WorkerThreadPool.add_group_task(_one, jobs.size() + 1)
	func _sheet(all: Dictionary, k: String, kind: String, big: float, n: int, size: float, beast: Dictionary) -> void:
		var cell := int(ceilf(big * {"thing": 1.45, "hit": 1.8, "bit": 1.7, "patch": 1.35}.get(kind, 1.2) / 4)) * 8; all[k] = {"frames": n, "columns": COLUMNS, "cell": cell, "size": size, "seconds": n / 10.0}; var qq := q; var ww := w
		if beast.size(): qq = beast.q; ww = beast.w
		for i in n: jobs.append([k, i, kind, big, cell, (i + 0.5) / n if kind == "hit" else 0.42 + 0.2 * i / n, qq, ww])
	func _one(i: int) -> void:
		if i == jobs.size(): icon = art.icon(r, w); return
		var j: Array = jobs[i]; var p := Painter.new(j[4], 128.0 / j[4]); var st := Staging.new(p, j[6], j[7], j[5]); p.bloom *= 0.45
		if j[2] == "": st.strip(j[0] == "line2")
		else: st.piece(j[2], j[3])
		var b := p.bytes(); b = _straight(b)
		out[i] = Image.create_from_data(j[4], j[4], false, Image.FORMAT_RGBA8, b)
	func ready() -> bool: return task < 0 or WorkerThreadPool.is_group_task_completed(task)
	func finish() -> Dictionary:
		if task < 0: return d
		WorkerThreadPool.wait_for_group_task_completion(task); task = -1; var im := {}
		for i in jobs.size():
			var j: Array = jobs[i]; var c: Dictionary = d.sheets[j[0]]
			if j[2] == "":
				# the ribbon and its mirror image, so that it goes on without a seam
				if not im.has(j[0]): im[j[0]] = Image.create(LINE[0] * 2, LINE[1] * 6, false, Image.FORMAT_RGBA8)
				var part: Image = out[i].get_region(Rect2i(0, 64 - LINE[1] / 2, LINE[0], LINE[1])); im[j[0]].blit_rect(part, Rect2i(0, 0, LINE[0], LINE[1]), Vector2i(0, j[1] * LINE[1])); part.flip_x(); im[j[0]].blit_rect(part, Rect2i(0, 0, LINE[0], LINE[1]), Vector2i(LINE[0], j[1] * LINE[1]))
			else:
				if not im.has(j[0]): im[j[0]] = Image.create(mini(COLUMNS, c.frames) * c.cell, ceili(c.frames / float(COLUMNS)) * c.cell, false, Image.FORMAT_RGBA8); c.columns = mini(COLUMNS, c.frames)
				im[j[0]].blit_rect(out[i], Rect2i(0, 0, c.cell, c.cell), Vector2i(j[1] % COLUMNS, j[1] / COLUMNS) * c.cell)
		d.pictures = im; return d
	func _straight(b: PackedByteArray) -> PackedByteArray:
		for i in range(0, b.size(), 4):
			# light on top has no place in an ordinary PNG: it becomes see-through colour; the faintest haze goes
			var a := maxi(b[i + 3], maxi(b[i], maxi(b[i + 1], b[i + 2]))); if a < 34: b[i + 3] = 0; continue
			b[i] = mini(255, b[i] * 255 / a); b[i + 1] = mini(255, b[i + 1] * 255 / a); b[i + 2] = mini(255, b[i + 2] * 255 / a); b[i + 3] = a
		return b
## makes it playable without a file
static func ready_to_play(d: Dictionary, icon: Image = null) -> Dictionary:
	var o := d.duplicate(); o.sheets = {}; o.erase("pictures")
	for k in d.sheets:
		var c: Dictionary = d.sheets[k].duplicate(); o.sheets[k] = c
		if k.begins_with("line"): c.frame = range(int(c.frames)).map(func(i): return ImageTexture.create_from_image(d.pictures[k].get_region(Rect2i(0, i * int(c.high), d.pictures[k].get_width(), int(c.high)))))
		else: c.tex = ImageTexture.create_from_image(d.pictures[k])
	if icon: o.icon = ImageTexture.create_from_image(icon)
	return o
## → the folder, or "" when it could not be written
static func save(art: RefCounted, id: String, s: Dictionary, r: Dictionary, place := PLACE, beast: Dictionary = {}) -> String:
	var dir: String = place + (slug(s.name) if s.has("name") else slug(id)); if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir)) != OK: return ""
	var j := start(art, id, s, r, beast); var d: Dictionary = j.finish(); var full := ProjectSettings.globalize_path(dir) + "/"
	for k in d.pictures: if d.pictures[k].save_png(full + k + ".png") != OK: return ""
	if j.icon.save_png(full + "icon.png") != OK: return ""
	var o := d.duplicate(); o.erase("pictures"); var f := FileAccess.open(dir + "/spell.json", FileAccess.WRITE); if f == null: return ""
	f.store_string(JSON.stringify(o, "\t", false)); f.close(); return dir
## the stats as plain numbers, by their names, so that a game can count with them: "8.5 s" → 8.5
static func numbers(stats: Dictionary) -> Dictionary:
	var o := {}; var find := RegEx.create_from_string("-?\\d+(\\.\\d+)?")
	for k in stats:
		if k in ["Effect chance", "Effect strength", "Effect duration", "Max stacks", "Damage type"]: continue # these say it for each effect: see effects
		var m := find.search(str(stats[k])); if m: o[k] = float(m.get_string()) * (-1.0 if str(stats[k]).ends_with("pulled") else 1.0)
	return o
