extends Node2D
## A piece of ground that does something for a while: a zone, a trap, a wall, a fire left behind.
var r := 100.0
var dur := 3.0
var tick := 0.5
var t := 0.0
var next := 0.15
var follow: Node2D
var each: Callable # every tick
var frame: Callable # every frame
var last: Callable # when it ends
var drag := 0.0
var spr: Sprite2D
func _physics_process(d: float) -> void:
	t += d
	if follow and is_instance_valid(follow): position = follow.position
	if frame.is_valid(): frame.call(self, d)
	if t >= next and tick > 0: next += tick; if each.is_valid(): each.call(self)
	if t >= dur:
		if last.is_valid(): last.call(self)
		queue_free()
func stop() -> void: dur = t; if spr and is_instance_valid(spr): spr.dur = minf(spr.dur, spr.t + 0.25)
