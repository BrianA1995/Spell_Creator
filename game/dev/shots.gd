extends Node
## Casts skills in the real, visible game and saves a contact sheet:
##   godot --path . res://game/dev/shots.tscn -- out.png light,shadow barbarian,guardian,mage [bow] [water,storm ranger,rogue,mage ...]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); Save.test = true; var out := a[0]; var builds := []; var q := 1
	while q + 2 < a.size() + 0: builds.append([a[q].split(","), a[q + 1].split(","), a[q + 2]]); q += 3
	var ims := []; var names := []
	for b in builds:
		Save.p.crests = Array(b[0]); var s := Array(b[1]); Save.p.stones = [s, s, s]; Save.p.weapon = b[2]
		var W: Node2D = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; await _s(0.3); var H: Node2D = W.hero
		for i in 10:
			if Data.quiet(H.kit[i]): continue
			for f in W.foes: f.queue_free()
			W.foes.clear(); H.position = W.SIZE / 2 + Vector2(-60, 160); H.st.clear(); H.guards.clear(); H.buffs.clear()
			for k in [["goblin", 130, 10], ["orc", 200, -60], ["skeleton", 230, 60], ["spider", 70, 90], ["wraith", 110, -80]]: W.spawn(k[0], H.position + Vector2(k[1], k[2])); W.foes[-1].hp = 900; W.foes[-1].maxhp = 900; W.foes[-1].give("stun", 1.0)
			await _s(0.3); H.cds[i] = 0; H.mana = 100; H.hp = 110; H.aim = 0; H.aim_at = H.position + Vector2(170, 0); W.spells.cast(i)
			await _s(1.3 if H.kit[i].d == "self" else 0.8 if i == 9 or H.kit[i].d in ["zone", "self", "summon"] else 0.32); await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im = im.get_region(Rect2i(340, 90, 640, 427)); im.resize(480, 320, Image.INTERPOLATE_BILINEAR); ims.append(im); names.append("%d %s (%s)" % [ims.size(), H.kit[i].name, H.kit[i].design]); await _s(0.4)
		W.queue_free(); await _s(0.1)
	var sheet := Image.create(1920, 320 * ceili(ims.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in ims.size(): sheet.blit_rect(ims[i], Rect2i(0, 0, 480, 320), Vector2i(i % 4 * 480, floori(i / 4.0) * 320))
	sheet.save_png(out); print("SHEET ", ", ".join(names)); get_tree().quit()
func _s(t: float) -> void: await get_tree().create_timer(t).timeout
