extends Sprite2D
## Plays one sheet from pixel-yak. Modes: "once" (then gone), "loop", "last" (intro 0–2, loop 3–8, end 9–11 for `dur` seconds).
var id := ""
var fps := 18.0
var mode := "once"
var dur := 0.0
var from := 0
var to := 0
var t := 0.0
var follow: Node2D
var thin := 1.0 # after a moment, fade to this: a shield must not hide the one it protects
signal done
static var glow := _glow() # magic shines by itself: the arena's dusk does not dim it

static func _glow() -> CanvasItemMaterial: var m := CanvasItemMaterial.new(); m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED; return m

static func make(i: String, o := {}) -> Sprite2D:
	var f: Sprite2D = load("res://game/fx.gd").new(); f.show_sheet(i, o); return f

func show_sheet(i: String, o := {}) -> void:
	if i.begins_with("spell_") or i.begins_with("trail_") or i.begins_with("foeshot_") or i in ["prop_brazier", "prop_torch"]: material = glow
	id = i; texture = Data.tex(i); region_enabled = true; centered = false
	var a: Dictionary = Data.art[i]
	offset = -Vector2(a.ax, a.ay); from = 0; to = int(a.n) - 1; t = 0.0
	for k in o: set(k, o[k])
	step(0.0)

func step(d: float) -> void:
	t += d
	var n := to - from + 1; var i := int(t * fps)
	match mode:
		"loop": i = from + i % n
		"last":
			var end := dur - 3.0 / fps
			if t >= dur: _finish(); return
			i = 9 + mini(2, int((t - end) * fps)) if t >= end else i if i < 3 else 3 + (i - 3) % 6
		"hold": i = mini(from + i, to)
		_:
			if i >= n: _finish(); return
			i += from
	region_rect = Data.frame_rect(id, i)

func _finish() -> void: done.emit(); queue_free()
func _process(d: float) -> void:
	step(d)
	if thin < 1.0 and t > 0.55: modulate.a = move_toward(modulate.a, thin, d * 1.6)
	if follow:
		if is_instance_valid(follow): position = follow.position
		elif mode == "last": dur = minf(dur, t + 3.0 / fps); follow = null
