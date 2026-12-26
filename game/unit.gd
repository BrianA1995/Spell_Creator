extends CharacterBody2D
## What the hero, enemies and spirits share: health, being thrown, stopped, slowed, and the crest effects on them.
const FX := preload("res://game/fx.gd")
var hp := 100.0
var maxhp := 100.0
var radius := 20.0
var dead := false
var push := Vector2.ZERO
var st := {} # crest effects: name -> { kind, n (stacks), t, el }
var timers := {} # stun, root, slow, blind, vuln, silence, fear, freeze, bleed …: name -> seconds left
var amount := {} # how strong the slow or the bleed is

static func gap(a: Vector2, b: Vector2) -> float: return a.distance_to(b)
func has(k: String) -> bool: return timers.get(k, 0.0) > 0.0
func give(k: String, secs: float, v := 0.0) -> void:
	timers[k] = maxf(timers.get(k, 0.0), secs)
	if v != 0.0: amount[k] = maxf(amount.get(k, 0.0) if has(k) else 0.0, v)
func stacks(n: String) -> int: return st[n].n if st.has(n) else 0
func strip(n: String) -> int: var k := stacks(n); st.erase(n); return k
func tick_timers(d: float) -> void:
	for k in timers.keys():
		timers[k] -= d
		if timers[k] <= 0.0: timers.erase(k); amount.erase(k)
func shape(r: float, layer: int, mask: int) -> void:
	radius = r; var c := CollisionShape2D.new(); var s := CircleShape2D.new(); s.radius = r; c.shape = s; add_child(c)
	collision_layer = layer; collision_mask = mask; motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
func slide(v: Vector2, d: float) -> void:
	velocity = v + push; push = push.lerp(Vector2.ZERO, minf(1.0, d * 7.0)); move_and_slide()
func shadow(size: String) -> void:
	var s := Sprite2D.new(); s.texture = Data.tex("shadow_" + size); s.modulate.a = 0.35; s.z_index = -1; add_child(s)
