extends Node2D
## Anything that flies: the hero's arrows and bolts, spells that travel, and what enemies throw.
const FX := preload("res://game/fx.gd")
const Unit := preload("res://game/unit.gd")
var o := {} # spd, size, pierce, life, home, boom, back, bounce, weave, helix, stick, foe (thrown by an enemy)
var v := Vector2.ZERO
var t := 0.0
var spr: Sprite2D
var seen := {}
var hits := 0
var land: Callable # what happens to whoever it hits
var ended := false
var base_v := Vector2.ZERO
var stuck := 0.0

func setup(sheet: String, fly: Array, hit: Array, pos: Vector2, dir: float, opt: Dictionary, on_hit: Callable) -> void:
	o = opt; land = on_hit; position = pos; v = Vector2.from_angle(dir) * o.get("spd", 400); base_v = v
	spr = FX.make(sheet, {"mode": "loop", "fps": 12, "from": fly[0], "to": fly[1]}); spr.set_meta("hit", hit); add_child(spr); _turn()
	if o.has("tint"): spr.modulate = o.tint

func _turn() -> void: spr.rotation = v.angle()

func _physics_process(d: float) -> void:
	if ended: return
	var W: Node2D = Data.world; t += d
	if stuck > 0: # a blade that hangs in place and keeps cutting
		stuck -= d; hits += 1
		if hits % 15 == 0: for f in W.foes_in(position, 60): land.call(f, self)
		if stuck <= 0: finish()
		return
	if o.get("home", 0) > 0:
		var g: Node2D = (W.hero if o.has("foe") else W.nearest(position, 520, seen))
		if g: v = v.rotated(clampf(angle_difference(v.angle(), (g.position - position).angle()), -1, 1) * o.home * d); _turn()
	if o.get("back", 0) and t > 0.55: v = v.move_toward((W.hero.position - position).normalized() * base_v.length(), d * 1900); if t > 0.8 and Unit.gap(W.hero.position, position) < 30: queue_free(); return
	if o.get("back", 0) and t - d <= 0.7 and t > 0.7: seen.clear()
	var step: Vector2 = v * d * (1.0 - W.shot_slow(self))
	if o.get("weave", 0): step += v.orthogonal().normalized() * cos(t * 11) * 240 * d
	if o.has("helix"): step += v.orthogonal().normalized() * cos(t * 14) * 300 * d * o.helix
	position += step
	if t > o.get("life", 1.5) or W.solid(position): finish(); return
	var r: float = o.get("size", 14)
	if o.has("foe"):
		for w in W.walls:
			if Unit.gap(w.position, position) < w.r: finish(); return
		var who: Node2D = W.pet_at(position, r)
		if who == null and Unit.gap(W.hero.position, position) < r + 16: who = W.hero
		if who: _touch(who)
	else:
		for f in W.foes_in(position, r):
			if not seen.has(f) and not ended: seen[f] = 1; _touch(f)

func _touch(who: Node2D) -> void:
	if o.has("foe") and who == Data.world.hero and who.parry(self): return
	hits += 1; land.call(who, self)
	if o.get("bounce", 0) >= hits:
		var n: Node2D = Data.world.nearest(position, 320, seen)
		if n: v = (n.position - position).normalized() * v.length(); _turn(); return
	if o.get("stick", 0) > 0 and hits == 1: stuck = o.stick; return
	if hits > o.get("pierce", 0): finish()

func finish() -> void:
	if ended: return
	ended = true
	if o.has("on_end"): o.on_end.call(position)
	var h: Array = spr.get_meta("hit"); spr.mode = "once"; spr.from = h[0]; spr.to = h[1]; spr.t = 0; spr.fps = 20; spr.done.connect(queue_free)
