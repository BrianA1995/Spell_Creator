extends "res://game/ui/screen.gd"
## Two crests are chosen; the third forms from them. Each crest takes three different stones, and each stone awakens
## one skill: an active skill, an aura or a passive.
const FX := preload("res://game/fx.gd")
const Friend := preload("res://game/friend.gd")
const KIND := {"active": "Active skill", "aura": "Aura, always on", "passive": "Passive, always on", "companion": "Companion, fights by itself", "ultimate": "Ultimate"}
var body: VBoxContainer
var info: VBoxContainer
var show_: Node2D
var shown := ""
func build() -> void:
	body = Kit.col([], 12 if Data.base_crests().size() < 6 else 4); info = Kit.col([], 8); info.custom_minimum_size = Vector2(390, 0)
	var side := PanelContainer.new(); side.add_child(info); side.custom_minimum_size = Vector2(430, 0); side.clip_contents = true
	page("Crests and stones", Kit.row([body, side], 24), "Three different stones for each crest.    Back: Esc or B"); fill("c0_" + str(Save.p.crests[0]))
func fill(focus: String) -> void:
	for c in body.get_children(): body.remove_child(c); c.queue_free()
	var p: Dictionary = Save.p; var names := {}
	for i in 2:
		var strip := HBoxContainer.new(); strip.add_theme_constant_override("separation", 8); var roll := ScrollContainer.new(); roll.custom_minimum_size = Vector2(404, 84); roll.follow_focus = true; roll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; var pad := MarginContainer.new() # scrolls when there are many crests
		for m in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + m, 4)
		pad.add_child(strip); roll.add_child(pad); var kids: Array = [_w(Kit.label("Crest %d" % (i + 1), 20, Kit.DIM), 100), roll]
		for c in Data.base_crests():
			var b := _tile("crest_" + c.id, p.crests[i] == c.id, func(): pick_crest(i, c.id), func(): tell_crest(c)); b.disabled = p.crests[1 - i] == c.id; b.modulate.a = 0.35 if b.disabled else 1.0; names["c%d_%s" % [i, c.id]] = b; strip.add_child(b)
		kids.append(Kit.label(Data.crests[p.crests[i]].name, 20, Color(Data.crests[p.crests[i]].colors[3]))); body.add_child(Kit.row(kids, 8))
	var f: Dictionary = Data.fused(p.crests[0], p.crests[1]); var ids := [p.crests[0], p.crests[1], f.id]
	var ult: Dictionary = Data.skills[f.id + "_ultimate"]; var fb := _tile("crest_" + f.id, true, func(): pass, func(): tell_crest(f)); names.fused = fb; var ub := _tile("icon_" + ult.id, true, func(): pass, func(): tell(ult))
	body.add_child(Kit.row([_w(Kit.label("Formed", 20, Kit.DIM), 100), fb, Kit.label(f.name, 20, Color(f.colors[3])), _w(Control.new(), 30), ub, Kit.label(ult.name, 20, Kit.GOLD)], 8))
	var grid := GridContainer.new(); grid.columns = Data.book.stones.size() + 1; grid.add_child(Control.new())
	for s in Data.book.stones: var im := Kit.image(Data.tex("stone_" + s.id)); im.custom_minimum_size = Vector2(76, 60); grid.add_child(im)
	grid.add_child(Control.new())
	for s in Data.book.stones: var l := Kit.label(s.name, 20, Kit.DIM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size.x = 90; grid.add_child(l)
	for i in 3:
		grid.add_child(_w(Kit.label(Data.crests[ids[i]].name, 20, Color(Data.crests[ids[i]].colors[3])), 100))
		for s in Data.book.stones:
			var k: Dictionary = Data.skills[ids[i] + "_" + s.id]; var on: bool = p.stones[i].has(s.id); var b := _tile("icon_" + k.id, on, func(): pick_stone(i, s.id), func(): tell(k)); b.modulate = Color.WHITE if on else Color(0.62, 0.6, 0.7); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; names["s%d_%s" % [i, s.id]] = b; grid.add_child(b)
	body.add_child(grid); first = names.get(focus, names.fused); first.grab_focus.call_deferred()
func _w(c: Control, w: float) -> Control: c.custom_minimum_size.x = w; return c
func _tile(art: String, on: bool, fn: Callable, about: Callable) -> Button:
	var b := Button.new(); b.icon = Data.tex(art); b.custom_minimum_size = Vector2(72, 72); b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_theme_stylebox_override("normal", Kit.box(Color("3a3022") if on else Color("1c182b"), Kit.GOLD if on else Kit.EDGE, 2, 6))
	b.pressed.connect(func(): fn.call()); b.focus_entered.connect(func(): Audio.play("move"); about.call()); b.mouse_entered.connect(func(): about.call()); return b
func pick_crest(i: int, id: String) -> void: Save.p.crests[i] = id; Save.store(); Audio.play("select"); fill("c%d_%s" % [i, id])
## a fourth stone takes the place of the one chosen longest ago, so there are always three
func pick_stone(i: int, s: String) -> void:
	var l: Array = Save.p.stones[i]
	if l.has(s): Audio.play("deny"); return
	l.pop_front(); l.append(s); Save.store(); Audio.play("select"); fill("s%d_%s" % [i, s])
func _clear() -> void: for c in info.get_children(): info.remove_child(c); c.queue_free()
func tell_crest(c: Dictionary) -> void:
	if shown == c.id: return
	shown = c.id; _clear(); info.add_child(Kit.image(Data.tex("crest_" + c.id), 2)); info.add_child(Kit.label(c.name, 30, Color(c.colors[3])))
	if c.from: info.add_child(Kit.wrap("%s and %s: %s." % [Data.crests[c.from[0]].name, Data.crests[c.from[1]].name, c.role], 390, Kit.DIM)); info.add_child(Kit.wrap(c.rule, 390))
	else: info.add_child(Kit.wrap("%s: %s." % [c.status.name, Data.STATUS_TEXT[c.status.kind]], 390))
func tell(s: Dictionary) -> void:
	if shown == s.id: return
	shown = s.id; _clear(); var quiet: bool = Data.quiet(s)
	info.add_child(Kit.row([Kit.image(Data.tex("icon_" + s.id)), Kit.col([Kit.label(s.name, 20, Kit.GOLD), Kit.label(KIND[s.type], 20, Kit.DIM)], 2)]))
	info.add_child(Kit.wrap(s.text, 390)); if not quiet: info.add_child(Kit.label("%s s cooldown, %d mana" % [s.cooldown, s.cost], 20, Kit.DIM))
	if s.type == "companion": # itself, and what it attacks with
		var v := Control.new(); v.custom_minimum_size = Vector2(390, 150); var f: Node2D = Friend.new(); f.dress(Data.friend(s.crest, Save.p)); f.scale = Vector2(2, 2); f.rotation = -PI / 2; f.position = Vector2(195, 75); v.add_child(f); info.add_child(v)
		for id in Data.friend(s.crest, Save.p).spells: info.add_child(Kit.row([Kit.image(Data.tex("icon_" + id)), Kit.label(Data.arts[id].name, 20)]))
	elif s.type != "passive": # the animation itself, playing
		var a: Dictionary = Data.art["spell_" + s.id]; var v := Control.new(); v.custom_minimum_size = Vector2(390, 210); v.clip_contents = true; var k: float = 1.0 if a.w <= 390 and a.h <= 210 else 0.5
		var f: Sprite2D = FX.make("spell_" + s.id, {"mode": "loop", "fps": 11}); f.scale = Vector2(k, k); f.offset = -Vector2(a.w, a.h) / 2; f.position = Vector2(195, 105); v.add_child(f); info.add_child(v)
