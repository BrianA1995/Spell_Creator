extends Node2D
## The hero as a paper doll, for the menus (the arena sees them from above: top_doll.gd): a body, hair and one separate sheet per worn item, all on the same frames. Equipping is
## swapping a layer. Seen from the front, the side or behind; the weapon turns to where the hero aims.
const SHADER := preload("res://game/recolor.gdshader")
var look: Dictionary
var anim := "idle"
var t := 0.0
var speed := 1.0
var once := false # an attack, a roll …: back to idle or walk afterwards
var aim := 0.0
var view := "down"
var flip := false
var _layers: Array = [] # [sprite, id, slot]
var _arm: Array[Sprite2D] = []
var move_anim := "idle"
var _k := -1 # which drawing order is in use: 0 from the front or side, 1 from behind

func dress(l: Dictionary) -> void:
	look = l
	for c in get_children(): c.queue_free()
	_layers.clear(); _arm.clear()
	var s: String = l.sex; var pieces := [["body", "body"]]
	for slot in l.gear:
		if l.gear[slot] != "": pieces.append([l.gear[slot], slot])
	if l.hair != "": pieces.append(["hair_" + l.hair, "hair"]); pieces.append(["hairback_" + l.hair, "hairback"])
	for q in pieces:
		var id := "doll_%s_%s" % [s, q[0]]
		if not Data.art.has(id): continue
		var n := Sprite2D.new(); n.texture = Data.tex(id); n.region_enabled = true; n.centered = false; n.offset = -Vector2(Data.art[id].ax, Data.art[id].ay)
		var kind := "skin" if q[1] == "body" else "hair" if q[1] in ["hair", "hairback"] else "dye" if q[1] == "top" else "dye_legs" if q[1] == "bottom" else ""
		n.material = paint(kind, {"skin": l.skin, "hair": l.hair_color, "dye": l.dye, "dye_legs": l.dye_legs}.get(kind, ""))
		add_child(n); _layers.append([n, id, q[1]])
	var both: bool = Data.hero.arms[l.weapon].get("both", 0) == 1
	for i in (2 if both else 1):
		var w := Sprite2D.new(); var id := "arm_" + str(l.weapon); w.texture = Data.tex(id); w.region_enabled = true; w.centered = false; w.offset = -Vector2(Data.art[id].ax, Data.art[id].ay)
		w.material = paint("", ""); add_child(w); _arm.append(w)
	_k = -1; draw_frame()

## draw order is the order of the children (not z_index, which would mix heroes with whatever stands near them)
func _order(k: int) -> void:
	var all: Array = _layers.map(func(l): return [Data.hero.z[l[2]][k], l[0]]) + _arm.map(func(w): return [Data.hero.z.weapon[k], w])
	all.sort_custom(func(a, b): return a[0] < b[0])
	for q in all: move_child(q[1], -1)

static func paint(kind: String, option: String) -> ShaderMaterial:
	if kind != "" and Data.looks[kind].options.has(option) and option not in ["As drawn", "Chestnut"]: return recolor(Data.looks[kind].src, Data.looks[kind].options[option])
	return recolor([], [])
## every colour of S becomes the one at the same place in D
static func recolor(S: Array, D: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = SHADER; var a := PackedVector3Array(); var b := PackedVector3Array()
	for i in S.size(): a.append(Vector3(S[i][0], S[i][1], S[i][2]) / 255.0); b.append(Vector3(D[i][0], D[i][1], D[i][2]) / 255.0)
	var n := a.size(); a.resize(48); b.resize(48); m.set_shader_parameter("src", a); m.set_shader_parameter("dst", b); m.set_shader_parameter("n", n); return m

func flash(c: Color) -> void:
	for l in _layers: l[0].material.set_shader_parameter("flash", c)

func play(a: String, s := 1.0) -> void: anim = a; t = 0.0; speed = s; once = a not in ["idle", "walk"]; draw_frame()
func strike(s := 1.0) -> void: play(Data.hero.arms[look.weapon].move, s)
func length(a: String) -> float: return Data.hero.anims[a].n / float(Data.hero.anims[a].fps)
func face(a: float) -> void:
	aim = a; var v := Vector2.from_angle(a)
	view = "side" if absf(v.x) > absf(v.y) * 0.9 else "down" if v.y > 0 else "up"
	if absf(v.x) > 0.12: flip = v.x < 0

func _process(d: float) -> void:
	t += d * speed
	if once and anim != "death" and t >= length(anim): once = false
	if not once and anim != move_anim: anim = move_anim; t = 0.0
	draw_frame()

func draw_frame() -> void:
	if look.is_empty(): return
	var A: Dictionary = Data.hero.anims[anim]; var i := int(t * A.fps); i = mini(i, int(A.n) - 1) if once else i % int(A.n)
	var f := int(Data.hero.poses["%s_%s_%d" % [anim, view, i]]); scale.x = -1.0 if flip else 1.0; var k := 1 if view == "up" else 0
	if k != _k: _k = k; _order(k)
	for l in _layers: l[0].region_rect = Data.frame_rect(l[1], f)
	var arm: Dictionary = Data.hero.arms[look.weapon]; var hand: Array = Data.hero.hands[look.sex][f]; var hit: bool = anim == arm.move and once
	for j in _arm.size():
		var w := _arm[j]; w.visible = anim not in ["roll", "death"]; w.position = Vector2(hand[j * 2], hand[j * 2 + 1]); 
		var turned := PI - aim if flip else aim
		if arm.get("both", 0) == 1: w.rotation = deg_to_rad(hand[5 + j])
		elif hit: w.rotation = turned + deg_to_rad(hand[4])
		elif arm.get("shoots", 0) == 1 and anim != "cast": w.rotation = turned
		else: w.rotation = deg_to_rad(arm.hold)
		var u := 6 + mini(5, roundi(i * 5.0 / maxf(1, A.n - 1))) if hit else int(Time.get_ticks_msec() / 160.0) % 6
		w.region_rect = Data.frame_rect("arm_" + str(look.weapon), u)
