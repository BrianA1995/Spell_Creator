extends "res://game/ui/screen.gd"
const Doll := preload("res://game/doll.gd")
func build() -> void:
	back = ""; shade(); Audio.music("menu")
	var stage := Node2D.new(); stage.position = Vector2(910, 560); add_child(stage)
	var seal := Sprite2D.new(); seal.texture = Data.tex("floor_seal"); seal.scale = Vector2(1.25, 0.55); seal.modulate.a = 0.7; stage.add_child(seal)
	var i := 0
	for c in [Save.p.crests[0], Save.p.crests[1]]: var s := Sprite2D.new(); s.texture = Data.tex("crest_" + c); s.scale = Vector2(2, 2); s.position = Vector2(-220 + i * 440, -170); stage.add_child(s); i += 1
	var d := Doll.new(); d.scale = Vector2(3, 3); var hold := Node2D.new(); hold.scale = Vector2(3, 3); hold.add_child(d); stage.add_child(hold); d.scale = Vector2.ONE; d.dress(Save.p)
	first = Kit.button("Enter the arena", func(): go.emit("arena"), 320)
	var list := Kit.col([Kit.label("Spell Arena", 70, Kit.GOLD), Kit.label("Two crests. Six stones. One more wave.", 20, Kit.DIM), Control.new(), first,
		Kit.button("Character", func(): go.emit("character"), 320), Kit.button("Crests and stones", func(): go.emit("skills"), 320), Kit.button("Companions", func(): go.emit("companions"), 320), Kit.button("Settings", func(): go.emit("settings"), 320), Kit.button("Quit", func(): get_tree().quit(), 320)], 12)
	list.position = Vector2(80, 130); add_child(list)
	for b in list.get_children(): if b is Button: b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if Save.p.best_wave: var l := Kit.label("Best: wave %d of 10    Most gold: %d    Wins: %d" % [Save.p.best_wave, Save.p.best_gold, Save.p.wins], 20, Kit.DIM); l.position = Vector2(80, 650); add_child(l)
