extends "res://game/ui/screen.gd"
func build() -> void:
	back = "resume"; shade(Color(0.03, 0.02, 0.06, 0.72)); first = Kit.button("Resume", func(): go.emit("resume"), 300); var p := PanelContainer.new()
	p.add_child(Kit.col([Kit.label("Paused", 40, Kit.GOLD), first, Kit.button("Settings", func(): go.emit("settings"), 300), Kit.button("Leave the arena", func(): go.emit("menu"), 300)])); centered(p)
