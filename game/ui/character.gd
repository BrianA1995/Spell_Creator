extends "res://game/ui/screen.gd"
## Every piece is its own choice. Nothing here is a preset: each slot can be anything, or empty.
const Doll := preload("res://game/doll.gd")
const SLOTS := {"head": "Head", "top": "Chest", "bottom": "Legs", "boots": "Feet", "hands": "Hands"}
const STAT := {"armour": "armour", "speed": "speed", "maxmana": "mana", "maxhp": "health", "power": "damage", "crit": "critical chance", "attack": "attack speed"}
const Hero := preload("res://game/hero.gd")
var doll: Node2D
var info: Label
var pose := 0
var list: VBoxContainer
func build() -> void:
	list = Kit.col([], 6); var scroll := ScrollContainer.new(); scroll.custom_minimum_size.x = 560; scroll.follow_focus = true; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; var pad := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + s, 6)
	pad.add_child(list); scroll.add_child(pad); var view := Control.new(); view.custom_minimum_size = Vector2(560, 0)
	info = Kit.wrap("", 540, Kit.DIM); info.position = Vector2(20, 440); view.add_child(info)
	var hold := Node2D.new(); hold.position = Vector2(280, 410); hold.scale = Vector2(3, 3); view.add_child(hold); doll = Doll.new(); hold.add_child(doll)
	page("Character", Kit.row([scroll, view], 30), "Left and right change a slot.    Back: Esc or B"); fill()
func fill(focus := 0) -> void:
	for c in list.get_children(): list.remove_child(c); c.queue_free()
	var p: Dictionary = Save.p; var rows: Array = []
	var pick := func(name: String, ids: Array, names: Array, now, fn: Callable): var b := Kit.picker(names, ids.find(now), 380, func(i): fn.call(ids[i]); shown()); var l := Kit.label(name, 20, Kit.DIM); l.custom_minimum_size.x = 140; list.add_child(Kit.row([l, b])); rows.append(b)
	pick.call("Body", ["m", "f"], ["Male", "Female"], p.sex, func(v): p.sex = v; Save.fit_gear(); fill.call_deferred(0))
	pick.call("Skin", Data.looks.skin.options.keys(), Data.looks.skin.options.keys(), p.skin, func(v): p.skin = v)
	var hair: Array = Data.hero.hair[p.sex]; pick.call("Hair", hair.map(func(h): return h.id) + [""], hair.map(func(h): return h.name) + ["Shaved"], p.hair, func(v): p.hair = v)
	pick.call("Hair colour", Data.looks.hair.options.keys(), Data.looks.hair.options.keys(), p.hair_color, func(v): p.hair_color = v)
	for slot in SLOTS:
		var w: Array = Data.hero.wear[p.sex].filter(func(x): return x.slot == slot); pick.call(SLOTS[slot], [""] + w.map(func(x): return x.id), ["Nothing"] + w.map(func(x): return x.name), p.gear[slot], func(v): p.gear[slot] = v)
		if slot in ["top", "bottom"]: var k: String = "dye" if slot == "top" else "dye_legs"; pick.call("Chest dye" if slot == "top" else "Leg dye", Data.looks[k].options.keys(), Data.looks[k].options.keys(), p[k], func(v): p[k] = v)
	var arms: Array = Data.hero.arms.keys(); pick.call("Weapon", arms, arms.map(func(a): return Data.hero.arms[a].name), p.weapon, func(v): p.weapon = v)
	for i in rows.size(): rows[i].focus_neighbor_left = rows[i].get_path(); rows[i].focus_neighbor_right = rows[i].get_path()
	first = rows[focus]; first.grab_focus.call_deferred(); shown()
func shown() -> void:
	doll.dress(Save.p); Save.store(); var sum := {}
	for g in Save.p.gear.values(): for k in Hero.GEAR.get(g, {}): sum[k] = sum.get(k, 0) + Hero.GEAR[g][k]
	var bits: Array = sum.keys().map(func(k): return ("%+d " % sum[k] if k in ["maxhp", "maxmana"] else "%+d%% " % roundi(sum[k] * 100)) + STAT[k]); var A: Dictionary = Hero.ARMS[Save.p.weapon]
	info.text = "%s: %d damage, %.1f blows a second, %s.\nWorn: %s" % [Data.hero.arms[Save.p.weapon].name, A.dmg, 1.0 / A.cd, "ranged" if Data.hero.arms[Save.p.weapon].shot else "close", ", ".join(bits) if bits.size() else "nothing that helps"]
var t := 0.0
func _process(d: float) -> void: # shows itself off: stand, walk, strike and roll, from each side
	t += d
	if t < 1.7: return
	t = 0.0; pose += 1; doll.move_anim = "walk" if pose % 4 == 1 else "idle"; doll.face([PI / 2, 0.0, -PI / 2, PI][floori(pose / 4.0) % 4])
	if pose % 4 == 2: doll.strike()
	elif pose % 4 == 3: doll.play("roll")
