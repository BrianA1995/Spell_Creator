extends Node
## Performs real dodge rolls in the visible game and saves a film strip (right, left, down, up): godot --path . res://game/dev/rolls.tscn -- out.png
func _ready() -> void:
	Save.test = true; var W: Node2D = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; await get_tree().create_timer(0.5).timeout
	var H: Node2D = W.hero; var N := 13; var S := Image.create(N * 150, 4 * 170, false, Image.FORMAT_RGBA8); var row := 0; var seen := {}
	for v in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		H.position = W.SIZE / 2; await get_tree().create_timer(0.5).timeout
		H.roll_cd = 0; H.move = v; var from: Vector2 = H.position; H._roll()
		for i in N:
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); var c: Vector2 = H.get_global_transform_with_canvas().origin
			S.blit_rect(im, Rect2i(int(c.x) - 75, int(c.y) - 85, 150, 170), Vector2i(i * 150, row * 170)); seen["%s %s" % [H.doll.anim, roundi(rad_to_deg(H.doll.aim))]] = true
			await get_tree().create_timer(0.026).timeout
		print("ROLL ", v, " moved ", roundi(from.distance_to(H.position))); row += 1
	S.save_png(OS.get_cmdline_user_args()[0]); print("SEEN ", seen.keys()); get_tree().quit()
