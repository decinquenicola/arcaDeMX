class_name Shell
extends CanvasLayer
## Cornice dell'interfaccia: barra in alto, trasporto in basso, dialoghi.

const TOP := 44.0
const BOTTOM := 46.0

const NAV := [["booth", "booth"], ["build", "build"], ["dmx", "dmx"], ["effects", "effects"], ["timeline", "timeline"], ["live", "live"]]

var root := Control.new()
var fps := Label.new()
var current: Section
var work_light := true

var _body := Control.new()
var _bars := Control.new()
var _modal := Control.new()
var _toasts := VBoxContainer.new()
var _name := ""
var _title: Label
var _nav := {}
var _play: Button
var _time: Label
var _beat: Label
var _bpm: Label
var _undo: Button
var _redo: Button
var _black: Button
var _master: HSlider
var _fps_t := 0.0
var _dialog: FileDialog
## Vero finche' la finestra dei file di Windows e' aperta.
var picking := false
## Stato delle sezioni che sopravvive al cambio di schermata.
var memory := {}


func _ready() -> void:
	layer = 10
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Kit.theme()
	add_child(root)
	for c: Control in [_body, _bars, _modal]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_bottom = -BOTTOM - 14
	_toasts.offset_top = _toasts.offset_bottom
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)
	fps.position = Vector2(8, 3)
	fps.add_theme_font_size_override("font_size", 10)
	fps.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86, 0.9))
	fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	fps.add_theme_constant_override("outline_size", 3)
	fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps.visible = Settings.values.show_fps
	root.add_child(fps)


func _process(dt: float) -> void:
	_fps_t += dt
	if _fps_t >= 0.25:
		_fps_t = 0.0
		fps.text = "%d FPS" % Engine.get_frames_per_second()
	var t := App.i.transport
	if _time and _bars.visible:
		_time.text = clock(t.time)
		var b := t.beat
		_beat.text = "%d.%d" % [floori(b / 4.0) + 1, posmod(floori(b), 4) + 1]


static func clock(t: float) -> String:
	var a := absf(t)
	return "%s%d:%02d.%d" % ["-" if t < 0 else "", int(a / 60), int(a) % 60, int(a * 10) % 10]


# ---------------------------------------------------------------------- barre
func _build_bars() -> void:
	Kit.clear(_bars)
	_nav.clear()
	var a := App.i
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _bar_style(true))
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = TOP
	_bars.add_child(top)
	var h := Kit.hbox([], 4)
	top.add_child(h)
	var fps_room := Control.new()
	fps_room.custom_minimum_size.x = 46
	h.add_child(fps_room)
	h.add_child(Kit.icon_button("menu", open_menu, Tr.s("Menu (Esc dalla postazione)", "Menu (Esc from the booth)")))
	h.add_child(Kit.gap(4))
	for n: Array in NAV:
		var b := Kit.icon_button(n[1], func() -> void: a.go(n[0]), "F%d" % (NAV.find(n) + 1), 16)
		b.text = nav_label(n[0])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.add_theme_constant_override("h_separation", 7)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			var st: StyleBoxFlat = b.get_theme_stylebox(s).duplicate()
			st.content_margin_left = 10
			st.content_margin_right = 11
			b.add_theme_stylebox_override(s, st)
		_nav[n[0]] = b
		h.add_child(b)
	h.add_child(Kit.gap())
	_title = Kit.label("", Kit.MUTED, 12)
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.custom_minimum_size.x = 150
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(_title)
	h.add_child(Kit.gap(6))
	_undo = Kit.icon_button("undo", a.undo, Tr.s("Annulla (Ctrl+Z)", "Undo (Ctrl+Z)"))
	_redo = Kit.icon_button("redo", a.redo, Tr.s("Ripeti (Ctrl+Y)", "Redo (Ctrl+Y)"))
	h.add_child(_undo)
	h.add_child(_redo)
	h.add_child(Kit.icon_button("save", a.save, Tr.s("Salva (Ctrl+S)", "Save (Ctrl+S)")))
	h.add_child(Kit.icon_button("gear", open_settings, Tr.s("Impostazioni", "Settings")))

	var bot := PanelContainer.new()
	bot.add_theme_stylebox_override("panel", _bar_style(false))
	bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_top = -BOTTOM
	_bars.add_child(bot)
	var t := a.transport
	var g := Kit.hbox([], 6)
	bot.add_child(g)
	g.add_child(Kit.icon_button("start", func() -> void: t.seek(minf(t.offset, 0.0)), Tr.s("Torna all'inizio", "Back to start")))
	_play = Kit.icon_button("play", t.toggle, Tr.s("Riproduci / pausa (Spazio)", "Play / pause (Space)"), 20)
	g.add_child(_play)
	g.add_child(Kit.icon_button("stop", t.stop, Tr.s("Ferma", "Stop")))
	_time = Kit.label("0:00.0", Kit.TEXT, 15)
	_time.add_theme_font_override("font", Kit.font_mono())
	_time.custom_minimum_size.x = 78
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	g.add_child(_time)
	_beat = Kit.label("1.1", Kit.ACCENT, 15)
	_beat.add_theme_font_override("font", Kit.font_mono())
	_beat.custom_minimum_size.x = 60
	_beat.tooltip_text = Tr.s("Battuta e movimento", "Bar and beat")
	_beat.mouse_filter = Control.MOUSE_FILTER_STOP
	g.add_child(Kit.gap(4))
	g.add_child(_beat)
	_bpm = Kit.label("", Kit.MUTED, 12)
	g.add_child(_bpm)
	g.add_child(Kit.gap())
	g.add_child(Kit.label(Tr.s("Master", "Master"), Kit.MUTED, 12))
	_master = HSlider.new()
	_master.custom_minimum_size.x = 150
	_master.max_value = 1.0
	_master.step = 0.01
	_master.value = a.conductor.master
	_master.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_master.focus_mode = Control.FOCUS_NONE
	_master.tooltip_text = Tr.s("Intensità di tutto lo show", "Overall show intensity")
	_master.value_changed.connect(func(v: float) -> void: a.conductor.master = v)
	g.add_child(_master)
	_black = Kit.button(Tr.s("Blackout", "Blackout"), Callable(), "blackout", Tr.s("Spegne tutto finché è attivo", "Kills all light while on"))
	Kit.toggle(_black, a.conductor.blackout)
	_black.toggled.connect(func(on: bool) -> void: a.conductor.blackout = on)
	g.add_child(_black)


func _bar_style(top: bool) -> StyleBoxFlat:
	var s := Kit.box(Color("0f1217f2"), 0, 4)
	s.content_margin_left = 8
	s.content_margin_right = 10
	s.border_color = Kit.LINE
	if top:
		s.border_width_bottom = 1
	else:
		s.border_width_top = 1
	return s


static func nav_label(n: String) -> String:
	match n:
		"booth": return Tr.s("Postazione", "Booth")
		"build": return Tr.s("Costruisci", "Build")
		"dmx": return "DMX"
		"effects": return Tr.s("Effetti", "Effects")
		"timeline": return Tr.s("Brano e timeline", "Song & timeline")
		"live": return "Live"
	return n


# -------------------------------------------------------------------- sezioni
func rebuild() -> void:
	root.theme = Kit.theme()
	_name = ""
	if App.i.section != "":
		show_section(App.i.section)


func reset_state() -> void:
	memory.clear()


func show_section(name: String) -> void:
	if current:
		current.leave()
		current.queue_free()
		_body.remove_child(current)
	_name = name
	_build_bars()
	_bars.visible = name != "menu"
	match name:
		"menu": current = MenuSection.new()
		"booth": current = BoothSection.new()
		"build": current = BuildSection.new()
		"dmx": current = DmxSection.new()
		"effects": current = EffectsSection.new()
		"timeline": current = TimelineSection.new()
		_: current = LiveSection.new()
	_body.add_child(current)
	if name != "menu":
		current.offset_top = TOP
		current.offset_bottom = -BOTTOM
	current.build()
	for n: String in _nav:
		(_nav[n] as Button).set_pressed_no_signal(n == name)
	update_title()
	on_transport()
	update_insets()


func update_insets() -> void:
	if current:
		App.i.cam.insets = current.insets()


func on_doc(what: Dictionary) -> void:
	update_title()
	on_transport()
	if current:
		current.on_doc(what)


func on_transport() -> void:
	var t := App.i.transport
	if _play:
		_play.icon = Icons.tex("pause" if t.playing else "play", 20)
		_bpm.text = "%s BPM" % String.num(t.bpm, 1).trim_suffix(".0")
		_black.set_pressed_no_signal(App.i.conductor.blackout)
		_master.set_value_no_signal(App.i.conductor.master)
	if current:
		current.on_transport()


func update_title() -> void:
	if _title == null:
		return
	var d := App.i.doc
	var n: String = d.data.name if d.data.name != "" else Tr.s("Show senza nome", "Untitled show")
	_title.text = n + (" •" if d.dirty else "")
	_title.tooltip_text = d.path if d.path != "" else Tr.s("Non ancora salvato", "Not saved yet")
	_title.mouse_filter = Control.MOUSE_FILTER_STOP
	_undo.disabled = not d.can_undo()
	_redo.disabled = not d.can_redo()


# -------------------------------------------------------------------- dialoghi
func modal_open() -> bool:
	return _modal.get_child_count() > 0


func close_modal() -> void:
	Kit.clear(_modal)


func modal(content: Control, width := 460.0, closable := true) -> void:
	close_modal()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	if closable:
		dim.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				close_modal())
	_modal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(center)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color("171b22"), 10, 20, Kit.LINE, 1))
	p.custom_minimum_size.x = width
	p.add_child(content)
	center.add_child(p)


## buttons: elenco di [testo, azione, principale].
func ask(title: String, text: String, buttons: Array) -> void:
	var v := Kit.vbox([Kit.label(title, Kit.TEXT, 17, true), Kit.note(text)], 10)
	var h := Kit.hbox([Kit.gap()], 8)
	for b: Array in buttons:
		var act := func() -> void:
			close_modal()
			if (b[1] as Callable).is_valid():
				b[1].call()
		h.add_child(Kit.primary(b[0], act) if b[2] else Kit.button(b[0], act))
	v.add_child(Kit.gap(4))
	v.add_child(h)
	modal(v, 430)


func toast(text: String, bad := false) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color("0a0c10f2"), 6, 9, Kit.DANGER if bad else Kit.LINE, 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(Kit.label(text, Kit.TEXT, 13))
	_toasts.add_child(p)
	while _toasts.get_child_count() > 3:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(4.0 if bad else 1.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)


func pick_file(saving: bool, fn: Callable, filters := PackedStringArray(["*.arcademx;arcaDeMX"]), folder := "") -> void:
	if picking:
		return
	if _dialog:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.use_native_dialog = true
	_dialog.title = Tr.s("Salva lo show", "Save show") if saving else Tr.s("Apri", "Open")
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	_dialog.filters = filters
	var last: String = Settings.values.last_project
	var dir := folder if folder != "" else (last.get_base_dir() if last != "" and DirAccess.dir_exists_absolute(last.get_base_dir()) else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS))
	_dialog.current_dir = dir
	if saving:
		var n: String = App.i.doc.data.name
		_dialog.current_file = (n if n != "" else Tr.s("Il mio show", "My show")).validate_filename() + "." + ProjectIO.EXT
	_dialog.file_selected.connect(func(p: String) -> void:
		picking = false
		fn.call(p))
	_dialog.canceled.connect(func() -> void: picking = false)
	add_child(_dialog)
	picking = true
	_dialog.popup_centered_ratio(0.6)


func open_settings() -> void:
	modal(SettingsPanel.new(), 620)


func open_new_show() -> void:
	modal(NewShowPanel.new(), 560)


func open_menu() -> void:
	var a := App.i
	var v := Kit.vbox([Kit.label("arcaDeMX", Kit.TEXT, 20, true)], 8)
	v.custom_minimum_size.x = 260
	for it: Array in [
		[Tr.s("Riprendi", "Resume"), "play", func() -> void: pass],
		[Tr.s("Salva", "Save"), "save", func() -> void: a.save()],
		[Tr.s("Salva con nome…", "Save as…"), "save", func() -> void: a.save(true)],
		[Tr.s("Apri…", "Open…"), "open", func() -> void: a.guard_unsaved(func() -> void: pick_file(false, a.open_path))],
		[Tr.s("Nuovo show…", "New show…"), "plus", func() -> void: a.guard_unsaved(open_new_show)],
		[Tr.s("Impostazioni", "Settings"), "gear", open_settings],
		[Tr.s("Menu principale", "Main menu"), "menu", func() -> void: a.guard_unsaved(func() -> void:
			a.open_showcase()
			a.go("menu"))],
		[Tr.s("Esci", "Quit"), "close", func() -> void: a.guard_unsaved(a.quit)],
	]:
		var b := Kit.button(it[0], func() -> void:
			close_modal()
			it[2].call(), it[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 34
		v.add_child(b)
	modal(v, 300)
