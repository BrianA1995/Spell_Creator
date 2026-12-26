extends RefCounted
## Reads the lists: one option per line, "Name" or "Name: key value, value; key value". Nothing about spells is known here.
## "kind X" makes it a sort of X: everything the line does not say itself comes from X, and who may use X may use it too.
const DIR := "res://spell-creator/"
const FILES := ["effects", "damage-types", "deliveries", "triggers", "twists", "crests", "formed-crests", "stones", "combination-rules", "look-words", "weapons", "art-shapes", "art-motions", "creatures"]
var all := {} # file -> { name -> { key -> text } }, in the order of the file
var price := {} # power-budget.txt, in small letters -> points

func _init() -> void:
	for f in FILES: all[f] = _read(f); _inherit(all[f])
	for l in _lines("power-budget"): var i: int = l.rfind(":"); price[l.left(i).strip_edges().to_lower()] = float(l.substr(i + 1))
	for e in all.effects: # an effect may bring its own price; one of a kind costs what its kind costs
		var d: Dictionary = all.effects[e]; var k: String = d.get("kind", ""); var low: String = e.to_lower(); var line := low if d.has("instant") else "1 second of " + low
		if not price.has(line): price[line] = float(d.cost) if d.has("cost") else price.get(k.to_lower() if d.has("instant") else "1 second of " + k.to_lower(), 10.0)

func _lines(f: String) -> Array:
	return Array(FileAccess.get_file_as_string(DIR + f + ".txt").split("\n")).map(func(l): return l.strip_edges()).filter(func(l): return l != "" and not l.begins_with("#"))
func _read(f: String) -> Dictionary:
	var out := {}
	for l in _lines(f):
		var i: int = -1 if f == "combination-rules" else l.find(":"); var d := {}
		if i >= 0:
			for part in l.substr(i + 1).split(";", false): var q: String = part.strip_edges(); var k := q.find(" "); d[q if k < 0 else q.left(k)] = "" if k < 0 else q.substr(k + 1).strip_edges()
		out[l if i < 0 else l.left(i).strip_edges()] = d
	return out

func _inherit(d: Dictionary) -> void:
	for n in d: var k: String = d[n].get("kind", ""); if d.has(k) and k != n: d[n].merge(d[k])
## what it is a sort of; itself, when the line does not say
func kind(f: String, n: String) -> String: return get_(f, n, "kind", n)
func names(f: String) -> Array: return all[f].keys()
## one setting of one option, or `other` where the line does not say
func get_(f: String, n: String, key: String, other := "") -> String: return all[f].get(n, {}).get(key, other)
func many(f: String, n: String, key: String) -> Array: return Array(get_(f, n, key).split(",", false)).map(func(s): return s.strip_edges())
func yes(f: String, n: String, key: String) -> bool: return get_(f, n, key).begins_with("yes")
func cost(line: String, other := 10.0) -> float: return price.get(line.to_lower(), other)
