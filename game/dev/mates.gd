extends Node
## Checks the companions:  godot --headless --path . res://game/dev/mates.tscn
## all their attacks land, they fight by themselves with exactly the three chosen, and their page works with keys and a controller.
var bad := 0
func ok(what: String, yes: bool) -> void: print("ok    " if yes else "WRONG ", what); bad += 0 if yes else 1
func secs(t: float) -> void: await get_tree().create_timer(t, true, true).timeout
func tap(c: String) -> void:
	for on in [true, false]:
		var e := Binds.to_event(c); e.pressed = on; if e is InputEventKey: e.keycode = e.physical_keycode
		if e is InputEventJoypadButton: e.device = 0
		Input.parse_input_event(e); await secs(0.05)
func foes(W: Node2D, l: Array) -> void:
	for f in W.foes: f.queue_free()
	W.foes.clear()
	for v in l: W.spawn("goblin", W.hero.position + v); W.foes[-1].maxhp = 9000; W.foes[-1].hp = 9000; W.foes[-1].set_physics_process(false)
func _ready() -> void:
	Save.test = true; Save.p = Save.START.duplicate(true); var three := ["barbarian", "mage", "companion"]; Save.p.stones = [three.duplicate(), three.duplicate(), three.duplicate()]
	Save.p.friends = {"water": {"shape": "light", "tint": "fire", "wear": "crown", "spells": ["fire_pet_shot", "water_pet_shot", "fire_water_pet_strike"], "hunt": "strongest", "flight": "ahead"}, "fire": {"shape": "nothing", "tint": 4, "wear": "x", "spells": ["storm_pet_shot"], "hunt": "?", "flight": null}}
	var own := Data.friend("fire", Save.p); ok("a broken save falls back to how it was born", own.shape == "fire" and own.tint == "" and own.wear == "" and own.spells == Data.skills.fire_companion.spells and own.hunt == "nearest" and own.flight == "circle")
	var W: Node2D = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; await secs(0.2); var S: Node = W.spells; var H: Node2D = W.hero; ok("three stones, three companions", W.friends.size() == 3)
	for f in W.friends: f.set_physics_process(false)
	var miss := []
	for id in Data.arts: # every attack, at one enemy walking past
		foes(W, [Vector2(230, -60)]); S.landed.clear(); W.foes[0].velocity = Vector2(0, 80); for k in 12: W.later(k * 0.05, func(): if W.foes.size(): W.foes[0].position.y += 4)
		H.st.clear(); S.friend_cast(Data.arts[id], H.position + Vector2(40, 30), W.foes[0]); await secs(0.85); if not S.landed.has(id): miss.append(id)
	ok("all %d attacks land on a walking enemy %s" % [Data.arts.size(), miss], miss.is_empty())
	foes(W, [Vector2(150, 0), Vector2(190, 40), Vector2(-160, 30)]); W.foes[2].hp = 9500; W.foes[2].maxhp = 9500; S.landed.clear(); H.mana = 50; var hp: float = H.hp
	for f in W.friends: f.set_physics_process(true)
	Engine.time_scale = 4.0; Engine.physics_ticks_per_second = 240; await secs(16); Engine.time_scale = 1.0; Engine.physics_ticks_per_second = 60
	var want := {}; for f in W.friends: for q in f.f.spells: want[q] = 1
	ok("alone they use every chosen attack and no other: %s" % [S.landed], want.keys().all(func(q): return S.landed.has(q)) and S.landed.keys().all(func(q): return want.has(q)))
	ok("they stay near", W.friends.all(func(f): return f.position.distance_to(H.position) < 170)); ok("it costs the hero nothing", H.mana >= 50 and H.hp >= hp); W.queue_free(); await secs(0.2)
	# the page, with keys and then a controller
	var c: Control = load("res://game/ui/companions.gd").new(); add_child(c); await secs(0.3); ok("the page starts on the first awake companion", c.crest() == "fire")
	for dev in [["key:Down", "key:Right", "key:Up", "key:Enter"], ["btn:12", "btn:14", "btn:11", "btn:0"]]:
		var n: String = "keyboard" if dev[0].begins_with("key") else "controller"; var was: bool = Save.p.stones[0].has("companion"); await tap(dev[0]); await tap(dev[1]); ok(n + ": awake and asleep", Save.p.stones[0].has("companion") != was and Save.p.stones[0].size() == 3)
		await tap(dev[1]); await tap(dev[0]); var shape: String = c.f.shape; await tap(dev[1]); ok(n + ": another shape", c.f.shape != shape and Save.p.friends.fire.shape == c.f.shape)
		for k in 3: await tap(dev[0])
		var sp: Array = c.f.spells.duplicate(); await tap(dev[1]); await secs(0.1); await tap(dev[1]); await secs(0.1); var now: Array = c.f.spells; ok(n + ": another attack, never one twice", now != sp and now[0] != now[1] and now[1] != now[2] and now[0] != now[2] and Data.friend("fire", Save.p).spells == now)
		for k in 6: await tap(dev[2])
		await tap(dev[2]); c.tabs.get_child(1).grab_focus(); await tap(dev[3]); ok(n + ": to the next companion", c.crest() == "water"); c.tabs.get_child(0).grab_focus(); await tap(dev[3]); await secs(0.1)
	print("DONE ", "all right" if bad == 0 else "%d wrong" % bad); get_tree().quit()
