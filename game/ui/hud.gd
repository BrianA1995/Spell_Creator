extends CanvasLayer
## Health, mana, the ten abilities with the buttons for the device in use, the wave and the boss.
const Kit := preload("res://game/ui/kit.gd")
var world: Node2D
var boss: Node2D
var draw := Control.new()
var ban := Label.new()
var sub := Label.new()
var glare := ColorRect.new()
var shakes := {}
func _ready() -> void:
	layer = 5; draw.theme = Data.ui_theme; draw.set_anchors_preset(Control.PRESET_FULL_RECT); draw.mouse_filter = Control.MOUSE_FILTER_IGNORE; glare.set_anchors_preset(Control.PRESET_FULL_RECT); glare.mouse_filter = Control.MOUSE_FILTER_IGNORE; glare.color = Color(0, 0, 0, 0); add_child(glare); add_child(draw); draw.draw.connect(_paint)
	for q in [[ban, 60, 150, Kit.GOLD], [sub, 20, 216, Kit.TEXT]]: var l: Label = q[0]; l.theme = Data.ui_theme; l.add_theme_font_size_override("font_size", q[1]); l.add_theme_color_override("font_color", q[3]); l.add_theme_color_override("font_outline_color", Kit.INK); l.add_theme_color_override("font_shadow_color", Kit.INK); l.add_theme_constant_override("shadow_offset_y", 3); l.set_anchors_preset(Control.PRESET_TOP_WIDE); l.offset_top = q[2]; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.modulate.a = 0; add_child(l)
func banner(a: String, b: String) -> void:
	ban.text = a; sub.text = b
	for l in [ban, sub]: var t: Tween = l.create_tween(); t.tween_property(l, "modulate:a", 1.0, 0.2); t.tween_interval(1.4); t.tween_property(l, "modulate:a", 0.0, 0.5)
func flash(c: Color) -> void: glare.color = c; glare.create_tween().tween_property(glare, "color:a", 0.0, 0.4)
func shake_slot(i: int) -> void: shakes[i] = 0.25
func _process(d: float) -> void:
	for k in shakes.keys(): shakes[k] -= d; if shakes[k] <= 0: shakes.erase(k)
	draw.queue_redraw()
func _text(p: Vector2, s: String, c := Kit.TEXT, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	for q in [[Vector2(2, 2), Kit.INK], [Vector2.ZERO, c]]: draw.draw_string(Data.font, p + q[0], s, al, w, 20, q[1])
func _bar(r: Rect2, k: float, c: Color, extra := 0.0) -> void:
	draw.draw_rect(r.grow(3), Kit.INK); draw.draw_rect(r, Color("2a2438")); var w := roundf(r.size.x * clampf(k, 0, 1)); draw.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), c); draw.draw_rect(Rect2(r.position, Vector2(w, 4)), c.lightened(0.3))
	if extra > 0: draw.draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * clampf(extra, 0, 1)), 5)), Color("d8e4f4"))
func _paint() -> void:
	var H: Node2D = world.hero; if H == null: return
	var S := draw.size; _bar(Rect2(24, 24, 260, 20), H.hp / H.maxhp, Color("c8322e"), H.shield() / H.maxhp); _bar(Rect2(24, 54, 220, 12), H.mana / H.maxmana, Color("2f8fd0"))
	_text(Vector2(32, 42), "%d / %d" % [ceili(H.hp), H.maxhp] + ("  +%d" % H.shield() if H.shield() >= 1 else "")); _bar(Rect2(24, 76, 90, 6), 1 - H.roll_cd / 0.95, Color("8be06a"))
	var x := 24
	for n in H.st: _text(Vector2(x, 108), "%s %d" % [n, H.st[n].n], Color(Data.crests[H.st[n].el].colors[3])); x += int(Data.font.get_string_size("%s %d" % [n, H.st[n].n], 0, -1, 20).x) + 14
	_text(Vector2(S.x - 324, 42), "Wave %d of 10    %d gold" % [world.wave, H.gold], Kit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 300); if world.wave: _text(Vector2(S.x - 324, 66), "%d left" % (world.foes.size() + world.queue.size()), Kit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if boss and is_instance_valid(boss) and not boss.dead: _bar(Rect2(S.x / 2 - 260, 40, 520, 18), boss.hp / boss.maxhp, Color("a8240f")); _text(Vector2(S.x / 2 - 260, 34), "The Horned King", Kit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 520)
	var W := 10 * 56 + 3 * 18; x = int(S.x / 2 - W / 2.0); var y := S.y - 86
	for i in 10:
		if i in [3, 6, 9]: x += 18
		_slot(i, Vector2(x + (roundf(sin(shakes[i] * 60) * 4) if shakes.has(i) else 0.0), y)); x += 56
func _slot(i: int, p: Vector2) -> void:
	var H: Node2D = world.hero; var s: Dictionary = H.kit[i]; var quiet: bool = Data.quiet(s); var t := Data.tex("icon_" + s.id); var why: String = world.spells.can(i)
	draw.draw_texture(t, p + (Vector2(50, 50) - t.get_size()) / 2, Color(0.5, 0.55, 0.8) if why == "mana" else Color(1, 1, 1, 0.75) if quiet else Color.WHITE)
	if H.cds[i] > 0 and why != "": var k: float = H.cds[i] / float(s.cooldown); draw.draw_rect(Rect2(p + Vector2(1, 1), Vector2(48, 48 * clampf(k, 0, 1))), Color(0.03, 0.02, 0.06, 0.72)); _text(p + Vector2(0, 32), "%d" % ceili(H.cds[i]) if H.cds[i] >= 1 else "%.1f" % H.cds[i], Kit.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 50)
	if s.type == "companion": # its three attacks filling up again
		for f in world.friends: if f.crest == s.crest: for k in 3: var left: float = clampf(f.cds[k] / float(Data.arts[f.f.spells[k]].cooldown), 0, 1); draw.draw_rect(Rect2(p + Vector2(3 + k * 15, 53), Vector2(13, 5)), Kit.INK); draw.draw_rect(Rect2(p + Vector2(4 + k * 15, 54), Vector2(roundf(11 * (1 - left)), 3)), Kit.GOLD if left <= 0 else Kit.DIM)
	if not quiet: _text(p + Vector2(-6, 70), Binds.of("ultimate") if i == 9 else Binds.skill_label(i), Kit.GOLD if why == "" else Kit.DIM, HORIZONTAL_ALIGNMENT_CENTER, 62)
