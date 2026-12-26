extends Node2D
## How a companion looks: a small creature from above, its colour and what it wears. Used in the arena and on its own page.
const Doll := preload("res://game/doll.gd")
var body := Sprite2D.new()
var hat := Sprite2D.new()
var sheet := ""
var clock := 0.0
var cast_t := 9.0
func dress(f: Dictionary) -> void: # f: Data.friend()
	sheet = "pet_" + str(f.shape); var a: Dictionary = Data.art[sheet]
	for s in [body, hat]: s.centered = false; if s.get_parent() == null: add_child(s)
	body.texture = Data.tex(sheet); body.region_enabled = true; body.offset = -Vector2(a.ax, a.ay)
	var own: String = Data.crests[f.shape].from[0] if Data.crests[f.shape].from else f.shape; var T: Dictionary = Data.looks.tints
	body.material = Doll.recolor(T[own], T[f.tint]) if f.tint != "" and f.tint != own else Doll.recolor([], [])
	hat.visible = f.wear != ""
	if hat.visible: var w := "petwear_" + str(f.wear); hat.texture = Data.tex(w); hat.offset = -Vector2(Data.art[w].ax, Data.art[w].ay); hat.position = Vector2(Data.book.heads[f.shape], 0)
	_show()
func cast() -> void: cast_t = 0.0
func _process(d: float) -> void: clock += d; cast_t += d; _show()
func _show() -> void: if sheet != "": body.region_rect = Data.frame_rect(sheet, 6 + int(cast_t * 11) if cast_t < 0.36 else int(clock * 8) % 6)
