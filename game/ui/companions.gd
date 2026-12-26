extends "res://game/ui/screen.gd"
## The companions of the current build, one for each crest: whether it is awake, how it looks, and the three spells it
## attacks with, chosen from everything the build's three companions know.
const FX := preload("res://game/fx.gd")
const Friend := preload("res://game/friend.gd")
var at := 0
var top_row: Control
var tabs: HBoxContainer
var list: VBoxContainer
var stage := Control.new()
var info: VBoxContainer
var pet: Node2D
var f := {}
var t := 0.0
var spell: Sprite2D
func build() -> void:
	var ids := Data.trio(Save.p)
	for i in 3: if Save.p.stones[i].has("companion"): at = i; break
	tabs = Kit.row([], 10); list = Kit.col([], 7); stage.custom_minimum_size = Vector2(470, 300); stage.clip_contents = true; info = Kit.col([], 8); info.custom_minimum_size = Vector2(470, 200)
	var side := PanelContainer.new(); side.add_child(Kit.col([stage, info], 10)); side.custom_minimum_size = Vector2(510, 0); side.clip_contents = true
	var floor_ := Sprite2D.new(); floor_.texture = Data.tex("floor_seal"); floor_.position = Vector2(235, 150); floor_.scale = Vector2(0.62, 0.62); floor_.modulate.a = 0.35; stage.add_child(floor_)
	pet = Friend.new(); pet.scale = Vector2(3, 3); stage.add_child(pet); page("Companions", Kit.row([Kit.col([tabs, list], 12), side], 28), "Left and right change a line.    Back: Esc or B"); fill(-1 - at); _tabs(ids)
func _tabs(ids: Array) -> void:
	for i in 3:
		var s: Dictionary = Data.skills[ids[i] + "_companion"]; var b := Button.new(); b.icon = Data.tex("icon_" + s.id); b.text = Data.crests[ids[i]].name; b.custom_minimum_size = Vector2(200, 64); b.toggle_mode = false; b.set_meta("i", i)
		b.pressed.connect(func(): at = i; Audio.play("select"); fill(-1 - i)); b.focus_entered.connect(func(): Audio.play("move")); tabs.add_child(b)
	_mark(); first = tabs.get_child(at); first.grab_focus.call_deferred()
func _mark() -> void:
	for b in tabs.get_children(): var on: bool = b.get_meta("i") == at; b.add_theme_stylebox_override("normal", Kit.box(Color("3a3022") if on else Color("1c182b"), Kit.GOLD if on else Kit.EDGE, 2, 6)); b.modulate = Color.WHITE if Save.p.stones[b.get_meta("i")].has("companion") else Color(0.62, 0.6, 0.7); b.focus_neighbor_bottom = b.get_path_to(top_row)
	top_row.focus_neighbor_top = top_row.get_path_to(tabs.get_child(at))
func crest() -> String: return Data.trio(Save.p)[at]
func keep(k: String, v) -> void: f[k] = v; Save.p.friends[crest()] = f.duplicate(true); Save.store(); show_pet()
## its stone takes the place of the one chosen longest ago; put to sleep, the first free stone comes back
func wake(on: bool) -> void:
	var l: Array = Save.p.stones[at]
	if on and not l.has("companion"): l.pop_front(); l.append("companion")
	elif not on and l.has("companion"): l.erase("companion"); l.append(Data.book.stones.filter(func(s): return s.id != "companion" and not l.has(s.id))[0].id)
	Save.store(); _mark(); tell()
func fill(focus: int) -> void:
	f = Data.friend(crest(), Save.p); var rows: Array = []
	for q in list.get_children(): list.remove_child(q); q.queue_free()
	var pick := func(name: String, ids: Array, names: Array, now, fn: Callable, about := Callable()):
		var b := Kit.picker(names, ids.find(now), 440, func(i): fn.call(ids[i])); var l := Kit.label(name, 20, Kit.DIM); l.custom_minimum_size.x = 170; list.add_child(Kit.row([l, b])); rows.append(b); b.focus_entered.connect(about if about.is_valid() else tell); b.focus_neighbor_left = b.get_path(); b.focus_neighbor_right = b.get_path()
	pick.call("In the arena", [true, false], ["Awake", "Asleep"], Save.p.stones[at].has("companion"), wake)
	var shapes: Array = Data.crests.keys(); pick.call("Shape", shapes, shapes.map(func(s): return Data.skills[s + "_companion"].name), f.shape, func(v): keep("shape", v))
	var tints: Array = [""] + Data.looks.tints.keys(); pick.call("Colour", tints, tints.map(func(s): return Data.crests[s].name if s else "Its own"), f.tint, func(v): keep("tint", v))
	var wear: Array = [""] + Data.book.petwear.keys(); pick.call("Wears", wear, wear.map(func(s): return Data.book.petwear[s] if s else "Nothing"), f.wear, func(v): keep("wear", v))
	var pool := Data.art_pool(Save.p)
	for k in 3: pick.call("Attack %d" % (k + 1), pool, pool.map(func(s): return Data.arts[s].name), f.spells[k], func(v): choose(k, v), func(): tell_spell(f.spells[k]))
	pick.call("Goes for", Data.HUNT.keys(), Data.HUNT.values(), f.hunt, func(v): keep("hunt", v)); pick.call("Flies", Data.FLIGHT.keys(), Data.FLIGHT.values(), f.flight, func(v): keep("flight", v))
	for i in rows.size() - 1: rows[i].focus_neighbor_bottom = rows[i].get_path_to(rows[i + 1]); rows[i + 1].focus_neighbor_top = rows[i + 1].get_path_to(rows[i])
	top_row = rows[0]; if tabs.get_child_count(): _mark()
	show_pet(); tell()
	if focus >= 0: rows[focus].grab_focus.call_deferred()

## a spell another line already has changes places with this one, so no attack is there twice
func choose(k: int, v: String) -> void:
	var l: Array = f.spells.duplicate(); var o := l.find(v); if o >= 0: l[o] = l[k]
	l[k] = v; keep("spells", l)
	if o >= 0 and o != k: fill(4 + k)
	tell_spell(v)
func show_pet() -> void: pet.dress(f)
func _clear() -> void:
	for q in info.get_children(): info.remove_child(q); q.queue_free()
	if spell and is_instance_valid(spell): spell.queue_free()
	spell = null
func tell() -> void:
	_clear(); var s: Dictionary = Data.skills[crest() + "_companion"]; var on: bool = Save.p.stones[at].has("companion")
	info.add_child(Kit.label(s.name, 20, Kit.GOLD)); info.add_child(Kit.wrap("It floats around you and attacks by itself." if on else "Asleep. Awake, it takes one of the three places of the %s crest." % Data.crests[crest()].name, 460, Kit.DIM))
	info.add_child(Kit.row(f.spells.map(func(id): return Kit.image(Data.tex("icon_" + id))), 8))
func tell_spell(id: String) -> void:
	_clear(); var s: Dictionary = Data.arts[id]; info.add_child(Kit.row([Kit.image(Data.tex("icon_" + id)), Kit.col([Kit.label(s.name, 20, Kit.GOLD), Kit.label("Every %s s" % s.cooldown, 20, Kit.DIM)], 2)])); info.add_child(Kit.wrap(s.text, 460))
	var o := {"mode": "loop", "fps": 12}; if s.kind == "shot": o.from = 0; o.to = 5
	spell = FX.make("spell_" + id, o); spell.scale = Vector2(1.5, 1.5); spell.position = Vector2(350, 150); stage.add_child(spell)
func _process(d: float) -> void: # it shows itself: floating in a small round, or facing the spell being looked at
	t += d; var show_spell: bool = spell != null and is_instance_valid(spell)
	var to := Vector2(120, 150) if show_spell else Vector2(235, 150) + Vector2.from_angle(t * 0.9) * Vector2(80, 50); var go := to - pet.position; pet.position = pet.position.lerp(to, 1 - exp(-d * 6)); pet.rotation = lerp_angle(pet.rotation, 0.0 if show_spell and go.length() < 20 else go.angle() if go.length() > 2 else pet.rotation, 1 - exp(-d * 8))
	if fmod(t, 1.4) < d and show_spell: pet.cast()
