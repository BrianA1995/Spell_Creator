extends RefCounted
## Every crest and skill discovered so far. A combination that is in here is never made again: it is what it is.
const PLACE := "res://spell-creator/library.json"
var path := PLACE # "" keeps nothing (for checks)
var crests := {} # "fire+water" -> { id, name, from }
var skills := {} # "fire+water|mage" -> the skill
var attempts := {} # combination -> how often it was thrown away
var notes: Array = [] # what was wrong with the ones thrown away
var names := {}
var _count := {} # "way Beam" -> how many skills use it
var _where := {} # the same -> the skills that do
var _weight := {} # skill -> sum of its marks
var _kinds := {} # "way" -> [uses, different ones]

func _init(p := PLACE) -> void:
	path = p; if path == "" or not FileAccess.file_exists(path): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary: DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".broken")); push_warning("The library could not be read; a copy is kept beside it."); return
	crests = d.get("crests", {}); attempts = d.get("attempts", {}); notes = d.get("notes", [])
	for s in d.get("skills", {}).values(): _add(s)
func store() -> void:
	if path == "": return
	var f := FileAccess.open(path, FileAccess.WRITE); if f: f.store_string(JSON.stringify({"crests": crests, "skills": skills, "attempts": attempts, "notes": notes}, "\t", false))

## empties everything. What was there is kept once, beside it, as library-before-reset.json. False when that copy could not be made.
func reset() -> bool:
	if path != "" and FileAccess.file_exists(path) and DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path.get_basename() + "-before-reset.json")) != OK: return false
	for d in [crests, skills, attempts, names, _count, _where, _weight, _kinds]: d.clear()
	notes.clear(); store(); return true

func _add(s: Dictionary) -> void:
	skills[s.id] = s; names[s.name] = s.id; var sum := 0.0; for a in s.get("attacks", []): names[a.name] = s.id
	for m in s.marks:
		sum += s.marks[m]; _count[m] = _count.get(m, 0) + 1; var k: String = m.get_slice(" ", 0); if not _kinds.has(k): _kinds[k] = [0, 0]
		_kinds[k][0] += 1; if not _where.has(m): _where[m] = {}; _kinds[k][1] += 1
		_where[m][s.id] = 1
	_weight[s.id] = sum
func _drop(id: String) -> void:
	var s: Dictionary = skills[id]; names.erase(s.name); for a in s.get("attacks", []): names.erase(a.name)
	for m in s.marks: _count[m] -= 1; _kinds[m.get_slice(" ", 0)][0] -= 1; _where[m].erase(id)
	_weight.erase(id); skills.erase(id)
func discover(c: Dictionary, s: Dictionary) -> void:
	if c.from.size(): crests[c.id] = c
	if s: _add(s)
## a combination whose crest is formed anew: its old skills stay in the library, out of the way
func retire(crest: String) -> void:
	for s in skills.values().filter(func(x): return x.crest == crest): _drop(s.id); s.id = "old|" + s.id; s.crest = "old|" + crest; _add(s)
	crests.erase(crest)
## one skill that no longer suits its class: it stays in the library, out of the way
func shelve(id: String) -> void: var s: Dictionary = skills[id]; _drop(id); s.id = "old|" + id; s.crest = "old|" + s.crest; _add(s)
## thrown away, with the reason; the next try of this combination comes out different
func reject(id: String, why: String, what: String) -> void: notes.append({"skill": id, "name": skills[id].name, "text": skills[id].text, "why": why, "what": what}); attempts[id] = attempts.get(id, 0) + 1; _drop(id)

## how much more than its share something is used: 1 is average
func used(kind: String, n: String, of := 20) -> float: var k: Array = _kinds.get(kind, [0, 0]); return _count.get(kind + " " + n, 0) / maxf(1.0, float(k[0]) / of) if k[0] else 0.0
## the most similar known skill: [its id, 0 … 1]
func closest(marks: Dictionary) -> Array:
	var got := {}; var sum := 0.0
	for m in marks: sum += marks[m]; var w: float = marks[m]; for id in _where.get(m, {}): got[id] = got.get(id, 0.0) + w
	var best := ""; var top := 0.0
	for id in got: var a: float = got[id] / maxf(sum + _weight[id] - got[id], 0.1); if a > top: top = a; best = id
	return [best, top]
