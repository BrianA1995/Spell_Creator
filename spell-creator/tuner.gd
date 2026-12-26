extends RefCounted
## The Art tuning tab: sliders and options on the left (all from style.gd), what they do on the right, drawn again while you move them.
const Kit := preload("res://game/ui/kit.gd")
const Style := preload("res://spell-creator/style.gd")
const Forge := preload("res://spell-creator/forge.gd")
const Painter := preload("res://spell-creator/painter.gd")
const Help := preload("res://spell-creator/help.gd")
const PAGES := ["Runes", "Crystals", "Weapons", "Shapes", "My art", "Spells"]
const ROLES := {"Middle of a spell": "bodies", "Sign of a crest": "motifs", "Weapon": "weapons", "Loose bit": "bits", "Pattern on top": "surfaces"}
var mine := {"image": null, "file": "", "role": "Middle of a spell", "words": "", "name": "", "across": 1, "down": 1, "own": false}; var said: Label
var c: Control # the creator
var page := "Runes"; var tint := ""; var seeds: Array = []; var chosen := {}; var views: Array = []; var note: Label; var keep: Button
var task := -1; var work := {}; var out: Array = []; var dirty := false; var rounds := 0 # the parts being drawn
var samples: Array = []; var jobs: Array = []; var shown: Array = [] # the example spells
func _init(creator: Control) -> void: c = creator; _new_seeds()
func _new_seeds() -> void:
	seeds = range(12).map(func(_i): return randi() % 1000000); chosen = {}; samples = []; rounds = 0
func changed() -> void: dirty = true; rounds = 0; c.drawn.clear()

# ------------------------------------------------------------------ left: options and sliders
func left() -> void:
	var to: VBoxContainer = c.left; var bar := []
	for p in PAGES: var b: Button = Kit.button(p, func(): page = p; chosen = {}; c._left(); c._right(), 88); b.clip_text = false; b.add_theme_font_size_override("font_size", 18); Help.on(b, "page " + p); b.modulate = Color.WHITE if p == page else Color(1, 1, 1, 0.55); bar.append(b)
	to.add_child(Kit.row(bar, 6)); if page == "My art": _mine(to); return
	var ready_: Array = c.art._text("art-styles.txt").map(func(l): return l.left(l.find(":")))
	var pick: OptionButton = c._choice(ready_, -1, 270, "Ready-made styles", func(i): if i >= 0: _preset(ready_[i]), [], "styles"); var colors: Array = c.art.palettes.keys().map(func(k): return k.capitalize())
	to.add_child(Kit.row([pick, c._choice(colors, c.art.palettes.keys().find(tint), 282, "Preview in gray", func(i): tint = "" if i < 0 else c.art.palettes.keys()[i]; changed(), [], "preview")]) if page != "Spells" else Kit.row([pick]))
	to.add_child(Kit.row([Help.on(Kit.button("New set", func(): _new_seeds(); c._right(), 135), "new set"), Help.on(Kit.button("Surprise me", _surprise, 200), "surprise"), Help.on(Kit.button("Back to usual", func(): _preset("Usual"), 210), "usual")]))
	var list: VBoxContainer = Kit.col([], 4); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for where in ["Spells"] if page == "Spells" else [page, "Shape", "Art style"]:
		list.add_child(Kit.label({"Shape": "Shape of every part", "Art style": "Art style of every part", "Spells": "Look of every spell"}.get(where, page), 22, Kit.GOLD))
		for k in Style.ALL: if Style.ALL[k][1] == where: list.add_child(_option(k))
	var s := ScrollContainer.new(); s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.follow_focus = true; s.add_child(list); to.add_child(s)
# ------------------------------------------------------------------ your own pictures
func _mine(to: VBoxContainer) -> void:
	if not c.get_window().files_dropped.is_connected(_dropped): c.get_window().files_dropped.connect(_dropped)
	var line := func(k: String, t: String, what: Control) -> void: var l: Label = Help.on(Kit.label(t), k); l.custom_minimum_size.x = 170; to.add_child(Kit.row([Help.mark(k), l, Help.on(what, k)]))
	var typed := func(k: String, hint: String) -> LineEdit: var e := LineEdit.new(); e.text = mine[k]; e.placeholder_text = hint; e.custom_minimum_size = Vector2(340, 40); e.text_changed.connect(func(t): mine[k] = t); return e
	var count := func(k: String) -> SpinBox: var n := SpinBox.new(); n.min_value = 1; n.max_value = 32; n.value = mine[k]; n.custom_minimum_size = Vector2(120, 40); n.value_changed.connect(func(v): mine[k] = int(v); _take()); return n
	line.call("my file", "Picture", Kit.button(mine.file.get_file() if mine.file else "Choose a PNG", _ask, 340)); line.call("my role", "Used as", c._choice(ROLES.keys(), ROLES.keys().find(mine.role), 340, "", func(i): mine.role = ROLES.keys()[maxi(i, 0)]; _take()))
	line.call("my name", "Name", typed.call("name", "dragon-head")); line.call("my words", "What it is about", typed.call("words", "fire, dragon, beast")); line.call("my across", "Frames across", count.call("across")); line.call("my down", "Frames down", count.call("down"))
	var own := CheckButton.new(); own.button_pressed = mine.own; own.toggled.connect(func(on): mine.own = on; _take()); line.call("my own", "Keep its colors", own)
	to.add_child(Help.on(Kit.button("Add it to the parts", _add, 540), "my save")); said = Kit.wrap("Drag a PNG onto this window or choose one. The right side shows it in four spells.", 540, Kit.DIM); to.add_child(said)
func _ask() -> void:
	var d := FileDialog.new(); d.file_mode = FileDialog.FILE_MODE_OPEN_FILE; d.access = FileDialog.ACCESS_FILESYSTEM; d.use_native_dialog = true; d.filters = PackedStringArray(["*.png ; PNG pictures"]); d.file_selected.connect(func(f): _dropped([f]); d.queue_free()); d.canceled.connect(d.queue_free); c.add_child(d); d.popup_centered(Vector2i(900, 600))
func _dropped(files: Array) -> void:
	if not c.tuning or page != "My art" or files.is_empty(): return
	var im := Image.new(); if files[0].get_extension().to_lower() != "png" or im.load_png_from_buffer(FileAccess.get_file_as_bytes(files[0])) != OK: said.text = "This is not a PNG picture."; return
	mine.image = im; mine.file = files[0]; mine.name = _slug(files[0].get_file().get_basename()); if mine.words == "": mine.words = ", ".join(mine.name.split("-"))
	c._left(); _take()
static func _slug(t: String) -> String: return preload("res://spell-creator/exporter.gd").slug(t)
## shows it in the example spells, without keeping it
func _take() -> void:
	if mine.image == null: return
	var role: String = ROLES[mine.role]; var n := "~my-" + ("%dx%d" % [mine.across, mine.down] if mine.across * mine.down > 1 else "one"); for r in ROLES.values(): for k in c.art.parts[r].keys(): if k.begins_with("~my-"): c.art.parts[r].erase(k)
	c.art.parts[role][n] = c.art._part(mine.image.duplicate(), role, n, {n: ["color"] if mine.own else []}); mine.key = n; dirty = true
func _add() -> void:
	if mine.image == null: said.text = "Choose a picture first."; return
	var n: String = _slug(mine.name); if n == "": said.text = "Give it a name first."; return
	var about: Array = c.art._words(mine.words); var got: String = c.art.add_picture(mine.image, ROLES[mine.role], n, about, mine.across, mine.down, mine.own); said.text = "Added as %s. New spells may use it from now on." % got if got else "Could not save it."
func _with_mine(r: Dictionary) -> Dictionary:
	if page != "My art" or not mine.has("key"): return r
	var role: String = ROLES[mine.role]; r[role] = mine.key; r.made_for.erase(role); if role == "weapons": r.shows = "weapons"; r.layout = "enchant" if jobs.size() % 2 else "conjure"
	elif role != "bits" and r.get("shows", "") == "weapons": r.layout = "field"; r.erase("shows")
	if role == "motifs": r.join = ["satellites", "tip"][jobs.size() % 2]
	return r
func _option(k: String) -> Control:
	var d: Array = Style.ALL[k]; var name_: Label = Help.on(Kit.label(d[0]), k); name_.custom_minimum_size.x = 210; var q: Label = Help.mark(k)
	if Style.is_choice(k): return Kit.row([q, name_, c._choice(d[3].slice(1), d[3].find(c.art.style[k]) - 1, 280, d[3][0], func(i): _put(k, d[3][i + 1]), [], k)])
	var s := HSlider.new(); s.min_value = d[3]; s.max_value = d[4]; s.step = d[5]; s.value = c.art.style[k]; s.custom_minimum_size = Vector2(215, 32); Help.on(s, k); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.scrollable = false; s.set_meta("option", k)
	var n: Label = Kit.label(_say(k, s.value), 20, Kit.DIM); s.value_changed.connect(func(v): n.text = _say(k, v); _put(k, v)); return Kit.row([q, name_, s, n])
func _say(k: String, v: float) -> String: return str(int(v)) if Style.ALL[k][5] == 1.0 else "%d%%" % roundi(v * 100)
func _put(k: String, v) -> void: c.art.style[k] = Style.fit(k, v); changed()
func _preset(n: String) -> void:
	for l in c.art._text("art-styles.txt"): if l.left(l.find(":")) == n: c.art.style = Style.apply(Style.usual(), l.substr(l.find(":") + 1))
	changed(); c._left()
## throws every slider of this page
func _surprise() -> void:
	for k in Style.ALL:
		var d: Array = Style.ALL[k]; if k == "fresh" or (d[1] == "Spells") != (page == "Spells") or (d[1] in Forge.KINDS and d[1] != page): continue
		if not Style.is_choice(k): c.art.style[k] = Style.fit(k, snappedf(lerpf(d[2], randf_range(d[3], d[4]), 0.8), d[5]))
	changed(); c._left()

# ------------------------------------------------------------------ right: what comes out
func right() -> void:
	views = []; jobs = []; shown = []; dirty = true; var to: VBoxContainer = c.right; var g := GridContainer.new(); g.columns = 2 if page in ["Spells", "My art"] else 4
	for s in ["h_separation", "v_separation"]: g.add_theme_constant_override(s, 4)
	if page in ["Spells", "My art"]:
		note = Kit.wrap("Examples, not kept. These sliders change every spell at once." if page == "Spells" else "Examples with your picture, not kept.", 540, Kit.DIM)
		for i in 4: var v: Control = c.Arena.new(Vector2(274, 224)); v.quiet = true; g.add_child(v); views.append(v)
		to.add_child(g); to.add_child(note); return
	for i in 12:
		var b := Button.new(); b.custom_minimum_size = Vector2(132, 132); b.toggle_mode = true; Help.on(b, "pick"); b.button_pressed = chosen.has(i); var v := _view(128); v.position = Vector2(2, 2); b.add_child(v); g.add_child(b); views.append(v)
		b.modulate = Color.WHITE; b.toggled.connect(func(on): _choose(i, on, b)); _choose(i, chosen.has(i), b, true)
	keep = Help.on(Kit.button("", _keep, 250), "keep"); note = Kit.wrap("Press the ones you like. Kept parts can turn up in any new spell.", 270, Kit.DIM); to.add_child(g); to.add_child(Kit.row([keep, note])); _count()
func _view(size: int) -> TextureRect:
	var v := TextureRect.new(); v.size = Vector2(size, size); v.stretch_mode = TextureRect.STRETCH_SCALE; v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mix := CanvasItemMaterial.new(); mix.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA; v.material = mix; return v
func _choose(i: int, on: bool, b: Button, quiet := false) -> void:
	if on: chosen[i] = true
	else: chosen.erase(i)
	var look := Kit.box(Color("4a3a2a") if on else Color("1a1725"), Kit.GOLD if on else Kit.EDGE)
	for s in ["normal", "pressed", "hover", "hover_pressed"]: b.add_theme_stylebox_override(s, look)
	if not quiet: _count()
func _count() -> void: keep.text = "Keep the chosen (%d)" % chosen.size(); keep.disabled = chosen.is_empty()
func _keep() -> void:
	if task >= 0 or dirty or out.size() < 12: return
	var n := 0
	for i in chosen: if c.art.keep_part(page, out[i], seeds[i]) != "": n += 1
	note.text = "%d kept in spell-creator/art/%s." % [n, "weapons" if page == "Weapons" else "bodies"] if n == chosen.size() else "Could not save all of them."; chosen = {}
	for v in views: v.get_parent().set_pressed_no_signal(false); _choose(views.find(v), false, v.get_parent(), true)
	_count()

# ------------------------------------------------------------------ drawing, on every free core
func tick() -> void:
	if page in ["Spells", "My art"]: _spells(); return
	if task >= 0:
		if not WorkerThreadPool.is_group_task_completed(task): return
		stop()
		for i in 12: views[i].texture = ImageTexture.create_from_image(out[i].shown)
		_apart()
	if dirty and views.size() == 12:
		dirty = false; Style.store(c.art.style, c.art.style_path); work = {"kind": page, "seeds": seeds.duplicate(), "options": c.art.style.duplicate(), "ramp": c.art._ramp(tint, 0.0) if tint else [], "steps": c.art.style.fx_rim}; out = []; out.resize(12); task = WorkerThreadPool.add_group_task(_one, 12)
func _one(i: int) -> void:
	var d := Forge.make(work.kind, work.seeds[i], work.options); d.shown = d.image; d.print = Forge.print_of(d.image)
	if work.ramp.size(): var p := Painter.new(128); p.rims = work.steps; p.part(c.art._part(d.image.duplicate(), "bodies", "", {}), 0, 0, 0, 64, 64, work.ramp, {"fill": 1.0}); d.shown = Image.create_from_data(128, 128, false, Image.FORMAT_RGBA8, p.bytes())
	out[i] = d
## two that look the same: the second gets a new number, a few times at most
func _apart() -> void:
	if rounds >= 4: return
	for i in 12: for j in i: if Forge.apart(out[i].print, out[j].print) < 0.1 and not chosen.has(i): seeds[i] = randi() % 1000000; dirty = true; break
	if dirty: rounds += 1
func _spells() -> void:
	if jobs.size():
		if not jobs.all(func(j): return j.ready()): return
		for i in jobs.size(): var d: Dictionary = jobs[i].finish(); if i < views.size(): views[i].show_([c.Exporter.ready_to_play(d)], c.L.kind("weapons", samples[i].get("weapon", "Sword")) if samples[i].get("weapon", "") else "Sword")
		jobs = []
	if dirty and views.size() == 4:
		dirty = false; Style.store(c.art.style, c.art.style_path); if samples.is_empty(): _examples()
		for s in samples:
			var way: Dictionary = s
			if page == "My art" and mine.has("key") and ROLES[mine.role] == "weapons": way = s.merged({"delivery": ["Weapon ring", "Weapon rain", "Weapon wall", "Giant weapon"][jobs.size()]}, true)
			jobs.append(c.Exporter.start(c.art, "example %d" % jobs.size(), way, _with_mine(c.art._recipe(s, s.look, s.delivery, c.M, 0))))
## four skills that are never put in the library
func _examples() -> void:
	for k in 40:
		if samples.size() == 4: return
		var s: Dictionary = c.M.make(c.M.base(c.L.names("crests").pick_random()), c.L.names("stones").pick_random(), 5000 + randi() % 5000)
		if s.is_empty() or s.group == "Companion" or c.M.sort_of(s) in ["Passive", "Aura"] or samples.any(func(q): return q.delivery == s.delivery): continue
		samples.append(s)
func stop() -> void:
	if task >= 0: WorkerThreadPool.wait_for_group_task_completion(task); task = -1
	for j in jobs: j.finish()
	if jobs.size(): jobs = []; dirty = true
