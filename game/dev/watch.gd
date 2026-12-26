extends Node
## Plays a wave in the visible game with a cursor and keys and keeps pictures of every cast, a moment apart, to judge by eye:
##   godot --path . res://game/dev/watch.tscn -- out.png fire,water barbarian,mage,ranger bow
var W: Node2D
var H: Node2D
var shots: Array = []
func _s(t: float) -> void: await get_tree().create_timer(t).timeout
func key(a: String, on: bool) -> void: var e := Binds.to_event(Binds.now.kb[a]); e.pressed = on; if e is InputEventKey: e.keycode = e.physical_keycode; Input.parse_input_event(e)
func _process(_d: float) -> void:
	if H == null or H.dead: return
	var f: Node2D = W.nearest(H.position, 900); if f == null: return
	var m := InputEventMouseMotion.new(); m.position = W.get_viewport().get_final_transform() * W.get_viewport().get_canvas_transform() * f.position; m.relative = Vector2(9, 0); Input.parse_input_event(m)
	var g: float = f.position.distance_to(H.position); key("move_left", g > 180 and f.position.x < H.position.x - 40); key("move_right", g > 180 and f.position.x > H.position.x + 40)
func _snap() -> void: await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); var c: Vector2 = H.get_global_transform_with_canvas().origin; im = im.get_region(Rect2i(clampi(int(c.x) - 330, 0, 620), clampi(int(c.y) - 260, 0, 290), 660, 430)); shots.append(im)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); Save.test = true; Save.p = Save.START.duplicate(true); Save.p.crests = Array(a[1].split(",")); var s := Array(a[2].split(",")); Save.p.stones = [s, s, s]; Save.p.weapon = a[3]
	Binds.now.pad = {}; Binds._apply() # a controller lying on the desk must not play along
	W = load("res://game/world.gd").new(); add_child(W); W.rest = 1e9; H = W.hero; H.maxhp = 9999; H.hp = 9999; await _s(0.4); var names := []
	for i in 9:
		if H.kit[i].type != "active": continue
		for f in W.foes: f.queue_free()
		W.foes.clear(); for k in [["goblin", 260, 0], ["orc", 330, 70], ["goblin", 230, -90], ["skeleton", 300, -30]]: W.spawn(k[0], H.position + Vector2(k[1], k[2])); W.foes[-1].maxhp = 900; W.foes[-1].hp = 900
		await _s(0.25); H.mana = 100; key("s%d" % (i + 1), true); await _s(0.14); await _snap(); key("s%d" % (i + 1), false)
		for q in 3: await _s(0.13); await _snap()
		names.append(H.kit[i].name); await _s(0.5)
	var S := Image.create(4 * 495, names.size() * 322, false, Image.FORMAT_RGBA8)
	for i in shots.size(): shots[i].resize(495, 322, Image.INTERPOLATE_BILINEAR); S.blit_rect(shots[i], Rect2i(0, 0, 495, 322), Vector2i(i % 4 * 495, floori(i / 4.0) * 322))
	S.save_png(a[0]); print("ROWS ", ", ".join(names)); get_tree().quit()
