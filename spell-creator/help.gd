extends RefCounted
## The little helpers: a "?" next to an option, and a text when the mouse rests on it. All texts are in help.txt.
const Kit := preload("res://game/ui/kit.gd")
static var _all := {}
static func text(k: String) -> String:
	if _all.is_empty():
		for l in FileAccess.get_file_as_string("res://spell-creator/help.txt").split("\n"):
			var i: int = l.find(":")
			if i > 0 and not l.begins_with("#"): _all[l.left(i).strip_edges()] = l.substr(i + 1).strip_edges()
	return _all.get(k, "")
## broken into short lines, because a tooltip does not do that itself
static func lines(t: String, most := 46) -> String:
	var out := ""; var n := 0
	for w in t.split(" ", false):
		if n and n + w.length() > most: out += "\n"; n = 0
		elif n: out += " "; n += 1
		out += w; n += w.length()
	return out
## gives any control its helper
static func on(c: Control, k: String) -> Control:
	c.tooltip_text = lines(text(k)); if c.mouse_filter == Control.MOUSE_FILTER_IGNORE: c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c
## the small "?" that shows there is one
static func mark(k: String) -> Label:
	var l: Label = Kit.label("?", 18, Kit.GOLD); l.custom_minimum_size = Vector2(24, 24); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", Kit.box(Color("0f0c18"), Kit.EDGE, 1, 0)); l.mouse_default_cursor_shape = Control.CURSOR_HELP; return on(l, k)
## the three kinds of skill a class makes most
static func _top(a: Array) -> Array: a.sort_custom(func(x, y): return float(x.right(2)) > float(y.right(2))); return a.slice(0, 3).map(func(x): return x.left(x.rfind(" ")).to_lower())
## what a crest or a class stone brings, read from its own line in the lists
static func crest(L: RefCounted, n: String) -> String:
	var t := ""; var f := "formed-crests" if L.all["formed-crests"].has(n) else "crests"
	for k in [["ideas", "Stands for"], ["type", "Damage type:"], ["effects", "Often gives"], ["looks", "Looks"]]: if L.many(f, n, k[0]).size(): t += "%s %s. " % [k[1], ", ".join(L.many(f, n, k[0]))]
	return lines(t)
static func stone(L: RefCounted, n: String) -> String:
	var t := ""; var few := func(k: String, m: int) -> String: var a: Array = _top(L.many("stones", n, k)) if k == "kinds" else L.many("stones", n, k); return ", ".join(a.slice(0, m)) + (" and more" if a.size() > m else "")
	var g: Array = L.many("stones", n, "groups"); g.sort_custom(func(a, b): return float(a.get_slice(" ", 1)) > float(b.get_slice(" ", 1)))
	if g.size(): t += "Mostly %s. " % " and ".join(g.slice(0, 2).map(func(x): return x.get_slice(" ", 0)))
	for k in [["kinds", "Mostly:", 9], ["effects", "Effects:", 5], ["weapons", "Weapons:", 4]]: if L.many("stones", n, k[0]).size(): t += "%s %s. " % [k[1], few.call(k[0], k[2])]
	if L.get_("stones", n, "reach"): t += "Reaches %s meters." % L.get_("stones", n, "reach")
	return lines(t)
