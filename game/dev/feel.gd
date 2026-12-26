extends Node
## Checks how casting feels, with real key and controller events: no press is lost, nothing is wasted, the stick finds its target.
const Shot := preload("res://game/shot.gd")
var W: Node2D
var H: Node2D
var bad := 0
func secs(t: float) -> void: await get_tree().create_timer(t, true, true).timeout
func ev(c: String, on: bool, v := 1.0) -> void:
	var e := Binds.to_event(c)
	if e is InputEventJoypadMotion: e.axis_value = v if on else 0.0; e.device = 0
	else:
		e.pressed = on; if e is InputEventKey: e.keycode = e.physical_keycode
		if e is InputEventJoypadButton: e.device = 0
	Input.parse_input_event(e)
func tap(c: String) -> void: ev(c, true); await secs(0.06); ev(c, false)
func ok(what: String, yes: bool) -> void: print("ok    " if yes else "WRONG ", what); bad += 0 if yes else 1
func fresh(id: String, foes: Array) -> void:
	for f in W.foes: f.queue_free()
	W.foes.clear(); await secs(1.0); H.position = W.SIZE / 2 + Vector2(0, 90); H.kit[0] = Data.skills[id]; H.cds[0] = 0; H.mana = 100; H.roll_cd = 0; H.want = -1; H.holding = -1; H.dash = {}
	for v in foes: W.spawn("goblin", H.position + v); W.foes[-1].hp = 9000; W.foes[-1].maxhp = 9000; W.foes[-1].set_physics_process(false)
	W.spells.landed.clear(); await secs(0.5)
func point(p: Vector2) -> void: var m := InputEventMouseMotion.new(); m.position = W.get_viewport().get_final_transform() * W.get_viewport().get_canvas_transform() * p; m.relative = Vector2(9, 0); Input.parse_input_event(m); await secs(0.04)
func _ready() -> void:
	Save.test = true; Save.p = Save.START.duplicate(true); Save.p.stones[0] = ["barbarian", "mage", "rogue"]; Binds.reset("kb"); Binds.reset("pad"); Binds._apply(); W = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; H = W.hero; await secs(0.4)
	var R := Vector2(120, 0); var F := func() -> Node2D: return W.foes[0]
	await fresh("fire_barbarian", [R]); await point(F.call().position); await tap("key:Space"); await tap("key:1"); ok("pressed during a roll: waits, then casts", H.cds[0] <= 0); await secs(0.6); ok("  ... it did cast after the roll", H.cds[0] > 0)
	await fresh("fire_barbarian", [R]); H.cds[0] = 0.3; await point(F.call().position); await tap("key:1"); await secs(0.7); ok("pressed 0.3 s before it is ready: still casts", W.spells.landed.size() > 0)
	await fresh("light_barbarian", []); await tap("key:1"); await secs(0.3); ok("a strike with nobody in reach costs nothing", H.mana > 99 and H.cds[0] <= 0)
	await fresh("water_mage", [Vector2(300, -60)]); await point(H.position + Vector2(-200, 80)); ev("key:1", true); await secs(0.3); ok("a placed spell shows its area while held", H.holding == 0 and H.cds[0] <= 0)
	await point(F.call().position); ev("key:1", false); await secs(0.9); ok("  ... and lands where it was moved to", W.spells.landed.size() > 0)
	await fresh("water_mage", [R]); ev("key:1", true); await secs(0.2); await tap("key:Space"); ev("key:1", false); await secs(0.7); ok("rolling away cancels it", H.cds[0] <= 0 and H.mana > 99)
	for q in [["fire_storm_ranger", Vector2(240, -100), "a homing shot"], ["storm_ranger", Vector2(-260, 90), "a beam"], ["storm_light_mage", Vector2(150, 160), "a placed spell"], ["water_rogue", Vector2(60, -220), "a strike upward"], ["fire_shadow_ranger", Vector2(-200, -140), "a shot"]]:
		await fresh(q[0], [q[1], -q[1]]); var a: float = q[1].angle() + 0.2; ev("axis:2:+", true, cos(a)); ev("axis:3:+", true, sin(a)); await secs(0.1); await tap("btn:2"); await secs(2.3); ok("controller, stick 11 degrees off: %s hits the right enemy" % q[2], F.call().hp < 9000 and W.foes[1].hp >= 9000); ev("axis:2:+", false); ev("axis:3:+", false)
	print("DONE ", "all right" if bad == 0 else "%d wrong" % bad); get_tree().quit()
