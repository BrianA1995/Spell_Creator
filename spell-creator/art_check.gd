extends Node
## Checks the art generator:  godot --headless --path . res://spell-creator/art_check.tscn -- [folder for pictures, or -] [how many skills] [parts or spells: only that half, so both can run at once]
var bad := 0
func ok(what: String, yes: bool) -> void: print("ok    " if yes else "WRONG ", what); bad += 0 if yes else 1
func _ready() -> void:
	var L = load("res://spell-creator/lists.gd").new(); var lib = load("res://spell-creator/library.gd").new(""); var M = load("res://spell-creator/maker.gd").new(L, lib); var A = load("res://spell-creator/artist.gd").new(L, ""); var a := OS.get_cmdline_user_args(); var most := int(a[1]) if a.size() > 1 else 120; var only: String = a[2] if a.size() > 2 else ""
	if only == "parts": made_parts(A); print("DONE ", "all right" if bad == 0 else "%d wrong" % bad); get_tree().quit(); return
	if only == "moves": moving(A, M, L); print("DONE ", "all right" if bad == 0 else "%d wrong" % bad); get_tree().quit(); return
	for r in A.ROLES: print(r, " ", A.parts[r].size()); ok("every delivery has a layout", L.names("deliveries").all(func(d): return A.layouts.has(d) or A.layouts.has(L.kind("deliveries", d))))
	ok("every damage type has colours", L.names("damage-types").all(func(d): return A.palettes.has(d.to_lower()))); var names: Array = L.names("crests"); var skills := []; seed(4)
	for k in most:
		var n := names.duplicate(); n.shuffle(); var c: Dictionary = M.fuse(n[0], n[1]) if k % 2 else M.base(n[0]); var st: String = L.names("stones").pick_random(); if lib.skills.has(c.id + "|" + st.to_lower()): continue
		var s: Dictionary = M.make(c, st); lib.discover(c, s); skills.append(s)
	if only != "spells": made_parts(A)
	var T := Time.get_ticks_msec(); var apart := []; var empty := []
	for s in skills:
		var r: Dictionary = A.recipe(s.id, s, s.look if s.group != "Companion" else s.attacks[0].look, s.delivery if s.group != "Companion" else s.attacks[0].delivery, M); apart.append(r.apart)
		if A.prints[s.id].count(0) > A.prints[s.id].size() * 0.985: if r.layout != "none": empty.append(s.name)
	apart.sort(); print(skills.size(), " recipes in ", (Time.get_ticks_msec() - T) / 1000.0, " s"); ok("no spell is empty %s" % [empty], empty.is_empty()); ok("nearest two spells: %.2f apart, middle %.2f" % [apart[0], apart[apart.size() / 2]], apart[0] >= A.CLOSE)
	var x = skills[3]; var keep: Dictionary = A.recipes[x.id]; ok("the same recipe draws the same picture", A.draw(keep, 0.5) == A.draw(keep, 0.5)); var r2: Dictionary = keep.duplicate(); r2.bodies = "deleted"; ok("a deleted part is no problem", A.draw(r2, 0.5).size() == 128 * 128 * 4)
	A.recipe(x.id, x, x.look, x.delivery, M, true); ok("drawn differently when asked", A.recipes[x.id].hash() != keep.hash())
	var scores: Array = A.recipes.values().map(func(q): return q.score); scores.sort(); print("judge: spells score from %.2f to %.2f, middle %.2f" % [scores[0], scores[-1], scores[scores.size() / 2]])
	A.path = "user://art_check.json"; A.store(); var B = load("res://spell-creator/artist.gd").new(L, A.path); ok("kept and read back", B.recipes.size() == A.recipes.size() and B.draw(B.recipes[x.id], 0.4) == A.draw(A.recipes[x.id], 0.4)); DirAccess.remove_absolute(ProjectSettings.globalize_path(A.path))
	T = Time.get_ticks_msec(); var j = A.bake(keep); j.finish(); print("one spell drawn in ", Time.get_ticks_msec() - T, " ms")
	if a.size() and a[0] != "-":
		# one row per delivery: icon and seven moments
		var seen := {}; var rows := []; for s in skills: if s.group != "Companion" and not seen.has(s.delivery): seen[s.delivery] = 1; rows.append(s)
		var W := Image.create(8 * 132, rows.size() * 132, false, Image.FORMAT_RGBA8); W.fill(Color("1a1725"))
		for i in rows.size():
			var r: Dictionary = A.recipes[rows[i].id]; var ic: Image = A.icon(r); ic.resize(128, 128, Image.INTERPOLATE_NEAREST); W.blend_rect(ic, Rect2i(0, 0, 128, 128), Vector2i(2, i * 132 + 2)); print(i, " ", rows[i].name, " | ", rows[i].crest_name, " + ", rows[i].stone, " | ", rows[i].delivery, " | ", r.bodies, " + ", r.motifs, " ", r.join, " | ", r.surfaces, " ", r.bits, " | ", r.motion, " | ", rows[i].look.words)
			for k in 7:
				var d: PackedByteArray = A.draw(r, [0.12, 0.24, 0.32, 0.44, 0.58, 0.7, 0.85][k]); for z in range(0, d.size(), 4): var q := 1 - d[z + 3] / 255.0; d[z] = mini(255, int(d[z] + 26 * q)); d[z + 1] = mini(255, int(d[z + 1] + 23 * q)); d[z + 2] = mini(255, int(d[z + 2] + 37 * q)); d[z + 3] = 255
				W.blit_rect(Image.create_from_data(128, 128, false, Image.FORMAT_RGBA8, d), Rect2i(0, 0, 128, 128), Vector2i((k + 1) * 132 + 2, i * 132 + 2))
		W.save_png(a[0] + "/art_sheet.png")
	print("DONE ", "all right" if bad == 0 else "%d wrong" % bad); get_tree().quit()

# ------------------------------------------------------------------ the part maker
var F = load("res://spell-creator/forge.gd"); var St = load("res://spell-creator/style.gd"); var found: Array = []; var runes := 4000
func made_parts(A) -> void:
	var same := true; var empty := []; var prints := {}
	for kind in F.KINDS:
		prints[kind] = []
		for i in 24:
			var d: Dictionary = F.make(kind, i, St.usual()); prints[kind].append(F.print_of(d.image)); if i < 4 and F.make(kind, i, St.usual()).image.get_data() != d.image.get_data(): same = false
		for k in St.ALL:
			# every option at both ends, every choice
			if St.ALL[k][1] == "Spells" or (St.ALL[k][1] in F.KINDS and St.ALL[k][1] != kind): continue
			for v in St.ALL[k][3] if St.is_choice(k) else [St.ALL[k][3], St.ALL[k][4]]:
				var o: Dictionary = St.usual(); o[k] = v; var im: Image = F.make(kind, 7, o).image; var n := 0; var a := im.get_data(); for q in range(3, a.size(), 4): if a[q]: n += 1
				if n < 200 or im.get_size() != Vector2i(128, 128): empty.append("%s %s %s: %d" % [kind, k, v, n])
	ok("the same number gives the same part", same); ok("every option draws something %s" % [empty], empty.is_empty())
	for kind in F.KINDS:
		var twins := 0; for i in 24: for j in i: if F.apart(prints[kind][i], prints[kind][j]) < 0.1: twins += 1
		print("%s: %d of 276 pairs look nearly the same" % [kind, twins])
	found.resize(runes); found.fill(false); WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_hooked, runes)); ok("no rune of %d turns like a pinwheel" % runes, not found.has(true))
	ok("every ready-made style can be read", A._text("art-styles.txt").all(func(l): return St.apply(St.usual(), l.substr(l.find(":") + 1)).size() == St.ALL.size()))
## the same after a quarter turn, but not in a mirror: that is what hooked crosses do
func _hooked(i: int) -> void:
	var o: Dictionary = St.usual(); o.even = (i % 5) / 4.0; o.wild = (i % 3) / 2.0; o.frame = ["None", "Any"][i % 2]; o.wear = 0.0; o.pixels = 2.0; o.spikes = (i % 7) / 6.0; o.complex = (i % 11) / 10.0; var im: Image = F.make("Runes", i, o).image; var turned: Image = im.duplicate(); turned.rotate_90(CLOCKWISE); var other: Image = im.duplicate(); other.flip_x(); var p: PackedByteArray = F.print_of(im)
	found[i] = F.apart(p, F.print_of(turned)) < 0.3 and F.apart(p, F.print_of(other)) > 0.35

# ------------------------------------------------------------------ the animation algorithm
func moving(A, M, L) -> void:
	var V = A.moves; ok("every line of the animation lists can be read %s" % [V.strange.slice(0, 5)], V.strange.is_empty()); var n := 0; for l in V.lists: n += V.lists[l].size(); print(l, " ", V.lists[l].size())
	print(n, " pieces, %s ways to put them together" % String.num_scientific(V.ways())); ok("rhythms run from 0 to 1 and never back", V.lists.rhythms.values().all(func(p): return p.pts[0] == Vector2.ZERO and p.pts[-1] == Vector2.ONE and range(1, p.pts.size()).all(func(i): return p.pts[i].x > p.pts[i - 1].x and p.pts[i].y > p.pts[i - 1].y)))
	ok("a rhythm can be asked when something happens", V.lists.rhythms.values().all(func(p): return absf(V.warp(p.pts, V.unwarp(p.pts, 0.62)) - 0.62) < 0.001))
	# every piece drawn once in a spell of its own, at several moments; with other parts it must look different
	seed(9); var s: Dictionary = M.make(M.base("Fire"), "Mage"); var jobs := []
	for k in V.NEEDS: for x in V.lists[V.NEEDS[k]]: for lay in ["field", "fly", "link"]: var r: Dictionary = A._recipe(s, s.look, "Projectile", M, 0); r.layout = lay; r.wind_up = 0.2; r.fade = 0.6; r.anim.rhythm = V.lists.rhythms.keys()[0]; r.anim[k] = x; jobs.append([r, A.with_(r), k + " " + x])
	var out := []; out.resize(jobs.size()); WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i): out[i] = [0.07, 0.17, 0.25, 0.34, 0.5, 0.68, 0.82, 0.93].map(func(t): return A.draw(jobs[i][0], t, 64, jobs[i][1]).duplicate()), jobs.size()))
	var twins := {}; var alone := {}
	for i in jobs.size():
		var h: int = hash([out[i], jobs[i][0].layout, jobs[i][2].get_slice(" ", 0)]); if not twins.has(h): twins[h] = []
		twins[h].append(jobs[i][2])
	for h in twins: if twins[h].size() == 1: alone[twins[h][0]] = 1
	var same := {}; for j in jobs: if not alone.has(j[2]): same[j[2]] = 1
	print(jobs.size(), " drawn"); ok("every piece can be seen and does something of its own %s" % [same.keys().slice(0, 12)], same.size() < 4)
