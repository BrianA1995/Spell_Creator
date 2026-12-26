extends Node
## Pictures of the menus and of the arena, to judge by eye:  godot --path . res://game/dev/screens.tscn -- outfolder
func _s(t: float) -> void: await get_tree().create_timer(t).timeout
func _snap(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + n + ".png")
func _ready() -> void:
	Save.test = true; Save.p = Save.START.duplicate(true); Save.p.stones = [["barbarian", "mage", "companion"], ["ranger", "mage", "companion"], ["barbarian", "ranger", "companion"]]; Save.p.gear.top = "top_plate"; Save.p.gear.head = "head_band"
	Save.p.friends = {"water": {"shape": "storm", "tint": "water", "wear": "crown", "spells": ["water_pet_shot", "fire_pet_shot", "fire_water_pet_burst"], "hunt": "weakest", "flight": "shoulder"}}
	for n in ["menu", "character", "skills", "companions"]:
		var c: Control = load("res://game/ui/%s.gd" % n).new(); add_child(c); await _s(0.7); await _snap(n)
		if n == "companions": c.at = 1; c.fill(4); await _s(0.9); await _snap("companions2")
		c.queue_free(); await _s(0.1)
	var W: Node2D = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; W.hero.maxhp = 9999; W.hero.hp = 9999; await _s(0.5)
	var i := 0
	for k in ["slime", "bat", "spider", "goblin", "skeleton", "wraith", "orc", "golem", "demon"]: W.spawn(k, W.hero.position + Vector2.from_angle(i * 0.7) * 260); i += 1
	for q in 5: await _s(0.5); await _snap("fight%d" % q)
	for f in W.foes: f.queue_free()
	var n := 0
	for p in [Vector2(250, 180), Vector2(2100, 1400), W.SIZE / 2]: W.hero.position = p; await _s(1.4); await _snap("place%d" % n); n += 1
	W.cam.zoom = Vector2(0.45, 0.45); await _s(1.0); await _snap("all"); get_tree().quit()
