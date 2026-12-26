extends RefCounted
## THE SPELL ALGORITHM. Two crests form a third; a crest and a stone make one skill. The same pair starts from the same
## seed, and the library keeps what came out. Nothing here draws: a skill only carries `look`, settings for the artwork.
##   draft → rules → balance → compare with every known skill → words
const Lists := preload("res://spell-creator/lists.gd")
const GROUPS := ["Offensive", "Defensive", "Support", "Control", "Utility", "Companion"]
## the 33 locked stats, by the short names used below
const STATS := {
	"use": "Passive or active", "cast_way": "One shot or channel", "target": "Single target or area", "lasting": "Instant or continuous", "type": "Damage type",
	"damage": "Damage", "healing": "Healing", "shield": "Shield amount", "crit": "Critical chance", "critdmg": "Critical damage", "pen": "Armor penetration",
	"range": "Distance", "size": "Area size", "targets": "Number of targets", "shots": "Number of projectiles", "speed": "Projectile speed", "pierce": "Pierce", "bounces": "Bounces",
	"cooldown": "Cooldown", "cast": "Cast time", "duration": "Duration", "tick": "Tick rate", "hits": "Number of hits", "charges": "Charges",
	"mana": "Mana cost", "health": "Health cost", "stamina": "Stamina cost",
	"chance": "Effect chance", "strength": "Effect strength", "effect_time": "Effect duration", "stacks": "Max stacks", "knock": "Knockback or pull", "leech": "Life steal",
}
## the kinds of skill, the first thing that is decided. Only one aura fits in a build; passives are about a quarter of it
const SORTS := ["Special attack", "Weapon enchantment", "Conjuration", "Spell", "Movement", "Summon", "Familiar", "Form", "Passive", "Aura"]
const BUILD := 9 # three crests with three stones each
const LIMIT := 0.62 # how alike two skills may be: 0 nothing shared, 1 the same
const TRIES := 40
var L: Lists
var rng := RandomNumberGenerator.new()
var lib: RefCounted # what is already known: library.gd

func _init(lists: Lists, library: RefCounted) -> void: L = lists; lib = library

# ------------------------------------------------------------------ crests
static func key(n: String) -> String: return n.to_lower()
func base(n: String) -> Dictionary: return {"id": key(n), "name": n, "from": []}
## The third crest is a new idea of its own, not a mix of two names: the formed crest whose ideas fit both parents.
## The same two always make the same one, in either order. It keeps its parents, so two Dooms still make different skills.
func fuse(a: String, b: String) -> Dictionary:
	var two := [a, b]; two.sort(); var id := key(two[0]) + "+" + key(two[1])
	if lib.crests.has(id):
		if lib.crests[id].has("idea"): return lib.crests[id]
		lib.retire(id) # from before formed crests were ideas
	rng.seed = hash("crest " + id); var all := L.names("formed-crests"); var known := {}; var score := {}; var n := ""
	for c in lib.crests.values(): known[c.name] = known.get(c.name, 0) + 1
	for f in all:
		if L.get_("formed-crests", f, "made").trim_prefix("of ") in ["%s + %s" % two, "%s + %s" % [two[1], two[0]]]: n = f
		score[f] = pow(_fit(two[0], f) * _fit(two[1], f), 3.0) / (1.0 + 0.3 * known.get(f, 0))
	if n == "":
		if score.values().all(func(x): return x <= 0): for f in all: score[f] = _fit(two[0], f) + _fit(two[1], f) + 0.01
		n = _pick(all, func(f): return score[f])
	return {"id": id, "name": n, "from": two, "idea": true}
## how well a formed crest fits one parent: shared ideas, the first ones counting most
func _fit(parent: String, f: String) -> float:
	var mine := L.many("crests", parent, "ideas"); var its := L.many("formed-crests", f, "ideas"); var sum := 0.0
	for i in mine.size(): if its.has(mine[i]): sum += (5.0 - mini(i, 4)) * (6.0 - mini(its.find(mine[i]), 5))
	return sum
func parents(c: Dictionary) -> Array: return c.from if c.from.size() else [c.name]
## what gives a skill its character: a formed crest counts as much as both its parents together
func _roots(c: Dictionary) -> Array: return [c.name, c.name] + c.from if c.from.size() else [c.name]
func trait_(n: String, k: String) -> Array: return L.many("formed-crests" if L.all["formed-crests"].has(n) else "crests", n, k)
func _adj(t: String) -> Array: var l := trait_(t, "adjectives"); return l if l.size() else [t]
func _noun(t: String) -> Array: var l := trait_(t, "nouns"); return l if l.size() else [t]
func _likes(c: Dictionary, k: String) -> Array:
	var out := []
	for p in _roots(c): out.append_array(trait_(p, k))
	return out

# ------------------------------------------------------------------ chance
func _any(a: Array): return a[rng.randi() % a.size()]
func _between(a: float, b: float, step := 1.0) -> float: return snappedf(rng.randf_range(a, b), step)
func _pick(from: Array, weight: Callable) -> String:
	var w := from.map(weight); var sum := 0.0
	for x in w: sum += x
	if from.is_empty(): return ""
	var r := rng.randf() * sum
	for i in from.size(): r -= w[i]; if r <= 0 and w[i] > 0: return from[i]
	return from[0]
## what many skills already use comes up less often, so the world keeps moving on
const LIST := {"way": "deliveries", "attack": "deliveries", "effect": "effects", "trigger": "triggers", "twist": "twists", "weapon": "weapons", "word": "look-words", "shape": "art-shapes", "motion": "art-motions", "creature": "creatures"}
func _fresh(kind: String, n: String) -> float: var u: float = lib.used(kind, n, L.all[LIST[kind]].size()); return 1.0 / (1.0 + u * u * 0.6)

# ------------------------------------------------------------------ making one
## `build`: the other skills of this build, { kind -> how many }. It decides how likely another aura, passive or kind is.
func make(c: Dictionary, stone: String, attempt := 0, build := {}) -> Dictionary:
	var best := {}; var least := 9.0; rng.seed = hash("kind %s|%s|%d" % [c.id, stone, attempt]); var sort := _sort(stone, build)
	for k in TRIES:
		if k == TRIES / 2 and best.is_empty(): sort = _sort(stone, build) # nothing of that kind fits
		rng.seed = hash("%s|%s|%d|%d" % [c.id, stone, attempt, k]); var q := _draft(c, stone, sort); _rules(q)
		if not _balance(q): continue
		_rules(q); if absf(points(q) - q.budget) > 6: continue
		var a: Array = lib.closest(marks(q)); if a[1] < least: least = a[1]; best = q; q.alike = a
		if least < LIMIT: break
	if best.is_empty(): return {}
	return _finish(best, c, stone, attempt)

## which kind of skill it becomes
func _sort(stone: String, build: Dictionary) -> String:
	var lean := {}; for g in L.many("stones", stone, "kinds"): var i: int = g.rfind(" "); lean[g.left(i)] = float(g.substr(i + 1))
	var groups := L.many("stones", stone, "groups"); if groups.size() == 1 and groups[0].begins_with("Companion"): return "Familiar"
	var n := 0; for k in build: n += build[k]
	var left := maxf(1, BUILD - n); var aura := 0.1; var passive := 0.18
	if n: aura = 0.0 if build.get("Aura", 0) else clampf(0.9 / left, 0.1, 0.6); passive = clampf((2.0 - build.get("Passive", 0)) / left, 0.03, 0.4)
	var x := rng.randf(); if x < aura and ways(stone, "Aura").size(): return "Aura"
	if x < aura + passive: return "Passive"
	var open := SORTS.slice(0, 8).filter(func(k): return (lean.is_empty() or lean.has(k)) and ways(stone, k).size() > 0 or k == "Familiar" and lean.has(k))
	return _pick(open, func(k): return lean.get(k, 1.0 if lean.is_empty() else 0.0) / (1.0 + 1.2 * build.get(k, 0))) if open.size() else "Passive"
var _ways := {}
## the ways of one kind that this class may use
func ways(stone: String, sort: String) -> Array:
	var k := "%s|%s|%d" % [stone, sort, L.all.deliveries.size()]
	if not _ways.has(k) and sort == "Goes off":
		# skills that a passive sets off: only of kinds the class has
		var lean := L.many("stones", stone, "kinds").map(func(g): return g.left(g.rfind(" "))); _ways[k] = []
		for x in ["Weapon enchantment", "Conjuration", "Spell", "Summon", "Form"] + (["Special attack"] if L.yes("stones", stone, "close") else []): if lean.is_empty() or lean.has(x): _ways[k] += ways(stone, x)
	if not _ways.has(k): _ways[k] = L.names("deliveries").filter(func(d): return L.get_("deliveries", d, "sort", "Spell") == sort and allowed(stone, "deliveries", d) and (not L.all.deliveries[d].has("arm") or arms(stone, L.all.deliveries[d].arm).size() > 0))
	return _ways[k]
## the weapons of a class: melee, ranged or any
func arms(stone: String, which := "any") -> Array:
	var own := L.many("stones", stone, "weapons"); var all := L.names("weapons").filter(func(x): return own.has(x) or own.has(L.kind("weapons", x))) if own.size() else L.names("weapons")
	return all.filter(func(x): return which == "any" or ranged(x) == (which == "ranged"))
func ranged(weapon: String) -> bool: return L.kind("weapons", weapon) in ["Bow", "Crossbow"]
## the kind of any skill, also of one made before there were kinds
func sort_of(s: Dictionary) -> String:
	if s.has("sort"): return s.sort
	if s.group == "Companion": return "Familiar"
	var k := L.get_("deliveries", s.delivery, "sort", "Spell"); return "Passive" if k == "Passive" or s.get("start", {}) else "Aura" if s.get("always", false) and k != "Weapon enchantment" else k
func _draft(c: Dictionary, stone: String, sort := "") -> Dictionary:
	var q := {"crest": c, "stone": stone, "effects": [], "specials": [], "start": {}, "always": false, "sort": sort}; var lean := {}
	for g in L.many("stones", stone, "groups"): var i: int = g.rfind(" "); lean[g.left(i)] = float(g.substr(i + 1))
	if lean.is_empty(): for g in GROUPS: lean[g] = 1.0 # a stone the lists say nothing about leans nowhere
	var s := {"type": _type(c)}; q.s = s; q.look = _look(c, L.many("stones", stone, "shapes"))
	if sort == "Familiar": q.group = "Companion"; return _companion(q)
	var of := func(k: String) -> Array: return L.many("stones", stone, k)
	# a passive is either something you simply have, or a skill that goes off by itself when something happens
	var from := ways(stone, sort); var hidden := false
	if sort == "Passive":
		hidden = rng.randf() < 0.5
		if not hidden: from = ways(stone, "Goes off")
		if from.is_empty(): hidden = true; from = ways(stone, sort)
	var for_ := func(g: String) -> Array: return from.filter(func(d): var l := L.many("deliveries", d, "groups"); return l.is_empty() or l.has(g))
	lean.erase("Companion"); for g in lean.keys(): if for_.call(g).is_empty(): lean.erase(g)
	if lean.is_empty(): for g in GROUPS.slice(0, 5): if for_.call(g).size(): lean[g] = 1.0
	q.group = _pick(lean.keys(), func(g): return lean[g]); q.delivery = _pick(for_.call(q.group), func(d): return _fresh("way", d)); var D: Dictionary = L.all.deliveries.get(q.delivery, {}); q.D = D
	q.always = sort == "Aura" or hidden or sort == "Weapon enchantment" and D.has("always") and rng.randf() < 0.35; var passive: bool = sort == "Passive" or q.always; s.use = "Passive" if passive else "Active"
	if D.has("weapon") or D.has("arm"): s.weapon = _pick(arms(stone, D.get("arm", "any")), func(x): return _fresh("weapon", x)); q.arm = 1
	if D.has("creature"): q.creature = _creature(q)
	# reach
	q.reach = float(L.get_("stones", stone, "reach", "14")); if L.yes("stones", stone, "close"): q.reach = minf(q.reach, 5.0)
	var span: Array = {"melee": [1.5, 3], "short": [4, 7], "long": [7, 14]}.get(D.get("reach", "long"), [])
	if span: var top: float = minf(maxf(span[1], q.reach if span[1] > 10 else 0.0), q.reach); s.range = _between(minf(span[0], top * 0.7), top, 0.5)
	if D.get("reach") == "weapon" or D.get("arm") == "melee": s.range = minf(float(L.get_("weapons", s.weapon, "reach", "2.5")), q.reach)
	var maybe := func(k: String, p := 0.5) -> bool: var v: String = D.get(k, "no"); return v.begins_with("yes") or v.begins_with("maybe") and rng.randf() < p
	s.target = "Area" if maybe.call("area") else "Single target"
	if s.target == "Area": s.size = _between(2, 5, 0.5)
	if D.has("shot"): s.shots = _pick_n([1, 1, 1, 2, 3, 3, 4, 5]); s.speed = _between(8, 26); s.pierce = _pick_n([0, 0, 0, 1, 2, 3])
	if D.has("chain"): s.bounces = _pick_n([2, 2, 3, 4, 5])
	q.on_you = q.group in ["Support"] or q.group == "Defensive" and D.get("reach") == "self"
	s.lasting = "Continuous" if q.always or maybe.call("lasts") else "Instant"
	if s.lasting == "Continuous": s.tick = 1.0 if D.has("weapon") else _any([0.25, 0.5, 0.5, 1.0, 1.0, 1.5]); if not q.always: s.duration = _between(2, 8, 0.5)
	s.cast_way = "Channel" if not passive and s.lasting == "Continuous" and maybe.call("channel") else "One shot"
	if s.cast_way == "Channel": s.duration = minf(s.duration, 4.0)
	if s.lasting == "Instant" and maybe.call("hits", 0.35): s.hits = _pick_n([2, 2, 3, 3, 4])
	# time and cost
	if not q.always: s.cooldown = _between(2, 14, 0.5)
	if not passive:
		if rng.randf() < 0.45: s.cast = _between(0.2, 1.4, 0.1)
		if rng.randf() < 0.12: s.charges = _pick_n([2, 2, 3])
		var body: bool = D.has("travels") or D.get("reach") == "melee"; var r := rng.randf(); var pays: Array = of.call("pays")
		if pays.size() and r < 0.93:
			var k: String = pays[0] if rng.randf() < 0.7 else _any(pays); s[k] = _between(5, 20 if k == "health" else 40, 5)
		elif r < 0.09: s.health = _between(5, 20, 5)
		elif r < (0.75 if body else 0.2): s.stamina = _between(10, 35, 5)
		elif r < 0.93: s.mana = _between(5, 40, 5)
	# what it does, by its group
	var like := _likes(c, "effects"); var fx := func(test: Callable) -> void:
		var l := L.names("effects").filter(func(e): var g := L.many("effects", e, "groups"); return (g.is_empty() or g.has(q.group)) and test.call(e) and _steady(q, e) and not q.effects.any(func(x): return x.name == e))
		var own := l.filter(func(e): return like.has(e) or like.has(L.kind("effects", e)) or allowed(stone, "effects", e))
		if own.size(): l = own
		if l.size(): _effect(q, _pick(l, func(e): return _suit(q, e, like) * _fresh("effect", e)))
	var foe := func(e): return L.get_("effects", e, "on", "enemies") == "enemies"
	if D.has("gives"):
		var may := L.many("deliveries", q.delivery, "gives").filter(func(e): return L.all.effects.has(e)); _effect(q, _pick(may, func(e): return _fresh("effect", e))); q.main = "healing" if s.has("healing") else "shield" if s.has("shield") else "effect"
	else: match q.group:
		"Offensive": s.damage = 10.0; q.main = "damage"; if rng.randf() < 0.65: fx.call(foe); if rng.randf() < 0.25: fx.call(foe)
		"Control": s.damage = _any([0, 0, 4, 6, 8, 10]) * 1.0; q.main = "effect"; fx.call(foe); if rng.randf() < 0.35: fx.call(foe)
		"Defensive": fx.call(func(e): return L.yes("effects", e, "protects") and (not foe.call(e) or not q.on_you)); q.main = "shield" if s.has("shield") else "effect"; if rng.randf() < 0.3: fx.call(func(e): return foe.call(e) != q.on_you)
		"Support":
			if rng.randf() < 0.45: s.healing = 10.0
			else: fx.call(func(e): return not foe.call(e))
			q.main = "healing" if s.has("healing") else "shield" if s.has("shield") else "effect"; if rng.randf() < 0.35: fx.call(func(e): return not foe.call(e))
		"Utility": q.main = "move" if D.has("travels") else "effect"; if q.main == "effect" or rng.randf() < 0.5: fx.call(func(e): return not foe.call(e))
	var stats: Array = of.call("stats"); var odds := func(k: String, usual: float) -> float: return usual if not L.all.stones.get(stone, {}).has("reach") else 0.5 if stats.has(k) else usual * 0.3
	if s.get("damage", 0.0) > 0:
		if rng.randf() < odds.call("crit", 0.3): s.crit = _between(5, 30, 5); if rng.randf() < odds.call("critdmg", 0.4): s.critdmg = _between(160, 250, 10)
		if rng.randf() < odds.call("pen", 0.15): s.pen = _between(10, 50, 10)
		if rng.randf() < odds.call("leech", 0.12): s.leech = _between(5, 25, 5)
	if q.group in ["Offensive", "Control"] and rng.randf() < odds.call("knock", 0.22): s.knock = _any([-4, -3, -2, 1, 2, 3, 4]) * 1.0
	# the special part: when something happens, something changes. A passive without an end needs none to start it
	if passive and not q.always:
		q.start = _trigger(q, true)
		if q.start.is_empty(): q.start = {"when": "On hit", "when_says": "when you hit an enemy"}
	var n := 1 if rng.randf() < 0.75 else 2; if not hidden and rng.randf() < (0.3 if passive else 0.08): n -= 1
	for k in n: _special(q)
	return q

## how well an effect fits: the crest asks for it, and it suits the damage type, if it says which
func _suit(q: Dictionary, e: String, like: Array) -> float:
	var x := 4.0 if like.has(e) else 2.0 if like.has(L.kind("effects", e)) else 1.0; var t := L.many("effects", e, "suits"); if t.is_empty(): return x
	return x * (2.5 if t.has(q.s.type) or t.has(L.kind("damage-types", q.s.type)) else 0.04)
## something that never stops needs an effect that can be more or less strong: always a bit faster, but not always invisible
func _steady(q: Dictionary, e: String) -> bool: var d: Dictionary = L.all.effects.get(e, {}); return not q.always or d.get("on", "enemies") == "enemies" and not q.D.has("unseen") or d.has("strength") and d.get("on") == "you" or d.has("gives")
func _pick_n(a: Array) -> int: return int(_any(a))
## a class only uses what its line names. A stone with no such list uses everything; an effect, trigger or twist that no class names is open to all.
func allowed(stone: String, k: String, n: String) -> bool:
	if k in ["deliveries", "twists"] and L.yes("stones", stone, "close") and flies(k, n): return false
	var own := L.many("stones", stone, k); var sort := L.kind(k, n); if own.is_empty() or own.has(n) or own.has(sort): return true
	if k == "deliveries": return L.get_(k, n, "sort") == "Aura" or L.many(k, n, "like").any(func(x): return own.has(x))
	return not _named(k).has(n) and not _named(k).has(sort)
## whether something of it leaves the hero and hits from afar; read from what it really does in the game
func flies(k: String, n: String) -> bool:
	if not _far.has(n):
		var far := L.yes(k, n, "far")
		for row in _acts.plan(n, L.kind(k, n), 1, {"size": 3.0, "reach": 5.0}):
			if row.get("what", "") in ["hero", "none"]: continue
			for st in row.steps: if st["do"] in ["seek", "shoot", "lash", "hop", "bounce", "zip"] or st["do"] == "fly" and (st.a.is_empty() or st.a[0] > 4.0): far = true
		_far[n] = far
	return _far[n]
var _far := {}; var _acts := preload("res://spell-creator/behaviours.gd").new()
## whether a skill that is already in the library still suits its class
func suits_class(s: Dictionary) -> bool:
	if s.stone == "" or not L.all.stones.has(s.stone): return true
	if not s.has("sort"): return false # made before there were kinds: it was always some spell
	if s.group == "Companion": return true
	var k := sort_of(s); if k == "Passive": k = "Goes off" if s.get("start", {}) else "Passive"
	return ways(s.stone, k).has(s.delivery) or L.yes("deliveries", s.delivery, "unseen")
var _names := {}
## everything of one kind that some class names
func _named(k: String) -> Dictionary:
	if not _names.has(k) or _names[k][0] != L.all.stones.size():
		var d := {}; for x in L.names("stones"): for y in L.many("stones", x, k): d[y] = 1
		_names[k] = [L.all.stones.size(), d]
	return _names[k][1]
## deliveries that no class uses yet
func unused() -> Array: return L.names("deliveries").filter(func(d): return not _named("deliveries").has(d) and not _named("deliveries").has(L.kind("deliveries", d)) and L.get_("deliveries", d, "sort") != "Aura" and not L.many("deliveries", d, "like").any(func(x): return _named("deliveries").has(x)))
func _type(c: Dictionary) -> String:
	var p: String = _any(_roots(c)); var t := trait_(p, "type"); if t.is_empty(): return p
	var near: Array = L.names("damage-types").filter(func(x): return L.get_("damage-types", x, "kind") == t[0]); return _any(near) if near.size() and rng.randf() < 0.55 else t[0] # often something close to it: Ember or Ash instead of Fire
func _span(t: String) -> Array: # "3-9 damage a second" → [3, 9, " damage a second"]
	var i := t.find(" "); var r := (t if i < 0 else t.left(i)).split("-"); return [float(r[0]), float(r[-1]), "" if i < 0 else t.substr(i)]
func _effect(q: Dictionary, e: String) -> void:
	var d: Dictionary = L.all.effects.get(e, {})
	if d.has("gives"):
		if d.gives == "healing" and not q.s.has("tick"): q.s.lasting = "Continuous"; q.s.tick = _any([0.5, 1.0]); q.s.duration = _between(3, 8, 0.5); q.s.erase("hits")
		q.s[d.gives] = 10.0; q.effects.append({"name": e, "gives": d.gives}); return
	var o := {"name": e, "chance": 100.0 if q.group != "Offensive" or rng.randf() < 0.4 else _between(30, 90, 10), "foe": d.get("on", "enemies") == "enemies"}
	if d.has("strength"): var r := _span(d.strength); o.strength = _between(r[0], r[1], 1 if r[1] < 20 else 5); o.unit = r[2].strip_edges(); o.mid = (r[0] + r[1]) / 2
	if not d.has("instant"): o.top = float(d.get("longest", "8")); o.time = _between(0.5, minf(4, o.top), 0.5)
	if o.foe and d.has("strength") and "a second" in o.get("unit", "") and rng.randf() < 0.5: o.stacks = _pick_n([2, 3, 4, 5])
	q.effects.append(o)

# ------------------------------------------------------------------ triggers and twists
## what a skill has, in the words the lists use after "needs"
func _has(q: Dictionary) -> Dictionary:
	var s: Dictionary = q.s; var t := {}; var foe: bool = q.effects.any(func(e): return e.get("foe", false)) or s.get("damage", 0.0) > 0
	for x in [["active", s.use == "Active"], ["enemy", foe], ["damage", s.get("damage", 0.0) > 0], ["healing", s.has("healing")], ["crit", s.has("crit")], ["shield", s.has("shield")], ["moving", foe and q.D.has("moving")], ["oneway", not q.D.has("returns")],
		["area", foe and s.target == "Area"], ["lasting", s.lasting == "Continuous"], ["foe-effect", q.effects.any(func(e): return e.get("foe", false))], ["cost", s.has("mana") or s.has("stamina") or s.has("health")], ["free", not s.has("mana")], ["cooldown", s.get("cooldown", 0.0) >= 5]]: if x[1]: t[x[0]] = 1
	return t
func _fits(q: Dictionary, f: String, n: String) -> bool: var t := _has(q); return L.many(f, n, "needs").all(func(k): return t.has(k))
func _trigger(q: Dictionary, starts: bool, twist := "") -> Dictionary:
	var only := L.many("twists", twist, "only"); var never := L.many("twists", twist, "never"); var used: Array = q.specials.map(func(x): return x.when)
	var l := L.names("triggers").filter(func(n): return (L.yes("triggers", n, "starts") if starts else _fits(q, "triggers", n)) and (only.is_empty() or only.has(n)) and allowed(q.stone, "triggers", n) and not never.has(n) and not used.has(n) and q.start.get("when", "") != n)
	if l.is_empty(): return {}
	var n := _pick(l, func(x): return _fresh("trigger", x)); var says := L.get_("triggers", n, "says", n.to_lower()); return {"when": n, "when_says": _fill(L.get_("triggers", n, "self", says) if starts else says, q)}
func _special(q: Dictionary) -> void:
	var l := L.names("twists").filter(func(n): return allowed(q.stone, "twists", n) and _fits(q, "twists", n) and not q.specials.any(func(x): return x.do == n))
	for k in 5:
		if l.is_empty(): return
		var n := _pick(l, func(x): return _fresh("twist", x)); var t := _trigger(q, false, n); l.erase(n)
		if t: t.do = n; t.do_says = _fill(L.get_("twists", n, "says", "it " + n.to_lower()), q); q.specials.append(t); return
## {2-4} becomes a number, {nth 3-5} becomes "4th"
func _fill(t: String, q: Dictionary) -> String:
	while t.contains("{"):
		var i := t.find("{"); var j := t.find("}"); var x := t.substr(i + 1, j - i - 1); var v := x
		if x == "type": v = q.s.type.to_lower()
		elif x == "othertype": v = str(_any(L.names("damage-types").filter(func(y): return y != q.s.type))).to_lower()
		elif x.begins_with("nth "): var r := _span(x.substr(4)); var n := rng.randi_range(int(r[0]), int(r[1])); v = "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n, "th")]
		else: var r := _span(x); v = str(int(_between(r[0], r[1], 5 if r[1] > 25 else 1)))
		t = t.left(i) + v + t.substr(j + 1)
	for x in [[" 1 seconds", " 1 second"], [" 1 times", " once"], [" 1 more enemies", " 1 more enemy"]]: t = t.replace(x[0], x[1])
	return t

# ------------------------------------------------------------------ what cannot go together
## each line of combination-rules.txt and how to put a skill right. A line taken out of the file is no longer applied.
var RULES := {
	"Passives have no cast time": func(q): if q.s.use == "Passive": q.s.erase("cast"),
	"Passives have no mana, health or stamina cost": func(q): if q.s.use == "Passive": for k in ["mana", "health", "stamina"]: q.s.erase(k),
	"Passives can't channel": func(q): if q.s.use == "Passive": q.s.cast_way = "One shot",
	"Channels must last longer than an instant": func(q): if q.s.cast_way == "Channel" and q.s.lasting != "Continuous": q.s.cast_way = "One shot",
	"Tick rate needs a continuous effect": func(q): if q.s.lasting != "Continuous": q.s.erase("tick"),
	"Single target spells have no area size": func(q): if q.s.target != "Area": q.s.erase("size"),
	"Only projectiles use projectile speed and pierce": func(q): if not q.D.has("shot"): for k in ["speed", "pierce", "shots"]: q.s.erase(k),
	"Bounces need a second enemy to jump to": func(q): if q.s.get("bounces", 0) and not (_has(q).has("enemy") and q.D.has("moving")): q.s.erase("bounces"),
	"Melee spells stay short range": func(q): if q.D.get("reach") == "melee": q.s.range = minf(q.s.range, 3.0),
	"Every Offensive spell deals damage": func(q): if q.group == "Offensive" and q.s.get("damage", 0.0) <= 0: q.s.damage = 10.0,
	"Every Defensive spell prevents or absorbs damage": func(q): if q.group == "Defensive" and not q.effects.any(func(e): return L.yes("effects", e.name, "protects")): _effect(q, "Shield" if L.all.effects.has("Shield") else _any(L.names("effects"))); q.main = "shield",
	"Control spells deal low damage": func(q): if q.group == "Control": q.s.damage = minf(q.s.get("damage", 0.0), 10.0),
	"Support spells must help you or a companion": func(q): if q.group == "Support" and not q.s.has("healing") and not q.effects.any(func(e): return not e.get("foe", false)): q.s.healing = 10.0; q.main = "healing",
	"Stun and root can't be permanent": func(q): for e in q.effects: if L.yes("effects", e.name, "hard"): e.time = minf(e.time, q.s.cooldown * 0.5) if q.s.has("cooldown") else 0.5; if q.always: e.chance = minf(e.chance, 20),
	"A spell has one damage type unless a twist changes it": func(q): if not q.s.type is String: q.s.type = q.s.type[0],
	"No more than two effects per spell": func(q): q.effects = q.effects.slice(0, 2),
	"No more than two twists per spell": func(q): q.specials = q.specials.slice(0, 2),
	"A spell can't trigger itself forever": func(q): q.specials = q.specials.filter(func(x): return not (x.do in ["Resets its cooldown", "Copies your last spell"] and x.when in ["On cast", "On hit"]) and not (L.yes("twists", x.do, "again") and L.yes("triggers", x.when, "often"))),
	"A refund can't return more than the spell cost": func(q): q.specials = q.specials.filter(func(x): return L.kind("twists", x.do) != "Refunds its cost" or _has(q).has("cost")),
	"Opposite effects can't share a target, such as slow and haste": func(q): var on := {}; q.effects = q.effects.filter(func(e): on["%s %s" % [e.name, e.get("foe", false)]] = 1; return not on.has("%s %s" % [L.get_("effects", e.name, "opposite", "-"), e.get("foe", false)])),
}
func _rules(q: Dictionary) -> void: for r in L.names("combination-rules"): if RULES.has(r): RULES[r].call(q)
## lines in the file that this code does not know how to apply yet
func untaught() -> Array: return L.names("combination-rules").filter(func(r): return not RULES.has(r))

# ------------------------------------------------------------------ balance
## what a skill is worth, in points of power-budget.txt. A passive that never stops is measured over 5 seconds.
func points(q: Dictionary) -> float:
	if q.group == "Companion": return q.attacks.reduce(func(n, a): return n + _attack_points(a), 0.0)
	var s: Dictionary = q.s; var P := func(k: String, o := 10.0) -> float: return L.cost(k, o)
	var p := 0.0
	var times: float = s.get("hits", 1); if s.lasting == "Continuous": times = (5.0 if q.always else s.duration) / s.get("tick", 1.0) * 0.8
	var blow: float = s.get("damage", 0.0) * times * P.call("10 damage", 20) / 10; p += blow
	p += s.get("healing", 0.0) * times * P.call("10 healing", 25) / 10 + s.get("shield", 0.0) * P.call("10 shield", 18) / 10
	var wide: bool = s.target == "Area"; if wide: p += P.call("Area instead of single target", 30) * s.size / 3
	p += (s.get("shots", 1) - 1) * maxf(P.call("Each extra projectile", 15), blow * 0.5) + s.get("pierce", 0) * P.call("Each pierce", 8) + s.get("bounces", 0) * maxf(P.call("Each bounce", 12), blow * 0.35)
	if q.D.has("travels"): p += s.range * P.call("1 meter of movement", 5)
	elif s.get("range", 0.0) > 7: p += P.call("Long range", 10)
	p += s.get("crit", 0.0) / 10 * P.call("10% critical chance") + maxf(0, s.get("critdmg", 150.0) - 150) / 10 * P.call("10% critical damage", 4) + s.get("pen", 0.0) / 10 * P.call("10% armor penetration", 8) + s.get("leech", 0.0) / 10 * P.call("10% life steal", 20)
	p += absf(s.get("knock", 0.0)) * P.call("1 meter of knockback or pull", 6) + (s.get("charges", 1) - 1) * P.call("Each extra charge", 20)
	for e in q.effects:
		if e.has("gives"): continue
		var v: float = (P.call("1 second of " + e.name) * e.time if e.has("time") else P.call(e.name, 20)) * e.chance / 100 * (e.strength / e.mid if e.has("strength") else 1.0) * (1.3 if wide and e.foe else 1.0) * (1 + 0.2 * (e.get("stacks", 1) - 1)); p += v * (2.0 if q.always else 1.0)
	p += q.specials.size() * P.call("A twist", 25); if s.cast_way == "Channel": p += P.call("Channeling", -15)
	p += s.get("mana", 0.0) / 10 * P.call("10 mana cost", -10) + s.get("health", 0.0) / 10 * P.call("10 health cost", -20) + s.get("stamina", 0.0) / 10 * P.call("10 stamina cost", -10) + s.get("cast", 0.0) * P.call("1 second of cast time", -25)
	if s.has("cooldown"): p += (s.cooldown - 5) / 5 * P.call("5 extra seconds of cooldown", -20)
	return p
func _balance(q: Dictionary) -> bool:
	if q.group == "Companion": return true
	var s: Dictionary = q.s; q.budget = L.cost("Passive skill budget", 60) if s.use == "Passive" else L.cost("Active skill budget", 100)
	if s.get("damage", 0.0) <= 0 and not s.has("healing") and q.main != "damage": s.erase("tick")
	if s.has("cooldown"): s.cooldown = maxf(s.cooldown, _least(q))
	for k in 60:
		if _main(q): break
		if not _loosen(q): return false
	# the last few points: the cooldown, or the size of something that never stops
	for k in 80:
		var off: float = points(q) - q.budget; if absf(off) <= 2.5: break
		if s.has("cooldown"):
			var least := _least(q); var cd := clampf(snappedf(s.cooldown + off / 4.0, 0.5), least, maxf(24, least)); if cd != s.cooldown: s.cooldown = cd; continue
		if off < 0:
			var paid := false
			for c in ["mana", "stamina", "health", "cast"]:
				if not s.has(c): continue
				s[c] = snappedf(s[c] - (0.1 if c == "cast" else 5.0), 0.1); paid = true
				if s[c] <= 0.01: s.erase(c)
				break
			if paid: continue
			if s.use == "Active" and s.get("charges", 1) < 3 and off < -15: s.charges = s.get("charges", 1) + 1; continue
		var e: Array = q.effects.filter(func(x): return x.has("strength")); if e.size() and (off > 0 and e[0].strength > e[0].mid * 0.4 or off < 0 and e[0].strength < e[0].mid * 1.8): e[0].strength += -signf(off); continue
		if s.has("size") and (off > 0 and s.size > 1.5 or off < 0 and s.size < 9): s.size += 0.5 * -signf(off); continue
		break
	return absf(points(q) - q.budget) <= 6
func _shrink(q: Dictionary, e: Dictionary) -> void:
	if e.has("time") and e.time > 1: e.time -= 0.5; return
	q.effects.erase(e)
	if e.has("gives"): q.s.erase(e.gives)
## the shortest cooldown that makes sense: nothing may still be running when it can be used again
func _least(q: Dictionary) -> float:
	var n: float = maxf(1.0, q.s.get("duration", 0.0) + 1)
	for e in q.effects: if e.has("time"): n = maxf(n, e.time * 2 if L.yes("effects", e.name, "hard") else e.time + 1)
	return n
## give the skill's main job all the points that are left; false when there are too few for it to be worth having
func _main(q: Dictionary) -> bool:
	var s: Dictionary = q.s; var lo := 0.0; var hi := 0.0; var step := 1.0; var put: Callable
	match q.main:
		"damage", "healing", "shield": var many_: bool = s.lasting == "Continuous" and q.main != "shield"; lo = (3.0 if many_ else 8.0) / s.get("hits", 1); step = 0.5 if many_ else 1.0; hi = 90.0; put = func(v): s[q.main] = v
		"move": lo = 3.0; hi = minf(14, q.reach); step = 0.5; put = func(v): s.range = v
		_:
			var e: Dictionary = q.effects.filter(func(x): return not x.has("gives"))[0] if q.effects.any(func(x): return not x.has("gives")) else {}; if e.is_empty(): return false
			if not e.has("time"): return points(q) <= q.budget + 20
			if q.always and not e.foe and e.has("strength"):
				# always there: it can only be stronger or weaker
				e.time = 5.0; lo = 3.0; hi = e.mid * 2; put = func(v): e.strength = v
			else: lo = 0.5 if e.top < 4 else 1.5; hi = e.top; step = 0.5; put = func(v): e.time = v
	put.call(snappedf(lo, step) if snappedf(lo, step) > 0 else step); if points(q) > q.budget + 2: return false
	var v := snappedf(lo, step)
	while v + step <= hi:
		put.call(v + step)
		if points(q) > q.budget: break
		v += step
	put.call(maxf(v, step)); return true
## too expensive: give something up, or ask more for it
func _loosen(q: Dictionary) -> bool:
	var s: Dictionary = q.s; var w := []
	if s.has("cooldown") and s.cooldown < 18: w.append_array([func(): s.cooldown += 2, func(): s.cooldown += 1])
	if s.has("mana") and s.mana < 50: w.append(func(): s.mana += 5)
	if s.has("stamina") and s.stamina < 45: w.append(func(): s.stamina += 5)
	for k in ["crit", "critdmg", "pen", "leech", "knock", "charges", "pierce"]: if s.has(k): w.append(func(): s.erase(k))
	if s.get("shots", 1) > 1: w.append(func(): s.shots -= 1)
	if s.has("size") and s.size > 2: w.append(func(): s.size -= 0.5)
	if s.has("duration") and s.duration > 2: w.append(func(): s.duration -= 0.5)
	if s.has("tick") and s.tick < 2: w.append(func(): s.tick = minf(2, s.tick * 2))
	if s.get("bounces", 0) > 2: w.append(func(): s.bounces -= 1)
	for e in q.effects.slice(1): w.append(_shrink.bind(q, e))
	if q.main in ["damage", "healing", "shield", "move"] and q.effects.size() and not q.effects[0].has("gives"): w.append(func(): if q.effects[0].has("time") and q.effects[0].time > 0.5: q.effects[0].time -= 0.5)
	if w.is_empty():
		if q.specials.size(): q.specials.pop_back(); return true
		return false
	_any(w).call(); return true

# ------------------------------------------------------------------ companions: a creature with three attacks of its own
func _companion(q: Dictionary) -> Dictionary:
	var c: Dictionary = q.crest; q.main = "damage"; q.delivery = "Summon"; q.D = L.all.deliveries.get("Summon", {}); q.creature = _creature(q); q.budget = L.cost("Companion budget", 75); q.always = true
	q.s.merge({"use": "Passive", "cast_way": "One shot", "target": "Single target", "lasting": "Continuous", "tick": 1.0}); q.attacks = []; var like := _likes(c, "effects")
	var ways := L.names("deliveries").filter(func(d): return L.many("deliveries", d, "groups").has("Companion") and not L.all.deliveries[d].has("arm"))
	for i in 3:
		var a := {"type": _type(c), "look": _look(c)}; a.delivery = _pick(ways, func(d): return _fresh("attack", d)); ways.erase(a.delivery); a.every = [_between(1, 2, 0.5), _between(2.5, 4, 0.5), _between(5, 8, 0.5)][i]; a.range = 2.0 if L.get_("deliveries", a.delivery, "reach") == "melee" else _between(5, 10, 0.5); a.area = L.get_("deliveries", a.delivery, "area") in ["yes", "maybe"] and i > 0
		var fx := L.names("effects").filter(func(e): return L.many("effects", e, "groups").has("Companion") and not q.attacks.any(func(b): return b.get("effect", {}).get("name", "") == e))
		if i or rng.randf() < 0.5: var h := {"effects": [], "group": "Companion", "s": q.s}; _effect(h, _pick(fx, func(e): return _suit(q, e, like) * _fresh("effect", e))); a.effect = h.effects[0]; a.effect.erase("stacks"); a.effect.time = minf(a.effect.time, [1.0, 2.0, 3.0][i] if not L.yes("effects", a.effect.name, "hard") else 0.5 * maxi(i, 1)); a.effect.chance = [30.0, 60.0, 100.0][i]
		a.damage = 1.0; var share: float = (q.budget - q.attacks.reduce(func(n, b): return n + _attack_points(b), 0.0)) / (3 - i)
		while a.damage < 80 and _attack_points(a) < share: a.damage += 0.5
		q.attacks.append(a)
	return q
## the creature that suits the crest: a Dragon crest calls a drake or a lizard. What the class likes comes second.
func _creature(q: Dictionary) -> String:
	var fit := func(x: String) -> float:
		var suits := L.many("creatures", x, "suits"); var sum := 0.0; var of: Array = [q.crest.name] + q.crest.from
		for i in of.size():
			var weight := 1.0 if i == 0 else 0.35
			if of[i] == x: sum += 9.0 * weight
			var at := suits.find(of[i]); if at >= 0: sum += (7.0 - mini(at, 4)) * weight
			for id in trait_(of[i], "ideas"): if suits.has(id): sum += 0.8 * weight
		return (0.02 + sum * sum) * (1.6 if L.many("stones", q.stone, "creatures").has(x) else 1.0) * _fresh("creature", x)
	return _pick(L.names("creatures"), fit)
func _attack_points(a: Dictionary) -> float: # over 5 seconds
	var p: float = a.damage * L.cost("10 damage", 20) / 10 * (1.5 if a.area else 1.0)
	if a.has("effect"): p += L.cost("1 second of " + a.effect.name) * a.effect.time * a.effect.chance / 100 * (a.effect.strength / a.effect.mid if a.effect.has("strength") else 1.0)
	return p * 5 / a.every * 0.7

# ------------------------------------------------------------------ alike or not
## everything a player would recognise a skill by, and how much each counts
func marks(q: Dictionary) -> Dictionary:
	var m := {"group " + q.group: 1.0, "kind " + q.sort: 0.5, "way " + q.delivery: 2.0, "sort " + L.kind("deliveries", q.delivery): 1.0, "type " + q.s.type: 1.0, "shape " + q.look.shape: 2.0, "motion " + q.look.motion: 1.5, "word " + q.look.words[0]: 1.0, "use " + q.s.use: 0.5, "span " + q.s.lasting: 0.5, "aim " + q.s.target: 0.5}
	if q.D.has("unseen"): for k in m.keys(): if k.get_slice(" ", 0) in ["shape", "motion", "word", "type"]: m.erase(k) # nobody sees these
	if q.s.has("weapon"): m["weapon " + q.s.weapon] = 2.0
	if q.start: m["trigger " + q.start.when] = 2.0
	for e in q.effects: m["effect " + e.name] = 2.0
	for x in q.specials: m["twist " + x.do] = 3.0; m["trigger " + x.when] = 1.5
	if q.has("creature"): m["creature " + q.creature] = 4.0 if q.group == "Companion" else 2.0
	if q.group == "Companion": for a in q.attacks: m["attack " + a.delivery] = 1.5; if a.has("effect"): m["effect " + a.effect.name] = 1.0
	return m

# ------------------------------------------------------------------ the look: settings for the artwork, not used yet
func _look(c: Dictionary, fits := []) -> Dictionary:
	var like := _likes(c, "looks"); var w := func(x): return (3.0 if like.has(x) else 1.0) * _fresh("word", x)
	var a := _pick(L.names("look-words"), w); var b := _pick(L.names("look-words").filter(func(x): return x != a), w); var p := parents(c)
	var shapes := L.names("art-shapes"); var sh := _pick(shapes, func(x): return (4.0 if fits.has(x) else 1.0) * _fresh("shape", x)); var mo := L.names("art-motions"); var mind := _likes(c, "ideas") + [a.to_lower(), b.to_lower()]; var m := _pick(mo, func(x): return (3.0 if L.many("art-motions", x, "suits").any(func(z): return mind.has(z)) else 1.0) * _fresh("motion", x))
	return {"shape": sh, "shape_2": _any(shapes.filter(func(x): return x != sh)), "shape_2_amount": _between(0, 0.6, 0.05), "bend": _between(-0.6, 0.6, 0.05), "stretch": _between(0.6, 1.7, 0.05), "copies": _any([1, 1, 1, 2, 3, 4, 5, 6]),
		"words": [a, b], "word_strength": [_between(0.5, 1, 0.05), _between(0.2, 0.7, 0.05)], "motion": m, "motion_2": _any(mo.filter(func(x): return x != m)), "wind_up": _between(0.1, 0.45, 0.05), "peak": _between(0.5, 0.8, 0.05), "fade": _between(0.1, 0.5, 0.05),
		"color": p[0] if rng.randf() < 0.5 else p[-1], "color_2": p[-1] if rng.randf() < 0.5 else p[0], "seed": rng.randi()}

# ------------------------------------------------------------------ words
func _finish(q: Dictionary, c: Dictionary, stone: String, attempt: int) -> Dictionary:
	var s: Dictionary = q.s; var out := {"id": c.id + "|" + key(stone), "crest": c.id, "crest_name": c.name, "stone": stone, "attempt": attempt, "group": q.group, "sort": q.sort, "delivery": q.delivery, "always": q.always, "weapon": s.get("weapon", ""), "crest_from": parents(c), "effects": q.effects, "specials": q.specials, "start": q.start, "look": q.look, "points": roundi(points(q)), "budget": roundi(q.budget), "marks": marks(q), "alike": q.alike[1], "alike_to": q.alike[0]}
	if q.has("creature"): out.creature = q.creature
	if s.get("weapon", ""): out.weapon_reach = float(L.get_("weapons", s.weapon, "reach", "2.5")); out.ranged = ranged(s.weapon)
	if q.group == "Companion": out.attacks = q.attacks; for a in q.attacks: a.name = _name(q, a.delivery, a.look); a.text = _attack_text(a)
	out.name = _name(q, q.delivery, q.look); out.stats = _stats(q); out.text = _text(q); return out
func _name(q: Dictionary, way: String, look: Dictionary) -> String:
	var p := _roots(q.crest); var nouns := L.many("deliveries", way, "words"); if nouns.is_empty(): nouns = [way]
	if q.D.has("conjured") and way == q.delivery: nouns = L.many("weapons", q.s.weapon, "words") if L.many("weapons", q.s.weapon, "words").size() else [q.s.weapon]
	var st := L.many("stones", q.stone, "words"); if st.is_empty(): st = [q.stone]
	if q.group == "Companion" and way == q.delivery: nouns = [q.creature]
	var n := ""
	for k in 200:
		var adj: String = _any(_adj(_any(p)) + [look.words[0]]); var noun: String = _any(_noun(_any(p))); var way_: String = _any(nouns); var w: String = _any(st)
		n = _any(["%s %s" % [adj, way_], "%s %s" % [noun, way_], "%s of the %s %s" % [way_, adj, look.shape], "%s %s" % [adj, w], "%s of %s" % [w, noun], "The %s %s" % [adj, look.shape if q.group != "Companion" else way_], "%s's %s" % [noun, way_], "%s %s %s" % [adj, look.shape, way_]])
		if q.group == "Companion" and way == q.delivery and not n.contains(q.creature): continue
		var ws := Array(n.to_lower().replace("'s", "").split(" ")); if ws.any(func(x): return x != "the" and ws.count(x) > 1): continue
		if not lib.names.has(n): break
	return n
func _num(v: float) -> String: return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))
func _a(t: String) -> String: return ("an " if t[0].to_lower() in ["a", "e", "i", "o", "u"] else "a ") + t
const MANY := {"mouse": "mice", "wolf": "wolves", "goose": "geese", "octopus": "octopuses", "squid": "squid", "pike": "pike", "koi": "koi", "shark": "sharks", "homunculus": "homunculi", "phoenix": "phoenixes", "jellyfish": "jellyfish", "starfish": "starfish", "leaf": "leaves", "tooth": "teeth", "fish": "fish", "antler": "antlers"}
func _plural(t: String) -> String:
	for k in MANY: if t == k or t.ends_with(" " + k): return t.trim_suffix(k) + MANY[k]
	return t.left(-1) + "ies" if t.ends_with("y") and not t.right(2)[0] in ["a", "e", "o", "u"] else t + ("es" if t.ends_with("s") or t.ends_with("x") or t.ends_with("ch") or t.ends_with("sh") else "s")
func _things(q: Dictionary, look: Dictionary) -> Array: # [one, many]
	var t: String = "%s, %s %s" % [look.words[0].to_lower(), look.words[1].to_lower(), "%s"]; var sh: String = look.shape.to_lower(); var n: int = q.get("shots", 1); var many_: String = t % _plural(sh); return ["%d %s" % [n, many_] if n > 1 else _a(t % sh), many_]
func _clause(way: String, th: Array, always := false) -> String:
	var t := L.get_("deliveries", way, "always" if always else "says", "use {thing} as a " + way.to_lower()); return t.replace("{things}", th[1]).replace("{thing}", th[0])
func _cap(t: String) -> String: return t.left(1).to_upper() + t.substr(1)
func _effect_text(e: Dictionary, wide := false, once := false) -> String:
	var v := L.get_("effects", e.name, "says", e.name.to_lower()); var t := "%s%% chance to " % _num(e.chance) if e.chance < 100 else ""; var how := ""
	if e.has("strength"): how = " (%s%s%s)" % [_num(e.strength), "" if e.unit.begins_with("%") else " ", e.unit]
	if e.get("always", false): return "You always have %s%s." % [v, how]
	if e.foe: return "%s%s %s%s%s%s%s." % [_cap(t) if t else "", v if t else _cap(_plural(v)), "them" if wide else "the target", " for %s s" % _num(e.time) if e.has("time") else "", how, ", up to %d stacks" % e.stacks if e.has("stacks") else "", ", only the first time it touches them" if once and not e.has("strength") else ""]
	if not e.has("time"): return "It removes every bad effect from you." if v == "cleanse" else "You gain %s." % v
	return "%s%s for %s s%s." % ["You gain " if not t else t.replace("to ", "to gain "), v, _num(e.time), how]
func _text(q: Dictionary) -> String:
	var s: Dictionary = q.s; var th := _things(s, q.look); var o := PackedStringArray()
	if q.group == "Companion":
		return "%s, %s %s of %s, marked with %s, is always at your side and fights on its own, whatever else you do. Its attacks are %s." % [_cap(_a(q.look.words[0].to_lower())), q.look.words[1].to_lower(), q.creature.to_lower(), q.crest.name.to_lower(), _a(q.look.shape.to_lower()), "%s, %s and %s" % q.attacks.map(func(a): return a.name)]
	var act := _clause(q.delivery, th, q.always).replace("{weapon}", _a(s.get("weapon", "weapon").to_lower())).replace("{arm}", s.get("weapon", "weapon").to_lower()).replace("{creatures}", _plural(q.get("creature", "creature").to_lower())).replace("{creature}", _a(q.get("creature", "creature").to_lower())).replace("{type}", s.type.to_lower()).replace("{crest}", q.crest.name.to_lower()).replace("{words}", "%s and %s" % [q.look.words[0].to_lower(), q.look.words[1].to_lower()])
	if s.get("shots", 1) > 1: for w in [["that hunts its target", "that hunt their target"], ["that glances", "that glance"], ["that nails", "that nail"], ["that splits", "that split"], ["that curves around and strikes", "that curve around and strike"]]: act = act.replace(w[0], w[1])
	if q.start: act = "%s, %s" % [q.start.when_says, act]
	if s.cast_way == "Channel": act += " for as long as you hold it, up to %s s" % _num(s.duration)
	elif s.has("duration"): act += ". It lasts %s s" % _num(s.duration)
	o.append(_cap(act) + "."); var often := "" if s.lasting != "Continuous" else " every %s s" % _num(s.tick) if s.get("tick", 1.0) != 1 else " every second"; var many_: int = s.get("hits", 1)
	var who: String = "every enemy within %s m" % _num(s.size) if s.target == "Area" else "one enemy"; if s.get("bounces", 0): who = "an enemy, then leaps to %d more" % s.bounces
	var arm: bool = q.D.has("weapon"); if arm: often = " with each hit"
	if not arm and s.get("damage", 0.0) > 0: o.append("It deals %s %s damage%s to %s%s." % [_num(s.damage), s.type.to_lower(), " %d times" % many_ if many_ > 1 else "", who, often])
	if arm and s.get("damage", 0.0) > 0: o.append("Each hit %s deals %s%s %s damage to %s." % ["with it" if q.D.has("conjured") else "of your weapon", _num(s.damage), "" if q.D.has("conjured") else " extra", s.type.to_lower(), who])
	if s.has("healing"): o.append("It heals you for %s%s%s." % [_num(s.healing), often, " %d times" % many_ if many_ > 1 else ""])
	if s.has("shield"): o.append("It gives you a shield of %s%s." % [_num(s.shield), ", which grows back 8 s after it breaks" if q.always else ""])
	for e in q.effects: if not e.has("gives"): o.append(_effect_text(e.merged({"always": q.always and not e.foe}), s.target == "Area", s.lasting == "Continuous"))
	if s.get("knock", 0.0) != 0: o.append("It %s enemies %s m." % ["pushes" if s.knock > 0 else "pulls", _num(absf(s.knock))])
	for x in q.specials: o.append("%s, %s." % [_cap(x.when_says), x.do_says])
	return " ".join(o)
func _attack_text(a: Dictionary) -> String:
	var t := "%s: %s %s damage%s" % [_cap(_clause(a.delivery, _things({}, a.look))), _num(a.damage), a.type.to_lower(), " to everyone it catches" if a.area else ""]; return t + ". " + _effect_text(a.effect, a.area) if a.has("effect") else t + "."
## the locked stats this skill uses, in their order, ready to read
func _stats(q: Dictionary) -> Dictionary:
	var s: Dictionary = q.s.duplicate(); var out := {}; var real: Array = q.effects.filter(func(e): return not e.has("gives"))
	if q.group == "Companion":
		s.damage = q.attacks.reduce(func(n, a): return n + a.damage / a.every, 0.0); return {STATS.use: "Passive", STATS.cast_way: "One shot", STATS.target: "Single target and area" if q.attacks.any(func(a): return a.area) else "Single target", STATS.lasting: "Continuous", STATS.type: s.type, STATS.damage: _num(snappedf(s.damage, 0.1)) + " a second in all"}
	if s.get("damage", 0.0) <= 0: s.erase("damage"); s.erase("type")
	if s.has("damage") and not s.has("critdmg") and s.has("crit"): s.critdmg = 150.0
	if q.always: real = real.map(func(e): return e if e.foe else e.merged({"time": "always"}, true))
	if q.D.has("unseen"): s.erase("size"); s.erase("range"); s.target = "Single target"
	if s.target == "Single target" and not s.has("bounces") and s.get("shots", 1) == 1: s.targets = 1
	for k in [["chance", "chance", "%"], ["strength", "strength", ""], ["effect_time", "time", " s"], ["stacks", "stacks", ""]]:
		var l := real.filter(func(e): return e.has(k[1])).map(func(e): return "%s always" % e.name if e[k[1]] is String else "%s %s%s" % [e.name, _num(e[k[1]]), k[2] if k[0] != "strength" else e.unit if e.unit.begins_with("%") else " " + e.unit]); if l.size(): s[k[0]] = ", ".join(l)
	var unit := {"crit": "%", "critdmg": "%", "pen": "%", "leech": "%", "range": " m", "size": " m", "speed": " m a second", "cooldown": " s", "cast": " s", "duration": " s", "tick": " s"}
	for k in STATS:
		if not s.has(k) or (s[k] is float or s[k] is int) and s[k] == 0: continue
		var v = s[k]; out[STATS[k]] = v if v is String else ("%s m %s" % [_num(absf(v)), "pushed" if v > 0 else "pulled"] if k == "knock" else "each hit of the weapon" if k == "tick" and q.D.has("weapon") else ("every " if k == "tick" else "") + _num(v) + unit.get(k, ""))
	return out
