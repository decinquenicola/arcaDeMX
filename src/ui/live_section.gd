class_name LiveSection
extends Section
## Pad da lanciare al volo, sopra la timeline.

const HEIGHT := 300.0
const RIGHT := 280.0
const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I,
	KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M, KEY_COMMA]

var picked := 0
var _grid := GridContainer.new()
var _right: VBoxContainer
var _pads: Array[Control] = []
var _keys := PackedStringArray()
var _skip := false


func insets() -> Vector4:
	return Vector4(0, Shell.TOP, RIGHT, Shell.BOTTOM + HEIGHT)


func build() -> void:
	picked = app.shell.memory.get("pad", 0)
	# Nome del tasto secondo la tastiera in uso; chiederlo al sistema costa, basta una volta.
	for k: Key in KEYS:
		var local := k
		if DisplayServer.get_name() != "headless":
			local = DisplayServer.keyboard_get_keycode_from_physical(k)
		var s := OS.get_keycode_string(local)
		_keys.append(s if s.length() == 1 else {KEY_COMMA: ","}.get(local, s))
	var bp := dock("bottom", HEIGHT)
	bp.offset_right = -RIGHT
	_grid.columns = 8
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	bp.add_child(_grid)
	for i in 32:
		var p := Control.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p.draw.connect(_draw_pad.bind(p, i))
		p.gui_input.connect(_pad_input.bind(i))
		_grid.add_child(p)
		_pads.append(p)
	var rp := dock("right", RIGHT)
	_right = Kit.vbox([], 7)
	rp.add_child(_right)
	_fill_right()


func leave() -> void:
	app.shell.memory["pad"] = picked


func _pad(slot: int) -> Dictionary:
	for p: Dictionary in app.doc.data.pads:
		if int(p.slot) == slot:
			return p
	return {}


func _process(_dt: float) -> void:
	for p in _pads:
		p.queue_redraw()


func _draw_pad(c: Control, slot: int) -> void:
	var p := _pad(slot)
	var r := Rect2(Vector2.ZERO, c.size)
	var on := app.conductor.pads.has(slot)
	var f := c.get_theme_default_font()
	var key := _keys[slot]
	if p.is_empty():
		c.draw_style_box(Kit.box(Color("171b2299"), 6, 0, Kit.SELECT if slot == picked else Kit.LINE, 1), r)
		c.draw_string(f, Vector2(7, 15), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Kit.FAINT)
		return
	var e := app.doc.find("effects", int(p.effect))
	var col := Color.from_string(e.get("color", "#ffffff"), Color.WHITE)
	c.draw_style_box(Kit.box(col.darkened(0.12) if on else col.darkened(0.74), 6, 0, Kit.SELECT if slot == picked else Color(col, 0.7), 2 if slot == picked else 1), r)
	var ink := Color(0.04, 0.04, 0.05) if on and col.get_luminance() > 0.35 else Kit.TEXT
	c.draw_string(f, Vector2(7, 15), key + (Tr.s("  tieni", "  hold") if p.flash else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(ink, 0.65))
	var x0 := 60.0 if p.flash else 24.0
	c.draw_string(f, Vector2(x0, 15), app.doc.group_name(app.doc.target_of(p)), HORIZONTAL_ALIGNMENT_RIGHT, maxf(c.size.x - x0 - 7, 1.0), 10, Color(ink, 0.65))
	c.draw_multiline_string(f, Vector2(7, c.size.y - 20), e.get("name", "?"), HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 12, 12, 2, ink)


func _fire(slot: int, down: bool) -> void:
	var p := _pad(slot)
	if p.is_empty():
		return
	var c := app.conductor
	if p.flash:
		if down:
			c.pad_on(slot, c.free_beat)
		else:
			c.pad_off(slot)
	elif down:
		if c.pads.has(slot):
			c.pad_off(slot)
		else:
			c.pad_on(slot, c.free_beat)


func _pad_input(e: InputEvent, slot: int) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and picked != slot:
				picked = slot
				_fill_right()
			_fire(slot, e.pressed)
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			picked = slot
			_fill_right()


func _input(e: InputEvent) -> void:
	# Il rilascio del tasto va colto sempre, altrimenti un lampo resta acceso.
	if e is InputEventKey and not e.pressed:
		var i := KEYS.find(e.physical_keycode)
		if i >= 0 and _pad(i).get("flash", false):
			_fire(i, false)


func handle(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.ctrl_pressed:
		var i := KEYS.find(e.physical_keycode)
		if i >= 0:
			if not e.echo:
				_fire(i, true)
			return true
	return false


func on_doc(_what: Dictionary) -> void:
	if _skip:
		_skip = false
		return
	_fill_right()


func _fill_right() -> void:
	Kit.clear(_right)
	_right.add_child(Kit.title("Pad %d" % (picked + 1)))
	var fx := [[0, Tr.s("Vuoto", "Empty")]]
	for e: Dictionary in app.doc.data.effects:
		fx.append([int(e.id), e.name])
	var p := _pad(picked)
	_right.add_child(Kit.row(Tr.s("Effetto", "Effect"), Kit.option(fx, int(p.get("effect", 0)), func(id: int) -> void:
		var d := app.doc.data
		app.doc.edit("pads", "pad", func() -> void:
			if id == 0:
				d.pads = d.pads.filter(func(q: Dictionary) -> bool: return int(q.slot) != picked)
			elif p.is_empty():
				d.pads.append(ShowData.new_pad(picked, id))
			else:
				p.effect = id))))
	if app.doc.data.effects.is_empty():
		_right.add_child(Kit.note(Tr.s("Prima crea qualche effetto nella sezione Effetti.", "First create some effects in the Effects section.")))
	if not p.is_empty():
		_right.add_child(Kit.row(Tr.s("Luci", "Lights"), EffectsSection.group_option(app, int(p.group), EffectsSection.from_effect(app.doc, int(app.doc.find("effects", int(p.effect)).get("group", 0))), func(g: int) -> void:
			app.doc.edit("pads", "pad", func() -> void: p.group = g))))
		_right.add_child(Kit.row(Tr.s("Pressione", "Press"), Kit.segments([[false, Tr.s("Interruttore", "Toggle")], [true, Tr.s("Finché tieni", "Hold")]], p.flash, func(x: bool) -> void:
			app.doc.edit("pads", "pad", func() -> void: p.flash = x))))
	_right.add_child(Kit.gap(6))
	_right.add_child(Kit.button(Tr.s("Spegni tutti i pad", "Release all pads"), app.conductor.pads_clear, "stop"))
	_right.add_child(Kit.note(Tr.s("Clicca un pad o premi il tasto indicato. I pad suonano sopra la timeline: puoi improvvisare anche mentre il brano va.", "Click a pad or press its key. Pads play on top of the timeline, so you can improvise while the song runs.")))
