extends Node
## Moves between the screens and the arena.
const SCREENS := {"menu": "menu", "character": "character", "skills": "skills", "companions": "companions", "settings": "settings"}
var screen: Control
var world: Node2D
var layer := CanvasLayer.new()
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; layer.layer = 10; add_child(layer); RenderingServer.set_default_clear_color(Color("0b0912"))
	if Save.p.set.fullscreen: preload("res://game/ui/settings.gd").screen()
	open("menu")
func _show(n: String, o := {}) -> void:
	if screen: screen.queue_free(); screen = null
	if n == "": return
	screen = load("res://game/ui/%s.gd" % n).new(); for k in o: screen.set(k, o[k])
	screen.go.connect(open); layer.add_child(screen); if n == "settings" and world: screen.back = "pause"
func open(where: String) -> void:
	match where:
		"arena": _leave(); _show(""); world = load("res://game/world.gd").new(); world.process_mode = Node.PROCESS_MODE_PAUSABLE; world.ended.connect(func(r): get_tree().paused = true; _show("results", {"r": r})); add_child(world)
		"resume": _show(""); get_tree().paused = false
		"pause": get_tree().paused = true; _show("pause")
		"settings": _show("settings")
		_: _leave(); _show(where)
func _leave() -> void:
	get_tree().paused = false
	if world: world.queue_free(); world = null
func _unhandled_input(e: InputEvent) -> void:
	if world and screen == null and not world.over and e.is_action_pressed("pause"): get_viewport().set_input_as_handled(); Audio.play("back"); open("pause")
func _notification(what: int) -> void: # looking away pauses the fight
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and world and screen == null and not world.over and not OS.has_feature("editor"): open("pause")
