extends RefCounted
## The look of every menu: one theme and a few helpers.
const INK := Color("07060d")
const PANEL := Color("171426")
const EDGE := Color("4a4266")
const TEXT := Color("e8e2d2")
const DIM := Color("a59db8")
const GOLD := Color("ffcf5a")

static func box(bg: Color, edge: Color, w := 2, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = edge; s.set_border_width_all(w); s.set_content_margin_all(pad); s.anti_aliasing = false; return s

static func make_theme(font: Font) -> Theme:
	var t := Theme.new(); t.default_font = font; t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	for c in ["Button", "OptionButton", "CheckButton"]:
		t.set_stylebox("normal", c, box(Color("252038"), EDGE)); t.set_stylebox("hover", c, box(Color("342d4e"), Color("8579ad"))); t.set_stylebox("pressed", c, box(Color("4a3a2a"), GOLD))
		t.set_stylebox("hover_pressed", c, box(Color("5a4630"), GOLD)); t.set_stylebox("disabled", c, box(Color("1b1828"), Color("2c2740"))); var f := box(Color(0, 0, 0, 0), Color.WHITE, 2, 10); f.draw_center = false; f.set_expand_margin_all(3); t.set_stylebox("focus", c, f)
		t.set_color("font_color", c, TEXT); t.set_color("font_hover_color", c, Color.WHITE); t.set_color("font_pressed_color", c, GOLD); t.set_color("font_hover_pressed_color", c, GOLD); t.set_color("font_focus_color", c, Color.WHITE); t.set_color("font_disabled_color", c, Color("6a6380"))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, EDGE, 2, 16))
	var bar := box(INK, EDGE, 2, 0); bar.content_margin_top = 5; bar.content_margin_bottom = 5; t.set_stylebox("slider", "HSlider", bar)
	t.set_stylebox("grabber_area", "HSlider", box(Color("b8862e"), EDGE, 2, 0)); t.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD, Color.WHITE, 2, 0))
	var img := Image.create(10, 24, false, Image.FORMAT_RGBA8); img.fill(TEXT); var g := ImageTexture.create_from_image(img)
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]: t.set_icon(k, "HSlider", g)
	t.set_constant("separation", "VBoxContainer", 10); t.set_constant("separation", "HBoxContainer", 10); t.set_constant("h_separation", "GridContainer", 10); t.set_constant("v_separation", "GridContainer", 8)
	return t

static func label(text: String, size := 20, color := TEXT) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", color); return l
static func wrap(text: String, width: float, color := TEXT) -> Label:
	var l := label(text, 20, color); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = width; return l
static func button(text: String, fn: Callable, width := 0.0) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(width, 40); b.pressed.connect(func(): Audio.play("select"); fn.call()); b.focus_entered.connect(func(): Audio.play("move")); return b
static func image(tex: Texture2D, scale := 1.0) -> TextureRect:
	var r := TextureRect.new(); r.texture = tex; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.custom_minimum_size = tex.get_size() * scale; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r
static func row(kids: Array, gap := 10) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", gap);
	for k in kids: h.add_child(k)
	return h
static func col(kids: Array, gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", gap);
	for k in kids: v.add_child(k)
	return v
## < value >: left and right change it
static func picker(names: Array, at: int, width: float, fn: Callable) -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(width, 40); b.set_meta("at", maxi(0, at)); b.focus_entered.connect(func(): Audio.play("move"))
	var show := func(): b.text = "<  %s  >" % names[b.get_meta("at")]
	var turn := func(by: int): b.set_meta("at", posmod(b.get_meta("at") + by, names.size())); show.call(); Audio.play("select"); fn.call(b.get_meta("at"))
	b.gui_input.connect(func(e):
		if e.is_action_pressed("ui_left"): turn.call(-1); b.accept_event()
		elif e.is_action_pressed("ui_right"): turn.call(1); b.accept_event())
	b.pressed.connect(func(): turn.call(-1 if not Binds.pad and b.get_local_mouse_position().x < b.size.x * 0.35 and Input.is_action_just_released("attack") else 1)); show.call(); return b
