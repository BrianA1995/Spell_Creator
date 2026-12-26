extends "res://game/unit.gd"
## An enemy. TYPES holds every number; the body does the rest: walk up, wind up, strike, recover.
const TYPES := {
	"slime": {"hp": 34, "dmg": 8, "spd": 78, "r": 20, "reach": 62, "cd": 1.5, "size": "medium", "gold": 2},
	"bat": {"hp": 20, "dmg": 6, "spd": 165, "r": 16, "reach": 56, "cd": 1.1, "size": "small", "gold": 2, "fly": 1},
	"spider": {"hp": 32, "dmg": 8, "spd": 115, "r": 24, "reach": 300, "cd": 2.6, "size": "medium", "gold": 3, "shot": "web", "shot_spd": 260, "keep": 210},
	"goblin": {"hp": 40, "dmg": 10, "spd": 138, "r": 18, "reach": 62, "cd": 1.2, "size": "medium", "gold": 3},
	"skeleton": {"hp": 52, "dmg": 12, "spd": 88, "r": 18, "reach": 360, "cd": 2.2, "size": "medium", "gold": 4, "shot": "bone", "shot_spd": 330, "keep": 250},
	"wraith": {"hp": 48, "dmg": 14, "spd": 98, "r": 18, "reach": 340, "cd": 2.8, "size": "medium", "gold": 5, "shot": "curse", "shot_spd": 210, "keep": 220, "home": 1.6, "fly": 1, "blink": 1},
	"orc": {"hp": 110, "dmg": 20, "spd": 84, "r": 26, "reach": 84, "cd": 1.9, "size": "large", "gold": 7, "charge": 1},
	"golem": {"hp": 230, "dmg": 28, "spd": 52, "r": 36, "reach": 110, "cd": 2.6, "size": "large", "gold": 14, "slam": 120, "heavy": 0.25},
	"demon": {"hp": 2400, "dmg": 30, "spd": 78, "r": 48, "reach": 150, "cd": 1.8, "size": "boss", "gold": 100, "slam": 150, "heavy": 0.08, "boss": 1},
}
var type := ""
var T: Dictionary
var spr: Sprite2D
var anim := ""
var look := PI / 2 # where it faces
var at := 0.0
var cool := 0.8
var state := "walk"
var tele := {} # a warning on the ground: { pos, r, t, max, to }
var pattern := 0
var dash_v := Vector2.ZERO
var hurt_t := 0.0
var power := 1.0
var last_from := Vector2.ZERO
var side := 1.0

func setup(k: String, pos: Vector2, tough := 1.0) -> void:
	type = k; T = TYPES[k]; position = pos; maxhp = T.hp * tough; hp = maxhp; power = lerpf(1.0, tough, 0.5); side = 1.0 if randf() < 0.5 else -1.0
	shape(T.r, 4, 1 if not T.has("fly") else 8); shadow(T.size)
	spr = Sprite2D.new(); var id := "foe_" + k; spr.texture = Data.tex(id); spr.region_enabled = true; spr.centered = false; spr.offset = -Vector2(Data.art[id].ax, Data.art[id].ay)
	spr.material = preload("res://game/doll.gd").paint("", ""); add_child(spr); show_anim("walk"); cool = randf_range(0.4, 1.2)

func show_anim(a: String) -> void:
	if a != anim: anim = a; at = 0.0
func length() -> float: return {"attack": 0.6, "cast": 0.6, "hurt": 0.22, "death": 0.7}.get(anim, 1.0)
func boss() -> bool: return T.has("boss")

func _physics_process(d: float) -> void:
	if spr == null: return
	at += d; hurt_t = maxf(0, hurt_t - d)
	var F: Array = Data.art["foe_" + type].anims[anim]
	var i := int(at / length() * F.size()) if anim in ["attack", "cast", "hurt", "death"] else int(at * (8.0 if anim == "walk" else 5.0)) % F.size()
	spr.region_rect = Data.frame_rect("foe_" + type, F[mini(i, F.size() - 1)])
	var ice := has("freeze") or has("stop"); spr.material.set_shader_parameter("flash", Color(1, 1, 1, hurt_t * 5.0) if hurt_t > 0 else Color(0.5, 0.8, 1.0, 0.45) if ice else Color(1, 0.9, 0.4, 0.25) if has("stun") else Color(1, 1, 1, 0))
	spr.rotation = lerp_angle(spr.rotation, look, 1.0 - exp(-d * 9.0)); spr.modulate.a = 0.75 if type == "wraith" else 1.0
	if dead:
		if at > length() + 0.6: modulate.a -= d * 2.0
		if modulate.a <= 0: queue_free()
		return
	tick_timers(d); _effects(d)
	if dead: return
	if has("stun") or has("freeze") or has("stop"): tele = {}; state = "walk"; show_anim("idle"); slide(Vector2.ZERO, d); queue_redraw(); return
	cool -= d * (1.0 - Data.world.aura_foe(self, "hush"))
	_think(d); queue_redraw()

func _effects(d: float) -> void:
	for n in st.keys():
		var s: Dictionary = st[n]; s.t -= d / (1.0 + Data.world.aura_foe(self, "linger"))
		if s.kind == "dot": s.tick = s.get("tick", 0.0) + d; if s.tick >= 0.5: s.tick -= 0.5; Data.world.spells.sting(self, s.n * 1.0, n)
		if dead: return
		if not st.has(n): continue
		if s.t <= 0.0:
			if s.get("jump", false): Data.world.spells.jump(self, n)
			st.erase(n)
	if has("bleed"): amount.bl = amount.get("bl", 0.0) + d; if amount.bl >= 0.5: amount.bl = 0.0; Data.world.spells.sting(self, 2.0, "bleed")

func speed() -> float:
	var v: float = T.spd * (1.0 - amount.get("slow", 0.0) if has("slow") else 1.0)
	for n in st:
		if st[n].kind == "slow": v *= 1.0 - 0.06 * st[n].n
	return v * (1.0 - Data.world.aura_foe(self, "chill")) * (0.0 if has("root") else 1.0)

func _think(d: float) -> void:
	var W: Node2D = Data.world; var target: Node2D = W.bait(self); var to := target.position - position; var far := gap(target.position, position)
	if has("fear"): show_anim("walk"); _look(-to); slide(-to.normalized() * speed() * 1.1, d); return
	if dash_v != Vector2.ZERO: # an orc or the demon rushing
		slide(dash_v, d); state = "dash"
		if W.hero_near(position, radius + 26): W.hero.take(T.dmg * power, self); W.hero.push += dash_v.normalized() * 420; dash_v = Vector2.ZERO
		if at > 0.55 or get_slide_collision_count() > 0: dash_v = Vector2.ZERO
		if dash_v == Vector2.ZERO: state = "walk"; cool = T.cd
		return
	if state == "strike":
		slide(Vector2.ZERO, d)
		if tele:
			tele.t += d
			if tele.t >= tele.max: _land()
			return
		if at >= length(): state = "walk"
		return
	var lost: bool = target == W.hero and W.hero.hidden_from(self)
	if lost: show_anim("idle"); slide(Vector2.from_angle(at * 0.7 + side) * speed() * 0.25, d); return
	var keep: float = T.get("keep", 0); var dir := to.normalized()
	if keep > 0 and far < keep * 0.75: dir = -dir
	elif keep > 0 and far < keep * 1.2: dir = dir.orthogonal() * side; if randf() < d * 0.3: side = -side
	elif far < T.reach * 0.6: dir = Vector2.ZERO
	for f in W.foes: # leave each other room
		if f != self and not f.dead:
			var g := gap(f.position, position)
			if g < radius + f.radius + 14: dir += (position - f.position).normalized() * 0.7
	show_anim("walk" if dir.length() > 0.1 else "idle"); _look(to); slide(dir.limit_length(1.0) * speed(), d)
	if cool <= 0 and not has("silence" if T.has("shot") else "none"):
		if boss(): _boss(target, far)
		elif far < T.reach: _begin("cast" if T.has("shot") else "attack", target.position, T.get("slam", 0), 0.55 if T.has("slam") else 0.3)
		elif T.has("charge") and far < 330 and far > 150: _begin("rush", target.position, 0, 0.55)

func _begin(what: String, at_pos: Vector2, r: float, wind: float) -> void:
	state = "strike"; show_anim("cast" if what in ["cast", "ring", "call"] else "attack"); at = 0.0; _look(at_pos - position)
	tele = {"what": what, "pos": position if r > 0 else at_pos, "r": r, "t": 0.0, "max": wind}

func _land() -> void:
	var W: Node2D = Data.world; var k: Dictionary = tele; tele = {}; cool = T.cd * randf_range(0.8, 1.2)
	var blind := has("blind")
	match k.what:
		"rush": dash_v = (k.pos - position).normalized() * 560; at = 0.0; Audio.play("reap", 0.7); return
		"cast": W.foe_shot(self, (W.bait(self).position - position).angle() + (randf_range(-0.6, 0.6) if blind else 0.0)); Audio.play("bolt", 0.7); if T.has("blink") and randf() < 0.5: position = W.free_spot(position + Vector2.from_angle(randf() * TAU) * 160)
		"ring": for i in 14: W.foe_shot(self, i * TAU / 14 + pattern * 0.2)
		"call": for i in 3: W.spawn(["bat", "goblin", "skeleton"][i], W.free_spot(position + Vector2.from_angle(i * 2.1) * 170))
		_:
			if k.r > 0: Audio.play("boom", 0.9); W.shake(8); W.dust(position, k.r)
			var target: Node2D = W.bait(self); var ok: bool = gap(target.position, k.pos) < k.r + target.radius if k.r > 0 else gap(target.position, position) < T.reach + target.radius + 14
			if ok and not (blind and randf() < 0.6): target.take(T.dmg * power, self)

func _boss(target: Node2D, far: float) -> void:
	pattern += 1; var rage := hp < maxhp * 0.5
	if far < T.reach and pattern % 4 != 0: _begin("slam", position, T.slam, 0.6 if rage else 0.75)
	elif pattern % 5 == 4: Audio.play("roar"); _begin("call", position, 0, 0.9)
	elif pattern % 2 == 0: _begin("ring", position, 0, 0.7)
	elif far > 200: _begin("rush", target.position, 0, 0.6)
	else: _begin("cast", target.position, 0, 0.5)
	if rage: cool *= 0.6

func _look(v: Vector2) -> void: look = v.angle()

func _draw() -> void:
	if tele and not dead: # the ground shows where and when a heavy blow lands
		var u: float = tele.t / tele.max
		if tele.r > 0: draw_circle(Vector2.ZERO, tele.r, Color(0.9, 0.15, 0.1, 0.16)); draw_circle(Vector2.ZERO, tele.r * u, Color(0.95, 0.2, 0.1, 0.2)); draw_arc(Vector2.ZERO, tele.r, 0, TAU, 48, Color(1, 0.35, 0.2, 0.7), 3)
		elif tele.what == "rush": var v: Vector2 = (tele.pos - position).normalized() * 300 * u; draw_line(Vector2.ZERO, v, Color(1, 0.3, 0.2, 0.35), radius)
	if not dead and hp < maxhp and not boss():
		var y: float = -T.r * 1.7 - 18; draw_rect(Rect2(-22, y, 44, 6), Color("07060d")); draw_rect(Rect2(-20, y + 2, 40 * hp / maxhp, 2), Color("dd4138"))
		var x := -20
		for n in st: draw_rect(Rect2(x, y - 6, 4, 4), Color(Data.crests[st[n].el].colors[3])); x += 6

func die() -> void:
	dead = true; tele = {}; show_anim("death"); collision_layer = 0; collision_mask = 0; Audio.play("death", 0.7 if T.r > 30 else 1.1); queue_redraw()
