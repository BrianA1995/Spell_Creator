extends RefCounted
## Every option and slider of the art. The screen builds itself from this list, so a new line here is a new slider.
## key: [name, where it shows, usual value, least, most, step] or [name, where, usual choice, [choices]]
const PLACE := "res://spell-creator/art-style.json"
const WEAPONS := ["Sword", "Greatsword", "Dagger", "Axe", "Warhammer", "Spear", "Staff", "Scythe", "Bow", "Crossbow", "Gauntlet", "Whip"]
static var _drawn: Array = []
## the names of the blueprints in art/drawn-shapes.txt, creatures and tools left out
static func drawn() -> Array:
	if _drawn.is_empty(): for l in FileAccess.get_file_as_string("res://spell-creator/art/drawn-shapes.txt").split("\n"): if ":" in l and not l.begins_with("#") and not l.get_slice(":", 0).ends_with(" body") and not l.get_slice(":", 0).ends_with(" tool"): _drawn.append(l.get_slice(":", 0))
	return _drawn
static var ALL := {
	"shape": ["Shape", "Shapes", "Any", ["Any"] + drawn()],
	"frame": ["Frame", "Runes", "Any", ["Any", "None", "Circle", "Double circle", "Broken circle", "Diamond", "Square", "Hexagon", "Triangle"]],
	"mirror": ["Symmetry", "Runes", "Any", ["Any", "Free", "Mirrored", "Mirrored twice", "Star of 3", "Star of 4", "Star of 5", "Star of 6"]],
	"ends": ["Line ends", "Runes", "Any", ["Any", "Plain", "Points", "Dots", "Bars", "Forks"]],
	"curves": ["Curves", "Runes", 0.3, 0.0, 1.0, 0.05],
	"dots": ["Loose dots", "Runes", 0.3, 0.0, 1.0, 0.05],
	"form": ["Form", "Crystals", "Any", ["Any", "Single", "Cluster", "Burst", "Splinters", "Ring", "Gem"]],
	"facets": ["Facets", "Crystals", 0.5, 0.0, 1.0, 0.05],
	"lean": ["Spread", "Crystals", 0.5, 0.0, 1.0, 0.05],
	"weapon": ["Weapon", "Weapons", "Any", ["Any"] + WEAPONS],
	"blade": ["Blade", "Weapons", "Any", ["Any", "Straight", "Tapered", "Leaf", "Curved", "Wavy", "Toothed", "Hooked", "Forked", "Broken"]],
	"length": ["Length", "Weapons", 0.5, 0.0, 1.0, 0.05],
	"ornament": ["Ornament", "Weapons", 0.4, 0.0, 1.0, 0.05],
	"engrave": ["Engraving", "Weapons", 0.3, 0.0, 1.0, 0.05],
	"wild": ["Wildness", "Shape", 0.7, 0.0, 1.0, 0.05],
	"complex": ["Complexity", "Shape", 0.45, 0.0, 1.0, 0.05],
	"thick": ["Thickness", "Shape", 0.5, 0.0, 1.0, 0.05],
	"sharp": ["Sharpness", "Shape", 0.7, 0.0, 1.0, 0.05],
	"even": ["Evenness", "Shape", 0.8, 0.0, 1.0, 0.05],
	"spikes": ["Spikes", "Shape", 0.15, 0.0, 1.0, 0.05],
	"wear": ["Cracks and chips", "Shape", 0.1, 0.0, 1.0, 0.05],
	"pixels": ["Pixel size", "Art style", 1.0, 1.0, 4.0, 1.0],
	"shades": ["Shades", "Art style", 6.0, 2.0, 6.0, 1.0],
	"outline": ["Dark outline", "Art style", 1.0, 0.0, 4.0, 1.0],
	"round": ["Roundness", "Art style", 0.6, 0.0, 1.0, 0.05],
	"hot": ["Hot middle", "Art style", 0.3, 0.0, 1.0, 0.05],
	"fresh": ["Parts made for one spell", "Spells", 0.6, 0.0, 1.0, 0.05],
	"fx_care": ["Quality: versions tried", "Spells", 5.0, 1.0, 16.0, 1.0],
	"fx_detail": ["Pixels", "Spells", "Fine", ["Fine", "Medium", "Chunky", "Very chunky"]],
	"fx_glow": ["Glow", "Spells", 1.0, 0.4, 1.8, 0.1],
	"fx_steps": ["Light steps", "Spells", 16.0, 8.0, 24.0, 1.0],
	"fx_line": ["Line thickness", "Spells", 1.0, 0.7, 1.6, 0.1],
	"fx_sparks": ["Sparks", "Spells", 1.0, 0.4, 2.0, 0.1],
	"fx_fill": ["Solid shapes", "Spells", 0.5, 0.25, 1.0, 0.05],
	"fx_rim": ["Bright edges", "Spells", 0.75, 0.3, 1.0, 0.05],
	"fx_color": ["Color strength", "Spells", 1.0, 0.6, 1.3, 0.05],
	"fx_hue": ["Color shift", "Spells", 0.0, -0.08, 0.08, 0.01]}
static func usual() -> Dictionary:
	var o := {}
	for k in ALL: o[k] = ALL[k][2]
	return o
static func is_choice(k: String) -> bool: return ALL[k][3] is Array
## one value, made to fit its slider or its list of choices
static func fit(k: String, v):
	if is_choice(k): return v if v is String and v in ALL[k][3] else ALL[k][2]
	return clampf(float(v), ALL[k][3], ALL[k][4]) if v is float or v is int or (v is String and v.is_valid_float()) else ALL[k][2]
static func load_(path := PLACE) -> Dictionary:
	var o := usual(); if path == "" or not FileAccess.file_exists(path): return o
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d is Dictionary:
		var old: bool = not d.has("version") # saved when the spell sliders still went so low that they emptied the picture: those start over, the rest stays
		if old: DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path.get_basename() + "-old.json"))
		for k in d: if ALL.has(k) and not (old and k.begins_with("fx_") and k != "fx_detail" and k != "fx_care"): o[k] = fit(k, d[k])
	return o
static func store(o: Dictionary, path := PLACE) -> void:
	if path == "": return
	var f := FileAccess.open(path, FileAccess.WRITE); if f: f.store_string(JSON.stringify(o.merged({"version": 2}), "\t", false))
## "sharp +0.3; form Burst" put on top of a style; + and - change a value, anything else sets it
static func apply(o: Dictionary, text: String) -> Dictionary:
	for q in text.split(";", false):
		var w := q.strip_edges(); var i := w.find(" "); var k := w.left(i); if i < 0 or not ALL.has(k): continue
		var v := w.substr(i + 1).strip_edges(); var change := not is_choice(k) and (v.begins_with("+") or (v.begins_with("-") and k != "fx_hue"))
		o[k] = fit(k, float(o[k]) + float(v) if change else v)
	return o
