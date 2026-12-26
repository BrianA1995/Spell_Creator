extends Node2D
## The arena: builds the place, sends the waves, and answers every "who is near" question the skills ask.
const Hero := preload("res://game/hero.gd")
const Foe := preload("res://game/foe.gd")
const Shot := preload("res://game/shot.gd")
const Spells := preload("res://game/spells.gd")
const Hud := preload("res://game/ui/hud.gd")
const FX := preload("res://game/fx.gd")
const Unit := preload("res://game/unit.gd")
const Companion := preload("res://game/companion.gd")
const Aim := preload("res://game/aim.gd")
const SIZE := Vector2(2304, 1536)
const EDGE := 224 # wall and stands around the sand
## the gates: where along a side, and which side (0 top, 1 right, 2 bottom, 3 left)
const GATES := [[0.3, 0], [0.7, 0], [0.5, 1], [0.7, 2], [0.3, 2], [0.5, 3]]
## what walks in each wave; the last one is the boss
const WAVES := [
	{"slime": 6}, {"slime": 5, "bat": 5}, {"goblin": 8, "bat": 4}, {"spider": 5, "goblin": 6}, {"golem": 2, "slime": 8},
	{"skeleton": 7, "goblin": 6}, {"wraith": 6, "bat": 9}, {"orc": 6, "skeleton": 6}, {"golem": 3, "orc": 4, "wraith": 5}, {"demon": 1, "goblin": 6, "skeleton": 3},
]
signal ended(result: Dictionary)
var hero: Node2D
var spells: Node
var hud: CanvasLayer
var foes: Array = []
var pets: Array = []
var friends: Array = [] # companions
var walls: Array = [] # round barriers: { position, r }
var blocks: Array = [] # pillars and the like
var on_fell: Array = []
var ground := Node2D.new()
var bodies := Node2D.new()
var top := Node2D.new()
var cam := Camera2D.new()
var wave := 0
var over := false
var over_t := 0.0
var rest := 2.5
var queue: Array = []
var _jobs: Array = []
var _shake := 0.0
var _clock := 0.0
var _beats := {} # aura timers
var _loot: Array = []
var _torches: Array = []

func _ready() -> void:
	Data.world = self
	ground.z_index = -2; add_child(ground); bodies.y_sort_enabled = true; add_child(bodies); top.z_index = 5; add_child(top)
	_build()
	hero = Hero.new(); hero.setup(SIZE / 2 + Vector2(0, 160)); bodies.add_child(hero)
	spells = Spells.new(); spells.W = self; spells.H = hero; add_child(spells); var mark: Node2D = Aim.new(); mark.W = self; mark.H = hero; ground.add_child(mark)
	var mates: Array = hero.kit.filter(func(s): return s.type == "companion")
	for i in mates.size(): var f: Node2D = Companion.new(); f.setup(mates[i].crest, self, i, mates.size()); top.add_child(f); friends.append(f)
	cam.limit_left = -EDGE; cam.limit_top = -EDGE; cam.limit_right = int(SIZE.x) + EDGE; cam.limit_bottom = int(SIZE.y) + EDGE; cam.position = hero.position; add_child(cam); cam.make_current()
	hud = Hud.new(); hud.world = self; add_child(hud); Audio.music("battle")

func _exit_tree() -> void: if Data.world == self: Data.world = null

# ------------------------------------------------------------------ the place
func _put(id: String, pos: Vector2, on: Node2D, o := {}) -> Sprite2D:
	var n: int = Data.art[id].n; var f: Sprite2D = FX.make(id, {"mode": "loop" if n > 1 else "hold", "fps": o.get("fps", 8), "t": randf() * 3}); f.position = pos; on.add_child(f); if n == 1: f.set_process(false)
	return f
func _block(pos: Vector2, r: float) -> void:
	var b := StaticBody2D.new(); var c := CollisionShape2D.new(); var s := CircleShape2D.new(); s.radius = r; c.shape = s; b.add_child(c); b.position = pos; b.collision_layer = 1; bodies.add_child(b); blocks.append({"position": pos, "r": r})
func _light(pos: Vector2, size: float, color: Color, energy: float, on: Node2D) -> PointLight2D:
	var l := PointLight2D.new(); var g := GradientTexture2D.new(); var r := Gradient.new(); r.colors = PackedColorArray([Color.WHITE, Color(0.35, 0.35, 0.35), Color.BLACK]); r.offsets = PackedFloat32Array([0, 0.45, 1]); g.gradient = r; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1, 0.5); g.width = 128; g.height = 128
	l.texture = g; l.texture_scale = size / 64.0; l.color = color; l.energy = energy; l.position = pos; on.add_child(l); return l

func _build() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var floor_ := Node2D.new(); floor_.z_index = -10; add_child(floor_)
	var cols := int(SIZE.x / 64); var rows := int(SIZE.y / 64); var stones := ["plain", "plain", "plain", "cracked", "plain", "sandy", "shattered", "mossy"]
	var sand := func(x, y): return pow((x - cols / 2.0 + 0.5) / 12.5, 2) + pow((y - rows / 2.0 + 0.5) / 8.2, 2) < 1.0
	for y in rows:
		for x in cols:
			var in_sand: bool = sand.call(x, y); _tile(floor_, "floor_sand_%d" % [0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 3, 3, 2][rng.randi() % 14] if in_sand else "floor_stone_" + stones[rng.randi() % stones.size()], Vector2(x, y) * 64)
			if not in_sand: # the sand creeps over the paving
				var n: bool = sand.call(x, y - 1); var s: bool = sand.call(x, y + 1); var w: bool = sand.call(x - 1, y); var e: bool = sand.call(x + 1, y); var id := ("n" if n else "s" if s else "") + ("w" if w else "e" if e else "")
				if id == "": id = "nw_in" if sand.call(x - 1, y - 1) else "ne_in" if sand.call(x + 1, y - 1) else "sw_in" if sand.call(x - 1, y + 1) else "se_in" if sand.call(x + 1, y + 1) else ""
				if id != "": _tile(floor_, "edge_sand_" + id, Vector2(x, y) * 64)
	var seal := _tile(floor_, "floor_seal", SIZE / 2 - Vector2(250, 250)); seal.modulate.a = 0.55
	# the wall on all four sides, seen from above, and the stands behind it
	var dark := ColorRect.new(); dark.color = Color("2b2340"); dark.position = Vector2(-EDGE, -EDGE) * 2; dark.size = SIZE + Vector2(EDGE, EDGE) * 4; dark.z_index = -1; dark.mouse_filter = Control.MOUSE_FILTER_IGNORE; floor_.add_child(dark)
	for side in 4:
		var L: float = SIZE.x if side % 2 == 0 else SIZE.y
		for k in int(L / 64): _wall("wall_" + ["plain", "plain", "cracked", "ivy", "plain", "barred"][rng.randi() % 6], (k + 0.5) * 64 / L, side, 36, floor_)
		for row in 2: for k in ceili(L / 128) + row * 2: _wall("prop_crowd_%d" % (rng.randi() % 3), ((k + 0.5) * 128 - row * 128) / L, side, 110 + row * 74, floor_, {"fps": rng.randf_range(4, 8)})
	for q in [Vector2(-38, -38), Vector2(SIZE.x + 38, -38), Vector2(-38, SIZE.y + 38), SIZE + Vector2(38, 38)]: _put("wall_corner", q, floor_)
	for g in GATES: _wall("prop_gate", g[0], g[1], 37, floor_)
	for q in [[0.1, 0], [0.5, 0], [0.9, 0], [0.2, 1], [0.8, 1], [0.1, 2], [0.5, 2], [0.9, 2], [0.2, 3], [0.8, 3]]: _wall("prop_torch", q[0], q[1], 8, floor_, {"fps": 10}); _torches.append(_light(along_wall(q[0], q[1], -4), 260, Color("ffb060"), 0.8, self))
	for i in 8: _wall("prop_banner_" + ["red", "blue", "purple"][i % 3], [0.2, 0.8, 0.35, 0.65, 0.2, 0.8, 0.35, 0.65][i], [0, 0, 1, 1, 2, 2, 3, 3][i], 30, floor_)
	for q in [[0.24, 0.3], [0.76, 0.3], [0.24, 0.72], [0.76, 0.72]]: var p := Vector2(q[0], q[1]) * SIZE; _put("prop_pillar" if q[1] < 0.5 else "prop_pillar_broken", p, bodies); _block(p, 30)
	for q in [[0.5, 0.18], [0.12, 0.5], [0.88, 0.5], [0.5, 0.86]]: var p := Vector2(q[0], q[1]) * SIZE; _put("prop_brazier", p, bodies, {"fps": 10}); _block(p, 24); _torches.append(_light(p, 420, Color("ff9a48"), 1.0, self))
	for q in [["prop_statue", 0.06, 0.12], ["prop_statue", 0.94, 0.12], ["prop_weapon_rack", 0.36, 0.05], ["prop_barrel", 0.03, 0.88], ["prop_barrel", 0.055, 0.92], ["prop_crate", 0.96, 0.9], ["prop_obelisk", 0.05, 0.94], ["prop_crystal", 0.95, 0.95]]: var p := Vector2(q[1], q[2]) * SIZE; _put(q[0], p, bodies); _block(p, 28)
	for i in 14: _put(["prop_rubble", "prop_bones"][i % 2], Vector2(rng.randf_range(80, SIZE.x - 80), rng.randf_range(80, SIZE.y - 60)), ground)
	var edge := StaticBody2D.new(); edge.collision_layer = 8 | 1
	for q in [[Vector2(SIZE.x / 2, -40), Vector2(SIZE.x + 400, 100)], [Vector2(SIZE.x / 2, SIZE.y + 40), Vector2(SIZE.x + 400, 100)], [Vector2(-40, SIZE.y / 2), Vector2(100, SIZE.y + 400)], [Vector2(SIZE.x + 40, SIZE.y / 2), Vector2(100, SIZE.y + 400)]]:
		var c := CollisionShape2D.new(); var s := RectangleShape2D.new(); s.size = q[1]; c.shape = s; c.position = q[0]; edge.add_child(c)
	add_child(edge); var dim := CanvasModulate.new(); dim.color = Color("b4acc6"); add_child(dim)
func _tile(on: Node2D, id: String, pos: Vector2) -> Sprite2D: var s := Sprite2D.new(); s.texture = Data.tex(id); s.centered = false; s.position = pos; on.add_child(s); return s

## a point on side `side`, `at` (0 … 1) along it, `out` pixels outside the sand
func along_wall(at: float, side: int, out: float) -> Vector2: return [Vector2(SIZE.x * at, -out), Vector2(SIZE.x + out, SIZE.y * at), Vector2(SIZE.x * at, SIZE.y + out), Vector2(-out, SIZE.y * at)][side]
func _wall(id: String, at: float, side: int, out: float, on: Node2D, o := {}) -> void: var f := _put(id, along_wall(at, side, out), on, o); f.rotation = side * PI / 2

func solid(p: Vector2) -> bool: return p.x < 4 or p.y < 4 or p.x > SIZE.x - 4 or p.y > SIZE.y - 4 or blocks.any(func(b): return Unit.gap(b.position, p) < b.r * 0.8)
func free_spot(p: Vector2) -> Vector2:
	p = p.clamp(Vector2(50, 40), SIZE - Vector2(50, 40))
	for b in blocks: if Unit.gap(b.position, p) < b.r + 24: p = b.position + (p - b.position).normalized() * (b.r + 26)
	return p

# ------------------------------------------------------------------ time
## run something later, only while this fight is on
func later(t: float, fn: Callable) -> void: _jobs.append([_clock + t, fn])
func _physics_process(d: float) -> void:
	_clock += d
	for j in _jobs.filter(func(q): return q[0] <= _clock): _jobs.erase(j); if j[1].is_valid(): j[1].call()
	foes = foes.filter(func(f): return is_instance_valid(f) and not f.dead)
	_drops(d)
	if over: over_t += d; return
	if queue.size() and foes.size() < 14: _come(d)
	elif foes.is_empty() and queue.is_empty():
		rest -= d
		if rest <= 0:
			if wave >= WAVES.size(): _win()
			else: _next()

func _process(d: float) -> void:
	var look: Vector2 = (hero.aim_at - hero.position).limit_length(260) * (0.1 if not Binds.pad else 0.12)
	cam.position = cam.position.lerp(hero.position + look, minf(1, d * 7)); _shake = maxf(0, _shake - d * 30)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * float(Save.p.set.shake)
	for i in _torches.size(): _torches[i].energy = 0.85 + 0.14 * sin(_clock * 9 + i * 2.3) + 0.08 * sin(_clock * 23 + i)

# ------------------------------------------------------------------ waves
func _next() -> void:
	wave += 1; rest = 4.0; Audio.play("wave"); hero.used_wind = false; Audio.music("boss" if wave == WAVES.size() else "battle")
	if hero.stat.has("waveshield"): hero.guard({}, hero.stat.waveshield, 60)
	for k in WAVES[wave - 1]: for i in WAVES[wave - 1][k]: queue.append(k)
	queue.shuffle(); if queue.has("demon"): queue.erase("demon"); queue.push_front("demon")
	hud.banner("The Horned King" if wave == WAVES.size() else "Wave %d" % wave, "" if wave == WAVES.size() else "of %d" % WAVES.size())
var _gap := 0.0
func _come(d: float) -> void:
	_gap -= d
	if _gap <= 0: _gap = 0.45; var g: Array = GATES.pick_random(); spawn(queue.pop_front(), along_wall(g[0], g[1], -60) + Vector2(randf_range(-24, 24), randf_range(-24, 24)))
func spawn(k: String, p: Vector2) -> void:
	var f: Node2D = Foe.new(); f.setup(k, p, [0.8, 1.0, 1.3][int(Save.p.set.difficulty)] * (1.1 + 0.13 * wave)); bodies.add_child(f); foes.append(f); dust(p, 30)
	if f.boss(): Audio.play("roar"); hud.boss = f
func fell(f: Node2D) -> void:
	hero.kills += 1; var n: int = f.T.gold
	for i in clampi(ceili(n / 3.0), 1, 8): _drop("coin", f.position + Vector2(randf_range(-26, 26), randf_range(-16, 16)), ceili(n / clampf(ceilf(n / 3.0), 1, 8)))
	if randf() < 0.14 or f.T.gold >= 14: _drop(["potion_health", "potion_health", "potion_mana", "potion_stamina"][randi() % 4], f.position, 1)
	for q in on_fell.duplicate():
		if q.is_valid(): q.call(f)
		else: on_fell.erase(q)
	if foes.filter(func(g): return not g.dead).is_empty() and queue.is_empty() and wave < WAVES.size():
		_drop("potion_health", SIZE / 2 + Vector2(-40, 40), 1); if wave % 3 == 0: _chest()
	if f.boss():
		queue.clear()
		for g in foes.duplicate():
			if g != f and not g.dead: g.hp = 0; g.die()
func _win() -> void: _finish(true)
func lose() -> void: _finish(false)
func _finish(won: bool) -> void:
	if over: return
	over = true; Audio.play("win" if won else "lose"); Audio.song = ""; Audio._music.stop(); var p: Dictionary = Save.p
	var reached := wave if won else wave - 1; var best: bool = reached > p.best_wave; p.best_wave = maxi(p.best_wave, reached); p.best_gold = maxi(p.best_gold, hero.gold); if won: p.wins += 1
	Save.store(); get_tree().create_timer(1.6).timeout.connect(func(): if is_instance_valid(self) and is_inside_tree(): ended.emit({"won": won, "wave": wave, "gold": hero.gold, "kills": hero.kills, "time": hero.clock, "best": best}))

# ------------------------------------------------------------------ things to pick up
func _drop(k: String, p: Vector2, n: int) -> void: var s := _put("prop_" + k, free_spot(p), bodies, {"fps": 9}); _loot.append({"k": k, "s": s, "n": n, "t": 0.0})
func _chest() -> void: var s := _put("prop_chest", SIZE / 2 + Vector2(40, 0), bodies); s.mode = "hold"; s.to = 0; s.t = 0; _loot.append({"k": "chest", "s": s, "n": 1, "t": 0.0})
func _drops(d: float) -> void:
	var pull: float = 190.0 if hero.auras.any(func(a): return a.go.has("magnet")) else 74.0
	for l in _loot.duplicate():
		l.t += d; var far := Unit.gap(l.s.position, hero.position)
		if hero.dead or l.t < 0.35: continue
		if l.k == "chest":
			if far < 60: _loot.erase(l); l.s.t = 0; l.s.to = 4; l.s.fps = 9; Audio.play("coin", 0.8); later(0.5, func(): for i in 7: _drop("coin" if i else "potion_mana", l.s.position + Vector2.from_angle(i) * 46, 5)); later(4, func(): l.s.queue_free())
			continue
		if far < pull: l.s.position = l.s.position.move_toward(hero.position, d * 460)
		if far < 24:
			var k: float = 1 + hero.stat.get("potion", 0); _loot.erase(l); l.s.queue_free()
			match l.k:
				"coin": hero.gold += ceili(l.n * (1.25 if pull > 100 else 1.0)); Audio.play("coin")
				"potion_health": hero.heal(35 * k); Audio.play("potion")
				"potion_mana": hero.give_mana(50 * k); Audio.play("potion"); say(hero.position, "mana", Color("66d2f0"))
				"potion_stamina": hero.buff("haste", 6, 0.25 * k); hero.roll_cd = 0; Audio.play("potion"); say(hero.position, "swift", Color("ffe953"))

# ------------------------------------------------------------------ who is where
func foes_in(p: Vector2, r: float) -> Array: return foes.filter(func(f): return is_instance_valid(f) and not f.dead and Unit.gap(f.position, p) < r + f.radius)
func foes_arc(p: Vector2, a: float, r: float, deg: float) -> Array:
	return foes.filter(func(f): return is_instance_valid(f) and not f.dead and f.position.distance_to(p) < r + f.radius and (absf(angle_difference(a, (f.position - p).angle())) < deg_to_rad(deg) / 2 + 0.15 or f.position.distance_to(p) < 34))
func foes_line(p: Vector2, a: float, L: float, w: float) -> Array:
	var u := Vector2.from_angle(a)
	return foes.filter(func(f): return is_instance_valid(f) and not f.dead and (f.position - p).dot(u) > -f.radius and (f.position - p).dot(u) < L + f.radius and absf((f.position - p).cross(u)) < w / 2 + f.radius)
func nearest(p: Vector2, r: float, not_in := {}) -> Node2D:
	var best: Node2D = null; var bd := r
	for f in foes: if is_instance_valid(f) and not f.dead and not not_in.has(f): var g := Unit.gap(f.position, p); if g < bd: bd = g; best = f
	return best
## the enemy the cursor is on: anywhere on its body counts, with a little room around it
func pointed(m: Vector2) -> Node2D:
	var best: Node2D = null; var bd := 16.0
	for f in foes:
		if not is_instance_valid(f) or f.dead: continue
		var g: float = f.position.distance_to(m) - f.radius * 1.3
		if g < bd: bd = g; best = f
	return best
## the enemy closest to a line of aim from p, no more than `cone` radians off it
func along(p: Vector2, a: float, cone: float, far: float) -> Node2D:
	var best: Node2D = null; var bd := cone
	for f in foes:
		if not is_instance_valid(f) or f.dead or p.distance_to(f.position) > far: continue
		var off := absf(angle_difference(a, (f.position - p).angle())); if off < bd: bd = off; best = f
	return best
func nearest_many(p: Vector2, r: float, n: int, from: Vector2) -> Array:
	var l := foes.filter(func(f): return is_instance_valid(f) and not f.dead and f.position.distance_to(from) < r + f.radius); l.sort_custom(func(a, b): return Unit.gap(a.position, p) < Unit.gap(b.position, p)); return l.slice(0, n)
func bait(f: Node2D) -> Node2D:
	for q in pets: if is_instance_valid(q) and not q.dead and q.o.has("taunt") and Unit.gap(q.position, f.position) < 520: return q
	return hero
func pet_at(p: Vector2, r: float) -> Node2D:
	for q in pets: if is_instance_valid(q) and not q.dead and q.o.has("taunt") and Unit.gap(q.position, p) < r + 24: return q
	return null
func hero_near(p: Vector2, r: float) -> bool: return Unit.gap(hero.position, p) < r + 12 and hero.safe <= 0

# ------------------------------------------------------------------ shots
func shoot(sheet: String, fly: Array, hit: Array, p: Vector2, a: float, o: Dictionary, land: Callable) -> void:
	var s: Node2D = Shot.new(); s.setup(sheet, fly, hit, p, a, o, land); if o.has("scale"): s.scale = Vector2.ONE * o.scale
	bodies.add_child(s)
func foe_shot(f: Node2D, a: float) -> void:
	var kind: String = f.T.get("shot", "hellfire")
	shoot("foeshot_" + kind, [0, 3], [4, 7], f.position + Vector2.from_angle(a) * (f.radius + 12), a, {"spd": f.T.get("shot_spd", 290), "size": 12, "life": 2.6, "home": f.T.get("home", 0), "foe": 1}, func(who, _x):
		who.take(f.T.dmg * f.power if is_instance_valid(f) else 10.0, f if is_instance_valid(f) else null)
		if kind == "web" and who == hero: hero.give("slow", 1.6 * (1 - hero.stat.get("tenacity", 0)), 0.4))

# ------------------------------------------------------------------ auras (see spells/auras.js: each has one effect)
func aura_foe(f: Node2D, k: String) -> float:
	var v := 0.0
	for a in hero.auras: if a.go.has(k) and Unit.gap(f.position, hero.position) < a.go.r + f.radius: v += a.go[k]
	return v
func aura_self(what: String) -> float:
	var v := 0.0; var k: String = {"power": "crowdpower", "speed": "crowdhaste", "armour": "crowdarmour"}[what]
	for a in hero.auras:
		if a.go.has(k): v += minf(a.go[k] * 6, a.go[k] * foes_in(hero.position, a.go.r).size())
		if what == "speed" and a.go.has("scent") and foes_in(hero.position, a.go.r).any(func(f): return f.hp < f.maxhp * 0.5): v += a.go.scent
	return v
func aura_hit(f: Node2D) -> float:
	var v := 0.0
	for a in hero.auras:
		if a.go.has("farpower") and Unit.gap(f.position, hero.position) > a.go.r: v += a.go.farpower
		if a.go.has("quarry") and nearest(hero.position, a.go.r) == f: v += a.go.quarry
	return v
func shot_slow(s: Node2D) -> float:
	var v := 0.0
	if s.o.has("foe"): for a in hero.auras: if a.go.has("shotslow") and Unit.gap(s.position, hero.position) < a.go.r: v += a.go.shotslow
	return minf(v, 0.8)
func _beat(k: String, every: float, d: float) -> bool:
	_beats[k] = _beats.get(k, 0.0) + d
	if _beats[k] < every: return false
	_beats[k] = 0.0; return true
func aura_tick(d: float) -> void:
	for a in hero.auras:
		var g: Dictionary = a.go; var inside := foes_in(hero.position, g.r); var id: String = a.id
		if g.has("hurt") and _beat(id + "h", 0.5, d): for f in inside: spells.sting(f, g.hurt * 0.5, "aura")
		if g.has("thornfield") and _beat(id + "t", 0.5, d): for f in inside: if f.velocity.length() > 15: spells.sting(f, g.thornfield * 0.5, "aura")
		if g.has("sip") and _beat(id + "s", 1.0, d): for f in inside: spells.sting(f, g.sip, "aura")
		if g.has("sip"): hero.hp = minf(hero.maxhp, hero.hp + g.sip * inside.size() / 3.0 * d)
		if g.has("stagger") and _beat(id + "g", g.stagger, d): dust(hero.position, 60); for f in inside: f.give("stun", 0.4 if not f.boss() else 0.12)
		if g.has("seep") and _beat(id + "e", g.seep, d): for f in inside: for x in a.statuses: if x.on == "foe": spells.afflict(f, x, 1, "")
		if g.has("pulse") and _beat(id + "p", 6.0, d) and inside.size(): dust(hero.position, g.r); Audio.play("boom", 1.6); for f in inside: spells.sting(f, g.pulse, "aura")
		if g.has("shieldtick") and _beat(id + "k", g.shieldtick, d) and inside.size(): hero.guard({}, 4, 12)
		if g.has("intercept"):
			_beats[id + "i"] = _beats.get(id + "i", 0.0) + d
			if _beats[id + "i"] >= g.intercept:
				for s in bodies.get_children(): if s is Shot and s.o.has("foe") and not s.ended and Unit.gap(s.position, hero.position) < g.r: s.finish(); _beats[id + "i"] = 0.0; Audio.play("shield", 1.5); break
		if g.has("crowdmana"): hero.give_mana(g.crowdmana * inside.size() * d)
		if g.has("calm") and inside.is_empty() and foes.size(): hero.hp = minf(hero.maxhp, hero.hp + g.calm * d)
		if g.has("gravity"): for f in inside: f.position += (hero.position - f.position).normalized() * g.gravity * d * f.T.get("heavy", 1.0)
		if g.has("repel"): for f in inside: f.position += (f.position - hero.position).normalized() * g.repel * d * f.T.get("heavy", 1.0)

# ------------------------------------------------------------------ feel
func shake(n: float) -> void: _shake = minf(14, maxf(_shake, n))
func flash(c: Color) -> void: hud.flash(c)
func say(p: Vector2, text: String, c: Color, big := false) -> void:
	var l := Label.new(); l.text = text; l.material = FX.glow; l.theme = Data.ui_theme; l.add_theme_font_size_override("font_size", 30 if big else 20); l.add_theme_color_override("font_color", c); l.add_theme_color_override("font_shadow_color", Color("07060d")); l.add_theme_constant_override("shadow_offset_x", 2); l.add_theme_constant_override("shadow_offset_y", 2); l.z_index = 20
	l.position = p + Vector2(-10 - text.length() * 3, -84); top.add_child(l); var w := create_tween(); w.tween_property(l, "position:y", l.position.y - 34, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); w.parallel().tween_property(l, "modulate:a", 0.0, 0.2).set_delay(0.45); w.tween_callback(l.queue_free)
func dust(p: Vector2, r: float) -> void: var q := Puff.new(); q.position = p; q.r = r; ground.add_child(q)
## a hit you can see: a bright ring and sparks in the skill's own colours, exactly as wide as the blow
func spark(p: Vector2, r: float, cols: Array) -> void: var q := Spark.new(); q.position = p; q.r = r; q.cols = cols; q.material = FX.glow; top.add_child(q)
class Spark extends Node2D:
	var r := 40.0
	var t := 0.0
	var cols: Array = []
	func _process(d: float) -> void: t += d * 3.6; queue_redraw(); if t >= 1: queue_free()
	func _draw() -> void:
		var u := 1 - pow(1 - t, 3); var n := maxi(14, int(r * 0.7))
		for k in n: var a := k * TAU / n; var s := roundf(7 * (1 - t)) + 2; draw_rect(Rect2((Vector2(cos(a), sin(a)) * r * u).round(), Vector2(s, s)), Color(cols[k % cols.size()], 1 - t * t))
		for k in 7: var a := k * TAU / 7 + 0.4; var v := Vector2(cos(a), sin(a)) * r; draw_line((v * u * 0.5).round(), (v * u * 0.85).round(), Color(cols[k % cols.size()], 1 - t), 4)
class Puff extends Node2D: # a ring of dust in the arena's own sand colours, in whole pixels
	var r := 40.0
	var t := 0.0
	func _process(d: float) -> void: t += d * 2.6; queue_redraw(); if t >= 1: queue_free()
	func _draw() -> void:
		for k in 16: var a := k * TAU / 16 + k * 0.7; var q := r * (0.35 + 0.65 * (1 - pow(1 - t, 3))) * (0.8 + 0.2 * sin(k * 5.0)); var s := roundf(8 * (1 - t)) + 2; draw_rect(Rect2((Vector2(cos(a), sin(a)) * q).round(), Vector2(s, s)), Color(["e0c496", "b08a65", "c9a67a"][k % 3], 0.8 * (1 - t)))
