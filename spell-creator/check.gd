extends Node
## Makes skills for every crest and stone and checks them:  godot --headless --path . res://spell-creator/check.tscn -- [how many crests of 210]
const Lists := preload("res://spell-creator/lists.gd")
const Library := preload("res://spell-creator/library.gd")
const Maker := preload("res://spell-creator/maker.gd")
var bad := 0
func ok(what: String, yes: bool) -> void: print("ok    " if yes else "WRONG ", what); bad += 0 if yes else 1
func _ready() -> void:
	var L := Lists.new(); var lib := Library.new(""); var M := Maker.new(L, lib); var T := Time.get_ticks_msec(); var a := OS.get_cmdline_user_args(); var most := int(a[0]) if a.size() else 60
	var names := L.names("crests"); var all: Array = names.map(func(n): return M.base(n)); var pairs := []
	for i in names.size(): for j in range(i + 1, names.size()): pairs.append([names[i], names[j]])
	seed(5); pairs.shuffle(); for p in pairs: var c := M.fuse(p[0], p[1]); lib.crests[c.id] = c; all.append(c)
	ok("the same two crests make the same third, in either order", M.fuse("Water", "Fire") == M.fuse("Fire", "Water")); var cn := {}; for c in lib.crests.values(): cn[c.name] = cn.get(c.name, 0) + 1
	ok("%d pairs, each forms one simple idea from the list" % lib.crests.size(), cn.keys().all(func(n): return L.names("formed-crests").has(n) and not names.has(n)))
	var u2: Array = L.names("formed-crests").map(func(n): return [cn.get(n, 0), n]); u2.sort(); print("formed  least ", u2.slice(0, 5), "  most ", u2.slice(-5)); ok("Blood and Shadow make Doom", M.fuse("Shadow", "Blood").name == "Doom")
	var loose := lib.crests.values().filter(func(c): return M._fit(c.from[0], c.name) * M._fit(c.from[1], c.name) <= 0); print("pairs whose crest fits only one parent: ", loose.size())
	for c in lib.crests.values().slice(0, 45): print("   ", c.from[0], " + ", c.from[1], " = ", c.name)
	var fail := []; var groups := {}; var alike := []; var off := []; var odd := []; var over := 0; var words := {}; var labels: Array = Maker.STATS.values(); ok("33 stats", labels.size() == 33)
	for c in all.slice(0, most): for st in L.names("stones"):
		var s := M.make(c, st); if s.is_empty(): fail.append(c.id + "|" + st); continue
		groups[s.group] = groups.get(s.group, 0) + 1; alike.append(s.alike); off.append(absf(s.points - s.budget)); if s.alike > Maker.LIMIT: over += 1
		var t: String = s.text + s.name; if t.contains("{") or t.contains("  ") or t.contains("%s") or t.contains("null") or s.stats.keys().any(func(k): return not labels.has(k)): odd.append([s.id, t])
		words[s.text] = 1; if lib.names.has(s.name): odd.append(["name twice", s.name])
		lib.discover(c, s)
	var wrong := []; var seen_ways := {}; var borrowed := 0
	for s in lib.skills.values():
		if s.group == "Companion": continue
		if not M.allowed(s.stone, "deliveries", s.delivery) or s.get("weapon", "") and not M.arms(s.stone).has(s.weapon) or s.specials.any(func(x): return not M.allowed(s.stone, "twists", x.do) or not M.allowed(s.stone, "triggers", x.when)) or s.start and not M.allowed(s.stone, "triggers", s.start.when) or s.delivery == "" or float(s.stats.get("Distance", "0")) > float(L.get_("stones", s.stone, "reach")): wrong.append([s.id, s.delivery, s.stats.get("Distance")])
		var from: Array = names.filter(func(n): return n.to_lower() in s.crest.split("+")) + [s.crest_name]; if s.effects.any(func(e): return not M.allowed(s.stone, "effects", e.name) and not from.any(func(n): return M.trait_(n, "effects").has(e.name))): borrowed += 1
		if not seen_ways.has(s.stone): seen_ways[s.stone] = {}
		seen_ways[s.stone][s.delivery] = seen_ways[s.stone].get(s.delivery, 0) + 1
	var unfit := lib.skills.values().filter(func(s): return not M.suits_class(s)); ok("every skill suits its class stone %s" % [unfit.slice(0, 3).map(func(s): return [s.id, s.delivery])], unfit.is_empty())
	var close: Array = lib.skills.values().filter(func(s): return L.yes("stones", s.stone, "close")); var far := close.filter(func(s): return M.sort_of(s) in ["Spell", "Summon"] or s.sort != "Aura" and M.flies("deliveries", s.delivery) or s.specials.any(func(x): return M.flies("twists", x.do)) or float(s.stats.get("Distance", "0")) > 5 or s.stats.has("Number of projectiles")); ok("hand-to-hand classes never cast or shoot: %d skills %s" % [close.size(), far.slice(0, 4).map(func(s): return [s.id, s.delivery, s.stats.get("Distance"), s.stats.get("Number of projectiles"), s.specials.map(func(x): return x.do)])], far.is_empty() and close.size() > 0)
	ok("every skill keeps to its class: delivery, reach, triggers, twists %s" % [wrong.slice(0, 5)], wrong.is_empty()); print("effects from neither the class nor the crest: ", borrowed)
	for st in seen_ways: print("   ", st, " ", seen_ways[st])
	for st in L.names("stones"): for g in L.many("stones", st, "groups"): var gn: String = g.left(g.rfind(" ")); if gn != "Companion" and not L.many("stones", st, "deliveries").any(func(d): return L.many("deliveries", d, "groups").has(gn)): ok("%s has a way to be %s" % [st, gn], false)
	# every way, aura and twist has something it does in the game
	var acts = load("res://spell-creator/behaviours.gd").new(); var silent := (L.names("deliveries").filter(func(d): return not L.yes("deliveries", d, "unseen")) + L.names("twists")).filter(func(d): return not acts.all.has(d)); ok("every way and twist has its own behaviour %s" % [silent], silent.is_empty())
	var lines := {}; for d in acts.all: lines[acts.all[d]] = d
	ok("no two behaviours are the same line (%d)" % acts.all.size(), lines.size() == acts.all.size()); for d in acts.all: for k in 5: acts.plan(d, d, k, {})
	ok("every behaviour can be read %s" % [acts.strange.slice(0, 3)], acts.strange.is_empty())
	# builds of nine
	var auras := {}; var hidden := {}; var kinds := {}; var b_lib := Library.new(""); var b_m := Maker.new(L, b_lib)
	for k in 60:
		var build := {}; var pool: Array = names.duplicate(); pool.shuffle(); var st: Array = L.names("stones"); st.shuffle()
		for i in 9:
			var c := b_m.base(pool[i / 3]); var s := b_m.make(c, st[i], k, build); if s.is_empty() or b_lib.skills.has(s.id): continue
			b_lib.discover(c, s); build[s.sort] = build.get(s.sort, 0) + 1; kinds[s.sort] = kinds.get(s.sort, 0) + 1
		auras[build.get("Aura", 0)] = auras.get(build.get("Aura", 0), 0) + 1; hidden[build.get("Passive", 0)] = hidden.get(build.get("Passive", 0), 0) + 1
	print("60 builds: auras ", auras, "  passives ", hidden, "  kinds ", kinds); ok("never two auras in a build", auras.keys().all(func(x): return x < 2)); ok("every kind of skill turns up", kinds.size() == Maker.SORTS.size())
	alike.sort(); off.sort(); var n: int = lib.skills.size()
	print(n, " skills in ", snappedf((Time.get_ticks_msec() - T) / 1000.0, 0.1), " s  ", groups); ok("every combination gives a skill %s" % [fail.slice(0, 5)], fail.is_empty()); ok("all within 6 points of their budget (worst %s)" % off[-1], off[-1] <= 6); ok("names and texts are whole %s" % [odd.slice(0, 4)], odd.is_empty()); ok("no two texts are the same", words.size() == n)
	ok("alike: middle %.2f, highest %.2f, %d above the limit of %.2f" % [alike[n / 2], alike[-1], over, Maker.LIMIT], over == 0)
	for f in [["way", "deliveries"], ["effect", "effects"], ["twist", "twists"], ["trigger", "triggers"], ["shape", "art-shapes"]]: var u: Array = L.names(f[1]).map(func(x): return [lib._count.get(f[0] + " " + x, 0), x]); u.sort(); print(f[0], "  least ", u.slice(0, 3), "  most ", u.slice(-3))
	var x: Dictionary = lib.skills.values()[7]; var l2 := Library.new(""); var m2 := Maker.new(Lists.new(), l2); var c0: Dictionary = all[0]; ok("the same combination in a new world starts the same", m2.make(c0, "Mage") == m2.make(c0, "Mage")); ok("thrown away, it comes back different", m2.make(c0, "Mage", 1).text != m2.make(c0, "Mage").text)
	lib.path = "user://spell_check.json"; lib.store(); var back := Library.new(lib.path); ok("saved and read back", back.skills.size() == n and back.skills[x.id].text == x.text and back.closest(x.marks)[1] > 0.99); DirAccess.remove_absolute(ProjectSettings.globalize_path(lib.path))
	for f in ["crests", "stones", "effects", "damage-types", "deliveries", "triggers", "twists", "look-words", "art-shapes", "art-motions", "creatures"]: L.all[f]["New " + f] = {}
	var m3 := Maker.new(L, Library.new("")); var gone := 0; var seen := {}; var nc := m3.base("New crests")
	for k in 500:
		if seen.size() == 4: break
		for st in ["New stones", "Mage"]:
			var s := m3.make(nc if k % 2 else m3.fuse("New crests", "Fire"), st, k)
			if s.is_empty(): gone += 1; continue
			m3.lib.discover(nc, s); for w in ["New effects", "New deliveries", "New triggers", "New twists"]: if s.marks.keys().any(func(q): return q.ends_with(w)): seen[w] = 1
	ok("new lines that are only a name work, and get used %s" % [seen.keys()], gone == 0 and seen.size() == 4); L = Lists.new(); M.L = L
	ok("every rule in the file is applied %s" % [M.untaught()], M.untaught().is_empty()); seed(Time.get_ticks_usec())
	var barb: Array = lib.skills.values().filter(func(s): return s.stone == "Barbarian"); barb.shuffle()
	for s in barb.slice(0, 9) + range(9).map(func(_i): return lib.skills.values().pick_random()): print("\n", s.name, "  [", s.crest_name, " + ", s.stone, " · ", s.group, " · ", s.points, "]\n  ", s.text, "\n  ", s.stats); for q in s.get("attacks", []): print("   - ", q.name, " (every ", q.every, " s) ", q.text)
	print("DONE ", "all right" if bad == 0 else "%d wrong" % bad); get_tree().quit()
