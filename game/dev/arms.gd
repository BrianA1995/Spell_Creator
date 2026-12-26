extends Node
## Every weapon in the hero's hands, at rest, walking backwards and striking, as the arena shows it: godot --path . res://game/dev/arms.tscn -- out.png
func _input(e: InputEvent) -> void: if not e is InputEventMouse: print("INPUT ", e.as_text())
func _ready() -> void:
	Save.test = true; var ids: Array = Data.hero.arms.keys(); var S := Image.create(ids.size() * 136, 5 * 170, false, Image.FORMAT_RGBA8); var D: Array = []
	var bg := ColorRect.new(); bg.color = Color("96705a"); bg.size = Vector2(1280, 720); add_child(bg)
	for i in ids.size(): Save.p.weapon = ids[i]; Save.p.sex = "m" if i % 2 else "f"; Save.fit_gear(); var d: Node2D = load("res://game/top_doll.gd").new(); d.position = Vector2(70 + i % 7 * 170, 130 + i / 7 * 260); add_child(d); d.dress(Save.p.duplicate(true)); d.face(-0.5); D.append(d)
	for row in 5:
		if row == 1: for d in D: d.move_anim = "walk"; d.heading = -0.5 + PI
		if row == 2: for d in D: d.move_anim = "idle"; d.strike(0.35)
		await get_tree().create_timer(0.35 if row < 2 else 0.22).timeout; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
		for i in D.size(): S.blit_rect(im, Rect2i(D[i].position.x - 60, D[i].position.y - 90, 136, 170), Vector2i(i * 136, row * 170))
	S.save_png(OS.get_cmdline_user_args()[0]); print(ids); get_tree().quit()
