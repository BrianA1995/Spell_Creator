extends "res://game/unit.gd"
## Something on the hero's side: a ballista, an obelisk, a puppet, a spirit.
var spr: Sprite2D
var o := {} # rate, act (Callable each beat), dur, taunt, walks, last
var t := 0.0
var next := 0.5
func setup(pos: Vector2, sprite: Sprite2D, opt: Dictionary) -> void:
	position = pos; o = opt; spr = sprite; hp = o.get("hp", 60); radius = 20; add_child(spr); shadow("small")
func take(n: float, _from = null) -> void: hp -= n; if hp <= 0: end()
func end() -> void:
	if dead: return
	dead = true; if o.has("last"): o.last.call(self)
	queue_free()
func _physics_process(d: float) -> void:
	t += d
	if o.has("walks"):
		var g: Node2D = Data.world.nearest(position, 700)
		if g and gap(g.position, position) > g.radius + 24: position += (g.position - position).normalized() * 190 * d; spr.rotation = (g.position - position).angle()
	next -= d
	if next <= 0 and o.has("act"): next = o.get("rate", 1.0); o.act.call(self)
	if t >= o.dur: end()
