extends Node
## The controls: one list of actions, each with a key or mouse button and a controller button, all changeable.
signal device_changed
const LIST := [ # action, name, key or mouse, controller ("" = not on that device)
	["move_up", "Move up", "key:W", "axis:1:-"], ["move_down", "Move down", "key:S", "axis:1:+"], ["move_left", "Move left", "key:A", "axis:0:-"], ["move_right", "Move right", "key:D", "axis:0:+"],
	["aim_up", "Aim up", "", "axis:3:-"], ["aim_down", "Aim down", "", "axis:3:+"], ["aim_left", "Aim left", "", "axis:2:-"], ["aim_right", "Aim right", "", "axis:2:+"],
	["attack", "Attack", "mouse:1", "axis:5:+"], ["roll", "Dodge roll", "key:Space", "btn:0"],
	["s1", "Crest 1, skill 1", "key:1", ""], ["s2", "Crest 1, skill 2", "key:2", ""], ["s3", "Crest 1, skill 3", "key:3", ""],
	["s4", "Crest 2, skill 1", "key:Q", ""], ["s5", "Crest 2, skill 2", "key:E", ""], ["s6", "Crest 2, skill 3", "key:R", ""],
	["s7", "Crest 3, skill 1", "key:Z", ""], ["s8", "Crest 3, skill 2", "key:X", ""], ["s9", "Crest 3, skill 3", "key:C", ""],
	["p1", "Skill 1", "", "btn:2"], ["p2", "Skill 2", "", "btn:3"], ["p3", "Skill 3", "", "btn:1"],
	["mod2", "Hold for crest 2", "", "btn:9"], ["mod3", "Hold for crest 3", "", "btn:10"],
	["ultimate", "Ultimate", "key:F", "axis:4:+"], ["pause", "Pause", "key:Escape", "btn:6"],
]
const BTN := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start", 7: "L3", 8: "R3", 9: "LB", 10: "RB", 11: "Up", 12: "Down", 13: "Left", 14: "Right"}
const AXIS := {"0-": "LS left", "0+": "LS right", "1-": "LS up", "1+": "LS down", "2-": "RS left", "2+": "RS right", "3-": "RS up", "3+": "RS down", "4+": "LT", "5+": "RT"}
var pad := false # what the player touched last
var now := {"kb": {}, "pad": {}}

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset("kb"); reset("pad")
	for d in Save.p.binds:
		for a in Save.p.binds[d]:
			if now.has(d) and now[d].has(a): now[d][a] = Save.p.binds[d][a]
	_apply()
	for q in [["ui_accept", 0], ["ui_cancel", 1], ["ui_up", 11], ["ui_down", 12], ["ui_left", 13], ["ui_right", 14]]:
		var e := InputEventJoypadButton.new(); e.button_index = q[1]; e.device = -1
		if not InputMap.action_has_event(q[0], e): InputMap.action_add_event(q[0], e)

func reset(d: String) -> void:
	for l in LIST:
		var c: String = l[2 if d == "kb" else 3]
		if c != "": now[d][l[0]] = c

func _apply() -> void:
	for l in LIST:
		if InputMap.has_action(l[0]): InputMap.action_erase_events(l[0])
		else: InputMap.add_action(l[0], 0.35)
		for d in now:
			if now[d].has(l[0]): InputMap.action_add_event(l[0], to_event(now[d][l[0]]))

func to_event(c: String) -> InputEvent:
	var q := c.split(":")
	match q[0]:
		"key": var e := InputEventKey.new(); e.physical_keycode = OS.find_keycode_from_string(q[1]); return e
		"mouse": var e := InputEventMouseButton.new(); e.button_index = int(q[1]) as MouseButton; return e
		"btn": var e := InputEventJoypadButton.new(); e.button_index = int(q[1]) as JoyButton; e.device = -1; return e
	var e := InputEventJoypadMotion.new(); e.axis = int(q[1]) as JoyAxis; e.axis_value = -1.0 if q[2] == "-" else 1.0; e.device = -1; return e

## an input as text, or "" if it is not something to bind
func code(e: InputEvent, d: String) -> String:
	if d == "kb":
		if e is InputEventKey and e.pressed and not e.echo: return "key:" + OS.get_keycode_string(e.physical_keycode if e.physical_keycode else e.keycode)
		if e is InputEventMouseButton and e.pressed: return "mouse:%d" % e.button_index
	else:
		if e is InputEventJoypadButton and e.pressed: return "btn:%d" % e.button_index
		if e is InputEventJoypadMotion and absf(e.axis_value) > 0.6: return "axis:%d:%s" % [e.axis, "+" if e.axis_value > 0 else "-"]
	return ""

## give an action a new input; whatever had it gets the old one
func bind(d: String, action: String, c: String) -> void:
	for a in now[d]:
		if now[d][a] == c and a != action: now[d][a] = now[d][action]
	now[d][action] = c
	_keep()

func defaults(d: String) -> void: reset(d); _keep()

func _keep() -> void:
	_apply(); Save.p.binds = now.duplicate(true); Save.store(); device_changed.emit()

func label(c: String) -> String:
	var q := c.split(":")
	match q[0]:
		"key": return {"Escape": "Esc", "Space": "Space"}.get(q[1], q[1])
		"mouse": return {"1": "LMB", "2": "RMB", "3": "MMB", "4": "Wheel up", "5": "Wheel down"}.get(q[1], "Mouse " + q[1])
		"btn": return BTN.get(int(q[1]), "Button " + q[1])
		"axis": return AXIS.get(q[1] + q[2], "Axis " + q[1] + q[2])
	return "-"

func of(action: String) -> String: return label(now["pad" if pad else "kb"].get(action, ""))

## the button for skill 0 … 8 on the device in use
func skill_label(i: int) -> String:
	if not pad: return of("s%d" % (i + 1))
	var b := of("p%d" % (i % 3 + 1)); var g := floori(i / 3.0)
	return b if g == 0 else of("mod%d" % (g + 1)) + "+" + b

func skill_pressed() -> int:
	for i in 9:
		if Input.is_action_just_pressed("s%d" % (i + 1)): return i
	var g := 2 if Input.is_action_pressed("mod3") else 1 if Input.is_action_pressed("mod2") else 0
	for i in 3:
		if Input.is_action_just_pressed("p%d" % (i + 1)): return g * 3 + i
	return -1

func skill_held(i: int) -> bool: return Input.is_action_pressed("p%d" % (i % 3 + 1)) if pad else Input.is_action_pressed("s%d" % (i + 1))

func move_vec() -> Vector2: return Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.25)
func aim_vec() -> Vector2: return Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.35)

## where the cursor is on the screen, from its own events (works in tests without a window too)
var mouse := Vector2(640, 300)
func _input(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	var was := pad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5): pad = true
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 3): pad = false
	if was != pad:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if pad else Input.MOUSE_MODE_VISIBLE
		device_changed.emit()

func rumble(weak: float, strong: float, t: float) -> void:
	if pad: Input.start_joy_vibration(0, weak, strong, t)
