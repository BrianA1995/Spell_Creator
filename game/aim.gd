extends Node2D
## What you see of your aim, on the ground: a ring under the enemy your next shot or strike goes to, and, while a placed
## spell is held, exactly the area it will hit and how far you can reach.
var H: Node2D
var W: Node2D
func _ready() -> void: material = preload("res://game/fx.gd").glow # not dimmed by the dusk
func _process(_d: float) -> void: queue_redraw()
## a circle in whole pixels, broken into dashes that turn slowly
func ring(p: Vector2, r: float, c: Color, px := 3.0) -> void:
	var n := maxi(16, int(r * TAU / px / 1.6)); var turn := Time.get_ticks_msec() * 0.0006
	for k in n:
		if (k * 16 / n) % 2: continue
		var a := k * TAU / n + turn; draw_rect(Rect2((p + Vector2(cos(a), sin(a)) * r).round(), Vector2(px, px)), c)
func _draw() -> void:
	if H == null or H.dead or W.over: return
	var f: Node2D = H.target if is_instance_valid(H.target) and not H.target.dead else null
	if f: ring(f.position, f.radius + 12, Color("07060d", 0.6), 5.0); ring(f.position, f.radius + 12, Color("ffe07a"), 4.0)
	if H.holding >= 0:
		var s: Dictionary = H.kit[H.holding]; var go: Dictionary = s.go; var p: Vector2 = W.spells.spot(go, 0.0); var R: float = go.r * W.spells.size(); var c := Color(Data.crests[s.elements[0]].colors[3])
		draw_circle(p, R, Color(c, 0.2))
		ring(p, R, Color(c, 1.0)); ring(H.position, go.reach, Color(1, 1, 1, 0.22), 2.0)
