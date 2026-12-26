extends Node2D
## The hero in the arena, from straight above. The legs turn to where you walk and the upper body to where you aim, so you
## can run one way and strike another. Every worn piece is its own sheet, as on the front view in the menus (doll.gd).
const Doll := preload("res://game/doll.gd")
const WHOLE := ["roll", "death"] # moves of the whole body: legs and all
var look: Dictionary
var anim := "idle"
var t := 0.0
var speed := 1.0
var once := false # an attack, a roll …: back to idle or walk afterwards
var aim := 0.0
var heading := 0.0 # where the feet go
var move_anim := "idle"
var stride := 0.0
var legs := Node2D.new()
var upper := Node2D.new()
var _layers: Array = [] # [sprite, id, on the legs]
var _arm: Array[Sprite2D] = []

func _init() -> void: add_child(legs); add_child(upper)
func dress(l: Dictionary) -> void:
	look = l
	for g in [legs, upper]: for c in g.get_children(): g.remove_child(c); c.queue_free()
	_layers.clear(); _arm.clear(); var both: bool = Data.hero.arms[l.weapon].get("both", 0) == 1
	for part in Data.hero.above.stack:
		if part == "weapon":
			if not both: _weapon()
			continue
		var piece: String = part if part in ["legs", "body"] else ("hair_" + l.hair if l.hair != "" else "") if part == "hair" else l.gear.get(part, "")
		var id := "top_%s_%s" % [l.sex, piece]
		if piece == "" or not Data.art.has(id): continue
		var kind: String = {"legs": "skin", "body": "skin", "hair": "hair", "top": "dye", "bottom": "dye_legs"}.get(part, ""); var low: bool = part in ["legs", "boots", "bottom"]
		var n := _sprite(id, legs if low else upper); n.material = Doll.paint(kind, {"skin": l.skin, "hair": l.hair_color, "dye": l.dye, "dye_legs": l.dye_legs}.get(kind, "")); _layers.append([n, id, low])
	if both: _weapon(); _weapon()
	draw_frame()
func _sprite(id: String, on: Node2D) -> Sprite2D: var n := Sprite2D.new(); n.texture = Data.tex(id); n.region_enabled = true; n.centered = false; n.offset = -Vector2(Data.art[id].ax, Data.art[id].ay); on.add_child(n); return n
func _weapon() -> void: _arm.append(_sprite("arm_" + str(look.weapon), upper))

func flash(c: Color) -> void: for l in _layers: l[0].material.set_shader_parameter("flash", c)
func play(a: String, s := 1.0) -> void: anim = a; t = 0.0; speed = s; once = a not in ["idle", "walk"]; draw_frame()
func strike(s := 1.0) -> void: play(Data.hero.arms[look.weapon].move, s)
func length(a: String) -> float: return Data.hero.anims[a].n / float(Data.hero.anims[a].fps)
func face(a: float) -> void: aim = a

func _process(d: float) -> void:
	t += d * speed
	if once and anim != "death" and t >= length(anim): once = false
	if not once and anim != move_anim: anim = move_anim; t = 0.0; speed = 1.0
	var whole := anim in WHOLE; var back := move_anim == "walk" and absf(angle_difference(aim, heading)) > 1.9 # walking backwards, not turning round
	stride += -d if back else d; var feet := aim if whole or move_anim != "walk" else heading + (PI if back else 0.0)
	upper.rotation = lerp_angle(upper.rotation, aim, 1.0 if whole else 1.0 - exp(-d * 30)); legs.rotation = lerp_angle(legs.rotation, feet, 1.0 if whole else 1.0 - exp(-d * 18)); draw_frame()

func draw_frame() -> void:
	if look.is_empty(): return
	var A: Dictionary = Data.hero.anims[anim]; var i := int(t * A.fps); i = mini(i, int(A.n) - 1) if once else i % int(A.n)
	var f := int(Data.hero.above.poses["%s_%d" % [anim, i]]); var W: Dictionary = Data.hero.anims[move_anim]; var g := int(Data.hero.above.legs["%s_%d" % [anim, i] if anim in WHOLE else "%s_%d" % [move_anim, posmod(int(stride * W.fps), int(W.n))]])
	for l in _layers: l[0].region_rect = Data.frame_rect(l[1], g if l[2] else f)
	var arm: Dictionary = Data.hero.arms[look.weapon]; var hand: Array = Data.hero.above.hands[look.sex][f]; var hit: bool = anim == arm.move and once
	for j in _arm.size():
		var w := _arm[j]; w.visible = anim not in WHOLE; w.position = Vector2(hand[j * 2], hand[j * 2 + 1]); w.rotation = deg_to_rad(hand[5 + j] if _arm.size() > 1 else hand[4])
		var u := 6 + mini(5, roundi(i * 5.0 / maxf(1, A.n - 1))) if hit else int(Time.get_ticks_msec() / 160.0) % 6
		w.region_rect = Data.frame_rect("arm_" + str(look.weapon), u)
