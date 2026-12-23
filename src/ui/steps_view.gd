class_name StepsView
extends Control
## Passi di un effetto come barre su una griglia di battiti: si trascinano per
## spostarli e si allungano dal bordo destro.

signal selected(index: int)
signal edited(index: int, field: String, value: Variant)
signal toggled(index: int)

const ROW := 34.0
const HEAD := 178.0
const RULER := 20.0

var layers: Array = []
var pick := -1
var beat := Callable()
## Nome delle luci di un passo, vuoto se usa quelle dell'effetto.
var lights := Callable()
var cycle := 0.0
var _hover := -1
var _drag := ""
var _from := 0.0
var _base := 0.0


func refresh() -> void:
	custom_minimum_size.y = RULER + ROW * layers.size() + 6
	queue_redraw()


func _process(_dt: float) -> void:
	queue_redraw()


func _span() -> float:
	# Senza passi finiti mostra due battute.
	var m := 8.0
	for v in Effects.layout(layers):
		m = maxf(m, v.y if v.y != INF else v.x + 4.0)
	return maxf(m, cycle)


func _x(b: float) -> float:
	return HEAD + (size.x - HEAD - 12.0) * b / _span()


func _bar(i: int, spans: Array[Vector2]) -> Rect2:
	var v := spans[i]
	var end := v.y if v.y != INF else _span()
	var y := RULER + i * ROW
	return Rect2(_x(v.x), y + 4, maxf(_x(end) - _x(v.x), 8.0), ROW - 8)


func _draw() -> void:
	var span := _span()
	var f := get_theme_default_font()
	var step := 1.0
	while span / step > 24.0:
		step *= 2.0
	var b := 0.0
	while b <= span + 0.001:
		var x := _x(b)
		var bar := fmod(b, 4.0) == 0.0
		draw_line(Vector2(x, RULER - (6 if bar else 3)), Vector2(x, size.y), Color(1, 1, 1, 0.10 if bar else 0.04))
		if bar or step >= 4.0:
			draw_string(f, Vector2(x + 3, 12), str(int(b)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Kit.FAINT)
		b += step
	draw_string(f, Vector2(8, 13), Tr.s("Passi (in battiti)", "Steps (in beats)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Kit.FAINT)
	var spans := Effects.layout(layers)
	for i in layers.size():
		var l: Dictionary = layers[i]
		var y := RULER + i * ROW
		if i == pick or i == _hover:
			draw_style_box(Kit.box(Kit.ACCENT_DARK if i == pick else Color(1, 1, 1, 0.04), 5), Rect2(2, y + 1, size.x - 4, ROW - 2))
		var a := 1.0 if l.on else 0.35
		draw_texture_rect(Icons.tex("eye", 14, Kit.TEXT if l.on else Kit.FAINT), Rect2(8, y + 10, 14, 14), false)
		draw_texture_rect(Icons.tex(l.param, 16, Kit.ACCENT), Rect2(30, y + 9, 16, 16), false, Color(1, 1, 1, a))
		var own: String = lights.call(l) if lights.is_valid() else ""
		draw_string(f, Vector2(52, y + (21 if own == "" else 16)), EffectsSection.param_name(l.param), HORIZONTAL_ALIGNMENT_LEFT, HEAD - 74, 13, Color(Kit.TEXT, a))
		if own != "":
			draw_string(f, Vector2(52, y + 28), own, HORIZONTAL_ALIGNMENT_LEFT, HEAD - 74, 10, Color(Kit.SELECT, a))
		if i > 0:
			draw_texture_rect(Icons.tex("down" if l.mode == "after" else "plus", 11, Kit.MUTED), Rect2(HEAD - 20, y + 11, 11, 11), false)
		var r := _bar(i, spans)
		var tone := _tone(l)
		draw_style_box(Kit.box(Color(tone, 0.30 * a), 5, 0, Color(tone, 0.95 * a), 1 if i != pick else 2), r)
		_draw_wave(l, r, Color(tone, 0.95 * a), spans[i])
		if spans[i].y == INF:
			draw_string(f, Vector2(r.end.x - 20, r.position.y + 17), "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6 * a))
	if beat.is_valid():
		var t: float = beat.call()
		t = fposmod(t, cycle if cycle > 0.0 else span)
		draw_line(Vector2(_x(t), RULER - 6), Vector2(_x(t), size.y), Kit.DANGER, 1.5)


static func _tone(l: Dictionary) -> Color:
	match l.param:
		"dimmer": return Color("ffb02e")
		"color":
			return Color.from_string(l.colors[0], Color.MAGENTA).lightened(0.15) if l.color_mode != "rainbow" else Color("ff5fa8")
		"strobe": return Color("f2f4f8")
		"gobo", "gobo_rot", "zoom": return Color("b48cff")
		"effect": return Color("6fe08f")
	return Color("4fd2ff")


func _draw_wave(l: Dictionary, r: Rect2, c: Color, span: Vector2) -> void:
	if l.param == "effect" or r.size.x < 20.0:
		return
	var per := float(l.period)
	if l.unit == "sec":
		per *= 2.0
	var kind := Wave.index(l.wave)
	if l.param in ["circle", "eight"]:
		kind = Wave.SINE
	var pts := PackedVector2Array()
	var curve := PackedVector2Array()
	for p: Array in l.curve:
		curve.append(Vector2(p[0], p[1]))
	var len := (span.y if span.y != INF else _span()) - span.x
	var n := clampi(int(r.size.x / 2.0), 8, 400)
	for i in n + 1:
		var q := i / float(n)
		var cyc := q * len / per if per > 0.0 else 0.0
		var v := clampf(Wave.sample(kind, cyc + float(l.offset), l.duty, 0, curve), 0.0, 1.0)
		pts.append(Vector2(r.position.x + 2 + q * (r.size.x - 4), r.end.y - 4 - v * (r.size.y - 8)))
	draw_polyline(pts, c, 1.3, true)


func _gui_input(e: InputEvent) -> void:
	var spans := Effects.layout(layers)
	if e is InputEventMouseMotion:
		var i := int((e.position.y - RULER) / ROW)
		_hover = i if e.position.y >= RULER and i < layers.size() else -1
		if _drag != "" and pick >= 0:
			var d: float = (e.position.x - _from) / ((size.x - HEAD - 12.0) / _span())
			var v := snappedf(_base + d, 0.25)
			if _drag == "move":
				edited.emit(pick, "delay", v)
			else:
				edited.emit(pick, "dur", maxf(v, 0.25))
			accept_event()
			return
		mouse_default_cursor_shape = CURSOR_ARROW
		if _hover >= 0 and e.position.x > HEAD:
			var r := _bar(_hover, spans)
			if absf(e.position.x - r.end.x) < 7.0:
				mouse_default_cursor_shape = CURSOR_HSIZE
			elif r.has_point(e.position):
				mouse_default_cursor_shape = CURSOR_MOVE
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			_drag = ""
			return
		var i := int((e.position.y - RULER) / ROW)
		if e.position.y < RULER or i >= layers.size():
			return
		accept_event()
		if e.position.x < 26.0:
			toggled.emit(i)
			return
		selected.emit(i)
		if e.position.x <= HEAD:
			return
		var r := _bar(i, spans)
		_from = e.position.x
		if absf(e.position.x - r.end.x) < 7.0:
			_drag = "size"
			_base = (spans[i].y if spans[i].y != INF else _span()) - spans[i].x
		elif r.has_point(e.position):
			_drag = "move"
			_base = float(layers[i].delay)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _drag == "":
		_hover = -1
