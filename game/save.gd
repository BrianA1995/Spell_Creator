extends Node
## The player's character, build and settings, kept in user://profile.json.
const FILE := "user://profile.json"
const START := {
	"sex": "m", "skin": "As drawn", "hair": "swept", "hair_color": "Chestnut", "dye": "As drawn", "dye_legs": "As drawn", "weapon": "sword",
	"gear": {"head": "", "top": "top_tunic", "bottom": "bottom_trousers", "boots": "boots", "hands": ""},
	"crests": ["fire", "water"], "stones": [["barbarian", "mage", "companion"], ["ranger", "mage", "guardian"], ["barbarian", "ranger", "rogue"]],
	"friends": {}, # crest -> how its companion looks and fights (Data.friend)
	"best_wave": 0, "best_gold": 0, "wins": 0,
	"set": {"music": 0.6, "sfx": 0.8, "shake": 1.0, "auras": 0.35, "difficulty": 1, "numbers": true, "hold": true, "fullscreen": false},
	"binds": {},
}
var p: Dictionary
var test := false # the automated check never touches the player's file

func _enter_tree() -> void:
	p = START.duplicate(true)
	if FileAccess.file_exists(FILE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if d is Dictionary: _merge(p, d)
	_check()

func _merge(to: Dictionary, from: Dictionary) -> void:
	for k in from:
		if to.get(k) is Dictionary and from[k] is Dictionary and k != "binds": _merge(to[k], from[k])
		else: to[k] = from[k]

## an older save may name things that no longer exist: fall back instead of breaking
func _check() -> void:
	for i in 2:
		if not Data.crests.has(p.crests[i]) or Data.crests[p.crests[i]].from: p.crests = START.crests.duplicate()
	if p.crests[0] == p.crests[1]: p.crests = START.crests.duplicate()
	for row in p.stones:
		if row.size() != 3 or row.any(func(s): return not Data.stones.has(s)): p.stones = START.stones.duplicate(true); break
	if not p.friends is Dictionary: p.friends = {}
	if not Data.hero.arms.has(p.weapon): p.weapon = "sword"
	fit_gear()

## what fits one body may have another name on the other: swap to the same slot's first piece
func fit_gear() -> void:
	var wear: Array = Data.hero.wear[p.sex]
	for slot in p.gear:
		var id: String = p.gear[slot]
		if id != "" and not wear.any(func(w): return w.id == id): p.gear[slot] = wear.filter(func(w): return w.slot == slot)[0].id
	if p.hair != "" and not Data.hero.hair[p.sex].any(func(h): return h.id == p.hair): p.hair = Data.hero.hair[p.sex][0].id

func store() -> void:
	if test: return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(p, "\t"))
