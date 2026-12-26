extends Node
## Everything the pixel-yak export provides: art sheets, the generated spellbook, the hero's frames and colours.
const DIR := "res://assets/"
var art: Dictionary
var book: Dictionary
var hero: Dictionary
var looks: Dictionary
var crests := {}
var skills := {}
var arts := {} # the companions' attacks
var stones := {}
var world: Node2D # the running arena, or null
var _tex := {}
var ui_theme: Theme
var font: Font

const STATUS_TEXT := {
	"dot": "hurts every second", "slow": "slows, 6% a stack", "shock": "at 5 stacks it discharges into everyone near",
	"wither": "deals less and takes more damage, 4% a stack", "grace": "you take 3% less damage a stack", "root": "holds in place at 5 stacks",
}

func _enter_tree() -> void:
	art = _json("art"); book = _json("book"); hero = _json("hero"); looks = _json("looks")
	for c in book.crests: crests[c.id] = c
	for s in book.skills: skills[s.id] = s
	for s in book.arts: arts[s.id] = s
	for s in book.stones: stones[s.id] = s
	font = load(DIR + "font/pixel.fnt")
	ui_theme = preload("res://game/ui/kit.gd").make_theme(font)

func _json(n: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "data/" + n + ".json").replace("’", "'"))

func tex(id: String) -> Texture2D:
	if not _tex.has(id): _tex[id] = load(DIR + "art/" + id + ".png")
	return _tex[id]

func frame_rect(id: String, i: int) -> Rect2:
	var a: Dictionary = art[id]
	return Rect2((i % int(a.cols)) * int(a.w), floori(i / float(a.cols)) * int(a.h), a.w, a.h)

## one frame of a sheet as a picture for the UI
func pic(id: String, i := 0) -> AtlasTexture:
	var t := AtlasTexture.new(); t.atlas = tex(id); t.region = frame_rect(id, i); return t

func fused(a: String, b: String) -> Dictionary:
	for c in book.crests:
		if c.from and c.from.has(a) and c.from.has(b): return c
	return {}

func base_crests() -> Array: return book.crests.filter(func(c): return not c.from)

## the ten abilities of a build: { crests: [a, b], stones: [[3], [3], [3]] } → nine skills (the ones you cast come first
## in each crest) and the ultimate
func abilities(build: Dictionary) -> Array:
	var ids := [build.crests[0], build.crests[1], fused(build.crests[0], build.crests[1]).id]
	var out := []
	for i in 3:
		var three: Array = build.stones[i].map(func(s): return skills[ids[i] + "_" + s])
		out.append_array(three.filter(func(s): return s.type == "active") + three.filter(func(s): return s.type != "active"))
	out.append(skills[ids[2] + "_ultimate"])
	return out

## not something you press: it works by itself
func quiet(s: Dictionary) -> bool: return s.type in ["aura", "passive", "companion"]
## the three crests of a build
func trio(p: Dictionary) -> Array: return [p.crests[0], p.crests[1], fused(p.crests[0], p.crests[1]).id]
## what the companions of a build may attack with: three spells from each of its crests
func art_pool(p: Dictionary) -> Array:
	var l := []
	for c in trio(p): l.append_array(skills[c + "_companion"].spells)
	return l
const HUNT := {"nearest": "The nearest", "yours": "Your target", "weakest": "The weakest", "strongest": "The strongest"}
const FLIGHT := {"circle": "Circles you", "shoulder": "At your side", "behind": "Behind you", "ahead": "Ahead of you"}
## a crest's companion as the player made it; whatever no longer exists or fits the build falls back to how it was born
func friend(c: String, p: Dictionary) -> Dictionary:
	var own: Array = skills[c + "_companion"].spells; var f := {"shape": c, "tint": "", "wear": "", "spells": own.duplicate(), "hunt": "nearest", "flight": "circle"}; var g = p.get("friends", {}).get(c); if not g is Dictionary: return f
	for q in [["shape", crests], ["tint", looks.tints], ["wear", book.petwear], ["hunt", HUNT], ["flight", FLIGHT]]: if q[1].has(g.get(q[0])): f[q[0]] = g[q[0]]
	var l = g.get("spells"); var pool := art_pool(p)
	if l is Array and l.size() == 3 and l.all(func(s): return pool.has(s)) and l[0] != l[1] and l[1] != l[2] and l[0] != l[2]: f.spells = l.duplicate()
	return f
