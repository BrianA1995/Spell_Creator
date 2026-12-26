extends Node2D
## Plays a saved skill in a game: it does step by step what behaviours.txt says, among real enemies. It needs only the skill's own folder.
##     var Skill := preload("res://spell-creator/spell_player.gd")
##     var s := Skill.cast(arena, "res://spells/ember-fan", {"me": player, "foes": func(): return enemies, "bounds": arena_rect}, mouse_position)
## `me` and the enemies are any objects with a `position`. If they have these methods they are used:
##     enemy:  hurt(amount, skill) · suffer(effect_name, seconds, strength) · hold(seconds) · shove(offset) · lift(meters)
##     player: act(move, seconds) · face(direction) · fade(how_visible) · copy() → a Node2D that looks like the player · help(what, amount) · swell(scale)
## Lines of what happened come as signals too, so a game can do its own thing with them.
signal hit(foe: Object, amount: float, skill: Dictionary)
signal helped(what: String, amount: float)
signal twisted(special: Dictionary, where: Vector2) # one of its twists just happened
signal done
signal felt(how_hard: float) # shake the screen a little
const Matter := preload("res://spell-creator/matter.gd")
const Show := preload("res://spell-creator/show.gd")
const SOLID := ["crystal", "earth", "vine", "runes", "links"] # these keep their picture; the others are only matter
var air: Node2D; var low: Node2D; var show_: Node2D; var gone_: Array = []; var strands: Array = []; var kind := "light"; var loose: Array = ["spark"]; var stains: Array = []; var halt := 0.0; var over_ := false; var ended := 0.0; var last_dt := 0.016
const FOREVER := 100000.0
const MOST := 110 # things in the air at once
static var known := {}
var spell: Dictionary; var me: Object; var foes_: Callable; var bounds := Rect2(-1e5, -1e5, 2e5, 2e5); var meter := 32.0
var aim: Vector2; var start: Vector2; var target: Object; var clock := 0.0; var bodies: Array = []; var soon: Array = [] # [when, callable]
var blows := {} # enemy -> how often it was hit and when
var fired := {}; var stopping := false; var rng := RandomNumberGenerator.new(); var under := Node2D.new(); var lines := Node2D.new(); var over := Node2D.new(); var still := 0.0; var log: Array = [] # for the checks
var logging := false

class Body extends RefCounted:
	var row: Dictionary; var i := 0; var n := 1; var pos: Vector2; var dir := Vector2.RIGHT; var born: Vector2; var step := 0; var t := 0.0; var from: Vector2; var last: Vector2
	var foe: Object; var high := 0.0; var turn := 0.0; var grow := 1.0; var big := 1.0; var faint := 1.0; var group: Array = []; var seen := {}; var been: Array = []; var cargo: Array = []; var past := PackedVector2Array()
	var what := "thing"; var node: Node2D; var dark: Sprite2D; var trail: Line2D; var rope: Line2D; var count := 0; var next := 0.0; var vel: Vector2; var state := ""; var off: Vector2; var gone := false; var r0 := 0.0; var a0 := 0.0; var rounds := 1; var here: Vector2; var turn_last := 0.0; var age := 0.0; var style := ""; var tied: Array = []; var swept := false; var count_floor := 0.0; var spun := 0.0; var after := 0.0; var phase := 0.0

static func open(folder: String) -> Dictionary:
	if known.has(folder): return known[folder]
	var d = JSON.parse_string(FileAccess.get_file_as_string(folder + "/spell.json"))
	if not d is Dictionary: push_warning("No skill in " + folder); return {}
	for k in d.sheets:
		var im := _image(folder + "/" + k + ".png"); var s: Dictionary = d.sheets[k]
		if im == null: continue
		if k.begins_with("line"):
			s.frame = []
			for i in int(s.frames): s.frame.append(ImageTexture.create_from_image(im.get_region(Rect2i(0, i * int(s.high), im.get_width(), int(s.high)))))
		else: s.tex = ImageTexture.create_from_image(im)
	d.icon = ImageTexture.create_from_image(_image(folder + "/icon.png")); known[folder] = d; return d
static func _image(file: String) -> Image:
	if not ResourceLoader.exists(file): return Image.load_from_file(ProjectSettings.globalize_path(file)) # saved a moment ago, not imported yet
	var t: Texture2D = load(file); var im := t.get_image()
	if im.is_compressed(): im.decompress()
	return im
static func all(place := "res://spells/") -> Array: return Array(DirAccess.get_directories_at(place)).map(func(n): return place + n).filter(func(n): return FileAccess.file_exists(n + "/spell.json"))
static func cast(parent: Node, folder: String, world: Dictionary, at: Vector2, meter_ := 32.0) -> Node2D: return play(parent, open(folder), world, at, meter_)
static func play(parent: Node, skill: Dictionary, world: Dictionary, at: Vector2, meter_ := 32.0) -> Node2D:
	var s: Node2D = load("res://spell-creator/spell_player.gd").new(); s.spell = skill; s.me = world.me; s.foes_ = world.foes; s.bounds = world.get("bounds", s.bounds); s.logging = world.get("log", false); s.aim = at; s.meter = meter_; parent.add_child(s); return s
## ends something that never stops, such as an aura
func stop() -> void: stopping = true

func number(k: String, other := 0.0) -> float: return spell.numbers.get(k, other)
func foes() -> Array: return foes_.call().filter(func(f): return is_instance_valid(f) and not f.get("dead"))
func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST; rng.seed = hash(spell.get("id", "")) + Time.get_ticks_msec() % 1000
	for k in [under, lines, over]: add_child(k)
	if spell.is_empty(): done.emit(); queue_free(); return
	_pour_ready()
	start = me.position; target = near(aim, FOREVER)
	var reach := maxf(number("Distance", 6.0), 1.5) * meter
	if target and target.position.distance_to(aim) < 1.5 * meter: aim = target.position
	if aim.distance_to(start) > reach: aim = start + (aim - start).limit_length(reach)
	if aim.distance_to(start) < 4: aim = start + Vector2(meter, 0)
	if me.has_method("face"): me.face(way())
	if not spell.get("always", false):
		show_.call_up(start, way().angle(), me); soon.append([0.02, func(): if me.has_method("act") and spell.get("kind", "") in ["Spell", "Conjuration", "Summon"]: me.act("cast", 0.3)])
	for r in spell.act: if not r.each: _put(r, start, way(), target)
	_help_now(); _event("cast", target, start)
	# what its triggers wait for cannot always happen in a test; those twists are shown once
	soon.append([0.9, func(): _event("other", target if is_instance_valid(target) else null, aim)])
## the matter it is made of: one body of it in the air, one on the ground (only when something is left there)
func _pour_ready() -> void:
	var m: Dictionary = spell.get("matter", {"kind": "light", "ramp": ["202030", "404060", "8080a0", "a0a0c0", "d0d0e8", "ffffff"]}).duplicate(); kind = m.kind; loose = LOOSE.get(kind, ["spark"])
	if spell.sheets.has("motif_small"):
		var c: Dictionary = spell.sheets.motif_small; if not c.has("one"): var im: Image = c.tex.get_image(); var w := im.get_width() / int(c.columns); c.one = ImageTexture.create_from_image(im.get_region(Rect2i(0, 0, w, w)))
		m.sign = c.one
	spell_matter = m; air = Matter.new(); lines.add_child(air); var faint_ := 0.42 if spell.get("always", false) else 1.0; air.setup(kind, _view(), m, faint_, 1.0, 0.75 * m.get("glow", 1.0) * faint_)
	show_ = Show.new(); over.add_child(show_); show_.setup(m, str(spell.get("id", spell.get("name", ""))), under, 0.5 if faint_ < 1 else 1.0)
var spell_matter := {}
## what flies off, by element
const LOOSE := {"flame": ["ember", "spark", "ember", "puff"], "liquid": ["drip", "drip", "bubble", "spark"], "smoke": ["puff", "puff", "ember"], "void": ["ember", "star", "spark"], "light": ["star", "spark", "ember"], "wind": ["spark", "leaf", "flake"], "crystal": ["chunk", "flake", "star"], "earth": ["chunk", "chunk", "puff", "spark"], "vine": ["leaf", "leaf", "ember"], "runes": ["mark", "star", "ember"], "links": ["spark", "chunk", "spark"], "bolt": ["spark", "spark", "star"]}
func _view() -> Rect2: return bounds.grow(24) if bounds.size.x <= 700 and bounds.size.y <= 460 else Rect2((me.position + aim) * 0.5 - Vector2(320, 200), Vector2(640, 400))
func _ground() -> Node2D:
	if low == null: low = Matter.new(); under.add_child(low); under.move_child(low, 0); low.setup(kind, _view(), spell_matter, 0.4 if spell.get("always", false) else 0.85, 2.2, 0.0)
	return low
func way() -> Vector2: return (aim - start).normalized()
func near(p: Vector2, far: float, but: Array = []) -> Object:
	var best: Object = null
	for f in foes():
		var d: float = f.position.distance_to(p)
		if d < far and not but.has(f): far = d; best = f
	return best
func rad(f: Object) -> float: var r = f.get("radius"); return r if r is float or r is int else 0.5 * meter
func _help_now() -> void:
	for k in {"Healing": 1, "Shield amount": 1}:
		if spell.numbers.has(k):
			helped.emit(k, spell.numbers[k])
			if me.has_method("help"): me.help(k, spell.numbers[k])

# ------------------------------------------------------------------ putting things into the world
func _put(r: Dictionary, here: Vector2, dir: Vector2, foe: Object, small := 1.0) -> void:
	var n: int = r.n; var group := []; var origin: Vector2 = me.position; var wide := dir.orthogonal()
	var L := maxf((aim - start).length(), 2 * meter)
	var base: Vector2 = {"me": origin, "ahead": origin + dir * (2.3 if spell.get("kind", "") == "Summon" else 1.4) * meter, "back": origin - dir * 1.4 * meter, "aim": aim, "here": here, "beyond": aim + dir * 2.5 * meter, "path": origin}.get(r.get("at", "me"), origin)
	if r.at in ["foe", "behind"]:
		if foe == null or not is_instance_valid(foe): foe = near(aim, FOREVER)
		base = foe.position if foe else aim
		if r.at == "behind": base += (base - origin).normalized() * 1.3 * meter
	if r.at == "foe" and r.has("near") and (foe == null or foe.position.distance_to(origin) > r.near * meter): return
	if r.at == "aim" and here != start and r.each: base = here
	for i in n:
		if bodies.size() + group.size() > MOST: break
		var b := Body.new(); var u := i / (n - 1.0) - 0.5 if n > 1 else 0.0; b.row = r; b.i = i; b.n = n; b.dir = dir; b.foe = foe; b.what = r.what; b.big = r.size * small; b.faint = 0.45 if r.has("faint") else 1.0; b.rounds = r.x; b.here = here; b.phase = rng.randf()
		var p := base
		if r.has("sway") or r.has("mix"): b.dir = b.dir.rotated((rng.randf() - 0.5) * 0.5)
		if r.at == "foes": var l := foes(); l.sort_custom(func(x, y): return x.position.distance_to(aim) < y.position.distance_to(aim)); if l.size(): b.foe = l[i % l.size()]; p = b.foe.position + (Vector2.ZERO if i < l.size() else Vector2.from_angle(i * 2.4) * meter)
		if r.at == "path": p = origin + dir * L * ((i + 1.0) / n) if not r.has("mid") else origin.lerp(aim, 0.6)
		if r.has("line"): p += dir * (i + 1) * r.line * meter
		if r.has("fan"): b.dir = dir.rotated(deg_to_rad(r.fan) * u)
		if r.has("across"): p += wide * u * r.across * meter; if r.has("mix"): p += wide * (rng.randf() - 0.5) * 0.8 * meter
		if r.has("sides"): p += wide * (u if n > 1 else 0.5) * r.sides * meter
		if r.has("round"): var a := dir.angle() + i * TAU / n; p += Vector2.from_angle(a) * r.round * meter; b.dir = Vector2.from_angle(a)
		if r.has("arc"): var a := dir.angle() + deg_to_rad(r.arc) * u; p += Vector2.from_angle(a) * r.get("r", 1.0) * meter; b.dir = Vector2.from_angle(a)
		if r.has("scatter"): p += Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r.scatter * meter
		if r.has("spiral"): var j: float = i if n > 1 else float(fired.get("spiral", 0)); fired.spiral = fired.get("spiral", 0) + 1; p += Vector2.from_angle(j * 2.4) * sqrt(fposmod(j, 14) / 14.0 + 0.02) * r.spiral * meter
		if r.has("zig"): p += wide * (0.35 if i % 2 else -0.35) * meter; b.dir = dir.rotated(0.5 if i % 2 else -0.5)
		if r.has("turned"): b.dir = -dir if r.at == "beyond" else dir.orthogonal()
		if r.has("turnby"): b.dir = dir.rotated(deg_to_rad(r.turnby) * -0.5)
		if r.has("swell"): fired.swell = fired.get("swell", 0) + 1; b.big *= 1 + r.swell * fired.swell
		b.pos = p; b.born = p; b.last = p; b.from = p; b.group = group; group.append(b)
		var wait: float = r.get("delay", 0.0) + i * r.get("gap", 0.0) + (0.16 if clock < 0.01 and not spell.get("always", false) and r.what != "hero" else 0.0)
		if wait > 0: b.after = wait
		bodies.append(b)
	for b in group: if b.after <= 0: _begin(b)
func _begin(b: Body) -> void:
	if b.step == 0 and b.row.at in ["me", "back", "ahead"] and b.after > 0: b.pos += me.position - start if not b.row.each else Vector2.ZERO # you moved on meanwhile
	if b.row.has("behindyou"): b.pos = me.position - way() * 0.5 * meter
	b.after = 0; b.from = b.pos; b.last = b.pos; b.born = b.pos; _dress(b); _enter(b)
## the picture that stands for it
func _dress(b: Body) -> void:
	if b.node: b.node.queue_free(); b.node = null
	if b.what == "hero" or b.what == "none": return
	var under_: bool = b.what == "patch" or b.row.has("under")
	if b.what == "shade":
		b.node = me.copy() if me.has_method("copy") else null
		if b.node: b.node.modulate = Color(spell.color) * Color(1, 1, 1, 0.75) if not b.row.has("stone") else Color(0.55, 0.55, 0.6, 1); over.add_child(b.node); b.node.position = b.pos; return
	b.age = 0.0; if b.what == "creature": b.big *= 1.25; show_.add("floor", "glyph", b.pos, 0, 20 * b.big, 1.0)
	if not (b.what in ["weapon", "creature"] or b.what == "thing" and spell.get("kind", "") == "Summon" and b.row.size >= 1) or _mine(b): b.dark = null; return # everything else is drawn (show.gd), no picture
	var s := Sprite2D.new(); var k := sheet(b.what, b.big); s.texture = spell.sheets[k].tex; s.hframes = spell.sheets[k].columns; s.vframes = ceili(spell.sheets[k].frames / float(spell.sheets[k].columns)); s.set_meta("k", k)
	(under if under_ else over).add_child(s); b.node = s; s.position = b.pos; s.visible = false; var ap := ShaderMaterial.new(); ap.shader = preload("res://spell-creator/fx/appear.gdshader"); ap.set_shader_parameter("here", 0.0); ap.set_shader_parameter("edge", show_.C[3]); ap.set_shader_parameter("k", b.phase * 50); s.material = ap
	if not under_ and not b.what in ["bit"] and not _mine(b): b.dark = Sprite2D.new(); b.dark.texture = s.texture; b.dark.hframes = s.hframes; b.dark.vframes = s.vframes; b.dark.modulate = Color(0, 0, 0, 0.35 * b.faint); b.dark.visible = false; under.add_child(b.dark)
func sheet(what: String, big: float) -> String:
	if what == "shade": what = "thing"
	if what in ["creature", "weapon"] and not spell.sheets.has(what): what = "thing"
	return what + "_small" if big < 0.75 and spell.sheets.has(what + "_small") else what
## the weapon of an attack or an enchantment is the one in your hand: only its sweep is drawn
func _mine(b: Body) -> bool: return b.what == "weapon" and spell.get("kind", "") in ["Special attack", "Weapon enchantment"] and b.big < 1.5 and b.row.steps.any(func(x): return x["do"] in ["swing", "thrust"])

# ------------------------------------------------------------------ one step begins
func _enter(b: Body) -> void:
	if b.step >= b.row.steps.size():
		b.rounds -= 1
		if b.rounds > 0: b.step = 0; b.dir = b.dir.rotated(deg_to_rad(b.row.get("turnby", 0.0))); b.pos = me.position if b.row.at == "me" else b.born
		else: _gone(b); return
	var S: Dictionary = b.row.steps[b.step]; b.t = 0; b.from = b.pos; b.seen = {}; b.count = 0; b.next = 0.0; b.state = ""; b.spun = b.spun
	if S.has("as"): b.what = S.as; b.big *= S.get("big", 1.0); _dress(b)
	match S.do:
		"fly": if S.has("loose"): b.dir = b.dir.rotated((rng.randf() - 0.5) * 0.9)
		"seek":
			b.foe = _pick_foe(b, S); b.vel = b.dir * _speed(S)
			if S.has("late"): b.next = b.i * S.late
		"orbit": var c := _center(b, S.get("of", "me")); b.r0 = b.pos.distance_to(c); b.a0 = (b.pos - c).angle() if b.r0 > 3 else b.dir.angle() + b.i * TAU / b.n
		"bounce": b.vel = b.dir * _speed(S)
		"cling":
			if b.foe == null or not is_instance_valid(b.foe) or b.foe.get("dead"): b.foe = near(b.pos, 2 * meter)
			b.off = Vector2.from_angle(b.i * TAU / b.n) * S.round * meter if S.has("round") else (b.pos - b.foe.position).limit_length(0.45 * meter) if b.foe else Vector2.ZERO
		"split":
			var m: int = int(_a(S, 0, 2))
			if bodies.size() < MOST:
				for i in m:
					var c := Body.new(); c.row = b.row; c.i = i; c.n = m; c.what = b.what; c.big = b.big * 0.8; c.faint = b.faint; c.pos = b.pos; c.born = b.pos; c.last = b.pos; c.been = b.been.duplicate(); c.foe = b.foe; c.step = b.step + 1; c.group = b.group; c.phase = rng.randf()
					var full: bool = S.get("fan", 90) >= 360
					c.dir = b.dir.rotated(i * TAU / m if full else deg_to_rad(S.get("fan", 90)) * (i / maxf(m - 1.0, 1) - 0.5)); bodies.append(c); _dress(c); _enter(c)
			_gone(b)
		"swing", "thrust":
			if _mine(b) and not b.row.each:
				if me.has_method("face"): me.face(way() if S.do == "thrust" else way())
				if me.has_method("act"): me.act("strike", S.get("time", 0.2))
		"land": _land(b, S); _next(b)
		"to": if _a(S, 0, "") == "scatter": b.off = Vector2.from_angle((b.i + rng.randf() * 0.6) * TAU / b.n) * S.get("r", 2.0) * meter * (0.55 + 0.45 * rng.randf())
		"rise": if S.has("area") or S.has("launch") or S.has("hold"): soon.append([clock + 0.05, func(): if not b.gone: _area(b.pos, S.get("area", 0.7) if not S.get("area") is bool else _size(), S, b)])
		"blink":
			if b.what == "hero": _ghost(0.5)
			b.pos = _place(b, _a(S, 0, "behind")); _spark(b.pos, 5); _next(b)
func _next(b: Body) -> void: if not b.gone: b.step += 1; _enter(b)
func _gone(b: Body) -> void:
	b.gone = true
	var go := ((b.pos - b.last) / maxf(last_dt, 0.004)).limit_length(300); var at := b.pos - Vector2(0, b.high * 5)
	if b.what in ["thing", "motif", "bit", "weapon", "creature"] and b.grow > 0.2 and b.after <= 0 and b.age > 0:
		var drawn: bool = b.node == null and not _mine(b)
		show_.leave(_style(b) if drawn else "", at, b.turn, _wide(b), go, b.past, b.phase * 50); air.blob(at, _wide(b) * 1.1, 0.55 * b.faint, go * 0.7 + Vector2.from_angle(b.phase * 40) * 30); if b.what != "bit": show_.burst(loose, at, go.angle(), TAU if go.length() < 60 else 2.2, 3 + int(4 * minf(b.big, 2)), 90)
	if b.node: gone_.append({"n": b.node, "d": b.dark, "v": go * 0.5, "t": 0.0}); if b.what != "shade": show_.burst(loose, at, 0, TAU, 8, 70)
	b.node = null; b.dark = null
	for i in b.tied.size() - 1: show_.join(b.tied[i], b.tied[i + 1], 3.0, 0.3)
	if b.what == "hero": _whole()
## the hero as before
func _whole() -> void:
	if not is_instance_valid(me): return
	if me.has_method("fade"): me.fade(1.0)
	if me.has_method("swell"): me.swell(1.0)
	if me.has_method("spin"): me.spin(0.0)
	if me.has_method("raise"): me.raise(0.0)
func _a(S: Dictionary, i: int, other): return S.a[i] if S.a.size() > i else other
func _speed(S: Dictionary) -> float: return S.get("speed", clampf(number("Projectile speed", 14.0), 8, 26)) * meter
func _size() -> float: return clampf(number("Area size", 1.3), 0.8, 5.0)
func _pick_foe(b: Body, S: Dictionary) -> Object:
	var taken := b.been.duplicate()
	if S.has("other"): for c in b.group: if c != b and c.foe: taken.append(c.foe)
	if S.has("other") and b.foe: taken.append(b.foe)
	if S.has("weak"): var l := foes(); l.sort_custom(func(x, y): return _hp(x) < _hp(y)); if l.size(): return l[0]
	var f := near(b.pos, FOREVER, taken); return f if f else near(b.pos, FOREVER)
func _hp(f: Object) -> float: var h = f.get("hp"); return h if h != null else 1.0
func _center(b: Body, of) -> Vector2:
	match of:
		"me": return me.position
		"foe": return b.foe.position if b.foe and is_instance_valid(b.foe) else b.born
		"aim": return aim
		"ahead": return start + way() * clampf(aim.distance_to(start) * 0.5, meter * 1.5, meter * 5)
		"start": return start + way() * 1.4 * meter
		"here": return b.here
	return b.born
func _mean(b: Body) -> Vector2:
	var sum := Vector2.ZERO; var n := 0
	for x in b.group: if not x.gone: sum += x.pos; n += 1
	return sum / maxi(n, 1)
func _place(b: Body, k) -> Vector2:
	var foe: Object = b.foe if b.foe and is_instance_valid(b.foe) and not b.foe.get("dead") else near(b.pos, FOREVER)
	match k:
		"aim": return aim
		"me": return me.position
		"start": return start
		"here": return b.here
		"foe": return foe.position if foe else aim
		"beyond": return b.from + (aim - me.position).normalized() * (3.2 if b.what in ["hero", "weapon"] else 1.6) * meter if b.what != "hero" else (foe.position if foe else aim) + ((foe.position if foe else aim) - b.from).normalized() * 1.8 * meter
		"behind": var p: Vector2 = foe.position if foe else aim; return p + (p - me.position).normalized() * 1.4 * meter
		"center": return b.group[0].get_meta("c") if b.group[0].has_meta("c") else _mean(b)
		"scatter": return (b.born if b.row.at == "aim" else aim if b.row.at == "me" else b.from) + b.off
		"first": return b.been[0].position if b.been.size() and is_instance_valid(b.been[0]) else b.born
		"other": var f := near(b.pos, FOREVER, [b.foe] if b.foe else []); return f.position if f else b.pos
	return aim

# ------------------------------------------------------------------ time goes on
func _process(dt: float) -> void:
	dt = minf(dt, 0.05); halt -= dt; if halt > 0: dt *= 0.12 # a heavy blow holds the world for a moment
	tick(dt)
## the matter and the sparks go on, also when the skill itself is over
func _flowing(dt: float) -> void:
	last_dt = dt
	for g in gone_:
		# pictures that end fall apart into light
		g.t += dt; var u: float = g.t / 0.32; if not is_instance_valid(g.n): continue
		g.n.position += g.v * dt; g.v *= 1 - minf(1, dt * 7); if g.n.material: g.n.material.set_shader_parameter("here", 1 - u) 
		else: g.n.modulate.a = (1 - u) * 0.7
		if g.d: g.d.modulate.a = 0.35 * (1 - u)
		if u >= 1:
			g.n.queue_free()
			if g.d: g.d.queue_free()
	gone_ = gone_.filter(func(g): return g.t < 0.32)
	for q in stains: if clock < q.until: _soak(q.at, q.big, 0.5)
	stains = stains.filter(func(q): return clock < q.until)
	for x in show_.acts:
		# the drawings feed the matter: threads come off everything
		if x.w == "cut" and x.t < 0.13:
			var e: float = lerpf(x.a, x.b, show_.out((x.t + dt) / 0.085)); var from: float = x.get("e", x.a); if absf(e - from) > 0.02: air.fan(x.p, from, e, x.r * 0.55, x.r * 1.02, 0.6, 210)
			x.e = e
			if show_.randf_() < 0.9: show_.burst(loose, x.p + Vector2.from_angle(e) * x.r, e + PI / 2 * signf(x.b - x.a), 0.9, 2, 230)
	if spell.get("kind", "") == "Weapon enchantment" and is_instance_valid(me) and me.has_method("blade"):
		# the weapon itself is changed, from the hand to the point
		var u := clampf(clock / 0.35, 0, 1) if not over_ else clampf(1 - (ended - 0.5) / 0.4, 0, 1)
		for x in me.blade(): show_.edge(x[0], x[1], u); var g := rng.randf() * u; air.blob(x[0].lerp(x[1], g), 3.6, 0.34, Vector2.from_angle(rng.randf() * TAU) * 45); if rng.randf() < dt * 16 * u: show_.fling(loose[rng.randi() % loose.size()], x[0].lerp(x[1], g), Vector2.from_angle(rng.randf() * TAU) * 26, 0.8, 0.6)
	air.tick(dt); if low: low.tick(dt)
	show_.tick(dt)
func tick(dt: float) -> void:
	clock += dt
	if not is_instance_valid(me) or air == null: queue_free(); return
	show_.begin(dt); last_dt = dt
	if over_:
		_flowing(dt); ended += dt; if ended > 1.0 and (show_.quiet() and air.idle > 1.5 or ended > 3.0): queue_free()
		return
	while soon.size() and soon.any(func(x): return x[0] <= clock):
		var now := soon.filter(func(x): return x[0] <= clock); soon = soon.filter(func(x): return x[0] > clock); for x in now: x[1].call()
	for b in bodies.duplicate():
		if b.gone: continue
		if b.after > 0:
			b.after -= dt
			if b.after <= 0: b.after = 0.001; _begin(b)
			continue
		b.t += dt; b.last = b.pos; var S: Dictionary = b.row.steps[b.step] if b.step < b.row.steps.size() else {}
		if S.is_empty(): _gone(b); continue
		var end := _move(b, S, dt)
		if b.gone: continue
		_act(b, S, dt)
		if b.gone: continue
		_show(b, S, dt)
		if logging: log.append([clock, b.what, b.pos, b.row, b.i])
		if end: _finish(b, S)
	bodies = bodies.filter(func(b): return not b.gone); _flowing(dt)
	if bodies.is_empty() and soon.is_empty():
		still += dt
		if still > 0.3: _end()
	else: still = 0
func _end() -> void:
	if over_: return
	_whole(); over_ = true; done.emit()
func _finish(b: Body, S: Dictionary) -> void:
	match S.do:
		"drop": if S.has("area"): _area(b.pos, S.area if not S.area is bool else _size(), S, b); _spark(b.pos, 3)
		"to": if _a(S, 0, "") == "foe" and b.what != "hero" and b.foe and is_instance_valid(b.foe): _strike(b.foe, b, S)
		"home": if S.has("heal"): _spark(me.position, 2); _heal()
		"zip": _area(b.pos, 0.7, S, b)
	_next(b)
func _heal() -> void: helped.emit("back", 1.0); if me.has_method("help"): me.help("back", 1.0)
func _ease(u: float) -> float: return 1 - (1 - u) * (1 - u)

## moves one thing; true when this step is over
func _move(b: Body, S: Dictionary, dt: float) -> bool:
	var T: float = S.get("time", 0.0); var u := 0.0
	match S.do:
		"fly":
			var L = _a(S, 0, clampf(number("Distance", 7.0), 4, 12) + 1.5); L = float(L) * meter; T = T if T > 0 else absf(L) / _speed(S); u = minf(b.t / T, 1); var d: float = L * (_ease(u) if S.get("ease") == "out" else u); var o := b.dir.orthogonal(); var side := 0.0
			if S.has("wave"): side += sin(u * absf(L) / meter * 1.6 + b.i * TAU / b.n) * S.wave * meter * minf(1, u * 5)
			if S.has("curve"): side += sin(u * PI / 2) * L * 0.5 * tan(deg_to_rad(S.curve * 0.5))
			if S.has("high"): b.high = sin(u * PI / 2) * S.high
			if S.has("fade"): b.faint = 1 - u
			b.pos = b.from + b.dir * d + o * side; return u >= 1 or b.what != "hero" and not bounds.grow(60).has_point(b.pos)
		"seek":
			if b.next > 0 and b.t < b.next: b.pos = b.from; return false
			if b.foe == null or not is_instance_valid(b.foe) or b.foe.get("dead"): b.foe = _pick_foe(b, S)
			if b.foe == null: b.pos += b.vel * dt; return b.t > 1
			var want: Vector2 = b.foe.position - b.pos
			if S.has("loose"): want += Vector2.from_angle(b.phase * TAU + clock * (3 + b.i % 4)) * meter * 0.9
			b.vel = b.vel.lerp(want.normalized() * _speed(S), minf(1, dt * (5 + b.t * 9))); b.pos += b.vel * dt; b.dir = b.vel.normalized(); return b.t - b.next > float(_a(S, 0, 2.0)) or not S.has("stop") and want.length() < 6 and not S.has("loose")
		"hop":
			if b.foe == null or b.state == "":
				# choose where to jump next
				if b.count >= int(_a(S, 0, 2)): return true
				var skip := b.been.duplicate()
				if S.has("other") and b.foe: skip.append(b.foe)
				var f: Object = null
				if S.has("weak"): f = _pick_foe(b, S)
				else: f = near(b.pos, 9 * meter, skip)
				if f == null: f = near(b.pos, 9 * meter, b.been.slice(-1))
				if f == null: return true
				b.foe = f; b.from = b.pos; b.state = "go"; b.t = 0
			T = 0.07 if S.has("zip") else maxf(T, 0.1); u = minf(b.t / T, 1); if not is_instance_valid(b.foe): b.state = ""; b.foe = null; return b.count > 0
			var to: Vector2 = b.foe.position
			if S.has("through"): to += (to - b.from).normalized() * 1.1 * meter
			b.pos = b.from.lerp(to, _ease(u)); b.dir = (to - b.from).normalized(); b.high = sin(u * PI) * S.get("high", 0.0)
			if u >= 1:
				b.been.append(b.foe); b.count += 1; b.high = 0; b.state = "rest"; _strike(b.foe, b, S)
				if S.has("zip"): _bolt(b.from, b.pos, 0.8 * b.big + 0.3)
				b.next = b.t + (0.12 if S.has("zip") else 0.05)
				b.state = ""
			return false
		"zip": u = 1; b.pos = _place(b, _a(S, 0, "aim")); _bolt(b.from, b.pos, S.get("thick", 0.8)); return _cut(b.from, b.pos, b, S) if S.has("cut") else true
		"to":
			T = maxf(T, 0.05); u = minf(b.t / T, 1); var to := _place(b, _a(S, 0, "aim")) if not b.state == "set" else b.off
			if _a(S, 0, "") in ["beyond", "center"]: b.off = to; b.state = "set"
			if S.has("round"): to += Vector2.from_angle(b.i * TAU / b.n) * S.round * meter
			if S.has("short"): to -= (to - b.from).normalized() * S.short * meter
			b.pos = b.from.lerp(to, u * u * (3 - 2 * u)); if to.distance_to(b.from) > 2: b.dir = (to - b.from).normalized()
			if S.has("wave"): b.pos += b.dir.orthogonal() * sin(u * PI) * S.wave * meter * (1 if b.i % 2 else -1)
			b.high = sin(u * PI) * S.get("high", 0.0); return u >= 1
		"home":
			var to: Vector2 = me.position; var d := b.pos.distance_to(to); var v := _speed(S) * (0.45 + minf(b.t * 3, 0.9)); var way_ := (to - b.pos).normalized()
			if S.has("curve"): way_ = way_.rotated(deg_to_rad(S.curve) * clampf(d / (5 * meter), 0, 0.9))
			if S.has("wave"): way_ = way_.rotated(sin(b.t * 9 + b.i * 2) * S.wave)
			b.pos += way_ * minf(v * dt, d); b.dir = way_; return d < 0.35 * meter or b.t > 3
		"orbit":
			var c := _center(b, S.get("of", "me")); var r = S.get("r", 1.5); var forever: bool = S.get("turns", 1.0) is float and absf(S.get("turns", 1.0)) >= FOREVER; T = 1.0 if forever else maxf(T, 0.1); u = 0.0 if forever else minf(b.t / T, 1); var q: float = (r if not r is Array else lerpf(r[0], r[1], u)) * meter
			if S.has("breathe") and r is Array: q = lerpf(r[0], r[1], 0.5 + 0.5 * sin(b.t * 1.6 + b.i)) * meter
			if S.has("wave"): q += sin(b.t * 3 + b.i * 2) * S.wave * meter
			var spin_: float = b.t * (0.5 if S.has("slow") else 0.9) if forever else S.get("turns", 1.0) * TAU * u
			var in_ := minf(b.t / 0.18, 1); b.pos = c + Vector2.from_angle(b.a0 + spin_) * lerpf(b.r0, q, in_); b.dir = Vector2.from_angle(b.a0 + spin_ + PI / 2 * signf(S.get("turns", 1.0))); return stopping if forever else u >= 1
		"bounce":
			b.pos += b.vel * dt; var B := bounds.grow(-6); var turned := false
			if b.pos.x < B.position.x or b.pos.x > B.end.x: b.vel.x = -b.vel.x; turned = true
			if b.pos.y < B.position.y or b.pos.y > B.end.y: b.vel.y = -b.vel.y; turned = true
			b.pos = b.pos.clamp(B.position, B.end); if turned: _spark(b.pos, 2)
			for f in foes(): if not b.seen.has(f) and f.position.distance_to(b.pos) < rad(f) + 8: b.seen = {f: 1}; _strike(f, b, S); var o := near(b.pos, 8 * meter, [f]); b.vel = ((o.position - b.pos).normalized() if o else b.vel.bounce((b.pos - f.position).normalized()).normalized()) * b.vel.length(); break
			b.dir = b.vel.normalized(); return b.t > float(_a(S, 0, 1.5))
		"crawl":
			var f := near(b.pos, FOREVER, b.been); if f and f.position.distance_to(b.pos) < 0.6 * meter: b.been.append(f)
			if f == null: b.been = []
			b.pos += (f.position - b.pos).limit_length(1) * S.get("speed", 2.0) * meter * dt if f else Vector2.ZERO; return b.t > float(_a(S, 0, 3.0)) or stopping
		"wander":
			b.pos += Vector2.from_angle(sin(b.t * 0.9 + b.phase * 9) * 3 + b.phase * TAU) * S.get("speed", 0.7) * meter * dt
			if S.has("around"): b.pos = me.position + (b.pos - me.position).limit_length(S.around * meter); b.pos += (me.position - b.last) * 0.02
			return b.t > float(_a(S, 0, 2.0)) or stopping
		"gather": T = float(_a(S, 0, 0.3)); u = minf(b.t / T, 1); b.off = _mean(b) if b.t <= dt * 1.5 else b.off; return false
		"burst":
			if b.t <= dt * 1.5: b.off = (b.pos - _mean(b)).normalized() if b.n > 1 and b.pos.distance_to(_mean(b)) > 2 else Vector2.from_angle(b.i * TAU / b.n + b.phase * 0.4)
			T = maxf(T, 0.1); u = minf(b.t / T, 1); b.pos = b.from + b.off * float(_a(S, 0, 2.0)) * meter * _ease(u); b.dir = b.off; return u >= 1
		"swing":
			T = maxf(T, 0.1); u = minf(b.t / T, 1); var e := u * u * (3 - 2 * u); var r = S.get("r", 2.0); var q: float = (r if not r is Array else lerpf(r[0], r[1], e)) * meter; var base := b.row.get("base_dir", way()) as Vector2
			if b.row.has("mix") and b.i % 2 or b.row.has("mix") and fired.get("strikes", 0) % 2: e = 1 - e
			if b.foe and is_instance_valid(b.foe) and b.row.each: base = (b.foe.position - me.position).normalized()
			var a := base.angle() + deg_to_rad(lerpf(S.from, S.to, e)) + (b.i - (b.n - 1) / 2.0) * 0.16
			if S.has("lift"): b.high = sin(u * PI) * 1.4
			b.pos = me.position + Vector2.from_angle(a) * q; b.dir = Vector2.from_angle(a); return u >= 1
		"thrust": T = maxf(T, 0.1); u = minf(b.t / T, 1); b.pos = b.from + b.dir * sin(u * PI) * float(_a(S, 0, 2.0)) * meter; return u >= 1
		"drop": T = float(_a(S, 0, 0.3)); u = minf(b.t / T, 1); b.high = (1 - u * u) * 5; b.pos = b.from + Vector2(-0.6, -1) * S.get("slant", 0.0) * meter * (1 - u * u); return u >= 1
		"rise": T = float(_a(S, 0, 0.2)); u = minf(b.t / T, 1); b.grow = _back(u); return u >= 1
		"sink": T = float(_a(S, 0, 0.2)); u = minf(b.t / T, 1); b.grow = 1 - u; return u >= 1
		"stay":
			T = float(_a(S, 0, 1.0)); u = minf(b.t / T, 1)
			if S.has("grow"): b.grow = lerpf(S.grow[0], S.grow[1], u)
			if S.has("shake"): b.pos = b.from + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * 5
			if S.has("steps"):
				if me.position.distance_to(b.off) > 0.8 * meter: b.off = me.position; _each(me.position, way(), null)
			elif S.has("every") or S.has("still"):
				if b.t >= b.next: b.next = b.t + S.get("every", 0.35); var f := near(me.position, 5 * meter); if f or not b.row.steps[0].has("near"): _each(me.position, way(), f)
			if T >= FOREVER: b.pos = me.position; return stopping
			return u >= 1
		"wait":
			var c: Vector2 = b.pos if not b.row.has("sides") else _mean(b); var here := near(c, S.get("near", 1.0) * meter + 0.3 * meter); var ok: bool = b.t > S.get("late", 0.0)
			if S.has("line") and b.n > 1 and here == null: for f in foes(): if _far_from_line(f.position, b.group[0].pos, b.group[1].pos) < rad(f) * 0.8: here = f
			if here and ok or stopping: b.foe = here; _wake(b); return true
			if b.t > float(_a(S, 0, 4.0)): b.step = b.row.steps.size(); _enter(b)
			return false
		"cling":
			if b.foe == null or not is_instance_valid(b.foe): return true
			b.pos = b.foe.position + b.off; u = minf(b.t / float(_a(S, 0, 1.0)), 1)
			if S.has("grow"): b.grow = lerpf(S.grow[0], S.grow[1], u)
			return u >= 1 or b.foe.get("dead") == true
		"follow":
			var f := way(); var side := (b.i / (b.n - 1.0) - 0.5) * 2 if b.n > 1 else 0.0
			if S.has("loose"): b.pos = me.position + (b.born - start) + Vector2.from_angle(clock + b.i * 2) * 5
			elif S.has("round"): b.pos = me.position + Vector2.from_angle(b.i * TAU / b.n + b.t) * S.round * meter; b.dir = b.pos - me.position
			elif S.has("late"): b.pos = b.pos.lerp(me.position - f * 1.2 * meter, dt * 3); b.dir = f
			else: b.pos = me.position + f * S.get("ahead", 0.0) * meter + f.orthogonal() * side * S.get("wide", b.row.get("sides", b.row.get("across", 0.0)) * 0.5) * meter; b.dir = f.rotated(side * (1.2 if S.has("flap") else 0.35) + (sin(b.t * 14) * 0.35 * side if S.has("flap") else 0.0))
			return b.t > float(_a(S, 0, 1.0)) or stopping
		"guard":
			var r: float = S.get("r", 1.4) * meter
			if b.state == "":
				b.pos = b.pos.lerp(me.position + Vector2.from_angle(b.i * TAU / b.n + b.t * 1.5 + (way().angle() if b.n == 1 else 0.0)) * r, minf(1, dt * 9)); b.dir = Vector2.from_angle(b.i * TAU / b.n + b.t * 1.5)
				if b.t > b.next: var f := near(me.position, S.get("near", 2.5) * meter, b.group.filter(func(x): return x != b and x.state != "").map(func(x): return x.foe)); if f: b.foe = f; b.state = "out"; b.next = b.t
			elif b.state == "out":
				if not is_instance_valid(b.foe): b.state = "back"; return false
				b.dir = (b.foe.position - b.pos).normalized(); b.pos = b.pos.move_toward(b.foe.position, 17 * meter * dt)
				if b.pos.distance_to(b.foe.position) < rad(b.foe) * 0.7: _strike(b.foe, b, S); b.state = "back"
			else: b.dir = (me.position - b.pos).normalized(); b.pos = b.pos.move_toward(me.position, 10 * meter * dt); if b.pos.distance_to(me.position) < r * 1.1: b.state = ""; b.next = b.t + 0.5 + 0.2 * b.i
			return b.state == "" and (b.t > float(_a(S, 0, 3.0)) or stopping)
		"bite":
			if b.foe == null or not is_instance_valid(b.foe) or b.foe.get("dead"): b.foe = _nth(b.pos, b.i if S.has("flank") or b.n > 1 else 0)
			if b.foe == null: return b.t > 0.6
			var to: Vector2 = b.foe.position - b.pos; var close := to.length() < rad(b.foe) + 0.55 * meter
			if S.has("flank") and to.length() > 1.6 * meter: to = to.rotated(0.55 * (1 if b.i % 2 else -1))
			if b.state == "bite":
				b.high = sin(clampf((b.t - b.next + 0.22) / 0.22, 0, 1) * PI) * 0.8
				if b.t >= b.next: _strike(b.foe, b, S); b.count += 1; b.state = "rest"; b.next = b.t + 0.45; b.high = 0; b.foe = _nth(b.pos, 0) if b.count % 2 else b.foe
			elif b.state == "rest": b.state = "" if b.t >= b.next else "rest"
			elif close: b.state = "bite"; b.next = b.t + 0.22
			else: b.pos += to.normalized() * 6.5 * meter * dt
			b.dir = b.dir.slerp(to.normalized(), minf(1, dt * 10)) if to.length() > 1 and b.dir.length() > 0.1 else b.dir; return b.count >= int(_a(S, 0, 3)) and b.state == "" or b.t > maxf(T, 1.0) or stopping
		"strike":
			var n := int(_a(S, 0, 1))
			if b.count >= n: return b.t > b.next - S.get("every", 0.3) + 0.28
			if b.t >= b.next: b.count += 1; b.next = b.t + S.get("every", 0.35); _swing(b)
			return false
		"shoot":
			if b.count >= int(_a(S, 0, 4)): return true
			if b.t < b.next: return false
			b.next = b.t + S.get("every", 0.4); b.count += 1
			var g := near(b.pos, FOREVER); if g: b.dir = (g.position - b.pos).normalized()
			_each(b.pos, b.dir, g); return false
		"lash":
			if b.row.what == "none": b.pos = me.position
			if b.t >= b.next:
				b.next = b.t + S.get("every", 0.5); var f := near(b.pos, S.get("r", 6.0) * meter, b.been.slice(-1))
				if f == null: f = near(b.pos, S.get("r", 6.0) * meter)
				if f: b.foe = f; b.been.append(f); b.count += 1; b.dir = (f.position - b.pos).normalized(); _bolt(b.pos, f.position, S.get("thick", 0.9), 0.3, b.faint); _strike(f, b, S)
				elif b.t > 3 and float(_a(S, 0, 3)) < FOREVER: return true
			return stopping if float(_a(S, 0, 3)) >= FOREVER else b.count >= int(_a(S, 0, 3)) and b.t >= b.next - 0.15 or b.t > 6
		"hide":
			if me.has_method("fade"): me.fade(0.25 if S.has("soft") else 0.0)
			if b.t > float(_a(S, 0, 0.5)): me.fade(1.0) if me.has_method("fade") else null; return true
			return false
		"spin":
			u = minf(b.t / float(_a(S, 0, 1.0)), 1); if me.has_method("spin"): me.spin(b.t * TAU * 2.6)
			b.pos += way() * S.get("speed", 0.0) * meter * dt; if u >= 1 and me.has_method("spin"): me.spin(0.0)
			return u >= 1
		"grow":
			u = minf(b.t / maxf(T, 0.05), 1); var g := float(_a(S, 0, 1.0)); if b.what == "hero" and me.has_method("swell"): me.swell(lerpf(1.0 if g > 1 else 1.6, g, u))
			return u >= 1
	return true
func _back(u: float) -> float: return 1 + 2.2 * pow(u - 1, 3) + 1.2 * pow(u - 1, 2)
func _nth(p: Vector2, i: int) -> Object: var l := foes(); l.sort_custom(func(x, y): return x.position.distance_squared_to(p) < y.position.distance_squared_to(p)); return l[i % l.size()] if l.size() else null
## a trap closes: everything that belongs to it wakes up together
func _wake(b: Body) -> void:
	if b.row.has("sides") or b.row.steps[b.step].has("line"):
		var c := _mean(b); for x in b.group: x.set_meta("c", c); x.foe = b.foe; x.t = maxf(x.t, 0.01); if x != b and not x.gone and x.step == b.step: _next(x)
static func _far_from_line(p: Vector2, a: Vector2, b: Vector2) -> float: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
## you, or a copy of you, strike with the weapon in hand
func _swing(b: Body) -> void:
	var f := near(b.pos, FOREVER); var d: Vector2 = ((f.position if f else aim) - b.pos).normalized(); b.dir = d; fired.strikes = fired.get("strikes", 0) + 1
	if b.what == "hero" or b.node == null:
		if me.has_method("face"): me.face(d)
		if me.has_method("act"): me.act("strike", 0.3)
	elif b.node.has_method("strike"): b.node.strike()
	var far := number("Weapon reach", 2.4) * meter
	if not spell.get("ranged", false): var flip := -1.0 if int(fired.strikes) % 2 else 1.0; soon.append([clock + 0.05, func(): sweep(me if b.what == "hero" or b.node == null else null, b.pos, d.angle() - 1.15 * flip, d.angle() + 1.15 * flip, clampf(far, 38, 84), 0.45)])
	soon.append([clock + 0.13, func():
		if spell.get("ranged", false) and b.what == "hero" and f and is_instance_valid(f): _bolt(b.pos + d * 12, f.position, 0.4, 0.12); far = 14 * meter
		var got: Object = null
		for x in foes(): if x.position.distance_to(b.pos) < far + rad(x) and (absf(angle_difference(d.angle(), (x.position - b.pos).angle())) < 0.9 and not spell.get("ranged", false) or x == f): _strike(x, b, {"do": "strike"}); got = x
		_each(b.pos + d * 1.2 * meter, d, got if got else f)])
func sweep(who, at: Vector2, a: float, b: float, far: float, time: float) -> void: show_.sweep(at, a, b, far, who, time)
func _each(here: Vector2, dir: Vector2, foe: Object) -> void:
	for r in spell.act: if r.each: _put(r, here, dir, foe)

# ------------------------------------------------------------------ what it does on its way
func _act(b: Body, S: Dictionary, dt: float) -> void:
	if S.do == "gather": var u := minf(b.t / float(_a(S, 0, 0.3)), 1); b.pos = b.from.lerp(b.off, u * u); if u >= 1: b.pos = b.off; _finish(b, S); return
	if b.what == "hero": me.position = b.pos.clamp(bounds.position + Vector2(16, 16), bounds.end - Vector2(16, 16)); b.pos = me.position; if me.has_method("raise"): me.raise(b.high)
	var hurts: bool = S.has("pierce") or S.has("stop") or S.has("tick") or S.has("drag") or S.has("push") or S.do in ["swing", "thrust"]; var wide := 0.32 * meter * maxf(b.big, 0.6) + 4
	if hurts and b.high < 1.2 or S.has("hold") or S.has("block") or S.has("pull"):
		for f in foes():
			var p: Vector2 = f.position; var d: float = p.distance_to(b.pos) if S.do != "swing" else _far_from_line(p, me.position, b.pos)
			if S.has("pull") and d < 5 * meter and d > 0.5 * meter: _shove(f, (b.pos - p).normalized() * meter * dt * (0.5 if S.has("soft") else 1.6) / sqrt(b.n) * 1.6)
			if d > rad(f) + wide: continue
			if S.has("block"): _shove(f, ((p - me.position).normalized() if me.position.distance_to(b.pos) < 3 * meter else b.dir) * meter * dt * 5)
			if S.has("hold") and f.has_method("hold"): f.hold(0.25)
			if not hurts: continue
			if S.has("drag"): _shove(f, (b.pos - b.last) + (b.pos - p) * minf(1, dt * 12))
			var again: float = maxf(number("Tick rate", 0.5), 0.35)
			if b.seen.has(f) and (not S.has("tick") or clock - b.seen[f] < again): continue
			b.seen[f] = clock; b.foe = f; _strike(f, b, S)
			if S.has("stop") and not S.has("loose"): _next(b); return
	if S.has("leave") and (b.count == 0 or b.pos.distance_to(b.off) > 0.9 * meter) and S.do != "land": b.off = b.pos; b.count += 1; _patch(b.pos, 0.6, 1.1)
	if S.has("ghosts") and b.what == "hero" and clock - b.next > 0.035: b.next = clock; _ghost(0.35)
	if S.has("glint") and int(b.t * 12) != int((b.t - dt) * 12): _spark(b.pos + Vector2.from_angle(rng.randf() * TAU) * 14, 1)
	if S.has("threads"): _threads(b, S)
func _strike(f: Object, b: Body, S: Dictionary) -> void:
	if not is_instance_valid(f): return
	var k: Dictionary = blows.get(f, {"n": 0, "at": -9.0}); var dir := b.dir if b.dir.length() > 0.1 else Vector2.RIGHT
	if S.do == "swing": dir = b.dir.orthogonal() * signf(S.to - S.from)
	# the numbers of the skill hold, however often it touches: "deals 8 damage 3 times" is three hits, not ten
	var goes_on: bool = spell.stats.get("Instant or continuous", "") == "Continuous" or spell.get("always", false); var most := int(number("Number of hits", 1)) * (int(number("Number of projectiles", 1)) if b.row.n > 1 else 1) + (1 if spell.get("ranged", false) else 0)
	var counts: bool = clock - k.at >= maxf(number("Tick rate", 0.4) * 0.9, 0.3) if goes_on else k.n < most
	_splash(f.position, dir, b.faint); _event("touch", f, b.pos)
	if S.has("push"): _shove(f, dir * (S.push if not S.push is bool else 1.0) * meter)
	if S.has("launch") and f.has_method("lift"): f.lift(S.launch if not S.launch is bool else 1.0)
	if not counts: return
	if not spell.get("always", false) and clock - fired.get("felt", -1.0) > 0.22: fired.felt = clock; var hard := clampf(number("Damage", 8.0) / 25.0, 0.25, 1.0); halt = 0.035 + 0.045 * hard; felt.emit(hard)
	k.n += 1; k.at = clock; blows[f] = k; fired.hits = fired.get("hits", 0) + 1; var damage := number("Damage", 0.0); var crit := rng.randf() * 100 < number("Critical chance", 0.0)
	if crit: damage *= number("Critical damage", 150.0) / 100
	hit.emit(f, damage, spell)
	if logging: log.append([clock, "hit", f.position, b.row, b.i])
	if damage > 0 and f.has_method("hurt"): f.hurt(damage, spell)
	var knock := number("Knockback or pull", 0.0); if knock: _shove(f, (f.position - me.position).normalized() * knock * meter)
	for e in spell.effects: if e.get("foe", false) and rng.randf() * 100 < e.get("chance", 100) and f.has_method("suffer"): f.suffer(e.name, e.get("time", 1.0), e.get("strength", 0.0))
	_event("hit", f, b.pos); if crit: _event("crit", f, b.pos)
	if k.n % 3 == 0 or fired.hits % 3 == 0: _event("third", f, b.pos)
	if f.get("dead"): _event("kill", f, b.pos)
	var l := foes().filter(func(x): return x.position.distance_to(f.position) < 3.5 * meter).size(); _event("many" if l >= 3 else "alone" if l == 1 else "", f, b.pos)
	if k.n > 1: _event("again", f, b.pos)
func _shove(f: Object, by: Vector2) -> void:
	if f.has_method("shove"): f.shove(by)
	else: f.position += by
func _area(p: Vector2, r: float, S: Dictionary, b: Body) -> void:
	for f in foes():
		if f.position.distance_to(p) > r * meter + rad(f): continue
		var was := b.dir; b.dir = (f.position - p).normalized() if f.position.distance_to(p) > 2 else was; _strike(f, b, S); b.dir = was
		if S.has("hold") and f.has_method("hold"): f.hold(0.8)
func _cut(a: Vector2, c: Vector2, b: Body, S: Dictionary) -> bool:
	for f in foes():
		if _far_from_line(f.position, a, c) > rad(f) + 5: continue
		if clock - b.seen.get(f, -9.0) < maxf(number("Tick rate", 0.4), 0.35): continue
		b.seen[f] = clock; _strike(f, b, S); if S.has("hold") and f.has_method("hold"): f.hold(0.4)
	return true
## it hits the ground: debris flies on in the direction it came from, its element stays for a moment
func _land(b: Body, S: Dictionary) -> void:
	var r: float = _size() if S.get("area") is bool else S.get("area", 0.9 if b.big < 1.4 else _size()); if not S.has("small") or S.has("area"): _area(b.pos, r, S, b)
	_spark(b.pos, int(S.get("bits", 3)), r); _splash(b.pos, b.dir, 1.0, clampf(b.big, 0.6, 1.8))
	if S.has("leave"): for i in 4: _patch(b.pos + Vector2.from_angle(i * 1.9 + b.phase * 6) * r * meter * 0.45, 0.9, 2.0)
	if r > 1.8 and not S.has("small"): _patch(b.pos, 1.1, 0.9)

# ------------------------------------------------------------------ twists
func _event(ev: String, foe: Object, where: Vector2) -> void:
	if ev == "": return
	for i in spell.specials.size():
		var x: Dictionary = spell.specials[i]
		if x.get("ev", "") != ev or fired.get(i, 0) >= (3 if spell.get("always", false) else 1) or clock < fired.get("until %d" % i, 0.0): continue
		fired[i] = fired.get(i, 0) + 1; fired["until %d" % i] = clock + 2.5
		soon.append([clock + 0.12, func(): twisted.emit(x, where); for r in x.get("act", []): _put(r, where, _from(where), foe if foe and is_instance_valid(foe) else null)])
func _from(p: Vector2) -> Vector2: var d: Vector2 = p - me.position; return d.normalized() if d.length() > 4 else way()

# ------------------------------------------------------------------ what you see
func _show(b: Body, S: Dictionary, dt: float) -> void:
	var go := (b.pos - b.last) / maxf(dt, 0.001); go = go.limit_length(420)
	b.age += dt; var birth: float = 1 - pow(1 - clampf(b.age / 0.18, 0, 1), 3); var lift := Vector2(0, b.high * 5) # it grows out of where it starts
	if S.has("rope"): _rope(b, S, birth)
	if b.what == "patch": _soak(b.pos, b.big * b.grow, 0.5 * birth); if b.count_floor <= clock: b.count_floor = clock + 1.0; show_.stay(b.pos, 15.0 * b.big * maxf(b.grow, 0.6), 1.5)
	if S.do == "swing" and b.what != "hero":
		if not b.swept: b.swept = true; var base: float = (b.pos - me.position).angle() - deg_to_rad(S.from); var far := clampf(b.pos.distance_to(me.position) + 10 * b.big, 34, 150); if b.i == b.n / 2 or b.n < 3: show_.sweep(me.position, (b.pos - me.position).angle(), (b.pos - me.position).angle() + deg_to_rad(S.to - S.from), far, me, maxf(S.get("time", 0.2) + 0.25, 0.42))
	else: b.swept = false
	if S.do == "thrust" and b.what != "hero": air.line(PackedVector2Array([b.last - b.dir * 8, b.pos + b.dir * 14 * b.big]), 6 * b.big, 0.5, b.dir * 300); var o: Vector2 = me.position; show_.fly("lance", b.pos, b.dir.angle(), 9 * b.big * birth, b.phase, 0)
	elif not b.what in ["patch", "shade"]:
		var big := _wide(b); var h := b.pos - lift; var moving := go.length() > 25
		if b.what == "hero" and moving or moving or S.has("trail"):
			if b.what == "hero": big = 10.0
			air.line(PackedVector2Array([b.last - lift, h]), big * 0.75, (0.5 if S.has("trail") or b.what == "hero" else 0.26) * b.faint, go * 0.55); b.past.append(h); if b.past.size() > (18 if b.what != "bit" else 11): b.past = b.past.slice(1)
			if rng.randf() < dt * (30 if b.what != "bit" else 9): show_.fling(loose[rng.randi() % loose.size()], h, go * 0.3 + Vector2.from_angle(rng.randf() * TAU) * 40, minf(b.big, 1.3), 0.6)
		else:
			if b.past.size(): b.past = b.past.slice(1)
			if rng.randf() < dt * 14: var a := rng.randf() * TAU; air.blob(h + Vector2.from_angle(a) * big * 0.7, big * 0.6, 0.3 * b.faint, Vector2.from_angle(a + 1.4) * 60)
		if b.past.size() > 2: show_.tail(show_.own.tail if b.what != "hero" else "streaks", b.past, big, b.phase * 9)
	b.spun += S.get("spin", 0.0) * TAU * dt if not S.get("spin", 0.0) is bool else 9 * dt
	var moved := b.pos - b.last; var look := b.dir.angle()
	if S.do in ["fly", "seek", "home", "bounce", "to", "hop"] and moved.length() > 0.6: look = moved.angle()
	if S.do == "thrust": look = b.dir.angle()
	if S.do in ["stay", "rise", "sink", "drop", "cling", "wait"] and not b.what in ["thing", "weapon", "creature", "shade"]: look = 0.0
	if b.what == "patch": look = b.phase * TAU
	b.turn = look; var h := b.high
	if b.node == null:
		if b.what in ["thing", "motif", "bit"] or b.what == "weapon" and not _mine(b): show_.fly(_style(b), b.pos - lift, look + (b.spun if S.has("spin") else 0.0), _wide(b) * b.grow * birth * (1 + h * 0.08), b.phase * 50, go.length())
		return
	var n := b.node; if n.material: n.material.set_shader_parameter("here", clampf(b.age / 0.26, 0, 1))
	n.position = b.pos - Vector2(0, h * 5); n.rotation = look + b.spun; n.visible = true
	var swell := b.grow * (1 + h * 0.13) * (1.0 if not S.has("grow") or not S.grow is Array or S.do != "fly" else lerpf(S.grow[0], S.grow[1], minf(b.t * 2, 1)))
	if b.what == "creature": n.rotation += sin(clock * 16 + b.i * 2) * 0.13 # it runs
	if n is Sprite2D:
		var s: Dictionary = spell.sheets[n.get_meta("k")]; n.scale = Vector2.ONE * swell * b.big / s.size; if b.what == "creature": n.scale.y *= 1 + 0.08 * sin(clock * 16 + b.i)
		n.frame = int(clock * 10 + b.i * 3) % int(s.frames); n.modulate.a = b.faint * clampf(1.4 - h * 0.12, 0.3, 1.0)
		if b.dark: b.dark.visible = true; b.dark.position = b.pos + Vector2(2, 3 + h * 7); b.dark.rotation = n.rotation; b.dark.scale = n.scale * (1 - h * 0.05); b.dark.frame = n.frame
	else: n.scale = Vector2.ONE * swell; n.modulate.a = 0.75 * b.faint; if n.has_method("face"): n.rotation = 0; n.face(b.dir)
func _style(b: Body) -> String:
	if b.style == "": b.style = "sign" if b.what == "motif" else show_.own.small if b.what == "bit" or b.big < 0.5 else show_.own.flyer
	return b.style
func _wide(b: Body) -> float: return clampf({"bit": 3.6, "motif": 8.0, "creature": 9.0, "weapon": 8.0, "hero": 10.0}.get(b.what, 8.5) * b.big, 2.6, 30.0)
## the ground takes up some of it
func _soak(p: Vector2, big: float, much: float) -> void:
	var g := _ground(); var r := 15.0 * big; for i in 2: var a := rng.randf() * TAU; g.blob(p + Vector2.from_angle(a) * r * sqrt(rng.randf()), r * rng.randf_range(0.3, 0.6), last_dt * 9 * much, Vector2.from_angle(a + 1.5) * 30)
	if rng.randf() < last_dt * 3: show_.fling(loose[0], p + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * r * 2, Vector2(0, -14), 0.8, 0.8)
func _rope(b: Body, S: Dictionary, birth := 1.0) -> void:
	if not S.has("rope"): return
	var p := PackedVector2Array(); var thick: float = S.get("thick", 0.7); var live := b.group.filter(func(x): return not x.gone and x.after <= 0)
	match S.rope:
		"me": p = [me.position, b.pos]
		"start": p = [_center(b, "start") if b.row.at in ["ahead", "me"] else b.born, b.pos]
		"foe": if b.foe and is_instance_valid(b.foe): p = [b.pos, b.foe.position]
		"path": p = [b.born]; for f in b.been: if is_instance_valid(f): p.append(f.position)
		"next", "all", "star", "both":
			var i := live.find(b); if i < 0: return
			var ring: bool = live.size() > 2 and (b.row.has("round") or S.rope in ["star", "all"]); var j := i + (2 if S.rope == "star" and live.size() > 4 else 1)
			if j < live.size() or ring: p = [b.pos, live[j % live.size()].pos]
			if S.rope == "all": p = [_mean(b)] + Array(p)
			if S.rope == "both": p = [me.position] + (Array(p) if p.size() else [b.pos])
	if S.rope == "path" and S.do == "hop": p.append(b.pos)
	if p.size() < 2: return
	if S.has("pull"): for f in b.been: if is_instance_valid(f): _shove(f, ((b.pos - f.position) * dt_()))
	if S.has("cut"): for i in p.size() - 1: _cut(p[i], p[i + 1], b, S)
	elif S.has("hold"): for f in foes(): for i in p.size() - 1: if _far_from_line(f.position, p[i], p[i + 1]) < rad(f) and f.has_method("hold"): f.hold(0.3)
	for i in p.size() - 1:
		# it reaches out from the first place to the next, it is not simply there
		var e := p[i].lerp(p[i + 1], birth); show_.tie(p[i], e, 3.4 * thick * minf(b.big, 1.4), i + b.i * 3.0); var g := rng.randf(); air.blob(p[i].lerp(e, g), 4, 0.4 * b.faint, (e - p[i]).normalized() * 90 + (e - p[i]).normalized().orthogonal() * (rng.randf() - 0.5) * 120)
	b.tied = p
func dt_() -> float: return 0.06
func _threads(b: Body, S: Dictionary) -> void:
	var l := foes().filter(func(f): return f.position.distance_to(me.position) < S.threads * meter)
	for f in l:
		if int(clock * 8) % 2: _bolt(me.position, f.position, S.get("thick", 0.3), 0.13, b.faint)
		if clock - b.seen.get(f, -9.0) > maxf(number("Tick rate", 1.0), 0.35): b.seen[f] = clock; b.dir = (f.position - me.position).normalized(); _strike(f, b, S)
## a line of its element from here to there that is gone at once
func _bolt(a: Vector2, c: Vector2, thick: float, time := 0.22, faint := 1.0) -> void:
	if a.distance_to(c) < 4: return
	show_.join(a, c, 4.2 * thick, time + 0.12); var d := (c - a).normalized(); air.line(PackedVector2Array([a, c]), 3.5, 0.35 * faint, d * 170)
## where it meets an enemy: its element sprays on, in the direction of the blow
func _splash(p: Vector2, dir: Vector2, faint := 1.0, big := 0.8) -> void:
	if fired.get("splash", -1.0) > clock - 0.03: return
	fired.splash = clock; var a := dir.angle(); var hard := 150 + 170 * big; var n: int = fired.get("struck", 0); fired.struck = n + 1; var small: bool = spell.get("always", false)
	for i in 7: var u := rng.randf() - 0.5; var v := Vector2.from_angle(a + u * 2.2) * hard * (1.15 - absf(u)) * rng.randf_range(0.5, 1.2); air.blob(p + v * 0.03, (4 + 5 * rng.randf()) * big, 0.7 * faint, v)
	show_.strike(p, a, (13 if small else 20) * clampf(big + 0.15, 0.6, 1.5)); if n % 2 == 1 and not small: soon.append([clock + 0.07, func(): show_.strike(p, a, 15 * big, true)])
	show_.burst(loose, p, a, 2.3, int(9 * big) + 3, 230 * big)
## loose pieces that fly off and fall
func _spark(p: Vector2, n: int, r := 1.0) -> void:
	if n >= 3:
		var m := 6 + mini(n, 6); for i in m: var v := Vector2.from_angle(i * TAU / m + rng.randf() * 0.5) * r * meter * rng.randf_range(1.6, 3.2); air.blob(p + v * 0.05, 4 + 4 * minf(r, 2.2) * rng.randf(), 0.65, v)
		show_.strike(p, rng.randf() * TAU, clampf(r * meter * 0.72, 14, 70), int(fired.get("struck", 0)) % 3 == 2)
	show_.burst(loose, p, 0, TAU, mini(n * 3 + 2, 34), 70 + 85 * r)
func _patch(p: Vector2, big: float, time: float) -> void:
	if stains.size() < 40: stains.append({"at": p, "big": big, "until": clock + time * 0.75}); if stains.size() % 2: show_.stay(p, 17 * big, time * 1.3 + 0.4)
func _ghost(time: float) -> void:
	if not me.has_method("copy"): return
	var g: Node2D = me.copy(); g.position = me.position; g.modulate = Color(spell.color) * Color(1, 1, 1, 0.6); under.add_child(g); g.process_mode = PROCESS_MODE_DISABLED; var w := create_tween(); w.tween_property(g, "modulate:a", 0.0, time); w.tween_callback(g.queue_free)
