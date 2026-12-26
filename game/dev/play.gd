extends Node
## A bot that plays the whole game through real input events, from the menu to the results:
##   godot --headless --path . res://game/dev/play.tscn -- kb|pad fire,water barbarian,mage,rogue sword
var pad := false
var main: Node
var held := {}
var t := 0.0
var next := 0.0
var log_ := []
var casts := {}
var last_wave := 0
var hurt := 0.0
var was := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; seed(3); var a := OS.get_cmdline_user_args(); pad = a[0] == "pad"; Save.test = true; Save.p = Save.START.duplicate(true); Binds.reset("kb"); Binds.reset("pad"); Binds._apply()
	Save.p.crests = Array(a[1].split(",")); var s := Array(a[2].split(",")); Save.p.stones = [s, s, s]; Save.p.weapon = a[3]; if a.size() > 4: Save.p.set.difficulty = int(a[4])
	main = load("res://game/main.tscn").instantiate(); add_child(main); await _s(0.5); await tap("ok"); await _s(0.3)
	if main.world == null: print("RESULT menu did not start the arena"); get_tree().quit(1); return
	Engine.time_scale = 6; Engine.physics_ticks_per_second = 360; Engine.max_physics_steps_per_frame = 40
	main.world.ended.connect(done)
func _s(q: float) -> void: await get_tree().create_timer(q, true, false, true).timeout
func press(c: String, on: bool, v := 1.0) -> void:
	if held.get(c, false) == on and not c.begins_with("axis"): return
	held[c] = on; var e := Binds.to_event(c)
	if e is InputEventJoypadMotion: e.axis_value = v if on else 0.0; e.device = 0
	else:
		e.pressed = on; if e is InputEventKey: e.keycode = e.physical_keycode # a real keyboard sends both
		if e is InputEventJoypadButton: e.device = 0
	Input.parse_input_event(e)
func tap(what: String) -> void: var c: String = {"ok": "btn:0" if pad else "key:Enter", "pause": Binds.now["pad" if pad else "kb"].pause}[what]; press(c, true); await _s(0.1); press(c, false); await _s(0.1)
func act(a: String, on: bool) -> void: press(Binds.now["pad" if pad else "kb"][a], on)
func done(r: Dictionary) -> void:
	Engine.time_scale = 1; Engine.physics_ticks_per_second = 60
	for c in held.keys(): press(c, false)
	await _s(0.4); var ok: bool = main.screen != null; await tap("ok"); await _s(0.4); var again: bool = main.world != null and main.screen == null; await tap("pause"); var paused := get_tree().paused; await tap("ok"); await _s(0.2)
	print("RESULT ", "pad" if pad else "keyboard", " ", Save.p.crests, " ", Save.p.weapon, " won=", r.won, " waves=", r.wave, " kills=", r.kills, " gold=", r.gold, " time=", roundi(r.time), "s taken=", roundi(hurt), " casts=", casts, " results screen=", ok, " fight again=", again, " pause=", paused, " resume=", not get_tree().paused, " | ", " ".join(log_)); get_tree().quit()
func _physics_process(d: float) -> void:
	if main == null or main.world == null or main.world.over or main.screen or get_tree().paused or Engine.time_scale < 2: return
	var W: Node2D = main.world; var H: Node2D = W.hero; t += d
	if W.wave != last_wave: last_wave = W.wave; log_.append("w%d:%dhp@%ds" % [W.wave, H.hp, H.clock])
	if H.hp < was: hurt += was - H.hp
	was = H.hp; next -= d
	if next > 0: return
	next = 0.09; var f: Node2D = W.nearest(H.position, 2000); var go := Vector2.ZERO; var danger := false; var ranged: bool = Data.hero.arms[Save.p.weapon].shot; var want := 230.0 if ranged else 74.0
	if f:
		var to: Vector2 = f.position - H.position; var g := to.length(); go = to.normalized() * (1.0 if g > want else -1.0 if g < want * 0.7 else 0.0) + to.normalized().orthogonal() * (0.6 if fmod(t, 6.0) < 3 else -0.6)
		for e in W.foes: if e.tele and e.tele.t / e.tele.max > 0.5 and e.position.distance_to(H.position) < maxf(e.tele.r, e.T.reach if not e.T.has("shot") else 0) + 30: danger = true; go = (H.position - e.position).normalized()
		if H.hp < 45: for l in W._loot: if l.k == "potion_health": go = (l.s.position - H.position).normalized()
		if pad: stick(2, 3, to.normalized())
		else: var m := InputEventMouseMotion.new(); m.position = get_viewport().get_final_transform() * get_viewport().get_canvas_transform() * f.position; m.relative = Vector2(9, 0); Input.parse_input_event(m)
		act("attack", g < (520.0 if ranged else 130.0)); var i := randi() % 10
		for k in 9: if not pad: act("s%d" % (k + 1), false)
		act("ultimate", false)
		if pad: for k in 3: act("p%d" % (k + 1), false)
		if g < 260 and W.spells.can(i) == "":
			casts[i] = casts.get(i, 0) + 1
			if i == 9: act("ultimate", true)
			elif pad: act("mod2", i / 3 == 1); act("mod3", i / 3 == 2); Input.flush_buffered_events(); act("p%d" % (i % 3 + 1), true)
			else: act("s%d" % (i + 1), true)
	else:
		act("attack", false); for l in W._loot: go = (l.s.position - H.position).normalized(); break
	act("roll", danger and H.roll_cd <= 0 and randf() < 0.6)
	if pad: stick(0, 1, go.limit_length(1))
	else: act("move_left", go.x < -0.35); act("move_right", go.x > 0.35); act("move_up", go.y < -0.35); act("move_down", go.y > 0.35)
func stick(x: int, y: int, v: Vector2) -> void: for q in [[x, v.x], [y, v.y]]: var e := InputEventJoypadMotion.new(); e.axis = q[0]; e.axis_value = q[1]; e.device = 0; Input.parse_input_event(e)
