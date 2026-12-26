extends "res://game/ui/screen.gd"
var r := {}
func build() -> void:
	shade(Color(0.03, 0.02, 0.06, 0.72)); first = Kit.button("Fight again", func(): go.emit("arena"), 340); var p := PanelContainer.new()
	var l := [Kit.label("Champion of the arena" if r.won else "You have fallen", 40, Kit.GOLD if r.won else Color("dd4138")), Kit.label("Wave %d of 10    %d defeated    %d gold    %d:%02d" % [r.wave, r.kills, r.gold, int(r.time) / 60, int(r.time) % 60])]
	if r.best: l.append(Kit.label("A new best!", 20, Kit.GOLD))
	p.add_child(Kit.col(l + [first, Kit.button("Change crests", func(): go.emit("skills"), 340), Kit.button("Main menu", func(): go.emit("menu"), 340)])); centered(p)
