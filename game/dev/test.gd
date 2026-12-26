extends Node
## Automated check, run without a window:
##   godot --headless --path . res://game/dev/test.tscn -- 0/4      (part 0 of 4; run the four side by side)
## Loads every script, then casts every skill of every crest and stone in a real arena, with every weapon and enemy.
var W: Node2D
func _ready() -> void:
	for f in ["fx", "doll", "top_doll", "friend", "companion", "unit", "foe", "shot", "area", "pet", "hero", "spells", "world", "main", "ui/kit", "ui/screen", "ui/menu", "ui/character", "ui/skills", "ui/companions", "ui/settings", "ui/pause", "ui/results", "ui/hud"]:
		if not load("res://game/%s.gd" % f).can_instantiate(): print("BROKEN ", f); get_tree().quit(1); return
	if "scripts" in OS.get_cmdline_user_args(): print("scripts ok"); get_tree().quit(); return
	await run(); print("done"); get_tree().quit()
func secs(t: float) -> void: await get_tree().create_timer(t, true, true).timeout
func run() -> void:
	Engine.time_scale = 6.0; Engine.physics_ticks_per_second = 360; Engine.max_physics_steps_per_frame = 60
	var keep: Dictionary = Save.p.duplicate(true); Save.test = true; var weak := []; var arms: Array = Data.hero.arms.keys(); var n := 0
	var base: Array = Data.base_crests().map(func(c): return c.id); var builds := []
	for i in base.size(): for j in range(i + 1, base.size()): for k in 2: var row: Array = ["barbarian", "ranger", "mage"] if k == 0 else ["guardian", "rogue", "mage"]; builds.append({"crests": [base[i], base[j]], "stones": [row, row, row]})
	var part := 0; var parts := 1
	for a in OS.get_cmdline_user_args(): if a.contains("/"): part = int(a.split("/")[0]); parts = int(a.split("/")[1])
	builds = range(builds.size()).filter(func(q): return q % parts == part).map(func(q): return builds[q]); n = part
	for bd in builds:
		for s in bd: Save.p[s] = bd[s]
		Save.p.weapon = arms[n % arms.size()]; n += 1
		W = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; await secs(0.2); var H: Node2D = W.hero
		for i in 10:
			var s: Dictionary = H.kit[i]
			if Data.quiet(s): continue
			for f in W.foes.duplicate(): f.queue_free()
			W.foes.clear(); W.pets.clear(); H.st.clear(); H.guards.clear(); H.buffs.clear(); H.position = W.SIZE / 2; H.push = Vector2.ZERO; H.held = 0; H.dash = {}
			var types := ["slime", "bat", "spider", "goblin", "skeleton", "wraith", "orc", "golem"]
			for k in 6: W.spawn(types[(n + k) % 8], H.position + Vector2(60 + k * 22, (k % 3 - 1) * 30)); W.foes[-1].maxhp = 900; W.foes[-1].hp = 900; W.foes[-1].give("stun", 5)
			H.hp = 60; H.mana = 100; H.cds[i] = 0; H.aim = 0; H.aim_at = H.position + Vector2(120, 0)
			W.spells.landed.clear(); W.spells.cast(i); await secs(clampf(s.go.get("dur", 1.4) + 0.8, 1.6, 5.0))
			if s.damage > 0 and not W.spells.landed.has(s.id): weak.append(s.id + " (" + s.design + ", " + s.d + ")")
		H.hp = 60; H._attack(); H._roll(); await secs(1.0); W.queue_free(); await secs(0.1)
	print("builds ", builds.size(), "  skills that hurt nobody: ", weak); Save.p = keep
