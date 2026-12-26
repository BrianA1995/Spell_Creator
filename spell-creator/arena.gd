extends SubViewportContainer
## A small piece of the real arena, from straight above: your hero, enemies that walk up and strike, and the skill, played by the same
## spell_player.gd as in the game. A passive waits here for the moment it waits for in the game; an aura simply stays on.
const Player := preload("res://spell-creator/spell_player.gd")
const Companion := preload("res://spell-creator/companion.gd")
const Doll := preload("res://game/top_doll.gd")
const METER := 32.0
const ARMS := {"Sword": "sword", "Greatsword": "sword", "Axe": "axe", "Warhammer": "hammer", "Spear": "spear", "Dagger": "dagger", "Bow": "bow", "Crossbow": "crossbow", "Gauntlet": "gauntlets", "Scythe": "scythe", "Whip": "claws", "Staff": "oak_staff"}
const FOES := ["goblin", "skeleton", "slime", "spider"]
signal said(text: String)
var view := SubViewport.new(); var world := Node2D.new(); var ground := Node2D.new(); var actors := Node2D.new(); var effects := Node2D.new(); var words := Node2D.new(); var size_ := Vector2(560, 320)
var me: Hero; var foes: Array = []; var skills: Array = []; var turn := 0; var wait := 0.3; var now: Node2D; var auto := true; var rng := RandomNumberGenerator.new(); var arm := "sword"; var clock := 0.0; var pet: Dictionary = {}; var friends: Array = []; var friend: Node2D; var quiet := false; var shake := 0.0; var logging := false

class Hero extends Node2D:
	var doll: Node2D; var arena: Node; var hold_ := 0.0; var turned := false
	func setup(a: Node, look: Dictionary) -> void: arena = a; doll = Doll.new(); doll.dress(look); doll.scale = Vector2.ONE * 0.8; add_child(doll)
	func act(_k: String, _t: float) -> void: doll.strike()
	func face(d: Vector2) -> void: doll.face(d.angle()); doll.heading = d.angle()
	func fade(a: float) -> void: doll.modulate.a = a
	func swell(k: float) -> void: doll.scale = Vector2.ONE * 0.8 * k
	func spin(a: float) -> void: doll.rotation = a
	func raise(h: float) -> void: doll.position.y = -h * 9; doll.scale = Vector2.ONE * 0.8 * (1 + h * 0.08)
	## from the hand to the point of the weapon
	func blade() -> Array:
		if doll._arm.is_empty(): return []
		var id := "arm_" + str(doll.look.weapon); var o := []; for w in doll._arm: var m: Transform2D = transform * doll.transform * doll.upper.transform * w.transform; o.append([m * Vector2(4, 0), m * Vector2(Data.art[id].w - Data.art[id].ax - 2, 0)])
		return o
	func copy() -> Node2D: var c := Copy.new(); c.make(doll.look, doll.aim, doll.scale); return c
	func help(k: String, n: float) -> void: arena.word(position, ("+%d" % roundi(n)) if k != "back" else "+", Color("8fe39a") if k != "Shield amount" else Color("8fc4ff"))
class Copy extends Node2D:
	var doll: Node2D
	func make(look: Dictionary, aim: float, big: Vector2) -> void: doll = Doll.new(); doll.dress(look); doll.scale = big; add_child(doll); face(Vector2.from_angle(aim)); doll.upper.rotation = aim; doll.legs.rotation = aim
	func face(d: Vector2) -> void: if doll: doll.face(d.angle()); doll.heading = d.angle()
	func strike() -> void: doll.strike()
class Foe extends Node2D:
	var kind: String; var spr := Sprite2D.new(); var hp := 60.0; var full := 60.0; var dead := false; var radius := 17.0; var anim := "walk"; var at := 0.0; var held := 0.0; var air := 0.0; var arena: Node; var cool := 1.0; var gone := 0.0; var ill := {}; var glow := 0.0; var push := Vector2.ZERO; var look := PI
	func setup(a: Node, k: String) -> void:
		arena = a; kind = k; var id := "foe_" + k; spr.texture = Data.tex(id); spr.region_enabled = true; spr.centered = false; spr.offset = -Vector2(Data.art[id].ax, Data.art[id].ay); spr.scale = Vector2.ONE * 0.8; add_child(spr); at = randf() * 2
	func hurt(n: float, _s: Dictionary) -> void:
		hp -= n; glow = 1.0; arena.word(position, str(roundi(n)) if n >= 1 else str(snappedf(n, 0.1)), Color("ffe08a"))
		if hp <= 0 and not dead: dead = true; anim = "death"; at = 0
	func suffer(e: String, time: float, _k: float) -> void: ill[e] = time; arena.word(position + Vector2(0, -12), e.to_lower(), Color("d6a2ff"))
	func hold(t: float) -> void: held = maxf(held, t)
	func shove(by: Vector2) -> void: push += by
	func lift(m: float) -> void: air = maxf(air, m); held = maxf(held, 0.5)
	func step(d: float) -> void:
		at += d; held -= d; glow = maxf(0, glow - d * 6); air = maxf(0, air - d * 3); cool -= d
		position = (position + push * minf(1, d * 14)).clamp(Vector2(18, 18), arena.size_ - Vector2(18, 18)); push *= 1 - minf(1, d * 14)
		if dead:
			gone += d
			if gone > 1.1: arena.again(self)
		else:
			var to: Vector2 = arena.me.position - position
			if held > 0: anim = "idle"
			elif to.length() > 46: anim = "walk"; position += to.normalized() * 20 * d; look = to.angle()
			elif cool <= 0: anim = "attack"; at = 0; cool = 1.8; arena.struck(self)
			elif anim != "attack" or at > 0.6: anim = "idle"
		for e in ill.keys(): ill[e] -= d; if ill[e] <= 0: ill.erase(e)
		var id := "foe_" + kind; var F: Array = Data.art[id].anims[anim]; var i := int(at / (0.6 if anim != "death" else 0.7) * F.size()) if anim in ["attack", "death"] else int(at * 7) % F.size(); spr.region_rect = Data.frame_rect(id, F[mini(i, F.size() - 1)])
		spr.rotation = look; spr.position.y = -air * 14; spr.scale = Vector2.ONE * 0.8 * (1 + air * 0.12); modulate = Color.WHITE.lerp(Color(1.9, 1.9, 1.9), glow) if ill.is_empty() else Color(0.85, 0.75, 1).lerp(Color(1.9, 1.9, 1.9), glow); modulate.a = clampf(1.6 - gone * 1.5, 0, 1); queue_redraw()
	func _draw() -> void:
		draw_circle(Vector2(1, 3), 15, Color(0, 0, 0, 0.25))
		if not dead and hp < full: draw_rect(Rect2(-14, -27, 28, 3), Color("0f0c18")); draw_rect(Rect2(-14, -27, 28 * clampf(hp / full, 0, 1), 3), Color("c06a5a"))
func _init(big := Vector2(560, 320)) -> void:
	size_ = big; view.size = Vector2i(size_); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.transparent_bg = false; view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST; add_child(view); custom_minimum_size = size_; size_flags_vertical = SIZE_SHRINK_BEGIN; size_flags_horizontal = SIZE_SHRINK_BEGIN; mouse_filter = MOUSE_FILTER_IGNORE
	view.add_child(world); for n in [ground, actors, effects, words]: world.add_child(n)
	words.z_index = 6
func _ready() -> void:
	rng.randomize(); ground.modulate = Color(0.78, 0.76, 0.82); ground.draw.connect(_floor); me = Hero.new(); me.setup(self, _look()); actors.add_child(me); reset()
	effects.z_index = 1
func _look() -> Dictionary: return {"sex": "m", "skin": "As drawn", "hair": "swept", "hair_color": "Chestnut", "dye": "As drawn", "dye_legs": "As drawn", "gear": {"top": "tunic", "bottom": "trousers", "boots": "boots"}, "weapon": arm}
func _floor() -> void:
	ground.draw_rect(Rect2(Vector2.ZERO, size_), Color("221d2c")); var h := 0
	for y in range(0, int(size_.y), 40): for x in range(-20 if y / 40 % 2 else 0, int(size_.x), 40): h = hash(Vector2(x, y)) % 5; ground.draw_rect(Rect2(x + 1, y + 1, 38, 38), Color("282235").lightened(h * 0.008))
## the skills to show, one after another: [{ skill (ready to play), start }]
## `pets`: the familiars of this build. They are there whatever skill is shown
func show_(list: Array, weapon := "", pets: Array = []) -> void:
	skills = list; turn = 0; wait = 0.6; var a: String = ARMS.get(weapon, "sword"); _end_now()
	if a != arm and me: arm = a; me.doll.dress(_look())
	arm = a; for f in friends: if is_instance_valid(f): f.queue_free()
	friends = []; friend = null
	reset(); if me == null: await ready
	for p in pets.slice(0, 2): var c := Companion.new(); actors.add_child(c); c.setup(p, me, func(): return foes, friends.size()); friends.append(c)
	if friends.size(): friend = friends[0]
func _end_now() -> void: for k in effects.get_children(): k.queue_free()
func reset() -> void:
	if me == null: return
	me.position = Vector2(size_.x * 0.24, size_.y * 0.5); me.fade(1); me.swell(1); me.spin(0); me.raise(0); me.face(Vector2.RIGHT)
	for f in foes: f.queue_free()
	foes = []; for i in 5: var f := Foe.new(); f.setup(self, FOES[(i + hash(str(skills.size()))) % 4]); foes.append(f); actors.add_child(f); f.position = _spot(i)
func _spot(i: int) -> Vector2: return [Vector2(0.55, 0.5), Vector2(0.68, 0.27), Vector2(0.7, 0.74), Vector2(0.86, 0.45), Vector2(0.5, 0.82)][i % 5] * size_ + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 26
func again(f: Foe) -> void: f.dead = false; f.gone = 0; f.hp = f.full; f.anim = "walk"; f.position = Vector2(size_.x - 24, rng.randf_range(0.15, 0.85) * size_.y); f.ill = {}
func struck(_f: Foe) -> void: word(me.position, "3", Color("ff8a6b"))
## what just happened, in the corner: words must not hide the skill
var told: Array = []
func caption(t: String, c: Color) -> void:
	if quiet: return
	told = told.filter(func(l): return is_instance_valid(l)); for l in told: l.position.y -= 14
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", Data.font); l.add_theme_font_size_override("font_size", 10); l.add_theme_color_override("font_color", c); l.position = Vector2(8, size_.y - 18); words.add_child(l); told.append(l)
	var w := l.create_tween(); w.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(1.8); w.tween_callback(l.queue_free)
func word(at: Vector2, t: String, c: Color) -> void:
	if words.get_child_count() > 24 or quiet: return
	# words never stand on each other: the new one goes above
	var up := 0; while up < 6 and words.get_children().any(func(x): return absf(x.position.x + 5 - at.x) < 44 and absf(x.position.y - (at.y - 38 - up * 15)) < 13): up += 1
	at.y -= up * 15
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", Data.font); l.add_theme_font_size_override("font_size", 20 if t.is_valid_float() or t.begins_with("+") else 10); l.add_theme_color_override("font_color", c); l.add_theme_color_override("font_outline_color", Color("0f0c18")); l.add_theme_constant_override("outline_size", 4); l.position = at + Vector2(rng.randf_range(-14, 4), -38); words.add_child(l)
	var w := l.create_tween(); w.tween_property(l, "position:y", l.position.y - 20, 0.75); w.tween_callback(l.queue_free)
func _process(d: float) -> void: d = minf(d, 0.05); step(d)
func step(d: float) -> void:
	shake = maxf(0, shake - d * 5); world.position = (Vector2(sin(clock * 91), cos(clock * 77)) * 3.2 * shake * shake).round()
	clock += d; for f in foes: f.step(d if not is_instance_valid(now) or now.halt <= 0 else d * 0.12)
	if is_instance_valid(now) and not now.is_queued_for_deletion():
		if now.spell.get("always", false):
			# an aura shows best while you walk about
			var to := Vector2(0.3 + 0.13 * sin(clock * 0.7), 0.5 + 0.22 * sin(clock * 1.1)) * size_ - me.position; me.position += to.limit_length(52 * d); me.doll.move_anim = "walk"; if to.length() > 2: me.doll.heading = to.angle()
			if now.clock > 7: now.stop()
		return
	for f in friends: if is_instance_valid(f): f.busy = false
	me.doll.move_anim = "idle"; wait -= d
	if wait > 0 or skills.is_empty() or not auto: return
	play_next()
func play_next() -> void:
	var s: Dictionary = skills[turn % skills.size()]; turn += 1; wait = 0.8; var home := Vector2(size_.x * 0.24, size_.y * 0.5)
	if me.position.distance_to(home) > 60: me.position = home
	for i in foes.size(): var f: Foe = foes[i]; if not f.dead and f.position.distance_to(me.position) < 60 or f.position.x < home.x: f.position = _spot(i)
	if s.act.is_empty() or s.act[0].steps.size() == 1 and s.act[0].what == "none" and s.act[0].steps[0]["do"] == "stay" and s.act[0].steps[0].a[0] < 1: caption("always works", Color("8fc4ff")); wait = 2.5; return
	if s.start.size(): said.emit(s.start.when_says); caption(s.start.when, Color("8fc4ff"))
	var foe := foes.filter(func(f): return not f.dead); var target: Vector2 = foe[0].position if foe.size() else size_ * 0.6; var far: float = maxf(s.numbers.get("Distance", 6.0), 1.5) * METER
	if s.ranged == false and far < 4 * METER or s.get("weapon_first", false):
		# short reach: they have come to you
		for i in mini(3, foes.size()): if not foes[i].dead: foes[i].position = me.position + Vector2(clampf(far, 40, 70) + i * 9, [0, -46, 46][i])
		target = foes[0].position
	var from: Dictionary = {"me": me, "foes": func(): return foes, "bounds": Rect2(Vector2.ZERO, size_), "log": logging}
	for f in friends: if is_instance_valid(f): f.busy = false
	if is_instance_valid(friend) and s.get("by_pet", false): from.me = friend; friend.busy = true
	now = Player.play(effects, s, from, target, METER); now.felt.connect(func(k): shake = maxf(shake, k)); now.twisted.connect(func(x, at): caption(x.do, Color("ffb36b")))
