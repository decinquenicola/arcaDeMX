class_name TimelineSection
extends Section

const LEFT := 206.0
const RIGHT := 288.0

var _view := TimelineView.new()
var _left: VBoxContainer
var _right: VBoxContainer
var _tools: HBoxContainer
var _skip := false
var _taps: Array[int] = []
var _height := 330.0
var _wait_fit := true


func insets() -> Vector4:
	return Vector4(LEFT, Shell.TOP, RIGHT, Shell.BOTTOM + _height)


func build() -> void:
	var mem: Dictionary = app.shell.memory.get("timeline", {})
	_height = clampf(get_viewport_rect().size.y * 0.42, 260.0, 460.0)
	var lp := dock("left", LEFT)
	_left = Kit.vbox([], 6)
	lp.add_child(_left)
	var rp := dock("right", RIGHT)
	_right = Kit.vbox([], 7)
	rp.add_child(_right)
	var bp := dock("bottom", _height)
	bp.offset_left = LEFT
	bp.offset_right = -RIGHT
	bp.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL_SOLID, 0, 0))
	var bv := Kit.vbox([], 0)
	bp.add_child(bv)
	var tp := MarginContainer.new()
	for s in ["left", "right"]:
		tp.add_theme_constant_override("margin_" + s, 8)
	for s in ["top", "bottom"]:
		tp.add_theme_constant_override("margin_" + s, 5)
	_tools = Kit.hbox([], 5)
	tp.add_child(_tools)
	bv.add_child(tp)
	_view.app = app
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.brush = mem.get("brush", 0)
	_view.snap = mem.get("snap", 1.0)
	if mem.has("px"):
		_view.px = mem.px
		_view.left = mem.left
		_view.top = mem.top
		_wait_fit = false
	bv.add_child(_view)
	_view.selection_changed.connect(_fill_right)
	_view.open_effect.connect(_open_effect)
	app.transport.peaks_ready.connect(_on_peaks)
	if app.doc.find("effects", _view.brush).is_empty() and not app.doc.data.effects.is_empty():
		_view.brush = int(app.doc.data.effects[0].id)
	_fill_left()
	_fill_tools()
	_fill_right()


func leave() -> void:
	app.shell.memory["timeline"] = {"px": _view.px, "left": _view.left, "top": _view.top, "brush": _view.brush, "snap": _view.snap}
	app.transport.peaks_ready.disconnect(_on_peaks)


func _process(_dt: float) -> void:
	if _wait_fit and _view.size.x > 300.0:
		_wait_fit = false
		_view.fit()


func _on_peaks() -> void:
	_view.queue_redraw()
	_fill_right()


func _open_effect(id: int) -> void:
	var mem: Dictionary = app.shell.memory.get("effects", {})
	mem.id = id
	mem.tab = "mine"
	app.shell.memory["effects"] = mem
	app.go("effects")


func on_doc(what: Dictionary) -> void:
	var keep: Array[int] = []
	for id in _view.sel:
		if not app.doc.find("clips", id).is_empty():
			keep.append(id)
	_view.sel = keep
	if what.has("all") or what.has("effects"):
		_fill_left()
	if _skip and not what.has("all"):
		_skip = false
		return
	_skip = false
	if _view._drag == "":
		_fill_right()
	_fill_tools()


func on_transport() -> void:
	if _tools and _tools.has_node("loop"):
		(_tools.get_node("loop") as Button).set_pressed_no_signal(app.transport.loop)


# ------------------------------------------------------------------- strumenti
func _fill_tools() -> void:
	Kit.clear(_tools)
	var t := app.transport
	_tools.add_child(Kit.button(Tr.s("Importa brano…", "Import song…"), _import, "note", "MP3, OGG, WAV"))
	_tools.add_child(Kit.gap(4))
	var snaps := [[0.0, Tr.s("Libero", "Free")], [0.25, "1/4 beat"], [0.5, "1/2 beat"], [1.0, "1 beat"], [4.0, Tr.s("1 battuta", "1 bar")], [16.0, Tr.s("4 battute", "4 bars")]]
	var o := Kit.option(snaps, _view.snap, func(v: float) -> void: _view.snap = v)
	o.icon = Icons.tex("magnet", 14, Kit.MUTED)
	o.custom_minimum_size.x = 112
	o.tooltip_text = Tr.s("I blocchi si agganciano a questo passo (Alt per muoverli liberi)", "Blocks snap to this step (hold Alt to move freely)")
	_tools.add_child(o)
	var lp := Kit.icon_button("loop", Callable(), Tr.s("Ripeti il tratto: trascina con Maiusc sul righello per sceglierlo", "Loop a section: Shift-drag on the ruler to choose it"), 16)
	lp.name = "loop"
	Kit.toggle(lp, t.loop)
	lp.toggled.connect(func(on: bool) -> void:
		if on and t.loop_b <= t.loop_a:
			var b := maxf(floorf(t.beat / 16.0) * 16.0, 0.0)
			t.loop_a = b
			t.loop_b = b + 16.0
		t.loop = on)
	_tools.add_child(lp)
	_tools.add_child(Kit.icon_button("cut", _view.split_at_playhead, Tr.s("Dividi i blocchi al cursore (X)", "Split blocks at the playhead (X)"), 16))
	_tools.add_child(Kit.gap())
	_tools.add_child(Kit.button(Tr.s("Traccia", "Track"), func() -> void:
		app.doc.edit("timeline", Tr.s("aggiungi traccia", "add track"), func() -> void: app.doc.data.tracks.append(ShowData.new_track(app.doc.data, ""))), "plus", Tr.s("Aggiungi una traccia", "Add a track")))
	_tools.add_child(Kit.icon_button("minus", func() -> void: _view.zoom(0.75, _view.size.x * 0.5), Tr.s("Riduci (Ctrl + rotella)", "Zoom out (Ctrl + wheel)"), 16))
	_tools.add_child(Kit.icon_button("plus", func() -> void: _view.zoom(1.33, _view.size.x * 0.5), Tr.s("Ingrandisci (Ctrl + rotella)", "Zoom in (Ctrl + wheel)"), 16))
	_tools.add_child(Kit.icon_button("spread", _view.fit, Tr.s("Mostra tutto lo show", "Fit the whole show"), 16))


func _import() -> void:
	app.shell.pick_file(false, func(p: String) -> void:
		if app.import_song(p):
			_wait_fit = true
			app.shell.toast(Tr.s("Brano importato. Se la griglia non coincide, usa Trova BPM.", "Song imported. If the grid is off, use Find BPM.")),
		PackedStringArray(["*.mp3,*.ogg,*.wav;Audio"]), OS.get_system_dir(OS.SYSTEM_DIR_MUSIC))


# ------------------------------------------------------------------- tavolozza
func _fill_left() -> void:
	Kit.clear(_left)
	_left.add_child(Kit.title(Tr.s("Effetti", "Effects")))
	_left.add_child(Kit.note(Tr.s("Trascinali sulle tracce.", "Drag them onto the tracks.")))
	var v := Kit.vbox([], 3)
	for part: Array in EffectsSection.by_lights(app.doc):
		if part[0] != "":
			v.add_child(Kit.section(part[0]))
		for e: Dictionary in part[1]:
			var b := EffectChip.new()
			b.effect = e
			b.setup(int(e.id) == _view.brush)
			b.pressed.connect(func() -> void:
				_view.brush = int(e.id)
				_fill_left.call_deferred())
			v.add_child(b)
	if app.doc.data.effects.is_empty():
		v.add_child(Kit.note(Tr.s("Lo show non ha ancora effetti.", "The show has no effects yet.")))
		v.add_child(Kit.button(Tr.s("Vai agli effetti", "Go to effects"), func() -> void: app.go("effects"), "effects"))
	_left.add_child(Kit.scroll(v))


class EffectChip:
	extends Button
	var effect := {}

	func setup(on: bool) -> void:
		text = effect.name
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		clip_text = true
		focus_mode = Control.FOCUS_NONE
		toggle_mode = true
		set_pressed_no_signal(on)
		tooltip_text = Tr.s("Trascina su una traccia, oppure doppio clic su una traccia per inserirlo lì", "Drag onto a track, or double-click a track to insert it there")
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			var st := Kit.box({"normal": Kit.RAISED, "hover": Kit.RAISED_HI}.get(s, Kit.ACCENT_DARK), 5, 6)
			st.border_color = Color.from_string(effect.color, Kit.ACCENT)
			st.border_width_left = 4
			st.content_margin_left = 12
			add_theme_stylebox_override(s, st)

	func _get_drag_data(_p: Vector2) -> Variant:
		var l := Label.new()
		l.text = "  " + str(effect.name)
		l.add_theme_stylebox_override("normal", Kit.box(Color.from_string(effect.color, Kit.ACCENT).darkened(0.4), 5, 6))
		set_drag_preview(l)
		return {"effect_id": int(effect.id)}


# ------------------------------------------------------------------- ispettore
func _edit_song(field: String, v: Variant, merge := "") -> void:
	_skip = merge != ""
	app.doc.edit("song", Tr.s("brano", "song"), func() -> void: app.doc.data.song[field] = v, merge)


func _fill_right() -> void:
	Kit.clear(_right)
	if _view.sel.is_empty():
		_fill_song()
	else:
		_fill_clip()


func _fill_song() -> void:
	var s: Dictionary = app.doc.data.song
	_right.add_child(Kit.title(Tr.s("Brano e tempo", "Song and tempo")))
	if s.file != "":
		var n := Kit.label(s.title, Kit.ACCENT, 13)
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_right.add_child(Kit.hbox([n, Kit.label(Shell.clock(s.length), Kit.MUTED, 12), Kit.icon_button("trash", func() -> void: _edit_song("file", ""), Tr.s("Togli il brano", "Remove the song"), 14)]))
	_right.add_child(NumField.make("BPM", s.bpm, 40.0, 220.0, 0.1, func(v: float) -> void: _edit_song("bpm", v, "bpm")))
	var auto := Kit.button(Tr.s("Trova BPM", "Find BPM"), _detect, "effects", Tr.s("Analizza il brano e allinea la griglia", "Analyse the song and align the grid"))
	auto.disabled = app.transport.peaks.is_empty()
	_right.add_child(Kit.hbox([Kit.expand(auto), Kit.expand(Kit.button(Tr.s("Batti il tempo", "Tap tempo"), _tap, "target", Tr.s("Clicca a tempo, almeno quattro volte", "Click on the beat, at least four times")))]))
	_right.add_child(NumField.make(Tr.s("Primo battito", "First beat"), s.offset, -2.0, 10.0, 0.01, func(v: float) -> void: _edit_song("offset", v, "off"), {"suffix": " s", "reset": 0.0, "tip": Tr.s("Sposta la griglia finché coincide con la musica", "Shift the grid until it matches the music")}))
	_right.add_child(Kit.section(Tr.s("Come si usa", "How it works")))
	_right.add_child(Kit.note(Tr.s("Trascina un effetto su una traccia: nasce un blocco. Il blocco dice quale effetto parte, quando, per quanto e su quali luci.", "Drag an effect onto a track to make a block. A block says which effect plays, when, for how long and on which lights.")))
	_right.add_child(Kit.note(Tr.s("Tira i bordi del blocco per la durata e i pallini in alto per le dissolvenze. Cliccalo per cambiarne le luci.", "Pull a block's edges to set its length and the top dots to fade. Click it to change its lights.")))
	_right.add_child(Kit.note(Tr.s("La traccia più in alto ha la precedenza su colori e movimenti; per l'intensità vince il valore più forte.", "The top track wins for colour and movement; for intensity the highest value wins.")))
	_right.add_child(Kit.note(Tr.s("Ctrl trascina una copia. Ctrl+D duplica, Ctrl+C e Ctrl+V copiano, X divide, Canc elimina.", "Ctrl-drag makes a copy. Ctrl+D duplicates, Ctrl+C and Ctrl+V copy, X splits, Del deletes.")))


func _detect() -> void:
	var r := Transport.detect_bpm(app.transport.peaks)
	if r == Vector2.ZERO:
		app.shell.toast(Tr.s("Non trovo un ritmo chiaro: usa Batti il tempo", "No clear rhythm found: use Tap tempo"), true)
		return
	app.doc.edit("song", Tr.s("trova BPM", "find BPM"), func() -> void:
		app.doc.data.song.bpm = snappedf(r.x, 0.01)
		app.doc.data.song.offset = snappedf(r.y, 0.001))
	app.shell.toast("%s BPM" % String.num(r.x, 2))


func _tap() -> void:
	var now := Time.get_ticks_msec()
	if not _taps.is_empty() and now - _taps[_taps.size() - 1] > 2000:
		_taps.clear()
	_taps.append(now)
	if _taps.size() > 12:
		_taps.pop_front()
	if _taps.size() >= 4:
		var bpm := 60000.0 * (_taps.size() - 1) / float(_taps[_taps.size() - 1] - _taps[0])
		_edit_song("bpm", clampf(snappedf(bpm, 0.1), 40.0, 220.0), "tap")
		app.shell.toast("%s BPM" % String.num(bpm, 1))


func _fill_clip() -> void:
	var list: Array[Dictionary] = []
	for id in _view.sel:
		list.append(app.doc.find("clips", id))
	var c := list[0]
	var e := app.doc.find("effects", int(c.effect))
	_right.add_child(Kit.title(e.name if list.size() == 1 else Tr.plural(list.size(), "blocco selezionato", "blocchi selezionati", "block selected", "blocks selected")))
	var v := Kit.vbox([], 7)
	var put := func(field: String, x: Variant, merge: bool) -> void:
		_skip = merge
		app.doc.edit("timeline", Tr.s("blocco", "block"), func() -> void:
			for k in list:
				k[field] = x, "c_" + field if merge else "")
	var fx := []
	for q: Dictionary in app.doc.data.effects:
		fx.append([int(q.id), q.name])
	v.add_child(Kit.row(Tr.s("Effetto", "Effect"), Kit.option(fx, int(c.effect), func(id: int) -> void: put.call("effect", id, false))))
	v.add_child(Kit.row(Tr.s("Luci", "Lights"), EffectsSection.group_option(app, int(c.group), EffectsSection.from_effect(app.doc, int(e.group)), func(g: int) -> void: put.call("group", g, false)),
		Tr.s("Di solito quelle scelte nell'effetto. Cambiale per usare lo stesso effetto su altre luci, solo in questo blocco.", "Usually the ones chosen in the effect. Change them to use the same effect on other lights, in this block only.")))
	v.add_child(NumField.make(Tr.s("Intensità", "Intensity"), c.gain, 0.0, 1.0, 0.01, func(x: float) -> void: put.call("gain", x, true), {"scale": 100.0, "suffix": "%", "reset": 1.0}))
	v.add_child(NumField.make(Tr.s("Velocità", "Speed"), c.speed, 0.0625, 16.0, 0.01, func(x: float) -> void: put.call("speed", x, true), {"stops": [0.125, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 8.0], "stop_text": func(x: float) -> String: return EffectsSection.period_text(x) + "x", "reset": 1.0}))
	v.add_child(Kit.section(Tr.s("Durata (in battiti)", "Length (in beats)")))
	if list.size() == 1:
		v.add_child(NumField.make(Tr.s("Inizio", "Start"), c.start, 0.0, 1024.0, 0.25, func(x: float) -> void: put.call("start", x, true)))
	v.add_child(NumField.make(Tr.s("Lunghezza", "Length"), c.length, 0.25, 256.0, 0.25, func(x: float) -> void: put.call("length", x, true)))
	v.add_child(NumField.make(Tr.s("Entra in", "Fade in"), c.fade_in, 0.0, 32.0, 0.25, func(x: float) -> void: put.call("fade_in", x, true), {"reset": 0.0}))
	v.add_child(NumField.make(Tr.s("Esce in", "Fade out"), c.fade_out, 0.0, 32.0, 0.25, func(x: float) -> void: put.call("fade_out", x, true), {"reset": 0.0}))
	v.add_child(Kit.gap(4))
	if list.size() == 1:
		v.add_child(Kit.button(Tr.s("Modifica effetto", "Edit effect"), func() -> void: _open_effect(int(c.effect)), "effects"))
	v.add_child(Kit.hbox([Kit.expand(Kit.button(Tr.s("Duplica", "Duplicate"), _view.duplicate_selected, "copy", "Ctrl+D")), Kit.expand(Kit.button(Tr.s("Elimina", "Delete"), _view.delete_selected, "trash", Tr.s("Canc", "Del")))]))
	_right.add_child(Kit.scroll(v))


func handle(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_DELETE, KEY_BACKSPACE:
				_view.delete_selected()
				return true
			KEY_X:
				if not e.ctrl_pressed:
					_view.split_at_playhead()
					return true
			KEY_D:
				if e.ctrl_pressed:
					_view.duplicate_selected()
					return true
			KEY_C:
				if e.ctrl_pressed:
					_view.copy_selected()
					return true
			KEY_V:
				if e.ctrl_pressed:
					_view.paste()
					return true
			KEY_A:
				if e.ctrl_pressed:
					_view.sel.clear()
					for c: Dictionary in app.doc.data.clips:
						_view.sel.append(int(c.id))
					_fill_right()
					return true
			KEY_ESCAPE:
				if not _view.sel.is_empty():
					_view.sel.clear()
					_fill_right()
					return true
			KEY_LEFT, KEY_RIGHT:
				var t := app.transport
				var st := 4.0 if e.shift_pressed else 1.0
				t.seek(t.beat_to_time(maxf(roundf(t.beat) + (st if e.keycode == KEY_RIGHT else -st), 0.0)))
				return true
	return false
