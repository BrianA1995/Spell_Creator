extends Node
## Does a spell land where you point? Plays every damaging skill with a real cursor and key press at an enemy: pointing at its
## middle or its edge, near and far, standing and walking. Four parts side by side:  sh game/dev/aim.sh
const Shot := preload("res://game/shot.gd")
var W: Node2D
var H: Node2D
var foe: Node2D
var walk := Vector2.ZERO
var point := Vector2.ZERO
var tally := {}
var off := [] # how far the game's aim is from the cursor
func _physics_process(d: float) -> void:
	if W == null or foe == null or not is_instance_valid(foe): return
	var v := walk * (0.4 if foe.has("slow") else 1.0); foe.position += v * d; foe.velocity = v; var e := InputEventMouseMotion.new(); e.position = W.get_viewport().get_final_transform() * W.get_viewport().get_canvas_transform() * (foe.position + point); e.relative = Vector2(9, 0); Input.parse_input_event(e)
func secs(t: float) -> void: await get_tree().create_timer(t, true, true).timeout
func key(on: bool) -> void: var e := Binds.to_event(Binds.now.kb.s1); e.pressed = on; e.keycode = e.physical_keycode; Input.parse_input_event(e)
func _ready() -> void:
	Save.test = true; Save.p = Save.START.duplicate(true); Save.p.stones[0] = ["barbarian", "mage", "rogue"]; Binds.reset("kb"); Binds._apply(); Engine.time_scale = 6.0; Engine.physics_ticks_per_second = 360; Engine.max_physics_steps_per_frame = 60
	var part := int(OS.get_cmdline_user_args()[0].split("/")[0]); var parts := int(OS.get_cmdline_user_args()[0].split("/")[1])
	W = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; H = W.hero; await secs(0.3)
	var list: Array = Data.book.skills.filter(func(s): return s.damage > 0 and s.d in ["arc", "line", "dash", "proj", "burst", "strike", "zone"]); var n := -1
	W.spawn("goblin", H.position + Vector2(80, 0)); foe = W.foes[0]; await secs(1.0) # let the cursor and the camera settle
	for s in list:
		n += 1; if n % parts != part: continue
		var g: Dictionary = s.go; var reach: float = {"arc": g.get("r", 0), "line": g.get("len", 0), "dash": g.get("dist", 0), "proj": 330, "burst": g.r + (g.get("reach", 0) if g.get("at", "") == "aim" else 0) if g.has("r") else 0, "strike": g.get("range", 0), "zone": g.r + (g.get("reach", 0) if g.get("at", "") == "aim" else 0) if g.has("r") else 0}[s.d]
		var bad := []
		for far in [0.45, 0.9]:
			for dir in [0.0, 2.2, -1.57]:
				for mode in ["body", "edge", "walks"]:
					for f in W.foes: f.queue_free()
					W.foes.clear(); W._jobs.clear(); H.position = W.SIZE / 2 + Vector2(0, 90); H.dash = {}; H.push = Vector2.ZERO; H.held = 0; H.guards.clear(); H.st.clear(); H.buffs.clear(); H.timers.clear()
					for q in W.bodies.get_children(): if q is Shot: q.queue_free()
					for q in W.ground.get_children(): if q.get("each") != null: q.queue_free()
					H.kit[0] = s; H.cds[0] = 0; H.mana = 100; W.walls.clear()
					W.spawn("goblin", H.position + Vector2.from_angle(dir) * minf(reach, 340) * far); foe = W.foes[0]; foe.maxhp = 9000; foe.hp = 9000; foe.set_physics_process(false)
					point = Vector2(14, 12) if mode == "edge" else Vector2.ZERO; walk = Vector2.ZERO; await secs(0.25); walk = Vector2.from_angle(dir + PI / 2) * 130 if mode == "walks" else Vector2.ZERO
					await secs(0.1); W.spells.landed.clear(); off.append(minf(H.aim_at.distance_to(foe.position + point), H.aim_at.distance_to(foe.position))); key(true); await secs(0.07); key(false); await secs(clampf(g.get("dur", 0.9) + 0.4, 0.9, 2.4) if s.d == "zone" else 1.0)
					var k: String = s.d + " " + mode; var t: Array = tally.get(k, [0, 0]); t[1] += 1; if W.spells.landed.has(s.id): t[0] += 1
					else: bad.append("%s/%s/%d" % [mode, "far" if far > 0.5 else "near", roundi(rad_to_deg(dir))])
					tally[k] = t
		if bad.size(): print("MISS ", s.id, " ", s.d, " ", " ".join(bad))
	off.sort(); print("AIM off by ", roundi(off[off.size() / 2]), " (median), ", roundi(off[-1]), " at most"); print("TALLY ", JSON.stringify(tally)); get_tree().quit()
