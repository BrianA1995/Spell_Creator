extends "res://game/unit.gd"
## The player: moving, aiming, the weapon, the dodge roll, health and everything that protects it.
const Doll := preload("res://game/top_doll.gd")
## how each weapon plays. dmg, cd (seconds between blows), wind (when it lands) and its shape
const ARMS := {
	"sword": {"dmg": 15, "cd": 0.42, "wind": 0.12, "r": 104, "arc": 150, "sfx": "slash"}, "flame_blade": {"dmg": 14, "cd": 0.46, "wind": 0.12, "r": 108, "arc": 155, "sfx": "slash", "bleed": 3},
	"dagger": {"dmg": 9, "cd": 0.25, "wind": 0.05, "len": 92, "w": 44, "sfx": "stab", "crit": 0.15}, "spear": {"dmg": 16, "cd": 0.48, "wind": 0.14, "len": 146, "w": 40, "sfx": "stab"},
	"axe": {"dmg": 24, "cd": 0.66, "wind": 0.24, "r": 112, "arc": 170, "sfx": "chop", "knock": 90}, "hammer": {"dmg": 28, "cd": 0.8, "wind": 0.27, "slam": 62, "at": 80, "sfx": "chop", "knock": 200, "stun": 0.25},
	"scythe": {"dmg": 19, "cd": 0.62, "wind": 0.17, "r": 130, "arc": 250, "sfx": "reap", "leech": 0.06},
	"oak_staff": {"dmg": 12, "cd": 0.46, "wind": 0.14, "size": 16, "sfx": "bolt", "mana": 2}, "crystal_staff": {"dmg": 13, "cd": 0.5, "wind": 0.14, "size": 15, "pierce": 1, "sfx": "bolt", "slow": 1.0}, "wand": {"dmg": 9, "cd": 0.3, "wind": 0.06, "size": 14, "home": 2.2, "sfx": "bolt"},
	"bow": {"dmg": 18, "cd": 0.56, "wind": 0.2, "size": 12, "sfx": "bow", "crit": 0.12}, "crossbow": {"dmg": 30, "cd": 0.95, "wind": 0.14, "size": 12, "pierce": 2, "sfx": "crossbow", "knock": 130},
	"gauntlets": {"dmg": 10, "cd": 0.24, "wind": 0.06, "len": 86, "w": 56, "sfx": "punch", "stun": 0.08}, "claws": {"dmg": 11, "cd": 0.3, "wind": 0.11, "r": 98, "arc": 110, "sfx": "slash", "bleed": 3},
}
## what worn pieces add: small, so looks stay a free choice
const GEAR := {
	"top_plate": {"armour": 0.06, "speed": -0.03}, "top_vest": {"speed": 0.03}, "top_tunic": {"maxmana": 10}, "top_blouse": {"maxmana": 10}, "bottom_trousers": {"maxhp": 8}, "bottom_warskirt": {"power": 0.03},
	"boots": {"speed": 0.02}, "boots_plate": {"armour": 0.03}, "head_band": {"power": 0.02}, "head_hood": {"crit": 0.03}, "head_helm": {"armour": 0.03}, "hands_leather": {"attack": 0.05}, "hands_plate": {"armour": 0.02},
}
var doll := Doll.new()
var mana := 100.0
var maxmana := 100.0
var kit: Array = [] # the ten abilities
var cds: Array = []
var stat := {} # every passive and worn piece added up
var auras: Array = []
var guards: Array = [] # shields and other protections: { go, shield, max, t, spr }
var buffs := {} # name -> [seconds, amount]
var aim := 0.0
var aim_at := Vector2.ZERO
var gold := 0
var kills := 0
var atk_cd := 0.0
var roll_cd := 0.0
var roll_t := 0.0
var roll_v := Vector2.ZERO
var safe := 0.0 # nothing can touch you
var gone := 0.0 # nobody can see you
var move := Vector2.ZERO
var wounds: Array = [] # [time, damage] of the last seconds, for the retribution ultimate
var clock := 0.0
var used_wind := false
var last_dir := Vector2.RIGHT
var held := 0.0 # cannot act (after some ultimates)
var step_t := 0.0
var dash := {} # a skill moving you: { v, t }
var target: Node2D # the enemy under (or near) your aim
var want := -1 # a skill pressed a moment too early: cast as soon as it can be
var want_t := 0.0
var holding := -1 # a placed skill whose button is down: its area shows, letting go casts it
var busy := 0.0 # the short moment a cast owns the hands

func setup(pos: Vector2) -> void:
	position = pos; shape(19, 2, 1 | 8); shadow("medium"); add_child(doll); doll.dress(Save.p)
	kit = Data.abilities(Save.p); for i in 10: cds.append(0.0)
	for s in kit:
		if s.type == "passive": _sum(s.go)
		if s.type == "aura": auras.append(s)
	for g in Save.p.gear.values(): _sum(GEAR.get(g, {}))
	maxhp = 120.0 + stat.get("maxhp", 0); hp = maxhp; maxmana = 100.0 + stat.get("maxmana", 0); mana = maxmana
	for a in auras: # drawn very faintly, on the ground, under everyone
		var f: Sprite2D = FX.make("spell_" + a.id, {"mode": "loop", "fps": 7}); f.z_index = -2; f.modulate.a = Save.p.set.auras * 0.5; f.set_meta("aura", 1); add_child(f); move_child(f, 0)

func _sum(d: Dictionary) -> void:
	for k in d: stat[k] = stat.get(k, 0.0) + d[k]

func buff(k: String, secs: float, v := 1.0) -> void: buffs[k] = [maxf(secs, buffs[k][0] if buffs.has(k) else 0.0), maxf(v, buffs[k][1] if buffs.has(k) else 0.0)]
func b(k: String) -> float: return buffs[k][1] if buffs.has(k) else 0.0
func g_sum(k: String) -> float:
	var n := 0.0
	for g in guards: n += g.go.get(k, 0.0)
	return n
func shield() -> float:
	var n := 0.0
	for g in guards: n += g.shield
	return n
func grace() -> int:
	var n := 0
	for s in st.values(): n += s.n
	return n
func guard(go: Dictionary, amount_: float, secs: float, spr: Sprite2D = null) -> void: guards.append({"go": go, "shield": amount_ * (1 + stat.get("shieldpower", 0)), "max": amount_, "t": secs, "spr": spr, "had": amount_ > 0})
func hidden_from(f: Node2D) -> bool: return gone > 0 or g_sum("unseen") > 0 or f.has("blind") and gap(f.position, position) > 150
func heal(n: float, show := true) -> void: var was := hp; hp = minf(maxhp, hp + n); if show and hp - was >= 1: Data.world.say(position, "+%d" % roundi(hp - was), Color("8be06a"))
func give_mana(n: float) -> void: mana = minf(maxmana, mana + n)

func _physics_process(d: float) -> void:
	if dead: return
	clock += d; tick_timers(d); _tick(d)
	aim_now(); _presses(d)
	if held > 0: held -= d; doll.move_anim = "idle"; slide(Vector2.ZERO, d); return
	move = Binds.move_vec()
	if dash:
		dash.t -= d; velocity = dash.v; move_and_slide()
		if dash.t <= 0: dash = {}
		return
	if roll_t > 0: roll_t -= d; velocity = roll_v * (0.55 + roll_t * 1.6); move_and_slide(); return
	if Input.is_action_just_pressed("roll") and roll_cd <= 0: holding = -1; _roll(); return
	if move.length() > 0.1: last_dir = move.normalized(); doll.heading = move.angle(); step_t -= d; if step_t <= 0: step_t = 0.36; Audio.play("step")
	doll.move_anim = "walk" if move.length() > 0.1 else "idle"; slide(move * speed(), d); doll.face(aim)
	if want >= 0 and busy <= 0:
		if Data.world.spells.can(want) == "cooldown" and cds[want] < want_t: pass # nearly ready: wait for it
		else: Data.world.spells.cast(want); want = -1
	if Input.is_action_pressed("attack") and atk_cd <= 0 and busy <= 0 and want < 0: _attack()

## skill buttons are read every frame, also in the middle of a roll or a dash, so no press is ever lost
func _presses(d: float) -> void:
	busy -= d; want_t -= d; if want_t <= 0: want = -1
	var i := 9 if Input.is_action_just_pressed("ultimate") else Binds.skill_pressed(); var S: Node = Data.world.spells
	if holding >= 0 and not Binds.skill_held(holding): want = holding; want_t = 0.45; holding = -1
	if i < 0: return
	holding = -1
	if Save.p.set.hold and S.placed(kit[i]) and (S.can(i) == "" or (S.can(i) == "cooldown" and cds[i] < 0.45)): holding = i
	else: want = i; want_t = 0.45

func _tick(d: float) -> void:
	safe = maxf(0, safe - d); gone = maxf(0, gone - d); atk_cd -= d * (1 + stat.get("attack", 0) + b("fury")); roll_cd -= d * (1 + stat.get("rollcd", 0))
	var fast: float = (1.0 / maxf(0.3, 1.0 - stat.get("cdr", 0) - g_sum("cdr"))) * (3.0 if b("triple") > 0 else 1.0)
	for i in 10:
		if cds[i] > 0: cds[i] -= d * fast; if cds[i] <= 0 and i == 9: Audio.play("ready")
	give_mana(8.0 * (1 + stat.get("manaregen", 0)) * d); if hp < maxhp: hp = minf(maxhp, hp + (stat.get("regen", 0) + b("mend")) * d)
	for k in buffs.keys(): buffs[k][0] -= d; if buffs[k][0] <= 0: buffs.erase(k)
	for n in st.keys():
		st[n].t -= d
		if st[n].get("heals", false): heal(st[n].n * 0.6 * d, false)
		if st[n].t <= 0: st.erase(n)
	for g in guards.duplicate():
		g.t -= d
		if g.go.has("still") and move.length() < 0.1: g.shield = minf(g.max, g.shield + 6 * d)
		if g.go.has("volley"): g.v = g.get("v", 0.5) - d; if g.v <= 0: g.v = 1.0; Data.world.spells.volley()
		if g.t <= 0: _drop(g, false)
	doll.modulate.a = 0.4 if gone > 0 or g_sum("unseen") > 0 else 0.75 if safe > 0 and roll_t <= 0 else 1.0
	while wounds.size() and wounds[0][0] < clock - 6: wounds.pop_front()
	Data.world.aura_tick(d)

func speed() -> float:
	var v: float = 1 + stat.get("speed", 0) + b("haste") + b("killhaste") + g_sum("hastes") - g_sum("heavy") + Data.world.aura_self("speed")
	if grace() >= 5 and b("vanguard") > 0: v += 0.3
	if has("slow") and g_sum("glide") == 0: v *= 0.6
	return 235.0 * maxf(0.3, v)

func aim_now() -> void:
	var c := position; target = null
	if Binds.pad:
		var v := Binds.aim_vec()
		if v.length() > 0.1: # the stick points; an enemy close to that line is taken as the target
				aim = v.angle(); aim_at = position + v.limit_length(1) * (420 if holding >= 0 else 260); var f: Node2D = Data.world.along(c, aim, 0.3, 520); if f: at_foe(f)
		else: # no stick: help by looking at the nearest enemy
			var f: Node2D = Data.world.nearest(position, 430)
			if f: at_foe(f)
			else: aim = last_dir.angle(); aim_at = position + last_dir * 200
	else:
		var m: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * Binds.mouse - Data.world.cam.offset # (the shaking screen must not shake your aim)
		var f: Node2D = Data.world.pointed(m); if f: at_foe(f); return
		aim = (m - c).angle(); aim_at = m; target = Data.world.along(c, aim, 0.13, 560) if m.distance_to(c) > 60 else null
func at_foe(f: Node2D) -> void: target = f; aim_at = f.position; aim = (f.position - position).angle()
## where to send something that takes `wait` seconds to leave and flies at `spd` (0: arrives at once), to meet a moving target
func lead(wait: float, spd := 0.0) -> float:
	if not is_instance_valid(target) or target.dead: return aim
	var p := position + (target.position - position); var v: Vector2 = target.velocity.limit_length(220)
	for k in 3: p = target.position + v * (wait + (position.distance_to(p) / spd if spd > 0 else 0.0))
	return (p - position).angle()

func _roll() -> void:
	var dir := move.normalized() if move.length() > 0.1 else Vector2.from_angle(aim)
	roll_v = dir * 520; roll_t = 0.42; roll_cd = 0.95; safe = maxf(safe, 0.36); buff("rolled", 2.0); doll.face(dir.angle()); doll.heading = dir.angle(); doll.play("roll"); Audio.play("roll"); Data.world.dust(position, 24); strip_slows()
func strip_slows() -> void: timers.erase("slow"); timers.erase("root")

func _attack() -> void:
	var A: Dictionary = ARMS[Save.p.weapon]; var arm: Dictionary = Data.hero.arms[Save.p.weapon]; var W: Node2D = Data.world
	atk_cd = A.cd; gone = 0; var a := aim; doll.strike(maxf(1.0, doll.length(arm.move) / A.cd)); Audio.play(A.sfx); if target: a = lead(A.wind); doll.face(a)
	W.later(A.wind, func():
		if dead: return
		var c := position; var sheet := "trail_" + str(Save.p.weapon); var go := {"knock": A.get("knock", 30)}
		for k in ["stun", "slow", "leech", "bleed", "crit"]: if A.has(k): go[k] = A[k]
		var land := func(f, _x = null): W.spells.hit(f, A.dmg, {}, go, position); give_mana(A.get("mana", 3))
		if arm.shot:
			a = lead(0.0, arm.spd * (1 + stat.get("shotspeed", 0)))
			W.shoot(sheet, [0, 3], [4, 7], position + Vector2.from_angle(a) * 34, a, {"spd": arm.spd * (1 + stat.get("shotspeed", 0)), "size": A.size, "pierce": A.get("pierce", 0), "home": A.get("home", 0), "life": 1.3}, land); return
		W.spells.put(sheet, c, a, {"fps": 6.0 / maxf(0.22, A.cd * 0.75)})
		var got: Array
		if A.has("slam"): got = W.foes_in(position + Vector2.from_angle(a) * A.at, A.slam); W.shake(4)
		elif A.has("len"): got = W.foes_line(position, a, A.len, A.w)
		else: got = W.foes_arc(position, a, A.r, A.arc)
		for f in got: land.call(f))

## a projectile about to hit: true if it was turned away
func parry(s: Node2D) -> bool:
	if safe > 0: return true
	if g_sum("deflect") > 0 or b("block") > 0: s.finish(); Audio.play("shield", 1.4); return true
	if g_sum("reflect") > 0:
		s.o.erase("foe"); s.v = -s.v; s.seen = {}; s.t = 0; s._turn(); Audio.play("shield", 1.6)
		s.land = func(f, _x): Data.world.spells.hit(f, 24, {}, {}, position)
		return true
	return false

func take(n: float, from: Node2D = null) -> void:
	var W: Node2D = Data.world
	if dead or safe > 0 or W.over: return
	if from and (randf() < W.aura_foe(from, "haze")): W.say(position, "miss", Color("aab2c8")); return
	if randf() < stat.get("evade", 0): W.say(position, "evade", Color("aab2c8")); return
	if b("block") > 0 and from and absf(angle_difference(aim, (from.position - position).angle())) < 1.3: Audio.play("shield"); return
	var weak := 0.0
	if from:
		weak = W.aura_foe(from, "weak")
		for s in from.st.values(): if s.kind == "wither": weak += 0.04 * s.n
	n *= [0.7, 1.0, 1.35][int(Save.p.set.difficulty)] * maxf(0.3, 1 - weak)
	n *= 1.0 - minf(0.75, stat.get("armour", 0) + g_sum("armour") + 0.03 * grace() + W.aura_self("armour")); var got := n
	for g in guards.duplicate():
		if g.go.get("full", 0) and not g.get("spent", false): g.spent = true; n = 0
		if g.go.has("cdhitten"): for i in 9: cds[i] -= 1.0
		if from and g.go.has("thorns") and gap(from.position, position) < 130: W.spells.sting(from, g.go.thorns, "")
		var soak := minf(g.shield, n); g.shield -= soak; n -= soak
		if g.had and g.shield <= 0: _drop(g, true)
	if from: var sp: float = W.aura_foe(from, "spite"); if sp > 0: W.spells.sting(from, sp, "")
	wounds.append([clock, got])
	if n < 0.5: Audio.play("shield"); W.say(position, "blocked", Color("a8b7ca")); return
	hp -= n; W.say(position, str(roundi(n)), Color("ff6a5a")); Audio.play("hurt"); W.shake(5 + n * 0.12); Binds.rumble(0.3, 0.5, 0.15); safe = maxf(safe, 0.12)
	doll.flash(Color(1, 0.3, 0.25, 0.7)); W.later(0.1, func(): doll.flash(Color(1, 1, 1, 0)))
	if not doll.once: doll.play("hurt")
	if hp < maxhp * 0.3:
		for g in guards: if g.go.has("lowheal"): heal(g.go.lowheal); g.t = 0; break
	if hp <= 0:
		if b("undying") > 0: hp = 1
		elif stat.get("secondwind", 0) > 0 and not used_wind: used_wind = true; hp = 1; safe = 1.0; W.say(position, "second wind", Color("fff2b4"))
		else: hp = 0; dead = true; doll.play("death"); W.lose()

func _drop(g: Dictionary, broke: bool) -> void:
	guards.erase(g); if g.spr and is_instance_valid(g.spr): g.spr.dur = minf(g.spr.dur, g.spr.t + 0.3)
	if g.go.has("breakknock"): Data.world.dust(position, 120); for f in Data.world.foes_in(position, 150): f.push += (f.position - position).normalized() * g.go.breakknock * 3
	if broke: Audio.play("shield", 0.6)
