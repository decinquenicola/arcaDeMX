class_name TimelineView
extends Control
## Brano, griglia e blocchi. Tutto in battiti: se cambia il BPM i blocchi seguono.

signal selection_changed
signal open_effect(id: int)

const HEAD := 148.0
const RULER := 22.0
const WAVE := 46.0
const ROW := 31.0
const EDGE := 7.0

var app: App
var sel: Array[int] = []
var px := 14.0          # pixel per battito
var left := -1.0        # primo battito visibile
var top := 0.0          # scorrimento verticale in pixel
var snap := 1.0
var brush := 0          # effetto usato dal doppio clic
var follow := true

var _drag := ""
var _from := Vector2.ZERO
var _moved := false
var _start := {}
var _lead := 0
var _hover := 0
var _mouse := Vector2.ZERO
var _clipboard: Array = []
var _drop_at := Vector2.INF


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE


func tracks() -> Array:
	return app.doc.data.tracks


func to_x(beat: float) -> float:
	return HEAD + (beat - left) * px


func to_beat(x: float) -> float:
	return (x - HEAD) / px + left


func track_y(i: int) -> float:
	return RULER + WAVE + i * ROW - top


func track_at(y: float) -> int:
	if y < RULER + WAVE:
		return -1
	var i := int((y - RULER - WAVE + top) / ROW)
	return i if i < tracks().size() else -1


func snapped_beat(b: float) -> float:
	return b if snap <= 0.0 or Input.is_key_pressed(KEY_ALT) else snappedf(b, snap)


func fit() -> void:
	var t := app.transport
	var end := maxf(maxf(t.show_beats, (t.song_length - t.offset) * t.bpm / 60.0), 32.0)
	px = clampf((size.x - HEAD - 20.0) / (end + 2.0), 0.6, 120.0)
	left = -1.0
	queue_redraw()


func zoom(factor: float, at_x: float) -> void:
	var b := to_beat(at_x)
	px = clampf(px * factor, 0.6, 160.0)
	left = b - (at_x - HEAD) / px
	_limit()


func _limit() -> void:
	var t := app.transport
	var end := maxf(t.show_beats, (t.song_length - t.offset) * t.bpm / 60.0) + 64.0
	left = clampf(left, minf(-1.0, -t.offset * t.bpm / 60.0) - 1.0, maxf(end, 0.0))
	top = clampf(top, 0.0, maxf(0.0, tracks().size() * ROW + RULER + WAVE + 8.0 - size.y))


func _process(_dt: float) -> void:
	if follow and app.transport.playing and _drag == "":
		var x := to_x(app.transport.beat)
		if x > size.x - 60.0 or x < HEAD:
			left = app.transport.beat - 60.0 / px
			_limit()
	queue_redraw()


# --------------------------------------------------------------------- disegno
func _draw() -> void:
	var f := get_theme_default_font()
	var t := app.transport
	draw_rect(Rect2(Vector2.ZERO, size), Color("0e1115"))
	var solo := tracks().any(func(k: Dictionary) -> bool: return k.solo)
	for i in tracks().size():
		var y := track_y(i)
		if y > size.y or y + ROW < RULER + WAVE:
			continue
		draw_rect(Rect2(HEAD, y, size.x - HEAD, ROW - 1), Color("15191f") if i % 2 == 0 else Color("12161b"))
	_draw_grid(f)
	for c: Dictionary in app.doc.data.clips:
		_draw_clip(c, f, solo)
	if _drop_at != Vector2.INF:
		var i := track_at(_drop_at.y)
		if i >= 0:
			var b := maxf(snapped_beat(to_beat(_drop_at.x)), 0.0)
			draw_rect(Rect2(to_x(b), track_y(i) + 2, 8.0 * px, ROW - 5), Color(Kit.ACCENT, 0.35))
	# Fascia del brano, sopra le tracce scorrevoli.
	draw_rect(Rect2(0, 0, size.x, RULER + WAVE), Color("0b0d11"))
	_draw_wave()
	_draw_ruler(f)
	if t.loop and t.loop_b > t.loop_a:
		draw_rect(Rect2(to_x(t.loop_a), 0, (t.loop_b - t.loop_a) * px, RULER), Color(Kit.GOOD, 0.25))
	if _drag == "box" and _moved:
		var r := Rect2(_from, Vector2.ZERO).expand(_mouse)
		draw_rect(r, Color(Kit.SELECT, 0.12))
		draw_rect(r, Kit.SELECT, false, 1.0)
	var x := to_x(t.beat)
	if x >= HEAD - 1:
		draw_line(Vector2(x, 0), Vector2(x, size.y), Kit.DANGER, 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 0), Vector2(x + 6, 0), Vector2(x, 9)]), Kit.DANGER)
	_draw_heads(f, solo)


func _grid_step() -> float:
	for s: float in [0.25, 0.5, 1.0, 4.0, 16.0, 32.0, 64.0]:
		if s * px >= 9.0:
			return s
	return 128.0


func _draw_grid(_f: Font) -> void:
	var st := _grid_step()
	var b := floorf(left / st) * st
	var end := to_beat(size.x)
	while b <= end:
		var x := to_x(b)
		if x >= HEAD and b >= 0.0:
			var strong := fmod(b, 16.0) == 0.0
			var bar := fmod(b, 4.0) == 0.0
			draw_line(Vector2(x, RULER), Vector2(x, size.y), Color(1, 1, 1, 0.14 if strong else (0.075 if bar else 0.03)))
		b += st


func _draw_ruler(f: Font) -> void:
	var every := 4.0
	while every * px < 34.0:
		every *= 2.0
	var b := maxf(floorf(left / every) * every, 0.0)
	var end := to_beat(size.x)
	while b <= end:
		var x := to_x(b)
		if x >= HEAD:
			draw_line(Vector2(x, 14), Vector2(x, RULER), Color(1, 1, 1, 0.3))
			draw_string(f, Vector2(x + 4, 13), str(int(b / 4.0) + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Kit.MUTED)
		b += every


func _draw_wave() -> void:
	var t := app.transport
	var mid := RULER + WAVE * 0.5
	if t.peaks.is_empty():
		var msg := Tr.s("Analizzo il brano…", "Analysing the song…") if t.peaks_busy else Tr.s("Nessun brano: importane uno, oppure lavora solo a tempo.", "No song: import one, or just work to the beat.")
		draw_string(get_theme_default_font(), Vector2(HEAD + 14, mid + 4), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Kit.FAINT)
		return
	var n := t.peaks.size()
	var x := HEAD
	var lines := PackedVector2Array()
	while x < size.x:
		var a := t.beat_to_time(to_beat(x)) * Transport.PEAK_RATE
		var b := t.beat_to_time(to_beat(x + 2.0)) * Transport.PEAK_RATE
		if b > 0.0 and a < n:
			var m := 0.0
			var i := maxi(int(a), 0)
			var end := mini(maxi(int(b), i + 1), n)
			var inc := maxi((end - i) / 12, 1)
			while i < end:
				m = maxf(m, t.peaks[i])
				i += inc
			var h := maxf(m * (WAVE * 0.5 - 3.0), 0.5)
			lines.append(Vector2(x, mid - h))
			lines.append(Vector2(x, mid + h))
		x += 2.0
	if lines.size() > 1:
		draw_multiline(lines, Color("5b8fb0"), 1.4)


func clip_rect(c: Dictionary) -> Rect2:
	var i := -1
	for k in tracks().size():
		if int(tracks()[k].id) == int(c.track):
			i = k
	return Rect2(to_x(c.start), track_y(i) + 2, maxf(float(c.length) * px, 3.0), ROW - 5) if i >= 0 else Rect2()


func _draw_clip(c: Dictionary, f: Font, solo: bool) -> void:
	var r := clip_rect(c)
	if r.size.x <= 0.0 or r.end.x < HEAD or r.position.x > size.x or r.end.y < RULER + WAVE or r.position.y > size.y:
		return
	var e := app.doc.find("effects", int(c.effect))
	var col := Color.from_string(e.get("color", "#888888"), Color.GRAY)
	var tr := app.doc.find("tracks", int(c.track))
	var off: bool = tr.mute or (solo and not tr.solo)
	var on := sel.has(int(c.id))
	var a := 0.35 if off else 1.0
	draw_style_box(Kit.box(Color(col.darkened(0.50 if not on else 0.35), a), 4, 0, Color(Color.WHITE if on else col, a), 1), r)
	var fi := float(c.fade_in) * px
	var fo := float(c.fade_out) * px
	if fi > 1.0:
		draw_colored_polygon(PackedVector2Array([r.position, r.position + Vector2(minf(fi, r.size.x), 0), Vector2(r.position.x, r.end.y)]), Color(0, 0, 0, 0.45))
	if fo > 1.0:
		draw_colored_polygon(PackedVector2Array([Vector2(r.end.x, r.position.y), Vector2(r.end.x - minf(fo, r.size.x), r.position.y), r.end]), Color(0, 0, 0, 0.45))
	var x0 := maxf(r.position.x, HEAD) + 6.0
	var w := r.end.x - x0 - 4.0
	if w > 14.0:
		var name: String = e.get("name", "?")
		draw_string(f, Vector2(x0, r.position.y + 17), name, HORIZONTAL_ALIGNMENT_LEFT, w, 12, Color(1, 1, 1, 0.92 * a))
		# Le luci usate, se c'e' posto dopo il nome.
		var used := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10.0
		var lights := app.doc.group_name(app.doc.target_of(c))
		if w - used > f.get_string_size(lights, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x:
			draw_string(f, Vector2(x0 + used, r.position.y + 17), lights, HORIZONTAL_ALIGNMENT_LEFT, w - used, 10, Color(1, 1, 1, 0.6 * a))
	if (int(c.id) == _hover or on) and r.size.x > 26.0:
		for p: Vector2 in [r.position + Vector2(minf(fi, r.size.x - 6.0), 0), Vector2(r.end.x - minf(fo, r.size.x - 6.0), r.position.y)]:
			draw_circle(p + Vector2(0, 2), 3.5, Color.WHITE, true, -1.0, true)


func _draw_heads(f: Font, solo: bool) -> void:
	draw_rect(Rect2(0, RULER + WAVE, HEAD, size.y), Color("171b21"))
	draw_rect(Rect2(0, 0, HEAD, RULER + WAVE), Color("12151a"))
	draw_line(Vector2(HEAD, 0), Vector2(HEAD, size.y), Kit.LINE)
	var song: Dictionary = app.doc.data.song
	draw_texture_rect(Icons.tex("note", 16, Kit.MUTED), Rect2(8, RULER + 14, 16, 16), false)
	draw_string(f, Vector2(30, RULER + 27), song.title if song.file != "" else Tr.s("Senza brano", "No song"), HORIZONTAL_ALIGNMENT_LEFT, HEAD - 36, 12, Kit.TEXT if song.file != "" else Kit.FAINT)
	for i in tracks().size():
		var y := track_y(i)
		if y + ROW < RULER + WAVE or y > size.y:
			continue
		var t: Dictionary = tracks()[i]
		var name: String = t.name if t.name != "" else Tr.s("Traccia %d", "Track %d") % (i + 1)
		if y < RULER + WAVE - 8.0:
			continue
		draw_line(Vector2(0, y + ROW - 1), Vector2(HEAD, y + ROW - 1), Color(1, 1, 1, 0.05))
		draw_string(f, Vector2(9, y + 20), name, HORIZONTAL_ALIGNMENT_LEFT, HEAD - 62, 12, Color(Kit.TEXT, 0.4 if t.mute or (solo and not t.solo) else 1.0))
		for b: Array in [["M", t.mute, HEAD - 46, Kit.DANGER], ["S", t.solo, HEAD - 24, Kit.ACCENT]]:
			var r := Rect2(b[2], y + 7, 19, 17)
			draw_style_box(Kit.box(b[3] if b[1] else Kit.RAISED, 3), r)
			draw_string(f, r.position + Vector2(0, 13), b[0], HORIZONTAL_ALIGNMENT_CENTER, 19, 11, Color(0.08, 0.06, 0.04) if b[1] else Kit.MUTED)


# ----------------------------------------------------------------------- mouse
func clip_at(p: Vector2) -> Dictionary:
	var best := {}
	for c: Dictionary in app.doc.data.clips:
		if clip_rect(c).grow_individual(2, 0, 2, 0).has_point(p):
			best = c
	return best


func _get_tooltip(p: Vector2) -> String:
	var c := clip_at(p) if p.x > HEAD and p.y > RULER + WAVE and _drag == "" else {}
	if c.is_empty():
		return ""
	return "%s\n%s: %s" % [app.doc.find("effects", int(c.effect)).get("name", "?"), Tr.s("Luci", "Lights"), app.doc.group_name(app.doc.target_of(c))]


## Zona di un blocco sotto il mouse: fade_in, fade_out, start, end, move.
func _zone(c: Dictionary, p: Vector2) -> String:
	var r := clip_rect(c)
	if r.size.x > 26.0 and p.y < r.position.y + 9.0:
		if absf(p.x - r.position.x - minf(float(c.fade_in) * px, r.size.x - 6.0)) < 8.0:
			return "fade_in"
		if absf(p.x - r.end.x + minf(float(c.fade_out) * px, r.size.x - 6.0)) < 8.0:
			return "fade_out"
	if p.x > r.end.x - minf(EDGE, r.size.x * 0.3):
		return "end"
	if p.x < r.position.x + minf(EDGE, r.size.x * 0.3):
		return "start"
	return "move"


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_mouse = e.position
		_motion(e)
	elif e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var up := b.button_index == MOUSE_BUTTON_WHEEL_UP
			if b.ctrl_pressed:
				zoom(1.18 if up else 1.0 / 1.18, maxf(b.position.x, HEAD))
			elif b.shift_pressed or b.position.y < RULER + WAVE or b.position.x > HEAD and tracks().size() * ROW + RULER + WAVE <= size.y:
				left += (-70.0 if up else 70.0) / px
			else:
				top += -ROW if up else ROW
			_limit()
			accept_event()
		elif b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_press(b)
			else:
				_release()
			accept_event()
		elif b.button_index == MOUSE_BUTTON_RIGHT and b.pressed:
			_context(b.position)
			accept_event()
		elif b.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = "pan" if b.pressed else ""
			_from = b.position
			_start = {"left": left}
			accept_event()


func _press(b: InputEventMouseButton) -> void:
	_from = b.position
	_moved = false
	var p := b.position
	if p.x < HEAD:
		var i := track_at(p.y)
		if i >= 0:
			var t: Dictionary = tracks()[i]
			if p.x > HEAD - 26:
				app.doc.edit("timeline", "solo", func() -> void: t.solo = not t.solo)
			elif p.x > HEAD - 48:
				app.doc.edit("timeline", "mute", func() -> void: t.mute = not t.mute)
			elif b.double_click:
				_rename_track(i)
		return
	if p.y < RULER + WAVE:
		if b.shift_pressed:
			_drag = "loop"
			_start = {"a": snapped_beat(to_beat(p.x))}
		else:
			_drag = "seek"
			app.transport.seek(app.transport.beat_to_time(to_beat(p.x)))
		return
	var c := clip_at(p)
	if c.is_empty():
		if b.double_click:
			var i := track_at(p.y)
			if i >= 0:
				add_clip(brush, i, to_beat(p.x))
			return
		_drag = "box"
		return
	if b.double_click:
		open_effect.emit(int(c.effect))
		return
	var id := int(c.id)
	if b.shift_pressed:
		if sel.has(id):
			sel.erase(id)
		else:
			sel.append(id)
		selection_changed.emit()
	elif not sel.has(id):
		sel = [id]
		selection_changed.emit()
	if not sel.has(id):
		return
	_drag = _zone(c, p)
	if _drag == "move" and b.ctrl_pressed:
		_copy_in_place()
		id = sel[0]
	_lead = id
	_start = {}
	for s in sel:
		_start[s] = app.doc.find("clips", s).duplicate()
	app.doc.end_merge()


func _motion(e: InputEventMouseMotion) -> void:
	if _drag == "":
		var c := clip_at(e.position) if e.position.x > HEAD else {}
		_hover = int(c.get("id", 0))
		mouse_default_cursor_shape = CURSOR_ARROW
		if not c.is_empty():
			mouse_default_cursor_shape = {"move": CURSOR_MOVE, "start": CURSOR_HSIZE, "end": CURSOR_HSIZE}.get(_zone(c, e.position), CURSOR_POINTING_HAND)
		return
	if not _moved and e.position.distance_to(_from) < 3.0:
		return
	_moved = true
	match _drag:
		"seek":
			app.transport.seek(app.transport.beat_to_time(to_beat(e.position.x)))
		"pan":
			left = float(_start.left) - (e.position.x - _from.x) / px
			_limit()
		"loop":
			var b := snapped_beat(to_beat(e.position.x))
			var t := app.transport
			t.loop_a = maxf(minf(float(_start.a), b), 0.0)
			t.loop_b = maxf(maxf(float(_start.a), b), 0.0)
			t.loop = t.loop_b > t.loop_a
			app.shell.on_transport()
		"box":
			pass
		_:
			app.doc.edit("timeline", Tr.s("sposta blocco", "move block"), _apply.bind(e.position), "clipdrag")


func _apply(p: Vector2) -> void:
	var d := (p.x - _from.x) / px
	var lead: Dictionary = _start.get(_lead, {})
	if lead.is_empty():
		return
	match _drag:
		"move":
			var to := maxf(snapped_beat(float(lead.start) + d), 0.0)
			var shift := to - float(lead.start)
			for s: Dictionary in _start.values():
				shift = maxf(shift, -float(s.start))
			var rows := 0
			var target := track_at(clampf(p.y, RULER + WAVE + 1, RULER + WAVE + tracks().size() * ROW - top - 1))
			if target >= 0:
				rows = target - _track_index(int(lead.track))
			for s: Dictionary in _start.values():
				var i := _track_index(int(s.track)) + rows
				if i < 0 or i >= tracks().size():
					rows = 0
			for id: int in _start:
				var c := app.doc.find("clips", id)
				c.start = float(_start[id].start) + shift
				c.track = tracks()[_track_index(int(_start[id].track)) + rows].id
		"end":
			var end := maxf(snapped_beat(float(lead.start) + float(lead.length) + d), float(lead.start) + 0.25)
			var grow := end - float(lead.start) - float(lead.length)
			for id: int in _start:
				app.doc.find("clips", id).length = maxf(float(_start[id].length) + grow, 0.25)
		"start":
			var s0 := clampf(snapped_beat(float(lead.start) + d), 0.0, float(lead.start) + float(lead.length) - 0.25)
			var ds := s0 - float(lead.start)
			for id: int in _start:
				var o: Dictionary = _start[id]
				var k := clampf(ds, -float(o.start), float(o.length) - 0.25)
				var c := app.doc.find("clips", id)
				c.start = float(o.start) + k
				c.length = float(o.length) - k
		"fade_in", "fade_out":
			for id: int in _start:
				var o: Dictionary = _start[id]
				var v := float(o[_drag]) + (d if _drag == "fade_in" else -d)
				app.doc.find("clips", id)[_drag] = clampf(snappedf(v, 0.25), 0.0, float(o.length))


func _track_index(id: int) -> int:
	for i in tracks().size():
		if int(tracks()[i].id) == id:
			return i
	return 0


func _release() -> void:
	var was := _drag
	_drag = ""
	if was == "box":
		if _moved:
			var r := Rect2(_from, Vector2.ZERO).expand(_mouse)
			sel.clear()
			for c: Dictionary in app.doc.data.clips:
				if clip_rect(c).intersects(r):
					sel.append(int(c.id))
		else:
			sel.clear()
		selection_changed.emit()
	elif _moved and was not in ["seek", "pan", "loop", ""]:
		app.doc.end_merge()
		selection_changed.emit()


# --------------------------------------------------------------------- comandi
func add_clip(effect: int, track: int, beat: float) -> void:
	var e := app.doc.find("effects", effect)
	if e.is_empty():
		app.shell.toast(Tr.s("Prima scegli un effetto dall'elenco a sinistra", "Pick an effect from the list on the left first"), true)
		return
	var cyc := Effects.cycle_length(e)
	var length := cyc if cyc > 0.0 else 16.0
	var d := app.doc.data
	var c := ShowData.new_clip({"next_id": 0}, int(tracks()[track].id), effect, maxf(snapped_beat(beat), 0.0), length)
	app.doc.edit("timeline", Tr.s("aggiungi blocco", "add block"), func() -> void:
		c.id = ShowData.take_id(d)
		d.clips.append(c))
	sel = [int(c.id)]
	selection_changed.emit()


func delete_selected() -> void:
	if sel.is_empty():
		return
	var ids := sel.duplicate()
	sel.clear()
	app.doc.edit("timeline", Tr.s("elimina blocco", "delete block"), func() -> void:
		app.doc.data.clips = app.doc.data.clips.filter(func(c: Dictionary) -> bool: return not ids.has(int(c.id))))
	selection_changed.emit()


func _copy_in_place() -> void:
	var d := app.doc.data
	var ids := sel.duplicate()
	var made: Array[int] = []
	app.doc.edit("timeline", Tr.s("duplica blocco", "duplicate block"), func() -> void:
		for id: int in ids:
			var c := app.doc.find("clips", id).duplicate()
			c.id = ShowData.take_id(d)
			d.clips.append(c)
			made.append(int(c.id)))
	sel = made


func duplicate_selected() -> void:
	if sel.is_empty():
		return
	var a := INF
	var b := 0.0
	for id in sel:
		var c := app.doc.find("clips", id)
		a = minf(a, c.start)
		b = maxf(b, float(c.start) + float(c.length))
	var d := app.doc.data
	var ids := sel.duplicate()
	var made: Array[int] = []
	app.doc.edit("timeline", Tr.s("duplica blocco", "duplicate block"), func() -> void:
		for id: int in ids:
			var c := app.doc.find("clips", id).duplicate()
			c.id = ShowData.take_id(d)
			c.start = float(c.start) + b - a
			d.clips.append(c)
			made.append(int(c.id)))
	sel = made
	selection_changed.emit()


func copy_selected() -> void:
	_clipboard.clear()
	for id in sel:
		_clipboard.append(app.doc.find("clips", id).duplicate())


func paste() -> void:
	if _clipboard.is_empty():
		return
	var a := INF
	for c: Dictionary in _clipboard:
		a = minf(a, c.start)
	var at := maxf(snapped_beat(app.transport.beat), 0.0)
	var d := app.doc.data
	var made: Array[int] = []
	app.doc.edit("timeline", Tr.s("incolla", "paste"), func() -> void:
		for src: Dictionary in _clipboard:
			if app.doc.find("effects", int(src.effect)).is_empty() or app.doc.find("tracks", int(src.track)).is_empty():
				continue
			var c := src.duplicate()
			c.id = ShowData.take_id(d)
			c.start = float(c.start) - a + at
			d.clips.append(c)
			made.append(int(c.id)))
	sel = made
	selection_changed.emit()


func split_at_playhead() -> void:
	var b := app.transport.beat
	var d := app.doc.data
	var hit := []
	for c: Dictionary in d.clips:
		if (sel.is_empty() or sel.has(int(c.id))) and b > float(c.start) + 0.05 and b < float(c.start) + float(c.length) - 0.05:
			hit.append(c)
	if hit.is_empty():
		app.shell.toast(Tr.s("Porta il cursore sopra un blocco per dividerlo", "Move the playhead over a block to split it"), true)
		return
	app.doc.edit("timeline", Tr.s("dividi blocco", "split block"), func() -> void:
		for c: Dictionary in hit:
			var k := c.duplicate()
			k.id = ShowData.take_id(d)
			k.start = b
			k.length = float(c.start) + float(c.length) - b
			k.fade_in = 0.0
			c.length = b - float(c.start)
			c.fade_out = 0.0
			d.clips.append(k))


func _rename_track(i: int) -> void:
	var t: Dictionary = tracks()[i]
	var e := LineEdit.new()
	e.text = t.name
	e.placeholder_text = Tr.s("Nome traccia", "Track name")
	e.max_length = 40
	e.position = Vector2(4, track_y(i) + 2)
	e.size = Vector2(HEAD - 54, ROW - 4)
	add_child(e)
	e.grab_focus()
	e.select_all()
	e.text_submitted.connect(func(_x: String) -> void: e.release_focus())
	e.focus_exited.connect(func() -> void:
		if e.text != t.name:
			app.doc.edit("timeline", Tr.s("nome traccia", "track name"), func() -> void: t.name = e.text)
		e.queue_free())


func _context(p: Vector2) -> void:
	var m := PopupMenu.new()
	add_child(m)
	var acts: Array[Callable] = []
	var add := func(text: String, icon: String, fn: Callable) -> void:
		m.add_icon_item(Icons.tex(icon, 15), text, acts.size())
		acts.append(fn)
	var c := clip_at(p) if p.x > HEAD else {}
	var i := track_at(p.y)
	if not c.is_empty():
		if not sel.has(int(c.id)):
			sel = [int(c.id)]
			selection_changed.emit()
		add.call(Tr.s("Modifica effetto", "Edit effect"), "effects", func() -> void: open_effect.emit(int(c.effect)))
		add.call(Tr.s("Duplica dopo", "Duplicate after"), "copy", duplicate_selected)
		add.call(Tr.s("Dividi al cursore", "Split at playhead"), "cut", split_at_playhead)
		add.call(Tr.s("Elimina", "Delete"), "trash", delete_selected)
	elif i >= 0:
		if p.x > HEAD:
			add.call(Tr.s("Aggiungi un blocco qui", "Add a block here"), "plus", func() -> void: add_clip(brush, i, to_beat(p.x)))
		add.call(Tr.s("Rinomina traccia", "Rename track"), "effect", func() -> void: _rename_track(i))
		if i > 0:
			add.call(Tr.s("Sposta traccia su", "Move track up"), "up", func() -> void: _move_track(i, -1))
		if i < tracks().size() - 1:
			add.call(Tr.s("Sposta traccia giù", "Move track down"), "down", func() -> void: _move_track(i, 1))
		if tracks().size() > 1:
			add.call(Tr.s("Elimina traccia e i suoi blocchi", "Delete track and its blocks"), "trash", func() -> void: _delete_track(i))
	if acts.is_empty():
		m.queue_free()
		return
	m.id_pressed.connect(func(id: int) -> void: acts[id].call())
	m.popup_hide.connect(func() -> void: m.queue_free.call_deferred())
	m.position = Vector2i(get_screen_transform() * p)
	m.popup()


func _move_track(i: int, by: int) -> void:
	app.doc.edit("timeline", Tr.s("sposta traccia", "move track"), func() -> void:
		var t: Dictionary = tracks()[i]
		tracks().remove_at(i)
		tracks().insert(i + by, t))


func _delete_track(i: int) -> void:
	var id := int(tracks()[i].id)
	app.doc.edit("timeline", Tr.s("elimina traccia", "delete track"), func() -> void:
		app.doc.data.clips = app.doc.data.clips.filter(func(c: Dictionary) -> bool: return int(c.track) != id)
		tracks().remove_at(i))
	sel.clear()
	selection_changed.emit()


# ---------------------------------------------------------- trascina e rilascia
func _can_drop_data(p: Vector2, data: Variant) -> bool:
	var good: bool = typeof(data) == TYPE_DICTIONARY and data.has("effect_id") and p.x > HEAD and track_at(p.y) >= 0
	_drop_at = p if good else Vector2.INF
	return good


func _drop_data(p: Vector2, data: Variant) -> void:
	_drop_at = Vector2.INF
	add_clip(int(data.effect_id), track_at(p.y), to_beat(p.x))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT:
		_drop_at = Vector2.INF
		_hover = 0
