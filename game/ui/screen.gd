extends Control
## What every screen shares: full size, the theme, a title, and Back on Esc or B.
const Kit := preload("res://game/ui/kit.gd")
signal go(where: String)
var back := "menu"
var first: Control

func _init() -> void: set_anchors_preset(Control.PRESET_FULL_RECT)
func _ready() -> void:
	theme = Data.ui_theme; process_mode = Node.PROCESS_MODE_ALWAYS; build()
	if first: first.grab_focus.call_deferred()
func build() -> void: pass
func shade(c := Color("100d1a")) -> void: var r := ColorRect.new(); r.color = c; r.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(r)
## a page with a title on top, one body, and hints below
func page(title: String, body: Control, hint := "") -> void:
	shade(); var m := MarginContainer.new(); m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]: m.add_theme_constant_override("margin_" + s, 40)
	m.add_theme_constant_override("margin_top", 22); m.add_theme_constant_override("margin_bottom", 18); body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_child(Kit.col([Kit.label(title, 40, Kit.GOLD), body, Kit.label(hint, 20, Kit.DIM)], 12)); add_child(m)
func centered(c: Control) -> void: var m := CenterContainer.new(); m.set_anchors_preset(Control.PRESET_FULL_RECT); m.add_child(c); add_child(m)
func _unhandled_input(e: InputEvent) -> void:
	if back != "" and e.is_action_pressed("ui_cancel"): get_viewport().set_input_as_handled(); Audio.play("back"); go.emit(back)
