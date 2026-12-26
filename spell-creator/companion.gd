extends Node2D
## A familiar: it is always with you. It walks beside you, looks around, runs at enemies that come near, bites and comes back.
##     var pet := Companion.new(); arena.add_child(pet); pet.setup(skill, player, func(): return enemies)
## `skill` is a saved familiar (spell_player.open). `player` and the enemies need the same few things as for a skill.
const Show := preload("res://spell-creator/show.gd")
const Appear := preload("res://spell-creator/fx/appear.gdshader")
var skill: Dictionary; var me: Object; var foes: Callable; var spr := Sprite2D.new(); var dark := Sprite2D.new(); var show_: Node2D; var under := Node2D.new(); var home := 0; var look := 0.0; var state := "follow"; var t := 0.0; var rest := 1.2; var foe: Object; var busy := false; var past := PackedVector2Array(); var here := 0.0; var pace := 0.0; var v := Vector2.ZERO; var big := 1.15
func setup(s: Dictionary, me_: Object, foes_: Callable, place := 0) -> void:
	skill = s; me = me_; foes = foes_; home = place; texture_filter = TEXTURE_FILTER_NEAREST; top_level = false; var c: Dictionary = s.sheets.creature
	add_child(under); under.top_level = true; under.z_index = -1
	for x in [dark, spr]: x.texture = c.tex; x.hframes = c.columns; x.vframes = ceili(c.frames / float(c.columns)); add_child(x)
	dark.modulate = Color(0, 0, 0, 0.35); dark.position = Vector2(2, 4); var m: Dictionary = s.get("matter", {}); show_ = Show.new(); show_.top_level = true; add_child(show_); show_.setup(m, str(s.id), under, 0.85)
	var a := ShaderMaterial.new(); a.shader = Appear; a.set_shader_parameter("here", 0.0); a.set_shader_parameter("edge", show_.C[3]); spr.material = a; position = me.position + _place(); show_.stay(position, 24, 1.0)
func _place() -> Vector2: var a: float = [2.45, -2.45][home % 2] + sin(t * 0.7) * 0.2; return Vector2.from_angle(a) * 58 + Vector2(sin(t * 1.9), cos(t * 1.3)) * 4
func _near() -> Object:
	var best: Object = null; var far := 210.0; var taken := get_parent().get_children().filter(func(x): return x != self and x.get_script() == get_script() and x.state != "follow").map(func(x): return x.foe)
	for f in foes.call():
		if not is_instance_valid(f) or f.get("dead"): continue
		var d: float = f.position.distance_to(me.position); if d > 210: continue
		if taken.has(f): d += 150 # two pets look for an enemy each
		if best == null or d < far: far = d; best = f
	return best
func _process(dt: float) -> void:
	if not is_instance_valid(me): queue_free(); return
	dt = minf(dt, 0.05); t += dt; here = minf(1, here + dt * 2.6); spr.material.set_shader_parameter("here", here); show_.begin(dt); under.global_position = Vector2.ZERO; show_.global_position = Vector2.ZERO; var was := position; var over: Transform2D = get_parent().get_global_transform(); show_.global_transform = over; under.global_transform = over
	if not busy:
		if state == "run" and (foe == null or not is_instance_valid(foe) or foe.get("dead")): state = "follow"; rest = 0.4
		match state:
			"follow":
				var to: Vector2 = me.position + _place() - position; v = v.lerp(to * 4.0, minf(1, dt * 6)).limit_length(190); position += v * dt; rest -= dt
				if rest <= 0 and here >= 1: foe = _near(); rest = 0.5; if foe: state = "run"
			"run":
				var to: Vector2 = foe.position - position; v = v.lerp(to.normalized() * 260, minf(1, dt * 9)); position += v * dt
				if to.length() < 26: state = "bite"; pace = 0.0
			"bite":
				pace += dt; if pace > 0.13 and is_instance_valid(foe):
					show_.strike(foe.position, v.angle(), 15); show_.burst(["spark", "ember", "star"], foe.position, v.angle(), 2.0, 9, 170)
					if foe.has_method("hurt"): foe.hurt(maxf(1, roundf(skill.get("numbers", {}).get("Damage", 4.0) * 0.8)), skill)
					state = "follow"; rest = 1.5 + randf() * 0.8; v = -v * 0.4
	var moved := position - was; var fast := moved.length() / maxf(dt, 0.001); if fast > 14: look = lerp_angle(look, moved.angle(), minf(1, dt * 12))
	elif is_instance_valid(foe) and state != "follow": look = lerp_angle(look, (foe.position - position).angle(), minf(1, dt * 12))
	else: look = lerp_angle(look, sin(t * 0.8) * 0.7, minf(1, dt * 2))
	var stride := clampf(fast / 150, 0, 1); var c: Dictionary = skill.sheets.creature; var k: float = big / c.size
	spr.rotation = look + sin(t * 17) * 0.13 * stride; spr.scale = Vector2(k * (1 + 0.05 * sin(t * 17) * stride + 0.02 * sin(t * 2.6)), k * (1 + 0.07 * cos(t * 17) * stride + 0.03 * sin(t * 2.6))); spr.frame = int(t * (6 + 8 * stride)) % int(c.frames); dark.rotation = spr.rotation; dark.scale = spr.scale; dark.frame = spr.frame; dark.modulate.a = 0.35 * here
	show_.cv = show_.low; show_.glow(position, 34, 0.2); past.append(position); if past.size() > 13: past = past.slice(1)
	if fast > 110: show_.tail(show_.own.tail if show_.own.tail != "none" else "streaks", past, 8, 1.0)
	if randf() < dt * (3 + 14 * stride): show_.fling("ember" if randf() < 0.6 else "star", position + Vector2(randf() - 0.5, randf() - 0.5) * 24, Vector2(0, -12), 0.8, 0.7)
	show_.tick(dt)
# what a skill asks of the one who uses it, when the familiar itself attacks
func face(d: Vector2) -> void: look = d.angle()
func act(_k: String, _t: float) -> void: pass
func help(k: String, n: float) -> void: if me.has_method("help"): me.help(k, n)
func copy() -> Node2D: var s: Sprite2D = spr.duplicate(); s.material = null; return s
