extends "res://game/ui/screen.gd"
## The spell creator, on its own: open spell-creator/creator.tscn and press F6. Two crests form a third, each crest takes three stones,
## each stone makes a skill, and every skill is kept in the library. The art generator (artist.gd) draws it from the parts in art/.
const Lists := preload("res://spell-creator/lists.gd")
const Library := preload("res://spell-creator/library.gd")
const Artist := preload("res://spell-creator/artist.gd")
const Tuner := preload("res://spell-creator/tuner.gd")
const Maker := preload("res://spell-creator/maker.gd")
const Help := preload("res://spell-creator/help.gd")
const Exporter := preload("res://spell-creator/exporter.gd")
const Player := preload("res://spell-creator/spell_player.gd")
const Arena := preload("res://spell-creator/arena.gd")
const TINT := {"Offensive": Color("ff8a6b"), "Defensive": Color("8fc4ff"), "Support": Color("8fe39a"), "Control": Color("d6a2ff"), "Utility": Color("ffe08a"), "Companion": Color("ff9fd0")}
const WHY := ["Boring", "Too much like another", "Makes no sense", "Too strong", "Too weak", "Bad name", "Something else"]
const SORTS := ["Newest first", "Oldest first", "Name", "Crest", "Class stone", "Group"]
const SHOWN := 150 # the list shows this many at a time; search narrows it
var L := Lists.new(); var lib: Library; var M: Maker; var art: Artist
var stages: Array = [] # what is being drawn for the right side: { id, job, icon }
var drawn := {} # id -> the skill, ready to play, the latest few
var arena: Control; var foot: Label # the line at the bottom
var clock := 0.0; var tuner: Tuner; var tuning := false
var pair := [-1, -1]; var crests: Array = []; var stones := [[-1, -1, -1], [-1, -1, -1], [-1, -1, -1]]
var open := "" # the skill on the right
var sort := 0; var in_library := false; var find := {"text": "", "crest": "", "stone": "", "group": ""}
var left: VBoxContainer; var right: VBoxContainer; var scroll: ScrollContainer; var tabs: Array[Button] = []

func build() -> void:
	back = ""; if lib == null: lib = Library.new()
	if art == null: art = Artist.new(L)
	M = Maker.new(L, lib); theme = Data.ui_theme.duplicate()
	for c in ["normal", "focus"]: theme.set_stylebox(c, "LineEdit", Kit.box(Color("0f0c18"), Kit.EDGE if c == "normal" else Color.WHITE))
	theme.set_stylebox("panel", "PopupMenu", Kit.box(Kit.PANEL, Kit.EDGE)); theme.set_stylebox("hover", "PopupMenu", Kit.box(Color("4a3a2a"), Kit.GOLD, 1, 2)); theme.set_font_size("font_size", "PopupMenu", 20)
	theme.set_stylebox("panel", "TooltipPanel", Kit.box(Color("0f0c18"), Kit.GOLD, 2, 10)); theme.set_font_size("font_size", "TooltipLabel", 20); theme.set_color("font_color", "TooltipLabel", Kit.TEXT)
	left = Kit.col([], 4); left.custom_minimum_size.x = 570; right = Kit.col([], 8); right.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll = ScrollContainer.new(); scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true; scroll.size_flags_horizontal = SIZE_EXPAND_FILL; scroll.add_child(right)
	var panel := PanelContainer.new(); panel.size_flags_horizontal = SIZE_EXPAND_FILL; panel.add_child(scroll)
	tabs = [Kit.button("Create", func(): _tab(false), 150), Kit.button("Library", func(): _tab(true), 200), Kit.button("Nine random stones", _all_nine, 230), Kit.button("Art tuning", func(): tuning = true; _left(); _right(), 180)]; tuner = Tuner.new(self)
	for i in 4: Help.on(tabs[i], ["tab create", "tab library", "tab nine", "tab tuning"][i])
	var hint := "Page Up / Page Down or the right stick scrolls the skill"; if M.untaught().size(): hint = "Rules the creator has not been taught yet: " + ", ".join(M.untaught())
	if M.unused().size(): hint = "No class uses these deliveries yet, add them in stones.txt: " + ", ".join(M.unused())
	page("Spell creator", Kit.col([Kit.row(tabs), Kit.row([left, panel], 20)]), hint); foot = get_child(-1).get_child(0).get_child(2); foot.set_meta("hint", hint); foot.mouse_filter = MOUSE_FILTER_PASS; left.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	_tab(false); first = left.get_child(0).get_child(0)

func _process(dt: float) -> void:
	if tuning: tuner.tick()
	clock += dt
	if stages.any(func(x): return x.job != null) and stages.all(func(x): return x.job == null or x.job.ready()):
		for x in stages:
			if x.job: drawn[x.id] = Exporter.ready_to_play(x.job.finish(), x.job.icon); x.job = null
		_perform()
	var by := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y); if absf(by) < 0.25: by = 0.0
	if Input.is_key_pressed(KEY_PAGEDOWN): by = 1.0
	if Input.is_key_pressed(KEY_PAGEUP): by = -1.0
	scroll.scroll_vertical += int(by * dt * 900)

func _exit_tree() -> void: _stop()
func _stop() -> void:
	if tuner: tuner.stop()
	for s in stages: if s.job: s.job.finish()
	arena = null
	stages = []
	if drawn.size() > 24: drawn.clear()
## one skill's icon; its pictures for the arena are drawn in the background
func _stage(p: Array, big: int) -> TextureRect:
	var id: String = p[0]; var icon := Kit.image(ImageTexture.create_from_image(Image.create(Artist.ICON, Artist.ICON, false, Image.FORMAT_RGBA8)), big); icon.texture_filter = TEXTURE_FILTER_NEAREST; icon.size_flags_vertical = SIZE_SHRINK_BEGIN
	stages.append({"id": id, "icon": icon, "job": null if drawn.has(id) else Exporter.start(art, id, p[1], p[2])}); return icon
## the familiars of this build, drawn: they are with you whatever skill you look at
func _pets(but: String) -> Array:
	var o := []; var names := L.names("stones")
	for c in crests.size():
		for i in stones[c]:
			var id: String = "" if i < 0 else "%s|%s" % [crests[c].id, names[i].to_lower()]; if id == but or not lib.skills.has(id) or lib.skills[id].group != "Companion" or o.size() > 1: continue
			var s: Dictionary = lib.skills[id]
			if not drawn.has(id): var j = Exporter.start(art, id, s, art.recipe(id, s, s.look, s.delivery, M)); var d: Dictionary = j.finish(); drawn[id] = Exporter.ready_to_play(d, j.icon)
			o.append(drawn[id])
	return o
## everything is drawn: the arena can begin
func _perform() -> void:
	if stages.any(func(x): return not drawn.has(x.id)): return # another skill was opened meanwhile; it calls this again when it is drawn
	for x in stages: x.icon.texture = drawn[x.id].icon
	if not is_instance_valid(arena) or not lib.skills.has(open): return
	var s: Dictionary = lib.skills[open]; var own: Array = L.many("stones", s.stone, "weapons"); var weapon: String = s.get("weapon", ""); if weapon == "": weapon = own[0] if own.size() else "Sword"
	weapon = L.kind("weapons", weapon)
	if s.group == "Companion": arena.show_(stages.slice(1).map(func(x): return drawn[x.id].merged({"by_pet": true})), weapon, [drawn[s.id]] + _pets(s.id))
	else: arena.show_([drawn[s.id]], weapon, _pets(s.id))
## the live arena, the icon and what can be done with the picture; for a companion also its three attacks
func _art(s: Dictionary) -> void:
	arena = Arena.new(); right.add_child(arena); Help.on(arena, "arena"); var all := _pieces(s); art.store(); var pet: bool = s.group == "Companion"
	var again: Button = Help.on(Kit.button("Redraw", func(): _redraw(s), 130), "redraw"); var keep: Button = Help.on(Kit.button("Save", func(): pass, 130), "save game"); keep.pressed.connect(func(): keep.text = "Saved" if _save(s) else "Could not")
	var side := Kit.col([Kit.row([again, keep])]); side.size_flags_horizontal = SIZE_EXPAND_FILL; var row := Kit.row([_stage(all[0], 1), side]); right.add_child(row)
	if pet:
		for i in s.attacks.size():
			var a: Dictionary = s.attacks[i]; var t := Kit.wrap("%s, every %s s" % [a.name, M._num(a.every)], 100, Kit.GOLD); t.size_flags_horizontal = SIZE_EXPAND_FILL; var words := Kit.wrap(a.text, 100); words.size_flags_horizontal = SIZE_EXPAND_FILL; var c := Kit.col([t, words], 2); c.size_flags_horizontal = SIZE_EXPAND_FILL; right.add_child(Kit.row([_stage(all[i + 1], 1), c]))
	if stages.all(func(x): return x.job == null): _perform.call_deferred()
func _attack(s: Dictionary, a: Dictionary) -> Dictionary: return {"stats": {"Damage type": a.type}, "crest_name": s.crest_name, "crest_from": s.get("crest_from", []), "stone": s.stone, "effects": [a.effect] if a.has("effect") else []}
## another picture for the same skill; the skill itself stays as it is
func _redraw(s: Dictionary) -> void:
	_stop()
	if s.group == "Companion": drawn.erase(s.id); art.recipe(s.id, s, s.look, s.delivery, M, true)
	if s.group == "Companion": for i in s.attacks.size(): var a: Dictionary = s.attacks[i]; drawn.erase("%s#%d" % [s.id, i]); art.recipe("%s#%d" % [s.id, i], _attack(s, a), a.look, a.delivery, M, true)
	else: drawn.erase(s.id); art.recipe(s.id, s, s.look, s.delivery, M, true)
	art.store(); _right()
## what a skill is saved as: itself, and for a companion each of its attacks → [id, skill, recipe]
func _pieces(s: Dictionary) -> Array:
	var o := [[s.id, s, art.recipe(s.id, s, s.look, s.delivery, M)]]
	if s.group == "Companion":
		for i in s.attacks.size():
			var a: Dictionary = s.attacks[i]; var id := "%s#%d" % [s.id, i]; var st := {"Damage type": a.type, "Damage": M._num(a.damage), "Cooldown": M._num(a.every) + " s", "Distance": M._num(a.range) + " m"}
			if a.area: st["Area size"] = M._num(a.get("size", 2.5)) + " m"
			o.append([id, _attack(s, a).merged({"name": s.name + " " + a.name, "text": a.text, "group": "Companion", "delivery": a.delivery, "stats": st}, true), art.recipe(id, _attack(s, a), a.look, a.delivery, M)])
	return o
## → the folders, or nothing when one could not be written
func _save(s: Dictionary, place := Exporter.PLACE) -> Array:
	var out := []
	for p in _pieces(s):
		var dir: String = Exporter.save(art, p[0], p[1], p[2], place); Player.known.erase(dir); out.append(dir)
	art.store(); return [] if "" in out else out
## every skill in the list, one after another, so that the screen stays alive
func _save_all(b: Button) -> void:
	if b.has_meta("busy"): return
	b.set_meta("busy", 1); var all := matching(); var n := 0; _stop()
	for s in all:
		if not is_instance_valid(b) or not b.is_inside_tree(): return
		b.text = "%d of %d" % [n + 1, all.size()]; await get_tree().process_frame; if _save(s).size(): n += 1
	if is_instance_valid(b): b.text = "%d saved" % n; b.remove_meta("busy")
func _tab(library: bool) -> void: in_library = library; tuning = false; _left(); _right()
func _clear(n: Node) -> void:
	for k in n.get_children(): n.remove_child(k); k.queue_free()
func _choice(options: Array, at: int, width: float, empty: String, fn: Callable, taken: Array = [], help := "", each := Callable()) -> OptionButton:
	var b := OptionButton.new(); b.custom_minimum_size = Vector2(width, 40); b.clip_text = true; b.fit_to_longest_item = false; b.add_item(empty)
	for i in options.size(): b.add_item(options[i]); if taken.has(i): b.set_item_disabled(i + 1, true)
	if each.is_valid(): for i in options.size(): b.get_popup().set_item_tooltip(i + 1, each.call(options[i]))
	if help: Help.on(b, help)
	if at >= 0 and each.is_valid(): b.tooltip_text = each.call(options[at])
	b.selected = at + 1; b.item_selected.connect(func(i): Audio.play("select"); fn.call(i - 1)); return b

# ------------------------------------------------------------------ left: creating, or the library
## draws the left side again and puts the focus back on the same place
func _left() -> void:
	var was := get_viewport().gui_get_focus_owner(); var spots := _spots(); var n := spots.find(was)
	tabs[1].text = "Library (%d)" % lib.skills.size(); tabs[2].visible = not tuning and not in_library and crests.size() > 0; for i in 2: tabs[i].modulate = Color.WHITE if (i == 1) == in_library and not tuning else Color(1, 1, 1, 0.55)
	_clear(left); foot.text = foot.get_meta("hint"); foot.tooltip_text = ""
	tabs[3].modulate = Color.WHITE if tuning else Color(1, 1, 1, 0.55)
	if tuning: tuner.left()
	elif in_library: _library()
	else: _create()
	spots = _spots(); if n >= 0 and n < spots.size(): spots[n].grab_focus()
func _spots() -> Array: return left.find_children("*", "Control", true, false).filter(func(c): return c.focus_mode == FOCUS_ALL)

func _create() -> void:
	var names := L.names("crests"); var pick := func(k: int, i: int): pair[k] = i; stones = [[-1, -1, -1], [-1, -1, -1], [-1, -1, -1]]; open = ""; _form(); _left(); _right()
	var tell := func(n): return Help.crest(L, n)
	left.add_child(Kit.row([_choice(names, pair[0], 246, "First crest", func(i): pick.call(0, i), [pair[1]], "crest", tell), Kit.label("+"), _choice(names, pair[1], 246, "Second crest", func(i): pick.call(1, i), [pair[0]], "crest", tell), Help.mark("crest")]))
	if crests.is_empty(): left.add_child(Kit.wrap("Choose two crests. They form a third one, and the same two always form the same crest.", 560, Kit.DIM)); return
	for c in 3:
		var head: Label = Kit.label(crests[c].name + ("   formed from %s and %s" % crests[c].from if c == 2 else ""), 22, Kit.GOLD); head.mouse_filter = MOUSE_FILTER_PASS; head.tooltip_text = Help.crest(L, crests[c].name); left.add_child(Kit.row([head] + ([Help.mark("stone")] if c == 0 else [])))
		for i in 3: left.add_child(_slot(c, i))
	var b := _build(); if b.size(): foot.text = "This build: " + ", ".join(b.keys().map(func(k): return "%d %s" % [b[k], k.to_lower()])); Help.on(foot, "build")
## the skills this build already has: kind -> how many. `but` leaves one out
func _build(but := "") -> Dictionary:
	var o := {}; var names := L.names("stones")
	for c in crests.size(): for i in stones[c]:
		var id: String = "" if i < 0 else "%s|%s" % [crests[c].id, names[i].to_lower()]
		if id != but and lib.skills.has(id) and M.suits_class(lib.skills[id]): var k: String = M.sort_of(lib.skills[id]); o[k] = o.get(k, 0) + 1
	return o
func _form() -> void:
	crests = []; if pair.has(-1): return
	var names := L.names("crests"); var third := M.fuse(names[pair[0]], names[pair[1]]); lib.discover(third, {}); lib.store(); crests = [M.base(names[pair[0]]), M.base(names[pair[1]]), third]
func _slot(c: int, i: int) -> Control:
	var names := L.names("stones"); var at: int = stones[c][i]; var id := "" if at < 0 else "%s|%s" % [crests[c].id, names[at].to_lower()]
	var o := _choice(names, at, 190, "Class stone", func(k): stones[c][i] = k; _left(), _taken(c, i), "stone", func(n): return Help.stone(L, n))
	var b: Button = Kit.button("Choose a stone" if at < 0 else "Create the skill", func(): _make(crests[c], names[at]), 362) if not lib.skills.has(id) or not M.suits_class(lib.skills[id]) else Kit.button(lib.skills[id].name, func(): _show(id), 362)
	Help.on(b, "stone" if at < 0 else "known" if lib.skills.has(id) else "create"); b.disabled = at < 0; if b.disabled: b.focus_mode = FOCUS_NONE
	if lib.skills.has(id): b.add_theme_color_override("font_color", TINT.get(lib.skills[id].group, Kit.TEXT))
	b.clip_text = true; return Kit.row([o, b])
## stones that can't go here: those of this crest's other places, and a known second aura
func _taken(c: int, i: int) -> Array:
	var names := L.names("stones"); var at: int = stones[c][i]; var o: Array = stones[c].filter(func(x): return x >= 0 and x != at)
	if _build("" if at < 0 else "%s|%s" % [crests[c].id, names[at].to_lower()]).get("Aura", 0):
		for k in names.size(): var s: Dictionary = lib.skills.get("%s|%s" % [crests[c].id, names[k].to_lower()], {}); if s and k != at and M.sort_of(s) == "Aura": o.append(k)
	return o
func _make(c: Dictionary, stone: String) -> void:
	var id: String = c.id + "|" + stone.to_lower()
	if lib.skills.has(id) and not M.suits_class(lib.skills[id]): lib.shelve(id) # from before the class rules: kept in the library, but this place gets one that fits
	if not lib.skills.has(id):
		var s := M.make(c, stone, lib.attempts.get(id, 0), _build(id)); if s.is_empty(): push_warning("Nothing fits " + id); return
		lib.discover(c, s); lib.store()
	open = id; _left(); _right()
func _all_nine() -> void:
	stones = [[-1, -1, -1], [-1, -1, -1], [-1, -1, -1]]
	for c in 3: for i in 3:
		var no := _taken(c, i); stones[c][i] = range(L.names("stones").size()).filter(func(x): return not no.has(x)).pick_random(); _make(crests[c], L.names("stones")[stones[c][i]])

func _library() -> void:
	var known := []; for x in lib.crests.values().map(func(c): return c.name) + L.names("crests") + lib.skills.values().map(func(q): return q.crest_name): if not known.has(x): known.append(x)
	known.sort(); var list := Kit.col([], 4); list.size_flags_horizontal = SIZE_EXPAND_FILL
	var search := LineEdit.new(); search.placeholder_text = "Search names, effects, anything"; search.custom_minimum_size = Vector2(562, 40); search.text = find.text; search.text_changed.connect(func(t): find.text = t; _fill_list(list)); Help.on(search, "search")
	left.add_child(search); var r := Kit.row([])
	for f in [["crest", known, "Every crest"], ["stone", L.names("stones"), "Every stone"], ["group", Maker.GROUPS, "Every group"]]: r.add_child(_choice(f[1], f[1].find(find[f[0]]), 180, f[2], func(i): find[f[0]] = "" if i < 0 else f[1][i]; _fill_list(list), [], "filter " + f[0]))
	left.add_child(r); var order := _choice(SORTS.map(func(x): return "Sort: " + x), sort, 280, "", func(i): sort = maxi(i, 0); _fill_list(list)); order.set_item_disabled(0, true); Help.on(order, "sort")
	var wipe: Button = Kit.button("Reset library", func(): pass, 280); wipe.disabled = lib.skills.is_empty() and lib.crests.is_empty(); wipe.focus_mode = FOCUS_NONE if wipe.disabled else FOCUS_ALL; wipe.pressed.connect(_wipe.bind(wipe)); Help.on(wipe, "reset"); wipe.focus_exited.connect(func(): wipe.text = "Reset library"); left.add_child(Kit.row([order, wipe])); var every: Button = Help.on(Kit.button("Save these for the game", func(): pass, 570), "save all"); every.pressed.connect(_save_all.bind(every)); left.add_child(every)
	var s := ScrollContainer.new(); s.size_flags_vertical = SIZE_EXPAND_FILL; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.follow_focus = true; s.add_child(list); left.add_child(s); _fill_list(list)
## asks once more before it empties the library
func _wipe(b: Button) -> void:
	if b.text == "Reset library": b.text = "Sure? Press again"; return
	if not lib.reset(): b.text = "Could not back it up"; return
	_stop(); drawn.clear(); art.reset()
	pair = [-1, -1]; crests = []; stones = [[-1, -1, -1], [-1, -1, -1], [-1, -1, -1]]; open = ""; find = {"text": "", "crest": "", "stone": "", "group": ""}; _left(); _right(); tabs[1].grab_focus()
func matching() -> Array:
	var t: String = find.text.to_lower().strip_edges()
	return lib.skills.values().filter(func(s): return (find.crest == "" or s.crest_name == find.crest) and (find.stone == "" or s.stone == find.stone) and (find.group == "" or s.group == find.group) and (t == "" or t in (s.name + " " + s.text + " " + s.crest_name + " " + s.stone + " " + s.delivery).to_lower()))
func _sorted(all: Array) -> Array:
	if sort == 0: all.reverse()
	if sort < 2: return all
	var k: String = ["name", "crest_name", "stone", "group"][sort - 2]; all.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0 if a[k] == b[k] else a[k].naturalnocasecmp_to(b[k]) < 0); return all
func _fill_list(list: VBoxContainer) -> void:
	_clear(list); var all := _sorted(matching()); list.add_child(Kit.label("%d of %d skills" % [all.size(), lib.skills.size()] + ("; the first %d are shown" % SHOWN if all.size() > SHOWN else ""), 20, Kit.DIM))
	for s in all.slice(0, SHOWN): var b := Kit.button("%s   (%s + %s)" % [s.name, s.crest_name, s.stone], _show.bind(s.id)); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; b.add_theme_color_override("font_color", TINT.get(s.group, Kit.TEXT)); list.add_child(b)

# ------------------------------------------------------------------ right: one skill
func _show(id: String) -> void: open = id; _right()
func _line(t: String, c := Kit.TEXT) -> void: var l := Kit.wrap(t, 100, c); l.size_flags_horizontal = SIZE_EXPAND_FILL; right.add_child(l)
func _right() -> void:
	_stop(); _clear(right); scroll.scroll_vertical = 0
	if tuning: tuner.right(); return
	if not lib.skills.has(open): _line("Skills you create are kept in the library. A combination always gives the same skill.", Kit.DIM); return
	var s: Dictionary = lib.skills[open]; var name_ := Kit.wrap(s.name, 100, Kit.GOLD); name_.add_theme_font_size_override("font_size", 30); right.add_child(name_)
	_line("%s · %s · %s + %s" % [M.sort_of(s), s.group, s.crest_name, s.stone], TINT.get(s.group, Kit.TEXT))
	_art(s); _line(s.text)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 24); g.add_theme_constant_override("v_separation", 2)
	for k in Maker.STATS.values(): if s.stats.has(k): g.add_child(Help.on(Kit.label(k, 20, Kit.DIM), k)); g.add_child(Help.on(Kit.wrap(s.stats[k], 330), k))
	right.add_child(g); _line("Balance: %d of %d points" % [s.points, s.budget], Kit.DIM); Help.on(right.get_child(-1), "balance")
	if lib.skills.has(s.alike_to): _line("Closest skill when it was made: %s, %d%% alike" % [lib.skills[s.alike_to].name, roundi(s.alike * 100)], Kit.DIM)
	if art.recipes.has(s.id): var r: Dictionary = art.recipes[s.id]; _line("Drawn from: %s, %s, %s, %s. Lines of %s and %s. Joined: %s." % [r.weapons if r.get("shows", "") == "weapons" else r.bodies, r.motifs, r.surfaces, r.bits, r.stroke, r.stroke_2, r.join], Kit.DIM)
	_line("For testing: throw this one out", Kit.GOLD); var why := _choice(WHY, -1, 250, "What is wrong with it", func(_i): pass, [], "why"); var more := LineEdit.new(); more.placeholder_text = "Anything to add"; more.custom_minimum_size = Vector2(230, 40); Help.on(more, "more"); right.add_child(Kit.row([why, more]))
	var out := func(again: bool): _throw(s, (WHY[why.selected - 1] if why.selected > 0 else "") + (": " + more.text if more.text else ""), again)
	right.add_child(Kit.row([Help.on(Kit.button("Make a different one", func(): out.call(true), 250), "again"), Help.on(Kit.button("Delete", func(): out.call(false), 120), "delete")]))
func _throw(s: Dictionary, why: String, again: bool) -> void:
	var c: Dictionary = lib.crests.get(s.crest.trim_prefix("old|"), M.base(s.crest_name)); lib.reject(s.id, why, "remade" if again else "deleted"); lib.store(); open = ""; _stop()
	for k in [s.id, s.id + "#0", s.id + "#1", s.id + "#2"]: art.forget(k); drawn.erase(k)
	art.store()
	if again: _make(c, s.stone)
	else: _left(); _right()
	if get_viewport().gui_get_focus_owner() == null: tabs[1 if in_library else 0].grab_focus()
