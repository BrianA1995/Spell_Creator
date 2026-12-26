extends RefCounted
## The brushes: solid colour below, light added on top. (0, 0) is the middle, 1 unit = 1 pixel of 128. The result has premultiplied alpha,
## so that light really brightens what is under it: show it with BLEND_MODE_PREMULT_ALPHA.
var steps := 14.0; var rims := 1.0; var bloom := 1.0 # from the sliders
var n := 128; var k := 1.0; var h := 64.0
var col: PackedColorArray; var light: PackedColorArray; var _tmp: PackedFloat32Array

func _init(size := 128, zoom := 1.0) -> void: n = size; k = size / 128.0 * zoom; h = size / 2.0; col.resize(n * n); col.fill(Color(0, 0, 0, 0)); light.resize(n * n); light.fill(Color(0, 0, 0, 0)); _tmp.resize(n * n); _tmp.fill(-1.0)
static func rnd(i: float, s: float) -> float: return fposmod(sin(i * 127.1 + s * 311.7) * 43758.5453, 1.0)
static func noise(x: float, s: float) -> float: var i := floorf(x); var f := x - i; f = f * f * (3 - 2 * f); return lerpf(rnd(i, s), rnd(i + 1, s), f) * 2 - 1

func px(x: float, y: float, c: Color, a := 1.0) -> void:
	var i := floori(x * k + h); var j := floori(y * k + h); if i < 0 or j < 0 or i >= n or j >= n or a <= 0: return
	a = minf(a, 1); i += j * n; col[i] = col[i] * (1 - a) + Color(c.r * a, c.g * a, c.b * a, a)
func glow(x: float, y: float, r: float, c: Color, s: float) -> void:
	if s <= 0.01: return
	r *= k; x = x * k + h; y = y * k + h; var rr := maxf(r * r, 1.0)
	for j in range(maxi(0, floori(y - r)), mini(n, ceili(y + r) + 1)):
		var dy := (j + 0.5 - y) * (j + 0.5 - y)
		for i in range(maxi(0, floori(x - r)), mini(n, ceili(x + r) + 1)):
			var q := 1 - (dy + (i + 0.5 - x) * (i + 0.5 - x)) / rr; if q > 0: light[j * n + i] += c * (q * q * s)
func disc(x: float, y: float, r: float, c: Color, a := 1.0) -> void:
	r = maxf(r * k, 0.5); x = x * k + h; y = y * k + h; var rr := r * r; var p := Color(c.r * a, c.g * a, c.b * a, a)
	for j in range(maxi(0, floori(y - r)), mini(n, ceili(y + r) + 1)):
		var dy := (j + 0.5 - y) * (j + 0.5 - y)
		for i in range(maxi(0, floori(x - r)), mini(n, ceili(x + r) + 1)): if dy + (i + 0.5 - x) * (i + 0.5 - x) <= rr: var q := j * n + i; col[q] = col[q] * (1 - a) + p
## smoke, mist, dust: soft, lighter in the middle, in a few clean steps
func puff(x: float, y: float, r: float, dark: Color, lit: Color, a: float) -> void:
	if a <= 0.02: return
	r = maxf(r * k, 0.8); x = x * k + h; y = y * k + h; var rr := r * r
	for j in range(maxi(0, floori(y - r)), mini(n, ceili(y + r) + 1)):
		for i in range(maxi(0, floori(x - r)), mini(n, ceili(x + r) + 1)):
			var dx := i + 0.5 - x; var dy := j + 0.5 - y; var q := 1 - (dx * dx + dy * dy) / rr; if q <= 0: continue
			var b := a * ceilf(q * 3) / 3; var c := lit if (dx + r * 0.25) * (dx + r * 0.25) + (dy + r * 0.25) * (dy + r * 0.25) < rr * 0.28 else dark; var o := j * n + i; col[o] = col[o] * (1 - b) + Color(c.r * b, c.g * b, c.b * b, b)
func line(x0: float, y0: float, x1: float, y1: float, c: Color, a := 1.0, a1 := -1.0) -> void:
	var m := maxi(1, ceili(maxf(absf(x1 - x0), absf(y1 - y0)) * k)); if a1 < 0: a1 = a
	for i in m + 1: var u := float(i) / m; px(lerpf(x0, x1, u), lerpf(y0, y1, u), c, lerpf(a, a1, u))
## a glint with four long rays and four short ones
func flare(x: float, y: float, l: float, c: Color, hot: Color, s := 1.0) -> void:
	if l < 1: return
	for i in 8: var d := Vector2.from_angle(i * PI / 4) * l * (1.0 if i % 2 == 0 else 0.4); line(x, y, x + d.x, y + d.y, hot, s, 0.0)
	glow(x, y, l * 0.9, c, 0.55 * s); glow(x, y, l * 0.35, hot, 0.9 * s)
func cross(x: float, y: float, l: int, c: Color, hot: Color, a := 1.0) -> void:
	for i in range(1, l + 1): for d in [Vector2(i, 0), Vector2(-i, 0), Vector2(0, i), Vector2(0, -i)]: px(x + d.x / k, y + d.y / k, c, a * (1 - float(i) / (l + 1)))
	px(x, y, hot, a); glow(x, y, l * 3 + 2, c, 0.3 * a)
## a crystal or thorn: one side lit, one in shade, a white ridge
func shard(x: float, y: float, turn: float, l: float, w: float, C: Array, a := 1.0) -> void:
	var d := Vector2.from_angle(turn); var q := d.orthogonal(); var m := maxi(2, ceili(l * k * 1.4))
	for i in m:
		var u := float(i) / m; var b := w * (u / 0.3 if u < 0.3 else (1 - u) / 0.7); var p := Vector2(x, y) + d * l * u; var z := ceili(b * k * 1.4)
		for j in range(-z, z + 1): var v := p + q * j / k / 1.4; px(v.x, v.y, C[4] if j > 0 else C[2], a)
		px(p.x, p.y, C[5], a)
	glow(x + d.x * l * 0.6, y + d.y * l * 0.6, l * 0.7, C[3], 0.22 * a)
## a picture part: a bright rim, a tinted middle you can partly see through, light around it.
## o: fill 0-1 how solid · dark · surf (64×64 texture) · grain · ripple · scroll · gone 0-1 eaten away · bend · teeth
func part(p: Dictionary, x: float, y: float, turn: float, sx: float, sy: float, C: Array, o: Dictionary) -> void:
	sx *= k; sy *= k; if p.is_empty() or absf(sx) < 0.7 or absf(sy) < 0.7: return
	for z in p.get("small", []): if maxf(absf(sx), absf(sy)) * 2 <= z.w * 1.15: p = z
	x = x * k + h; y = y * k + h; var c := cos(turn); var s := sin(turn); var bend: float = o.get("bend", 0.0); var reach := ceili(sqrt(sx * sx + sy * sy) * (1 + absf(bend) * 0.6)); var A: PackedByteArray = p.alpha; var T: PackedByteArray = p.tone; var own: PackedByteArray = p.get("rgb", PackedByteArray()); var spots := {}; var w: int = p.w; var t: int = p.h; var most := maxf(w, t)
	var x0 := maxi(0, int(x) - reach); var x1 := mini(n, int(x) + reach + 1); var y0 := maxi(0, int(y) - reach); var y1 := mini(n, int(y) + reach + 1); if x0 >= x1 or y0 >= y1: return
	var F: PackedByteArray = o.get("surf", PackedByteArray()); var has := F.size() == 4096; var gr: float = o.get("grain", 0.0) if has else 0.0; var rp: float = o.get("ripple", 0.0) * 0.35 if has else 0.0; var gone: float = o.get("gone", 0.0); var off: int = o.get("scroll", 0); var teeth: float = o.get("teeth", 0.0); var sk := maxi(1, 128 / n)
	for j in range(y0, y1):
		var dy := j + 0.5 - y
		for i in range(x0, x1):
			var dx := i + 0.5 - x; var u := (c * dx + s * dy) / sx; var v := (c * dy - s * dx) / sy + bend * (u * u - 0.35); if u < -1.1 or u > 1.1 or v < -1.1 or v > 1.1: continue
			var g := 0.5
			if has: g = F[(j * sk + off & 63) * 64 + (i * sk + off / 2 & 63)] / 255.0; if g < gone: continue
			elif gone > 0.6: continue
			if rp > 0: u += (g - 0.5) * rp; v += (g - 0.5) * rp
			if teeth > 0: var z := 1 + teeth * 0.3 * absf(fposmod(atan2(v, u) * 1.91, 1.0) - 0.5); u *= z; v *= z
			var a := int((u * most + w) * 0.5); var b := int((v * most + t) * 0.5); if a < 0 or b < 0 or a >= w or b >= t: continue
			b = b * w + a; if own.size() and A[b] >= 110: spots[j * n + i] = Color8(own[b * 4], own[b * 4 + 1], own[b * 4 + 2])
			if A[b] >= 110: _tmp[j * n + i] = T[b] / 255.0 * (1 - gr * 0.6) + g * gr * 0.6
	var fill: float = o.get("fill", 0.8); var dark: float = o.get("dark", 0.0); var rim: float = o.get("rim", 1.0) * rims; var fade: float = o.get("a", 1.0); var hot: Color = C[5]; var edge: Color = C[4]; var ink: Color = C[0] * 0.55; var cut := 0.75 * fade if fill > 0.5 and minf(absf(sx), absf(sy)) > 5 else 0.0
	for j in range(y0, y1):
		for i in range(x0, x1):
			var q := j * n + i; var b := _tmp[q]
			if b < 0:
				if cut > 0 and i > 0 and j > 0 and i < n - 1 and j < n - 1 and (_tmp[q - 1] >= 0 or _tmp[q + 1] >= 0 or _tmp[q - n] >= 0 or _tmp[q + n] >= 0): col[q] = col[q] * (1 - cut) + Color(ink.r * cut, ink.g * cut, ink.b * cut, cut); light[q] *= 0.4 # a dark line around it, so it stands out from what is behind
				continue
			var out := i == 0 or j == 0 or i == n - 1 or j == n - 1 or _tmp[q - 1] < 0 or _tmp[q + 1] < 0 or _tmp[q - n] < 0 or _tmp[q + n] < 0; var e: Color; var a: float
			if own.size(): e = spots[q]; a = fade
			elif out: e = hot if b > 0.35 else edge; a = rim * fade; light[q] += e * (0.12 * a)
			else: b = b * b * 0.85 - dark; e = C[clampi(int(b * 6.6), 1, 5)]; a = (fill + (1 - fill) * b * 0.6) * fade
			col[q] = col[q] * (1 - a) + Color(e.r * a, e.g * a, e.b * a, a)
	for j in range(y0, y1): for i in range(x0, x1): _tmp[j * n + i] = -1.0
# ------------------------------------------------------------------ matter: fire, water, smoke … as moving texture that frays at its edges
## the textures everything is made of, 128 × 128, without a seam. Made once.
static var weave := {}
static func prepare() -> void:
	if weave.size(): return
	var f := FastNoiseLite.new(); f.seed = 7; f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; f.fractal_type = FastNoiseLite.FRACTAL_FBM; f.fractal_octaves = 4; f.frequency = 0.03; weave.cloud = _weave(f)
	f.fractal_type = FastNoiseLite.FRACTAL_RIDGED; f.fractal_octaves = 2; f.frequency = 0.022; weave.vein = _weave(f)
	f.fractal_type = FastNoiseLite.FRACTAL_NONE; f.noise_type = FastNoiseLite.TYPE_CELLULAR; f.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE; f.frequency = 0.075; weave.cell = _weave(f)
static func _weave(f: FastNoiseLite) -> PackedByteArray: var im := f.get_seamless_image(128, 128, false, false, 0.2, true); im.convert(Image.FORMAT_L8); return im.get_data()
## what a volume is made of. along/across: how fine the texture is with and against the flow; rough: how much it frays
class Matter extends RefCounted:
	var tex: PackedByteArray; var along := 1.0; var across := 1.0; var go := 0.0; var rough := 0.8; var gain := 1.3; var gone := 0.0; var alpha := 0.95; var kind := 0; var cool := 0.0; var shine := 0.12; var C: Array
func _dab(q: int, mass: float, u: float, v: float, m: Matter) -> void:
	var a := int(u * m.along - m.go); var b := int(v * m.across); var g := (m.tex[(b & 127) * 128 + (a & 127)] * 0.68 + m.tex[((b * 2 + 37) & 127) * 128 + ((a * 2 + 11) & 127)] * 0.32) / 255.0
	var x := mass * m.gain + (g - 0.5) * m.rough - m.gone; if x <= 0.04: return
	x = minf(x, 1); var c: Color; var o := m.alpha
	match m.kind:
		0: c = m.C[clampi(int(x * sqrt(x) * 5.6 + 0.75 - m.cool), 1, 5)]; if x < 0.16: o *= 0.6 # fire, energy
		1: c = m.C[4] if x < 0.15 else m.C[5] if g > 0.7 and x > 0.35 else m.C[clampi(1 + int(x * 2.6 + g), 1, 3)] # liquid: a bright skin, glints inside
		2: c = m.C[1 + int(x * 2.2)]; o *= 0.35 + 0.65 * floorf(x * 3 + 0.5) / 3 # smoke
		3: c = m.C[4] if x < 0.2 else m.C[3] if x < 0.27 else Color(0.03, 0.015, 0.06) # void
		_: c = m.C[clampi(int(g * 6 + x * 1.5 - 0.6), 1, 5)] # broken into pieces: ice, stone
	col[q] = col[q] * (1 - o) + Color(c.r * o, c.g * o, c.b * o, o); if m.shine > 0: light[q] += c * (m.shine * x * 0.5)
## a disc, a ring or a slice of one. r0 inner, r1 outer; wide: half the angle it covers, PI is all; swirl twists it
func radial(x: float, y: float, r0: float, r1: float, m: Matter, to := 0.0, wide := PI, swirl := 0.0, times := 2) -> void:
	if r1 < 1.5: return
	var R := r1 * 1.12 * k; var cx := x * k + h; var cy := y * k + h; var hole := r0 > 1; var round_ := 128 * times / TAU if wide < PI else 128 * maxf(1, roundf(times * m.across)) / m.across / TAU # the pattern goes round a whole number of times, or a seam shows
	for j in range(maxi(0, floori(cy - R)), mini(n, ceili(cy + R) + 1)):
		for i in range(maxi(0, floori(cx - R)), mini(n, ceili(cx + R) + 1)):
			var dx := (i + 0.5 - cx) / k; var dy := (j + 0.5 - cy) / k; var d := sqrt(dx * dx + dy * dy); if d > r1 or d < r0: continue
			var a := atan2(dy, dx); var mass := 1 - d / r1
			if hole: var z := (d - r0) / (r1 - r0); mass = z / 0.72 if z < 0.72 else (1 - z) / 0.28
			if wide < PI:
				var off := absf(wrapf(a - to, -PI, PI)) / wide; if off > 1: continue
				mass = (minf(1.0, (1 - d / r1) * 3) if not hole else mass) * minf(1, (1 - off) * 1.8)
			_dab(j * n + i, mass, d, (a + swirl * d / r1) * round_, m)
## a volume along a path. w: half width; taper as in the strokes
func path(p: PackedVector2Array, w: float, m: Matter, taper := 0) -> void:
	var c := p.size(); if c < 2: return
	var lo := p[0]; var hi := p[0]
	for q in p: lo = lo.min(q); hi = hi.max(q)
	var x0 := clampi(floori((lo.x - w) * k + h), 0, n); var x1 := clampi(ceili((hi.x + w) * k + h) + 1, 0, n); var y0 := clampi(floori((lo.y - w) * k + h), 0, n); var y1 := clampi(ceili((hi.y + w) * k + h) + 1, 0, n); if x0 >= x1 or y0 >= y1: return
	var wide := x1 - x0; var mass := PackedFloat32Array(); mass.resize(wide * (y1 - y0)); var us := PackedFloat32Array(); us.resize(mass.size()); var vs := PackedFloat32Array(); vs.resize(mass.size()); var run := 0.0; var step := maxi(1, int(minf(w * 0.35, 2) / maxf(p[0].distance_to(p[-1]) / c, 0.6)))
	for i in range(0, c, step):
		var u := float(i) / (c - 1); var r := w * (sin(clampf(u, 0.02, 0.98) * PI) if taper == 0 else pow(u, 0.6) if taper == 1 else 1.0); if i: run += p[i].distance_to(p[i - step])
		if r < 0.6: r = 0.6
		var d := (p[mini(i + 1, c - 1)] - p[maxi(i - 1, 0)]).normalized(); var cx := p[i].x * k + h; var cy := p[i].y * k + h; var R := r * k
		for y in range(maxi(y0, floori(cy - R)), mini(y1, ceili(cy + R) + 1)):
			for x in range(maxi(x0, floori(cx - R)), mini(x1, ceili(cx + R) + 1)):
				var dx := (x + 0.5 - cx) / k; var dy := (y + 0.5 - cy) / k; var z := 1 - sqrt(dx * dx + dy * dy) / r; var q := (y - y0) * wide + x - x0
				if z > mass[q]: mass[q] = z; us[q] = run + dx * d.x + dy * d.y; vs[q] = dy * d.x - dx * d.y
	for y in range(y0, y1): for x in range(x0, x1): var q := (y - y0) * wide + x - x0; if mass[q] > 0: _dab(y * n + x, mass[q], us[q], vs[q] + 64, m)
## light bleeds from what is bright: a tight halo and a wide one
func _bloom() -> void:
	var c := n / 4; var b := PackedFloat32Array(); b.resize(c * c * 3)
	for j in n:
		for i in n:
			var v := col[j * n + i]; var l := light[j * n + i]; var top := maxf(v.r, maxf(v.g, v.b)); if top < 0.5 and l.r + l.g + l.b < 0.2: continue
			var q := ((j >> 2) * c + (i >> 2)) * 3; var s := maxf(0, top - 0.45) * 0.11; b[q] += v.r * s + l.r * 0.02; b[q + 1] += v.g * s + l.g * 0.02; b[q + 2] += v.b * s + l.b * 0.02
	var near := Image.create_from_data(c, c, false, Image.FORMAT_RGBF, b.to_byte_array()); var wide: Image = near.duplicate(); near.resize(c / 2, c / 2, Image.INTERPOLATE_BILINEAR); near.resize(n, n, Image.INTERPOLATE_CUBIC); wide.resize(c / 2, c / 2, Image.INTERPOLATE_BILINEAR); wide.resize(maxi(4, c / 5), maxi(4, c / 5), Image.INTERPOLATE_BILINEAR); wide.resize(n, n, Image.INTERPOLATE_CUBIC)
	var A := near.get_data().to_float32_array(); var B := wide.get_data().to_float32_array(); var g := bloom * 0.62
	for i in n * n: var q := i * 3; light[i] += Color(maxf(0, A[q] * 0.75 + B[q] * 0.8) * g, maxf(0, A[q + 1] * 0.75 + B[q + 1] * 0.8) * g, maxf(0, A[q + 2] * 0.75 + B[q + 2] * 0.8) * g, 0)
## the finished pixels; light in clean steps, so it stays pixel art
func bytes() -> PackedByteArray:
	if bloom > 0: _bloom()
	var o := PackedByteArray(); o.resize(n * n * 4)
	for i in n * n:
		var c := col[i]; var l := light[i]; var m := maxf(l.r, maxf(l.g, l.b))
		if m > 0.03:
			# much light on one spot stays coloured instead of burning out
			var b := m / (1 + m * 0.75); c += l * ((1 - 0.55 * maxf(c.r, maxf(c.g, c.b))) * floorf(b * steps * 1.3 + 0.4) / (steps * 1.3) / m); var top := maxf(c.r, maxf(c.g, c.b)); if top > 1: c = (c / top).lerp(Color.WHITE, minf((top - 1) * 0.7, 0.8))
		var q := i * 4; o[q] = clampi(int(c.r * 255), 0, 255); o[q + 1] = clampi(int(c.g * 255), 0, 255); o[q + 2] = clampi(int(c.b * 255), 0, 255); o[q + 3] = clampi(int(col[i].a * 255), 0, 255)
	return o
