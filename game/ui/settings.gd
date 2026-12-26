extends "res://game/ui/screen.gd"
## Volumes, difficulty, and every control on both devices.
var wait := {} # the button waiting for an input: { d, a, b }
var grace := 0.0
func build() -> void:
	var S: Dictionary = Save.p.set; var left := Kit.col([], 8); left.custom_minimum_size.x = 440
	var slide := func(name: String, k: String): var h := HSlider.new(); h.max_value = 1; h.step = 0.05; h.value = S[k]; h.custom_minimum_size = Vector2(230, 30); h.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var n := Kit.label("%d" % roundi(S[k] * 100)); h.value_changed.connect(func(v): S[k] = v; n.text = "%d" % roundi(v * 100); Audio.volumes(); Audio.play("move"); Save.store()); var hold := PanelContainer.new(); var ring := Kit.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 2, 4); hold.add_theme_stylebox_override("panel", ring); h.focus_entered.connect(func(): ring.border_color = Color.WHITE); h.focus_exited.connect(func(): ring.border_color = Color(0, 0, 0, 0)); hold.add_child(h); left.add_child(Kit.row([_l(name), hold, n])); return h
	first = slide.call("Music", "music"); slide.call("Effects", "sfx"); slide.call("Screen shake", "shake"); slide.call("Aura glow", "auras")
	var pick := func(name: String, names: Array, at: int, fn: Callable): left.add_child(Kit.row([_l(name), Kit.picker(names, at, 240, func(i): fn.call(i); Save.store())]))
	pick.call("Difficulty", ["Easy", "Normal", "Hard"], int(S.difficulty), func(i): S.difficulty = i)
	pick.call("Damage numbers", ["Off", "On"], int(S.numbers), func(i): S.numbers = i == 1)
	pick.call("Placed spells", ["On press", "Hold to aim"], int(S.hold), func(i): S.hold = i == 1)
	pick.call("Fullscreen", ["Off", "On"], int(S.fullscreen), func(i): S.fullscreen = i == 1; screen())
	left.add_child(Kit.button("Reset keyboard", func(): Binds.defaults("kb"); again(), 390)); left.add_child(Kit.button("Reset controller", func(): Binds.defaults("pad"); again(), 390)); left.add_child(Kit.button("Back", func(): go.emit(back), 390))
	var grid := GridContainer.new(); grid.columns = 3; for h in ["", "Keyboard", "Controller"]: grid.add_child(Kit.label(h, 20, Kit.GOLD))
	for l in Binds.LIST:
		var n := Kit.label(l[1], 20, Kit.DIM); n.custom_minimum_size.x = 230; grid.add_child(n)
		for d in ["kb", "pad"]:
			if l[2 if d == "kb" else 3] == "": grid.add_child(Control.new()); continue
			var b := Kit.button("", func(): pass, 190); b.set_meta("bind", [d, l[0]]); b.pressed.connect(func(): listen(d, l[0], b)); grid.add_child(b)
	var sc := ScrollContainer.new(); sc.follow_focus = true; sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; var pad := MarginContainer.new(); for s in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + s, 6)
	pad.add_child(grid); sc.add_child(pad); page("Settings", Kit.row([left, sc], 40), "Choose a control, then press the new key or button.    Back: Esc or B"); again()
func _l(t: String) -> Label: var l := Kit.label(t, 20, Kit.DIM); l.custom_minimum_size.x = 150; return l
static func screen() -> void: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Save.p.set.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
func again() -> void:
	for b in find_children("*", "Button", true, false): if b.has_meta("bind"): var m: Array = b.get_meta("bind"); b.text = Binds.label(Binds.now[m[0]][m[1]])
func listen(d: String, a: String, b: Button) -> void: wait = {"d": d, "a": a, "b": b}; grace = 0.25; b.text = "press..." if d == "kb" else "press pad..."
func _process(dt: float) -> void: grace = maxf(0, grace - dt)
func _input(e: InputEvent) -> void: # before the menu sees it
	if wait.is_empty(): return
	if e is InputEventMouseMotion: return
	get_viewport().set_input_as_handled()
	if grace > 0: return
	if wait.d == "pad" and e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE: _done(); return # no controller at hand
	var c := Binds.code(e, wait.d)
	if c != "": Binds.bind(wait.d, wait.a, c); Audio.play("select"); _done()
func _done() -> void: var b: Button = wait.b; again(); get_tree().create_timer(0.2).timeout.connect(func(): wait = {}); b.grab_focus()
