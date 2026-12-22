class_name WaveView
extends Control
## Anteprima dell'onda con un punto per luce, e disegno della curva libera.

signal curve_changed(points: Array)

var layer := {}
var units := 8
var beat := Callable()
var _grab := -1

const PAD := 10.0


func _init() -> void:
	custom_minimum_size = Vector2(0, 92)


func _process(_dt: float) -> void:
	queue_redraw()


func _area() -> Rect2:
	return Rect2(Vector2(PAD, PAD), size - Vector2(PAD, PAD) * 2.0)


func _xy(p: Vector2) -> Vector2:
	var a := _area()
	return a.position + Vector2(p.x, 1.0 - p.y) * a.size


func _curve() -> PackedVector2Array:
	var c := PackedVector2Array()
	for p: Array in layer.curve:
		c.append(Vector2(p[0], p[1]))
	return c


func _draw() -> void:
	draw_style_box(Kit.box(Color("0f1217"), 6), Rect2(Vector2.ZERO, size))
	if layer.is_empty():
		return
	var a := _area()
	for k in 3:
		var y := a.position.y + a.size.y * k / 2.0
		draw_line(Vector2(a.position.x, y), Vector2(a.end.x, y), Color(1, 1, 1, 0.05))
	var kind := Wave.index(layer.wave)
	var curve := _curve()
	var line := PackedVector2Array()
	var n := 160
	for i in n + 1:
		var x := i / float(n)
		line.append(_xy(Vector2(x, clampf(Wave.sample(kind, x * 0.99999, layer.duty, 0, curve), 0.0, 1.0))))
	draw_polyline(line, Color(Kit.ACCENT, 0.85), 2.0, true)
	if kind == Wave.CURVE:
		for i in curve.size():
			draw_circle(_xy(curve[i]), 5.0, Kit.TEXT if i != _grab else Kit.ACCENT, true, -1.0, true)
	if beat.is_valid() and kind != Wave.CONST and float(layer.period) > 0.0:
		var cyc: float = beat.call() / float(layer.period)
		var m := mini(units, 24)
		for i in m:
			var ph := cyc + float(layer.offset) - float(i) / m * float(layer.spread)
			var f := fposmod(ph, 1.0)
			var v := clampf(Wave.sample(kind, f if kind not in [Wave.RANDOM, Wave.SMOOTH_RANDOM] else ph, layer.duty, i, curve), 0.0, 1.0)
			draw_circle(_xy(Vector2(f, v)), 3.0, Color(Kit.SELECT, 1.0 if i == 0 else 0.55), true, -1.0, true)


func _gui_input(e: InputEvent) -> void:
	if layer.is_empty() or layer.wave != "curve":
		return
	var a := _area()
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		var pts: Array = (layer.curve as Array).duplicate(true)
		var at: Vector2 = ((b.position - a.position) / a.size).clamp(Vector2.ZERO, Vector2.ONE)
		var near := -1
		for i in pts.size():
			if _xy(Vector2(pts[i][0], pts[i][1])).distance_to(b.position) < 10.0:
				near = i
		if b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
			if near < 0 and pts.size() < 32:
				pts.append([snappedf(at.x, 0.001), snappedf(1.0 - at.y, 0.001)])
				pts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
				for i in pts.size():
					if is_equal_approx(pts[i][0], snappedf(at.x, 0.001)):
						near = i
				curve_changed.emit(pts)
			_grab = near
			accept_event()
		elif b.pressed and b.button_index == MOUSE_BUTTON_RIGHT and near >= 0 and pts.size() > 1:
			pts.remove_at(near)
			curve_changed.emit(pts)
			accept_event()
		elif not b.pressed:
			_grab = -1
	elif e is InputEventMouseMotion and _grab >= 0:
		var pts: Array = (layer.curve as Array).duplicate(true)
		if _grab >= pts.size():
			return
		var at: Vector2 = ((e.position - a.position) / a.size).clamp(Vector2.ZERO, Vector2.ONE)
		var lo: float = pts[_grab - 1][0] + 0.002 if _grab > 0 else 0.0
		var hi: float = pts[_grab + 1][0] - 0.002 if _grab < pts.size() - 1 else 1.0
		pts[_grab] = [clampf(at.x, lo, maxf(hi, lo)), 1.0 - at.y]
		curve_changed.emit(pts)
		accept_event()
