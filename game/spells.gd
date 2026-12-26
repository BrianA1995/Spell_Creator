extends Node
## Carries out the spellbook. A skill is its delivery (d: how it reaches the enemy) and its effects (go: numbers and
## rules). Both come from pixel-yak's generator, so a new crest's skills work here without new code.
const FX := preload("res://game/fx.gd")
const Unit := preload("res://game/unit.gd")
const Area := preload("res://game/area.gd")
const Pet := preload("res://game/pet.gd")
var W: Node2D
var H: Node2D
var last_cast := {} # skill id -> when, for Velocity's free second use
var combo := 0
var landed := {} # skill id -> hits, for the automated check

func put(sheet: String, pos: Vector2, rot := 0.0, o := {}) -> Sprite2D:
	var f: Sprite2D = FX.make(sheet, o); f.position = pos
	if rot != 0.0 or o.has("turned"): f.rotation = rot
	W.top.add_child(f); return f
func size() -> float: return 1.0 + H.stat.get("area", 0.0)

# ------------------------------------------------------------------ casting
func can(i: int) -> String:
	var s: Dictionary = H.kit[i]
	if Data.quiet(s): return "always on"
	if H.cds[i] > 0 and not _again(s): return "cooldown"
	if H.mana < cost(s): return "mana"
	return ""
func _again(s: Dictionary) -> bool: return s.rule == "haste+haste" and H.clock - last_cast.get(s.id, -9.0) < 2.0
func cost(s: Dictionary) -> float: return 0.0 if H.b("free") > 0 or _again(s) else float(s.cost)

func cast(i: int) -> void:
	var s: Dictionary = H.kit[i]; var no := can(i)
	if no != "":
		if no != "always on": Audio.play("deny"); W.hud.shake_slot(i)
		return
	if s.d == "strike" and _marks(s.go).is_empty(): # nobody there: say so, and keep the mana
		Audio.play("deny"); W.hud.shake_slot(i); W.say(H.position, "out of reach", Color("aab2c8")); return
	var again := _again(s); var free: bool = randf() < H.stat.get("freecast", 0)
	if not free: H.mana -= cost(s)
	H.cds[i] = 0.0 if again else float(s.cooldown); last_cast[s.id] = -9.0 if again else H.clock
	var fly: float = s.go.get("spd", 0) * (1 + H.stat.get("shotspeed", 0)); H.busy = 0.16
	H.gone = 0.0; var a: float = H.lead(s.go.get("delay", 0.1) if s.d == "line" else 0.06, fly) if s.d in ["line", "proj", "dash"] else H.aim; var rule: String = s.rule if s.rule else ""
	H.doll.face(a); H.doll.play("cast", 1.3); Audio.play("ultimate" if s.type == "ultimate" else "cast_" + str(Data.crests[s.elements[combo % s.elements.size()]].motif)); combo += 1
	var ctx := {"s": s, "go": s.go, "dmg": float(s.damage), "a": a, "i": i, "hits": 0, "refund": false, "sheet": "spell_" + str(s.id), "boost": 1.0}
	if rule == "ruin+ward": ctx.boost += 0.1 * H.strip(s.statuses[1].name)
	if rule == "bind+ward": for f in W.foes: if not f.dead and f.stacks(s.statuses[0].name) > 0: grant(s.statuses[1], 1)
	for x in s.statuses: if x.on == "self": grant(x, x.stacks, rule)
	if s.type == "ultimate": _ult(ctx); return
	call("_" + str(s.d), ctx)

## stacks of a protective effect for the hero
func grant(x: Dictionary, n: int, rule := "") -> void:
	var o: Dictionary = H.st.get(x.name, {"kind": "grace", "n": 0, "t": 0.0, "el": x.el}); var k := 2 if rule == "ward+ward" else 1
	o.n = mini(10, int(o.n + n)); o.t = 8.0 * k; if rule == "ward+growth": o.heals = true
	H.st[x.name] = o; if rule == "haste+ward": H.buff("vanguard", 8)

# ------------------------------------------------------------------ hitting
func pain(c: Dictionary, f: Node2D, from := Vector2.INF, k := 1.0) -> void:
	c.hits += 1; landed[c.s.id] = landed.get(c.s.id, 0) + 1; hit(f, c.dmg * c.boost * k, c.s, c.go, H.position if from == Vector2.INF else from, c)

func hit(f: Node2D, dmg: float, s: Dictionary, go: Dictionary, from: Vector2, c := {}) -> void:
	if f.dead: return
	var mine: bool = s.get("type", "") != "pet" # a companion does not use up what you prepared for your own blow
	var P: Dictionary = H.stat; var full: bool = f.hp >= f.maxhp; var low: bool = f.hp < f.maxhp * 0.5; var rule: String = s.rule if s.get("rule") else ""; var st: Array = s.get("statuses", [])
	var m: float = 1 + P.get("power", 0) + H.g_sum("power") + H.b("power") + H.b("killpower") + W.aura_self("power") + W.aura_hit(f)
	if H.hp < H.maxhp * 0.4: m += P.get("lowpower", 0)
	if full: m += P.get("opener", 0)
	if H.move.length() < 0.1: m += P.get("stillpower", 0)
	if mine and H.b("rolled") > 0 and P.has("rollpower"): m += P.rollpower; H.buffs.erase("rolled")
	var behind := Vector2.from_angle(f.look).dot((from - f.position).normalized()) < -0.25
	if behind: m += P.get("behind", 0) + go.get("behindhit", 0)
	if low: m += go.get("exec", 0)
	if go.has("far"): m += go.far * clampf(Unit.gap(f.position, from) / 420.0, 0, 1)
	if go.has("centre") and Unit.gap(f.position, from) < go.r * 0.4: m += go.centre
	if go.has("ramp"): m += go.ramp * maxi(0, c.get("hits", 1) - 1)
	if mine and H.b("nextpower") > 0: m += H.b("nextpower"); H.buffs.erase("nextpower")
	if go.has("judge"): dmg += f.hp * (0.02 if f.boss() else 0.08)
	# what two natures do together, before the blow
	var A: String = st[0].name if st.size() > 1 else ""; var B: String = st[1].name if st.size() > 1 else ""; var two: bool = A != "" and f.stacks(A) > 0 and f.stacks(B) > 0; var sure := false
	match rule:
		"ruin+bind": var n: int = f.strip(B); if n > 0: dmg += n * 6; W.dust(f.position, 40)
		"ruin+haste": for i in 9: H.cds[i] -= 0.15 * f.stacks(A)
		"bind+haste": if f.stacks(A) > 0: sure = true; if not c.get("refund", true): c.refund = true; H.give_mana(s.cost * 0.5)
		"bind+blight": if two: f.give("silence", 2)
		"bind+growth": if f.stacks(A) > 0: f.give("root", 1)
		"haste+blight": if f.stacks(B) > 0: H.gone = maxf(H.gone, 0.8)
		"blight+ward": var n: int = f.strip(A); if n > 0: grant(st[1], n)
		"ruin+ruin": if two: m += 1.0
		"bind+bind": if two: f.give("stop", 1.0 if not f.boss() else 0.3)
		"blight+blight": if two and not f.boss(): f.maxhp = maxf(10, f.maxhp * (1 - 0.02 * (f.stacks(A) + f.stacks(B)))); f.hp = minf(f.hp, f.maxhp)
		"haste+growth": if not c.get("echo", false): W.later(0.35, func(): if is_instance_valid(f) and not f.dead: hit(f, dmg * 0.5, s, {}, from, {"echo": true}); var w := randf() * TAU; put("trail_scythe", f.position - Vector2.from_angle(w) * 60, w, {"modulate": Color(1, 1, 1, 0.5)}))
		"growth+growth": if W.pets.size() < 6: spirit(f.position, 6)
	var crit: float = P.get("crit", 0) + go.get("crit", 0) + (W.aura_foe(f, "nearcrit")); var big := sure or randf() < crit
	if mine and H.b("nextcrit") > 0: big = true; H.buffs.erase("nextcrit")
	if big: m *= 2.0 + P.get("critpower", 0)
	for x in f.st.values(): if x.kind == "wither": m += 0.04 * x.n
	if f.has("vuln"): m += 0.25
	var n := maxf(1, dmg * m); hurt(f, n, big)
	Audio.play("crit" if big else "hit"); if big: W.shake(3)
	# crest effects
	if rule == "blight+growth": st[0].first = true
	for x in st: if x.on == "foe": afflict(f, x, int(x.stacks) + (1 if randf() < P.get("extrastack", 0) else 0), rule)
	if H.b("addstatus") > 0 and not s.get("type", "") == "ultimate": for x in H.kit[9].statuses: if x.on == "foe": afflict(f, x, 1, "")
	if rule == "haste+ward": grant(st[1], 1, rule)
	# what the skill itself does
	var hard: float = 0.35 if f.boss() else 1.0
	for k in ["stun", "slow", "root", "blind", "vuln", "silence", "fear", "bleed"]:
		if go.has(k): f.give(k, (go[k] if go[k] >= 0.25 or k != "slow" else 1.0) * (hard if k in ["stun", "root", "fear"] else 1.0), 0.35 if k == "slow" else 0.0)
	if go.has("daze"): f.give("stun", 0.3 * hard)
	if go.has("luck"): f.give(["slow", "stun", "blind", "bleed"][randi() % 4], 1.5 * hard, 0.35)
	var away: Vector2 = (f.position - from).normalized() if f.position != from else Vector2.from_angle(randf() * TAU); var heavy: float = f.T.get("heavy", 1.0)
	if go.has("knock") or go.has("push"): f.push += away * (go.get("knock", 0) * 3.2 + go.get("push", 0) * 2.0) * heavy * (1 + P.get("force", 0))
	if go.has("pull"): f.push -= away * go.pull * 4.0 * heavy
	if go.has("leech") or P.has("leech"): H.heal(n * (go.get("leech", 0) + P.get("leech", 0)), n > 12)
	if go.has("healhit"): H.heal(go.healhit)
	if go.has("manahit") or go.has("steal"): H.give_mana(go.get("manahit", 0) + go.get("steal", 0))
	if go.has("drain") and c.get("hits", 1) == 1: H.give_mana(5)
	if go.has("shieldhit") or go.has("armourhit"): H.guard({}, go.get("shieldhit", 0) + go.get("armourhit", 0), 6)
	if go.has("hastehit"): H.buff("haste", go.hastehit, 0.25)
	if go.has("cdhit") and c.has("i"): H.cds[c.i] -= go.cdhit
	if f.hp <= 0:
		if go.has("reset") and c.has("i"): H.cds[c.i] = 0
		if go.has("killheal"): H.heal(go.killheal)
		kill(f, rule, A)

func afflict(f: Node2D, x: Dictionary, n: int, rule: String) -> void:
	var o: Dictionary = f.st.get(x.name, {"kind": x.kind, "n": 0, "t": 0.0, "el": x.el}); o.n = mini(8, int(o.n) + n); o.t = 4.0 * (2.0 if rule == "ruin+blight" else 1.0); if rule == "blight+growth" and x.get("first", false): o.jump = true
	if rule == "ruin+growth": o.spread = true
	f.st[x.name] = o
	if x.kind == "shock" and o.n >= 5: # discharge
		f.st.erase(x.name); put("trail_gauntlets", f.position + Vector2(-56, 0)); Audio.play("cast_spark", 1.3)
		for g in W.foes_in(f.position, 110): sting(g, 18, x.name)
	if x.kind == "root" and o.n >= 5: f.st.erase(x.name); f.give("root", 1.5)

func jump(f: Node2D, n: String) -> void:
	var g: Node2D = W.nearest(f.position, 260, {f: 1}); if g: g.st[n] = {"kind": f.st[n].kind, "n": f.st[n].n, "t": 4.0, "el": f.st[n].el}
## small damage over time: no effects of its own
func sting(f: Node2D, n: float, _why: String) -> void:
	if f.dead: return
	hurt(f, n * (1.25 if f.has("vuln") else 1.0), false, true); if f.hp <= 0: kill(f, "", "")
func hurt(f: Node2D, n: float, big := false, small := false) -> void:
	n *= 1.0 + W.aura_foe(f, "expose"); f.hp -= n
	if not small: f.hurt_t = 0.12
	var cull: float = W.aura_foe(f, "cull"); if cull > 0 and not f.boss() and f.hp < f.maxhp * cull: f.hp = 0
	if Save.p.set.numbers: W.say(f.position + Vector2(randf_range(-14, 14), 0), str(roundi(n)), Color("ffe953") if big else Color("c9a67a") if small else Color.WHITE, big)
func kill(f: Node2D, rule: String, a: String) -> void:
	if f.dead: return
	if (rule == "ruin+growth" and f.stacks(a) > 0) or f.st.values().any(func(x): return x.get("spread", false)):
		for g in W.foes_in(f.position, 170): if g != f: for n in f.st: g.st[n] = {"kind": f.st[n].kind, "n": f.st[n].n, "t": 4.0, "el": f.st[n].el}
	var P: Dictionary = H.stat; if P.has("killpower"): H.buff("killpower", 4, P.killpower)
	if P.has("killhaste"): H.buff("killhaste", 2, P.killhaste)
	var nk: float = W.aura_foe(f, "nearkillheal"); if nk > 0: H.heal(nk)
	f.die(); W.fell(f)

# ------------------------------------------------------------------ the nine ways a skill reaches its target
func times(c: Dictionary, first: float, gapt: float, fn: Callable) -> void:
	for k in int(c.go.get("hits", 1)): W.later(first + k * gapt, fn)

## the picture and the blow meet: how fast to play a sheet so it connects after `wait` seconds, and when it then really does
func beat(c: Dictionary, wait: float) -> Array:
	var k := float(c.s.get("peak", 3)) + 0.3; var fps := clampf(k / maxf(wait, 0.05), 15.0, 30.0); return [fps, maxf(wait, k / fps)]

func _arc(c: Dictionary) -> void:
	var go: Dictionary = c.go; var from: Vector2 = H.position; var stays: bool = go.has("backstep"); var tm := beat(c, 0.14); var spr := put(c.sheet, from, c.a, {"turned": 1, "scale": Vector2.ONE * size(), "fps": tm[0] if not go.has("hits") else 22.0}); if not stays: spr.follow = H # the blow moves with you
	W.shake(3)
	if go.has("block"): H.buff("block", go.block)
	if go.has("backstep"): H.dash = {"v": Vector2.from_angle(c.a + PI) * go.backstep / 0.2, "t": 0.2}; H.safe = maxf(H.safe, 0.3)
	times(c, tm[1] if not go.has("hits") else 0.14, 0.14, func(): for f in W.foes_arc(from if stays else H.position, c.a, go.r * size(), go.arc): pain(c, f))

func _line(c: Dictionary) -> void:
	var go: Dictionary = c.go; var from: Vector2 = H.position; var L: float = go.len * size(); var many := int(go.get("hits", 1)); var tm := beat(c, go.get("delay", 0.1)); var first: float = tm[1] if many == 1 else go.get("delay", 0.1)
	put(c.sheet, from, c.a, {"turned": 1, "scale": Vector2.ONE * size(), "fps": tm[0] if many == 1 else 12.0 / (first + many * 0.11 + 0.08)})
	if go.has("rays"): W.later(first, func(): for k in int(go.rays): for f in W.foes_line(from, c.a + deg_to_rad((k / (go.rays - 1.0) - 0.5) * go.fan), L, go.w): pain(c, f)); return
	var k := [0]
	times(c, first, 0.11, func():
		var got: Array = W.foes_line(from, c.a, L, go.w)
		if go.has("walk"): var p: Vector2 = from + Vector2.from_angle(c.a) * L * (k[0] + 0.5) / go.hits; got = W.foes_in(p, 70); W.dust(p, 40)
		if go.has("first") and got.size(): got.sort_custom(func(a, b): return Unit.gap(a.position, from) < Unit.gap(b.position, from)); got = [got[0]]
		k[0] += 1; for f in got: pain(c, f, from))
	if go.has("split"): W.later(first + 0.2, func(): var e := from + Vector2.from_angle(c.a) * L; W.dust(e, 70); Audio.play("boom"); for f in W.foes_in(e, 80): pain(c, f, e, go.split))

func _dash(c: Dictionary) -> void:
	var go: Dictionary = c.go; var dir := Vector2.from_angle(c.a); var from: Vector2 = H.position; var L: float = go.dist
	if go.has("behindfoe"): var f: Node2D = W.nearest(H.aim_at, 260); if f: dir = (f.position - from).normalized(); L = minf(L + 80, from.distance_to(f.position) + 54); c.a = dir.angle()
	if go.has("stop"): var got: Array = W.foes_line(from, c.a, L, 54); if got.size(): L = minf(L, maxf(20, got.map(func(f): return from.distance_to(f.position)).min() - 30))
	put(c.sheet, from, c.a, {"turned": 1, "fps": 22}); H.dash = {"v": dir * L / 0.2, "t": 0.2}; H.safe = maxf(H.safe, maxf(0.25, go.get("untouch", 0)))
	if go.has("nextcrit"): W.later(0.3, func(): H.buff("nextcrit", 5))
	W.later(0.12, func():
		var got: Array = W.foes_line(from, c.a, L + 34, 74); if go.has("stop"): got = got.slice(0, 1)
		for f in got: pain(c, f, from))
	if go.has("trail"): for k in 5: W.later(k * 0.04, func(): _fire(c, from + dir * L * (k + 0.5) / 5, 34, go.trail, 3))

## burning ground a skill leaves behind
func _fire(c: Dictionary, pos: Vector2, r: float, dur: float, dmg: float) -> void:
	var z: Node2D = _area(pos, r, dur, 0.5); z.each = func(q): for f in W.foes_in(q.position, r): sting(f, dmg, "ground")
	z.draw.connect(func(): z.draw_circle(Vector2.ZERO, r, Color(Data.crests[c.s.elements[0]].colors[2], 0.22)))

func _proj(c: Dictionary) -> void:
	var go: Dictionary = c.go; var n := int(go.get("n", 1)); var spd: float = go.spd * (1 + H.stat.get("shotspeed", 0))
	for k in n:
		W.later(0.06 + k * go.get("late", 0.0), func():
			var a: float = c.a + deg_to_rad(go.get("spread", 0) * (k / maxf(1, n - 1) - 0.5)) if n > 1 else c.a
			var o := {"spd": spd, "size": go.size * size(), "life": go.get("life", 1.1), "pierce": go.get("pierce", 0)}
			for q in ["home", "back", "bounce", "weave", "stick"]: if go.has(q): o[q] = go[q]
			if go.has("back"): o.life = 2.4
			if go.has("home"): o.life = go.get("life", 1.8)
			if go.has("helix"): o.helix = 1.0 if k % 2 else -1.0
			if go.has("boom"): o.on_end = func(p): Audio.play("boom", 1.3); W.dust(p, go.boom); W.shake(4); for f in W.foes_in(p, go.boom * size()): pain(c, f, p)
			if go.has("shards"): o.on_end = func(p): for j in int(go.shards): W.shoot(c.sheet, [0, 5], [6, 11], p, j * TAU / go.shards + 0.3, {"spd": 420, "size": 12, "life": 0.4, "scale": 0.5}, func(f, _x): pain(c, f, p))
			W.shoot(c.sheet, [0, 5], [6, 11], H.position + Vector2.from_angle(a) * 30, a, o, func(f, x): if not go.has("boom"): pain(c, f, x.position - x.v * 0.05)))

## the skills you put somewhere: their area shows while the button is held
func placed(s: Dictionary) -> bool: return s.d in ["burst", "zone"] and s.go.get("at", "") == "aim"
## where a placed skill lands: on the cursor, or where the enemy under it will be `wait` seconds from now
func spot(go: Dictionary, wait := 0.0) -> Vector2:
	if go.get("at", "self") != "aim": return H.position
	var p: Vector2 = H.aim_at; if is_instance_valid(H.target) and p == H.target.position: p += H.target.velocity.limit_length(220) * wait
	return W.free_spot(H.position + (p - H.position).limit_length(go.get("reach", 300)))
## who a strike falls on: the one you point at first, then whoever is closest to it
func _marks(go: Dictionary) -> Array: return W.nearest_many(H.target.position if is_instance_valid(H.target) else H.aim_at, go.range, int(go.n), H.position)

func _burst(c: Dictionary) -> void:
	var go: Dictionary = c.go; var wait: float = go.get("delay", 0.2); var tm := beat(c, wait); var many := int(go.get("hits", 1)); if many == 1: wait = tm[1]
	var p := spot(go, wait); var R: float = go.r * size(); var f := put(c.sheet, p, 0, {"scale": Vector2.ONE * size(), "fps": tm[0] if many == 1 else 12.0 / maxf(0.62, wait + many * 0.16 + 0.3)}); if go.has("moving"): f.follow = H
	if go.has("gainshield"): H.guard({}, c.s.shield, 8)
	if go.has("pull") and go.has("delay"): _area(p, R, wait, 0).frame = func(_q, d): for e in W.foes_in(p, R * 1.4): e.position += (p - e.position).normalized() * 230 * d * e.T.get("heavy", 1.0)
	times(c, wait, 0.16, func(): var q: Vector2 = H.position if go.has("moving") else p; Audio.play("boom", 1.2); W.shake(4); for e in W.foes_in(q, R): pain(c, e, q))
	if go.has("burn"): W.later(wait, func(): _fire(c, p, R * 0.7, go.burn, 5))

func _strike(c: Dictionary) -> void:
	for f in _marks(c.go): _blow(c, f, true)
func _blow(c: Dictionary, f: Node2D, more: bool) -> void:
	var go: Dictionary = c.go; put(c.sheet, f.position, 0, {"follow": f})
	if go.has("warp"): W.dust(H.position, 30); H.position = W.free_spot(f.position + (H.position - f.position).normalized() * 58); H.safe = maxf(H.safe, 0.3)
	times(c, 0.26, 0.11, func(): if is_instance_valid(f) and not f.dead: pain(c, f); W.shake(3))
	if go.has("again"): W.later(0.26 + go.again, func(): if is_instance_valid(f) and not f.dead: pain(c, f); W.dust(f.position, 40))
	if go.has("hop") and more: W.later(0.8, func(): if is_instance_valid(f): var g: Node2D = W.nearest(f.position, 300, {f: 1}); if g: _blow(c, g, false))

func _area(pos: Vector2, r: float, dur: float, tick: float) -> Node2D:
	var z: Node2D = Area.new(); z.position = pos; z.r = r; z.dur = dur; z.tick = tick; z.z_index = -1; W.ground.add_child(z); return z

func _zone(c: Dictionary) -> void:
	var go: Dictionary = c.go; var p := spot(go, 0.35); var R: float = go.r * size(); var z := _area(p, R, go.dur, go.get("tick", 0)); var spr := put(c.sheet, p, 0, {"mode": "last", "dur": go.dur, "fps": 10, "scale": Vector2.ONE * size()}); z.spr = spr
	W.top.remove_child(spr); (W.bodies if go.has("wall") or go.has("trap") else W.ground).add_child(spr) # flat magic lies under everyone
	if go.get("at", "") == "follow": z.follow = H; spr.follow = H
	if go.has("wall"): W.walls.append({"position": p, "r": R * 0.6}); z.last = func(_q): W.walls = W.walls.filter(func(w): return w.position != p)
	z.frame = func(q, d):
		var pull: float = go.get("drag", 0); if pull > 0: for f in W.foes_in(q.position, R): f.position += (q.position - f.position).normalized() * pull * d * f.T.get("heavy", 1.0)
		if go.has("wall"): for f in W.foes_in(q.position, R * 0.6): f.push = (f.position - q.position).normalized() * 160
		if go.has("trap") and q.t > 0.4: var got: Array = W.foes_in(q.position, R); if got.size(): Audio.play("chop"); for f in got: pain(c, f, q.position); q.stop()
		if go.has("finale"): for f in W.foes_in(q.position, R): f.give("slow", 0.2, 0.6) # it holds them until it closes
		if go.has("freeze"): for f in W.foes_in(q.position, R): f.give("slow", 0.2, go.freeze)
		if go.has("mend") and Unit.gap(H.position, q.position) < R: H.buff("mend", 0.2, go.mend)
		if go.has("hide") and Unit.gap(H.position, q.position) < R: H.gone = maxf(H.gone, 0.15)
	if go.has("finale"): z.tick = 0; z.last = func(q): Audio.play("boom"); W.shake(7); for f in W.foes_in(q.position, R): pain(c, f, q.position)
	elif not go.has("trap"):
		z.each = func(q):
			var got: Array = W.foes_in(q.position, R)
			if go.has("bolt") or go.has("randomhit"): # one place at a time
				var e: Vector2 = got.pick_random().position if got.size() and randf() < 0.75 else q.position + Vector2.from_angle(randf() * TAU) * randf() * R * 0.8; W.spark(e, go.get("boom", 46), c.s.elements.map(func(q): return Color(Data.crests[q].colors[3]))); if go.has("boom"): Audio.play("boom", 1.5)
				for f in W.foes_in(e, go.get("boom", 46)): pain(c, f, e)
			else: for f in got: pain(c, f, q.position)
	if go.has("grow"): W.on_fell.append(func(f): if is_instance_valid(z) and Unit.gap(f.position, z.position) < z.r: z.r += go.grow; spr.scale *= 1.0 + go.grow / z.r)

func _self(c: Dictionary) -> void:
	var go: Dictionary = c.go; var spr := put(c.sheet, H.position, 0, {"mode": "last", "dur": go.dur, "fps": 10, "follow": H, "thin": 0.32, "modulate": Color(1, 1, 1, 0.9)}); H.guard(go, c.s.shield, go.dur, spr); Audio.play("shield")
	if go.has("heal"): H.buff("mend", go.dur, go.heal / go.dur)
	if go.has("invis"): H.gone = go.dur; H.buff("nextpower", go.dur + 1, go.nextpower); W.dust(H.position, 60)
func volley() -> void: var f: Node2D = W.nearest(H.position, 420); if f: put("trail_dagger", H.position, (f.position - H.position).angle()); sting(f, 10, "")

func _pet(pos: Vector2, spr: Sprite2D, o: Dictionary) -> Node2D: var p: Node2D = Pet.new(); p.setup(pos, spr, o); W.bodies.add_child(p); W.pets.append(p); p.tree_exited.connect(func(): W.pets.erase(p)); return p
func spirit(pos: Vector2, dur: float) -> void: # a small helper that walks up and strikes
	var s: Sprite2D = FX.make("foe_wraith", {"mode": "loop", "fps": 8, "from": Data.art.foe_wraith.anims.walk[0], "to": Data.art.foe_wraith.anims.walk[-1], "modulate": Color(0.7, 1.4, 1.1, 0.6)}); s.scale = Vector2.ONE * 0.6
	_pet(W.free_spot(pos), s, {"dur": dur, "walks": 1, "rate": 0.7, "act": func(p): var f: Node2D = W.nearest(p.position, 70); if f: sting(f, 12, "spirit"); put("trail_claws", p.position, (f.position - p.position).angle())})
func _summon(c: Dictionary) -> void:
	var go: Dictionary = c.go; var n := int(go.get("count", 1))
	var p0: Vector2 = W.free_spot(H.position + (H.aim_at - H.position).limit_length(130)); var spr: Sprite2D = FX.make(c.sheet, {"mode": "last", "dur": go.dur, "fps": 10}); var o := {"dur": go.dur, "rate": go.get("rate", 1.0)}
	if go.has("shot"): o.act = func(p):
		var f: Node2D = W.nearest(p.position, 460)
		if f and go.shot == "bolt": p.spr.rotation = (f.position - p.position).angle() # a ballista turns to what it shoots
		if f: for k in n * (3 if go.has("triple") else 1): var a: float = (f.position - p.position).angle() + (k - (n * (3 if go.has("triple") else 1) - 1) / 2.0) * 0.18; W.shoot("trail_crossbow" if go.shot == "bolt" else "trail_oak_staff" if go.shot == "seed" else "trail_wand", [0, 3], [4, 7], p.position + Vector2.from_angle(a) * 20, a, {"spd": 520, "size": 14, "life": 1.0, "tint": Color(Data.crests[c.s.elements[0]].colors[3])}, func(e, _x): pain(c, e, p.position))
	if go.has("pulse"): o.act = func(p): W.dust(p.position, go.pulse); Audio.play("boom", 1.4); for f in W.foes_in(p.position, go.pulse): pain(c, f, p.position)
	if go.has("taunt"): o.taunt = 1; o.hp = 140; o.last = func(p): W.dust(p.position, go.blast); Audio.play("boom"); W.shake(6); for f in W.foes_in(p.position, go.blast): pain(c, f, p.position)
	_pet(p0, spr, o)

# ------------------------------------------------------------------ companions
## one of a companion's three attacks, from where it floats at the enemy it chose
func friend_cast(s: Dictionary, from: Vector2, f: Node2D) -> void:
	var go: Dictionary = s.go; var sheet := "spell_" + str(s.id); var c := {"s": s, "go": go, "dmg": float(s.damage), "hits": 0, "refund": false, "boost": 1.0}; Audio.play("cast_" + str(Data.crests[s.elements[0]].motif), 1.5)
	match str(s.kind):
		"shot":
			var a: float = (f.position + f.velocity.limit_length(220) * from.distance_to(f.position) / go.spd - from).angle()
			W.shoot(sheet, [0, 5], [6, 11], from + Vector2.from_angle(a) * 14, a, {"spd": go.spd, "size": go.size, "life": 1.1}, func(e, x): pain(c, e, x.position - x.v * 0.05))
		"strike":
			put(sheet, f.position, 0, {"follow": f, "fps": 20}); for x in s.statuses: if x.on == "self": grant(x, 1)
			W.later(0.25, func(): if is_instance_valid(f) and not f.dead: pain(c, f, from))
		"burst":
			var p: Vector2 = f.position + f.velocity.limit_length(220) * 0.2; put(sheet, p, 0, {"scale": Vector2.ONE * size(), "fps": 20})
			W.later(0.22, func(): for e in W.foes_in(p, go.r * size()): pain(c, e, p))

# ------------------------------------------------------------------ ultimates: one of a kind each
func _ult(c: Dictionary) -> void:
	var go: Dictionary = c.go; var s: Dictionary = c.s; var p: Vector2 = H.position; var R: float = go.get("r", 400) * size(); var A: String = s.statuses[0].name; var B: String = s.statuses[1].name; W.shake(10); W.flash(Color(Data.crests[s.elements[0]].colors[3], 0.35)); Binds.rumble(0.6, 0.9, 0.5)
	var last: float = go.get("dur", go.get("buff", 1.6)); var spr := put(c.sheet, p, 0, {"fps": 16.0 / maxf(1.6, minf(last, 3.0))})
	if last > 3.0: spr.mode = "hold"; spr.fps = 10; W.later(1.1, func(): if is_instance_valid(spr): spr.mode = "loop"; spr.from = 5; spr.to = 10; spr.t = 0.0; spr.modulate.a = 0.55); W.later(last, func(): if is_instance_valid(spr): spr.queue_free())
	if go.has("buff") or go.has("dome"): spr.follow = H if go.has("buff") else null
	H.safe = maxf(H.safe, 1.0); var all := func() -> Array: return W.foes_in(p, R)
	var boom := func(k := 1.0, extra := Callable()): Audio.play("boom", 0.8); W.shake(12); W.dust(p, R); for f in all.call(): (extra.call(f) if extra.is_valid() else null); pain(c, f, p, k)
	if go.has("detonate"): W.later(0.7, func(): boom.call(1.0, func(f): var n: int = f.strip(B); if n: sting(f, n * go.detonate, B)))
	elif go.has("free"): H.buff("free", go.buff); H.buff("haste", go.buff, go.hastes); H.buff("addstatus", go.buff); H.buff("fury", go.buff, 0.5)
	elif go.has("collect"): W.later(0.8, func(): boom.call(1.0, func(f): var n: int = f.strip(A) + f.strip(B); sting(f, n * 9.0, A)))
	elif go.has("avenge"):
		for w in H.wounds: c.dmg += w[1] * go.avenge
		W.later(0.75, boom)
	elif go.has("dots"):
		for f in all.call(): f.give("root", 1.5)
		for k in int(go.dur): W.later(0.6 + k, boom)
	elif go.has("bites"):
		for f in all.call(): f.give("root", go.rootall)
		for k in int(go.bites): W.later(0.4 + k * 0.28, func(): for f in all.call(): pain(c, f, p))
	elif go.has("gather"):
		for f in all.call(): f.give("stun", go.stunall * (0.4 if f.boss() else 1.0))
		_area(p, R, 0.9, 0).frame = func(_q, d):
			for f in W.foes_in(p, R):
				if Unit.gap(f.position, p) > 40: f.position = f.position.lerp(p, d * 4.0 * f.T.get("heavy", 1.0))
		W.later(1.0, boom)
	elif go.has("dome"):
		H.guard({}, go.shield, go.dur); W.walls.append({"position": p, "r": R})
		_area(p, R, go.dur, 1.0).frame = func(_q, d):
			for f in W.foes_in(p, R):
				f.position += (f.position - p).normalized() * 420 * d
				for x in s.statuses:
					if x.on == "foe" and f.stacks(x.name) == 0: afflict(f, x, 2, "")
		W.later(go.dur, func(): W.walls = W.walls.filter(func(w): return w.position != p))
	elif go.has("impale"): W.later(0.5, func(): boom.call(); for f in all.call(): f.give("stun", go.dur * (0.3 if f.boss() else 1.0)))
	elif go.has("strikes"): for k in int(go.strikes): W.later(0.2 + k * 0.13, func(): var got: Array = all.call(); if got.size(): var f: Node2D = got[k % got.size()]; put("trail_sword", f.position - Vector2.from_angle(k * 1.9) * 60, k * 1.9); pain(c, f, p))
	elif go.has("dive"): H.held = 0.75; H.safe = 1.2; W.later(0.8, func(): boom.call(); grant(s.statuses[1] if s.statuses[1].on == "self" else s.statuses[0], go.fullgrace))
	elif go.has("herd"): for k in int(go.herd): W.later(0.2 + k * 0.3, func(): for f in all.call(): pain(c, f, p); f.push += Vector2.from_angle(c.a) * 380 * f.T.get("heavy", 1.0))
	elif go.has("siphon"): W.later(0.7, func(): var n := [0]; boom.call(1.0, func(f): n[0] += f.strip(A)); H.heal(n[0] * 5 + 10); grant(s.statuses[1], mini(8, n[0])))
	elif go.has("reap"): W.later(0.7, func(): for f in all.call(): var had: bool = f.stacks(A) > 0; var q: Vector2 = f.position; pain(c, f, p); if had and f.dead: spirit(q, 10))
	elif go.has("guards"): H.buff("mend", go.dur, go.heal / go.dur); grant(s.statuses[0], 5, "ward+growth"); for k in int(go.guards): spirit(p + Vector2.from_angle(k * PI / 2) * 70, 12)
	elif go.has("selfstun"): W.later(0.9, boom); H.safe = 1.2; W.later(1.2, func(): H.held = go.selfstun)
	elif go.has("timestop"):
		for f in all.call(): f.give("stop", go.timestop * (0.5 if f.boss() else 1.0))
	elif go.has("triple"): H.buff("triple", go.buff); H.buff("haste", go.buff, go.hastes)
	elif go.has("unmake"): W.later(0.8, func(): boom.call(); for f in all.call(): if not f.boss() and f.hp < f.maxhp * go.unmake: f.hp = 0; kill(f, "", ""))
	elif go.has("undying"): H.buff("undying", go.buff); H.guard({}, go.shield, go.buff)
	elif go.has("legion"): for k in int(go.legion): spirit(p + Vector2.from_angle(k * TAU / go.legion) * 90, go.dur)
