extends "res://game/friend.gd"
## A companion in the arena: a little creature that floats around the hero and attacks by itself with its three spells.
## Nothing can hit it and nothing stands in its way.
var f: Dictionary # its choices: Data.friend()
var W: Node2D
var H: Node2D
var crest := ""
var at := 0 # which of `of` companions this is
var of := 1
var cds := [1.0, 1.6, 2.2]
var rest := 1.0 # a breath between two spells
var turn := 0.0
var patience := 0.0 # how long a burst has waited for a crowd
var shade_ := Sprite2D.new()

func setup(c: String, world: Node2D, i: int, n: int) -> void:
	crest = c; f = Data.friend(c, Save.p); W = world; H = W.hero; at = i; of = n; shade_.texture = Data.tex("shadow_small"); shade_.modulate.a = 0.22; shade_.scale = Vector2(0.6, 0.6); shade_.top_level = true; shade_.z_index = -1; add_child(shade_); dress(f); position = home()

## where it wants to be
func home() -> Vector2:
	var o := at * TAU / of; var bob := Vector2(sin(clock * 2.3 + o) * 5, cos(clock * 3.1 + o) * 6); var side := (at - (of - 1) / 2.0)
	match f.flight:
		"behind": return H.position + Vector2.from_angle(H.aim + PI + side * 0.7) * 72 + bob
		"ahead": return H.position + Vector2.from_angle(H.aim + side * 0.6 + 0.35) * 92 + bob
		"shoulder": return H.position + Vector2.from_angle(H.aim + [PI / 2, -PI / 2, PI][at % 3] - 0.3) * 56 + bob
	return H.position + Vector2.from_angle(clock * 1.1 + o) * 78 + bob

func _physics_process(d: float) -> void:
	var to := home(); var was := position; position = position.lerp(to, 1.0 - exp(-d * 6.0)); shade_.global_position = global_position + Vector2(6, 14)
	var go := position - was; var want: float = turn if cast_t < 0.5 else go.angle() if go.length() > 40 * d else H.aim; rotation = lerp_angle(rotation, want, 1.0 - exp(-d * 10.0))
	modulate.a = 0.45 if H.gone > 0 else 1.0
	if H.dead or W.over: return
	rest -= d; for i in 3: cds[i] -= d
	if rest > 0: return
	var foe := prey(); if foe == null: patience = 0.0; return
	for i in _order():
		var s: Dictionary = Data.arts[f.spells[i]]
		if cds[i] > 0: continue
		if s.kind == "burst" and not foe.boss() and W.foes_in(foe.position, s.go.r).size() < 2 and patience < 2.5: patience += d; continue
		patience = 0.0; cds[i] = float(s.cooldown); rest = 0.9; turn = (foe.position - position).angle(); cast(); W.spells.friend_cast(s, position, foe); return
## the slowest spell first, so that the quick one fills the gaps
func _order() -> Array: var l := [0, 1, 2]; l.sort_custom(func(a, b): return Data.arts[f.spells[a]].cooldown > Data.arts[f.spells[b]].cooldown); return l
func prey() -> Node2D:
	var near: Array = W.foes_in(H.position, 320); if near.is_empty(): return null
	if f.hunt == "yours" and is_instance_valid(H.target) and near.has(H.target): return H.target
	var by := func(e): return e.hp if f.hunt == "weakest" else -e.hp if f.hunt == "strongest" else position.distance_to(e.position)
	near.sort_custom(func(a, b): return by.call(a) < by.call(b)); return near[0]
