class_name EffectsSection
extends Section
## Programmazione degli effetti: libreria, passi concatenati e controlli.

const LEFT := 236.0
const RIGHT := 326.0
const BOTTOM := 246.0
const PERIODS := [0.0, 0.0625, 0.125, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0, 24.0, 32.0, 64.0]

var current := 0
var step := 0
var preset := {}
## Luci per il prossimo effetto aggiunto allo show e per provare quelli pronti.
var group := 0

var _tab := "mine"
var _advanced := false
var _left: VBoxContainer
var _head: HBoxContainer
var _right: VBoxContainer
var _steps := StepsView.new()
var _wave: WaveView
var _skip := false


func insets() -> Vector4:
	return Vector4(LEFT, Shell.TOP, RIGHT, Shell.BOTTOM + BOTTOM)


func build() -> void:
	var mem: Dictionary = app.shell.memory.get("effects", {})
	current = mem.get("id", 0)
	_tab = mem.get("tab", "mine" if not app.doc.data.effects.is_empty() else "ready")
	group = mem.get("group", 0)
	if group > 0 and app.doc.find("groups", group).is_empty():
		group = 0
	_advanced = mem.get("adv", false)
	var lp := dock("left", LEFT)
	_left = Kit.vbox([], 8)
	lp.add_child(_left)
	var rp := dock("right", RIGHT)
	_right = Kit.vbox([], 6)
	rp.add_child(_right)
	var bp := dock("bottom", BOTTOM)
	bp.offset_left = LEFT
	bp.offset_right = -RIGHT
	var bv := Kit.vbox([], 6)
	bp.add_child(bv)
	_head = Kit.hbox([], 6)
	bv.add_child(_head)
	_steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steps.beat = func() -> float: return app.conductor.preview_beat
	_steps.lights = func(l: Dictionary) -> String: return app.doc.group_name(int(l.group)) if int(l.group) != 0 else ""
	_steps.selected.connect(func(i: int) -> void:
		step = i
		_steps.pick = i
		app.doc.end_merge()
		_fill_right())
	_steps.toggled.connect(func(i: int) -> void:
		if preset.is_empty():
			_change(Tr.s("attiva passo", "toggle step"), func() -> void: _effect().layers[i].on = not _effect().layers[i].on))
	_steps.edited.connect(func(i: int, field: String, v: Variant) -> void:
		if preset.is_empty():
			_set_field(field, v, true))
	bv.add_child(Kit.scroll(_steps))
	if app.doc.find("effects", current).is_empty():
		current = int(app.doc.data.effects[0].id) if not app.doc.data.effects.is_empty() else 0
	refresh()


func leave() -> void:
	app.shell.memory["effects"] = {"id": current, "tab": _tab, "group": group, "adv": _advanced}
	app.conductor.set_preview({})


func _effect() -> Dictionary:
	return preset if not preset.is_empty() else app.doc.find("effects", current)


func refresh() -> void:
	_fill_left()
	_fill_head()
	_sync_steps()
	_fill_right()
	_send_preview()


func _sync_steps() -> void:
	var e := _effect()
	_steps.layers = e.get("layers", [])
	step = clampi(step, 0, maxi(_steps.layers.size() - 1, 0))
	_steps.pick = step if not _steps.layers.is_empty() else -1
	_steps.cycle = Effects.cycle_length(e) if not e.is_empty() else 0.0
	_steps.refresh()


func _send_preview() -> void:
	app.conductor.set_preview(_effect(), group if not preset.is_empty() else 0)


func on_doc(what: Dictionary) -> void:
	if _skip and not what.has("all"):
		_skip = false
		_sync_steps()
		_send_preview()
		return
	_skip = false
	if not preset.is_empty() and what.has("all"):
		_send_preview()
		return
	refresh()


# --------------------------------------------------------------------- libreria
func _fill_left() -> void:
	Kit.clear(_left)
	_left.add_child(Kit.segments([["mine", Tr.s("In questo show", "In this show")], ["ready", Tr.s("Pronti", "Ready-made")]], _tab, func(t: String) -> void:
		_tab = t
		if t == "mine":
			preset = {}
		refresh.call_deferred()))
	var v := Kit.vbox([], 3)
	if _tab == "mine":
		_left.add_child(Kit.primary(Tr.s("Nuovo effetto", "New effect"), _new_effect, "plus"))
		if app.doc.data.effects.is_empty():
			v.add_child(Kit.note(Tr.s("Ancora nessun effetto. Creane uno, oppure prendi spunto da quelli pronti.", "No effects yet. Create one, or start from a ready-made one.")))
		for part: Array in by_lights(app.doc):
			if part[0] != "":
				v.add_child(Kit.section(part[0]))
			for e: Dictionary in part[1]:
				v.add_child(_entry(e, int(e.id) == current, func() -> void:
					preset = {}
					current = int(e.id)
					step = 0
					refresh.call_deferred()))
	else:
		v.add_child(Kit.note(Tr.s("Clicca per provarlo sul palco, poi aggiungilo allo show.", "Click to try it on stage, then add it to the show.")))
		var last := ""
		for p in Presets.all():
			if p.cat != last:
				last = p.cat
				v.add_child(Kit.section(Presets.category_name(p.cat)))
			v.add_child(_entry(p, preset.get("name", "") == p.name, func() -> void:
				preset = p
				step = 0
				app.conductor.preview_beat = 0.0
				refresh.call_deferred()))
	_left.add_child(Kit.scroll(v))


## Effetti divisi secondo le luci che usano: elenco di [titolo, effetti].
static func by_lights(doc: Doc) -> Array:
	var parts := {}
	for e: Dictionary in doc.data.effects:
		if not parts.has(int(e.group)):
			parts[int(e.group)] = []
		parts[int(e.group)].append(e)
	var out := []
	for g: int in parts:
		out.append(["" if parts.size() == 1 and g == 0 else doc.group_name(g), parts[g]])
	return out


func _entry(e: Dictionary, on: bool, fn: Callable) -> Button:
	var b := Kit.button(e.name if e.name != "" else Tr.s("Senza nome", "Untitled"), fn)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		var st := Kit.box({"normal": Kit.RAISED, "hover": Kit.RAISED_HI}.get(s, Kit.ACCENT_DARK), 5, 6)
		st.border_color = Color.from_string(e.color, Kit.ACCENT)
		st.border_width_left = 4
		st.content_margin_left = 12
		b.add_theme_stylebox_override(s, st)
	return b


func _new_effect() -> void:
	var e := Effects.default_effect(0, Tr.s("Effetto %d", "Effect %d") % (app.doc.data.effects.size() + 1))
	e.color = "#" + Color.from_hsv(fposmod(app.doc.data.effects.size() * 0.618, 1.0), 0.65, 1.0).to_html(false)
	e.group = group
	e.layers.append(Effects.default_layer("dimmer"))
	_insert(e)


func _insert(e: Dictionary) -> void:
	var d := app.doc.data
	preset = {}
	_tab = "mine"
	step = 0
	app.doc.edit("effects", Tr.s("nuovo effetto", "new effect"), func() -> void:
		e.id = ShowData.take_id(d)
		current = e.id
		d.effects.append(e))


# -------------------------------------------------------------- testata e passi
func _fill_head() -> void:
	Kit.clear(_head)
	var e := _effect()
	if e.is_empty():
		_head.add_child(Kit.note(Tr.s("Scegli o crea un effetto.", "Pick or create an effect.")))
		return
	if not preset.is_empty():
		_head.add_child(Kit.title(e.name))
		_head.add_child(Kit.gap())
		_add_lights(group, func(g: int) -> void:
			group = g
			_send_preview())
		_head.add_child(Kit.primary(Tr.s("Aggiungi allo show", "Add to show"), func() -> void: _insert(Presets.instance(preset, 0, group)), "plus"))
		return
	var c := ColorPickerButton.new()
	c.color = Color.from_string(e.color, Color.WHITE)
	c.edit_alpha = false
	c.custom_minimum_size = Vector2(26, 26)
	c.focus_mode = Control.FOCUS_NONE
	c.tooltip_text = Tr.s("Colore dell'etichetta", "Label colour")
	c.color_changed.connect(func(col: Color) -> void: _change(Tr.s("colore etichetta", "label colour"), func() -> void: e.color = "#" + col.to_html(false), "ecol"))
	_head.add_child(c)
	var n := LineEdit.new()
	n.text = e.name
	n.custom_minimum_size.x = 90
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.max_length = 60
	n.text_submitted.connect(func(_t: String) -> void: n.release_focus())
	n.focus_exited.connect(func() -> void:
		if n.text != e.name:
			app.doc.edit("effects", Tr.s("nome effetto", "effect name"), func() -> void: e.name = n.text))
	_head.add_child(n)
	var add := MenuButton.new()
	add.text = Tr.s("Aggiungi passo", "Add step")
	add.icon = Icons.tex("plus", 16)
	add.flat = false
	add.focus_mode = Control.FOCUS_NONE
	var pop := add.get_popup()
	for i in Effects.PARAMS.size():
		pop.add_icon_item(Icons.tex(Effects.PARAMS[i], 16), param_name(Effects.PARAMS[i]), i)
	pop.id_pressed.connect(_add_step)
	_head.add_child(add)
	_head.add_child(Kit.gap(6))
	_add_lights(int(e.group), func(g: int) -> void: _change(Tr.s("luci dell'effetto", "effect lights"), func() -> void: e.group = g))
	_head.add_child(Kit.icon_button("copy", func() -> void:
		var k := e.duplicate(true)
		k.name = e.name + Tr.s(" copia", " copy")
		_insert(k), Tr.s("Duplica effetto", "Duplicate effect")))
	_head.add_child(Kit.icon_button("trash", _delete_effect, Tr.s("Elimina effetto", "Delete effect")))


func _add_lights(current_group: int, fn: Callable) -> void:
	_head.add_child(Kit.label(Tr.s("Luci", "Lights"), Kit.ACCENT, 12, true))
	var o := group_option(app, current_group, "", fn)
	o.custom_minimum_size.x = 168
	o.tooltip_text = Tr.s("Le luci che questo effetto comanda: tutte, un tipo oppure un tuo gruppo", "The lights this effect drives: all of them, one type or a group of yours")
	_head.add_child(o)


const NEW_GROUP := -999


## Scelta delle luci. zero: testo della voce "come nell'effetto"; vuoto se la
## scelta di partenza e' "tutte".
static func group_option(a: App, current_group: int, zero: String, fn: Callable) -> OptionButton:
	return Kit.option(groups_for(a.doc, zero), current_group, func(g: int) -> void:
		if g != NEW_GROUP:
			fn.call(g)
			return
		var mem: Dictionary = a.shell.memory.get("build", {})
		mem.tab = "groups"
		mem.group = 0
		a.shell.memory["build"] = mem
		a.go.call_deferred("build"))


static func from_effect(doc: Doc, effect_group: int) -> String:
	return Tr.s("Dell'effetto: %s", "The effect's: %s") % doc.group_name(effect_group)


static func groups_for(doc: Doc, zero := "") -> Array:
	var item := func(id: int) -> Array: return [id, "%s (%d)" % [doc.group_name(id), doc.group_size(id)]]
	var out: Array = [[0, zero], item.call(Effects.ALL)] if zero != "" else [item.call(0)]
	out.append(Tr.s("I tuoi gruppi", "Your groups"))
	for g: Dictionary in doc.data.groups:
		out.append(item.call(int(g.id)))
	out.append([NEW_GROUP, Tr.s("Crea un gruppo…", "Create a group…")])
	var types := range(Fixtures.ORDER.size()).filter(func(i: int) -> bool: return doc.group_size(-1 - i) > 0)
	if not types.is_empty():
		out.append(Tr.s("Per tipo", "By type"))
	for i: int in types:
		out.append(item.call(-1 - i))
	return out


func _add_step(i: int) -> void:
	var e := _effect()
	var param := Effects.PARAMS[i]
	var l := Effects.default_layer(param)
	if param == "effect":
		var options := _nestable()
		if options.is_empty():
			app.shell.toast(Tr.s("Serve almeno un altro effetto da inserire", "You need at least one other effect to insert"), true)
			return
		l.ref = options[0][0]
	step = e.layers.size()
	app.doc.edit("effects", Tr.s("aggiungi passo", "add step"), func() -> void: e.layers.append(l))


func _nestable() -> Array:
	var map := {}
	for e: Dictionary in app.doc.data.effects:
		map[int(e.id)] = e
	var out := []
	for e: Dictionary in app.doc.data.effects:
		if not Effects.would_cycle(map, current, int(e.id)):
			out.append([int(e.id), e.name])
	return out


func _delete_effect() -> void:
	var id := current
	var d := app.doc.data
	var used: int = d.clips.filter(func(c: Dictionary) -> bool: return int(c.effect) == id).size()
	var act := func() -> void:
		app.doc.edit("effects", Tr.s("elimina effetto", "delete effect"), func() -> void:
			d.effects = d.effects.filter(func(e: Dictionary) -> bool: return int(e.id) != id)
			d.clips = d.clips.filter(func(c: Dictionary) -> bool: return int(c.effect) != id)
			d.pads = d.pads.filter(func(p: Dictionary) -> bool: return int(p.effect) != id)
			for e: Dictionary in d.effects:
				e.layers = e.layers.filter(func(l: Dictionary) -> bool: return l.param != "effect" or int(l.ref) != id)
			current = int(d.effects[0].id) if not d.effects.is_empty() else 0)
	if used > 0:
		app.shell.ask(Tr.s("Eliminare l'effetto?", "Delete this effect?"), Tr.s("È usato in %s della timeline: spariranno anche quelli.", "It is used by %s on the timeline: they will be removed too.") % Tr.plural(used, "blocco", "blocchi", "block", "blocks"),
			[[Tr.s("Elimina", "Delete"), act, true], [Tr.s("Annulla", "Cancel"), Callable(), false]])
	else:
		act.call()


# ------------------------------------------------------------------- modifiche
func _change(label: String, fn: Callable, merge := "") -> void:
	_skip = merge != ""
	app.doc.edit("effects", label, fn, merge)


func _layer() -> Dictionary:
	var e := _effect()
	return e.layers[step] if not e.is_empty() and step < e.layers.size() else {}


## quiet: il pannello non si ridisegna, serve mentre si trascina un controllo.
func _set_field(field: String, v: Variant, quiet := false) -> void:
	var l := _layer()
	if l.is_empty() or not preset.is_empty():
		return
	_change(param_name(l.param), func() -> void: l[field] = v, "l%d_%s" % [step, field] if quiet else "")


# ------------------------------------------------------------------- controlli
static func param_name(p: String) -> String:
	match p:
		"dimmer": return Tr.s("Intensità", "Intensity")
		"color": return Tr.s("Colore", "Colour")
		"pan": return Tr.s("Pan (orizzontale)", "Pan (horizontal)")
		"tilt": return Tr.s("Tilt (verticale)", "Tilt (vertical)")
		"circle": return Tr.s("Cerchio", "Circle")
		"eight": return Tr.s("Otto", "Figure eight")
		"fan": return Tr.s("Ventaglio", "Fan")
		"aim": return Tr.s("Punta a", "Aim at")
		"zoom": return "Zoom"
		"gobo": return Tr.s("Gobo o figura", "Gobo or pattern")
		"gobo_rot": return Tr.s("Rotazione gobo", "Gobo rotation")
		"strobe": return Tr.s("Strobo", "Strobe")
	return Tr.s("Altro effetto", "Another effect")


static func wave_name(w: String) -> String:
	match w:
		"sine": return Tr.s("Sinusoide", "Sine")
		"triangle": return Tr.s("Triangolo", "Triangle")
		"square": return Tr.s("Quadra: acceso o spento", "Square: on or off")
		"ramp_up": return Tr.s("Rampa in salita", "Ramp up")
		"ramp_down": return Tr.s("Rampa in discesa", "Ramp down")
		"pulse": return Tr.s("Impulso con coda", "Pulse with tail")
		"random": return Tr.s("Casuale a scatti", "Random steps")
		"smooth_random": return Tr.s("Casuale morbido", "Smooth random")
		"curve": return Tr.s("Curva disegnata da te", "Your own curve")
	return Tr.s("Fisso, senza onda", "Steady, no wave")


static func period_text(v: float) -> String:
	if v <= 0.0:
		return Tr.s("fermo", "still")
	if v < 0.99 and absf(1.0 / v - roundf(1.0 / v)) < 0.01:
		return "1/%d" % int(roundf(1.0 / v))
	return String.num(v, 2).trim_suffix(".0")


func _fill_right() -> void:
	Kit.clear(_right)
	_wave = null
	var l := _layer()
	if l.is_empty():
		_right.add_child(Kit.title(Tr.s("Nessun passo", "No step")))
		_right.add_child(Kit.note(Tr.s("Un effetto è una serie di passi: aggiungine uno dal pannello in basso.", "An effect is a series of steps: add one from the panel below.")))
		return
	var h := Kit.hbox([Kit.title(param_name(l.param)), Kit.gap()], 0)
	_right.add_child(h)
	if not preset.is_empty():
		_right.add_child(Kit.note(Tr.s("Questo è un effetto pronto. Aggiungilo allo show per modificarlo.", "This is a ready-made effect. Add it to the show to edit it.")))
	else:
		h.add_child(Kit.icon_button("up", func() -> void: _reorder(-1), Tr.s("Sposta su", "Move up"), 15))
		h.add_child(Kit.icon_button("down", func() -> void: _reorder(1), Tr.s("Sposta giù", "Move down"), 15))
		h.add_child(Kit.icon_button("copy", func() -> void:
			var e := _effect()
			var c := l.duplicate(true)
			step += 1
			_change(Tr.s("duplica passo", "duplicate step"), func() -> void: e.layers.insert(step, c)), Tr.s("Duplica passo", "Duplicate step"), 15))
		h.add_child(Kit.icon_button("trash", func() -> void:
			var e := _effect()
			var k := step
			_change(Tr.s("elimina passo", "delete step"), func() -> void: e.layers.remove_at(k)), Tr.s("Elimina passo", "Delete step"), 15))
	var v := Kit.vbox([], 7)
	if not preset.is_empty():
		v.modulate = Color(1, 1, 1, 0.55)
	var sc := Kit.scroll(v)
	_right.add_child(sc)
	_fill_layer(v, l)
	if not preset.is_empty():
		_freeze(v)


static func _freeze(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children(true):
		_freeze(c)


func _reorder(by: int) -> void:
	var e := _effect()
	var to := step + by
	if to < 0 or to >= e.layers.size():
		return
	var from := step
	step = to
	_change(Tr.s("riordina passi", "reorder steps"), func() -> void:
		var l: Dictionary = e.layers[from]
		e.layers.remove_at(from)
		e.layers.insert(to, l))


func _num(text: String, l: Dictionary, field: String, lo: float, hi: float, st: float, opt := {}) -> NumField:
	return NumField.make(text, l[field], lo, hi, st, func(x: float) -> void: _set_field(field, int(x) if opt.get("int", false) else x, true), opt)


func _fill_layer(v: VBoxContainer, l: Dictionary) -> void:
	var p: String = l.param
	var base := group if not preset.is_empty() else int(_effect().group)
	v.add_child(Kit.row(Tr.s("Luci del passo", "Step lights"), group_option(app, int(l.group), from_effect(app.doc, base), func(g: int) -> void: _set_field("group", g)),
		Tr.s("Di solito le stesse dell'effetto. Scegline altre per far fare cose diverse a luci diverse nello stesso effetto.", "Usually the same as the effect. Pick others to make different lights do different things in one effect.")))
	if p == "effect":
		v.add_child(Kit.row(Tr.s("Effetto", "Effect"), Kit.option(_nestable(), int(l.ref), func(r: int) -> void: _set_field("ref", r))))
		_fill_when(v, l)
		return
	var wavy := p not in ["circle", "eight"]
	if wavy:
		v.add_child(Kit.section(Tr.s("Forma dell'onda", "Wave shape")))
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 3)
		grid.add_theme_constant_override("v_separation", 3)
		var bg := ButtonGroup.new()
		for w in Wave.NAMES:
			var b := Kit.button("", func() -> void: _set_field("wave", w), w, wave_name(w))
			b.icon = Icons.tex(w, 22)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.toggle_mode = true
			b.button_group = bg
			b.set_pressed_no_signal(l.wave == w)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(b)
		v.add_child(grid)
		_wave = WaveView.new()
		_wave.layer = l
		_wave.beat = func() -> float: return app.conductor.preview_beat * (60.0 / app.transport.bpm if l.unit == "sec" else 1.0)
		_wave.curve_changed.connect(func(pts: Array) -> void: _set_field("curve", pts, true))
		var s: FxEngine.Spread = app.conductor.engine._spread_for(app.conductor.engine._compile_layer(l, Vector2(0, INF)), int(l.group) if int(l.group) != 0 else base)
		_wave.units = maxi(s.units.size(), 1)
		v.add_child(_wave)
		if l.wave == "curve":
			v.add_child(Kit.note(Tr.s("Clic: aggiungi un punto. Trascina per spostarlo, tasto destro per toglierlo.", "Click: add a point. Drag to move it, right-click to remove it.")))
	match p:
		"dimmer":
			v.add_child(_num(Tr.s("Minimo", "Minimum"), l, "lo", -3.0, 1.0, 0.01, {"soft_lo": 0.0, "scale": 100.0, "suffix": "%", "tip": Tr.s("Puoi scrivere anche valori sotto zero: la luce resta spenta più a lungo", "You can also type values below zero: the light stays off longer")}) if l.wave != "const" else Kit.gap(0.01))
			v.add_child(_num(Tr.s("Massimo", "Maximum") if l.wave != "const" else Tr.s("Livello", "Level"), l, "hi", 0.0, 1.0, 0.01, {"scale": 100.0, "suffix": "%"}))
		"zoom":
			if l.wave != "const":
				v.add_child(_num(Tr.s("Da", "From"), l, "lo", 0.0, 1.0, 0.01, {"scale": 100.0, "suffix": "%"}))
			v.add_child(_num(Tr.s("A", "To") if l.wave != "const" else Tr.s("Apertura", "Opening"), l, "hi", 0.0, 1.0, 0.01, {"scale": 100.0, "suffix": "%"}))
		"pan", "tilt", "fan":
			var lim := 180.0 if p == "pan" else (120.0 if p == "tilt" else 90.0)
			if l.wave != "const":
				v.add_child(_num(Tr.s("Da", "From"), l, "lo", -lim, lim, 1.0, {"suffix": "°", "reset": 0.0}))
			v.add_child(_num(Tr.s("A", "To") if l.wave != "const" else Tr.s("Angolo", "Angle"), l, "hi", -lim, lim, 1.0, {"suffix": "°", "reset": 0.0}))
		"circle", "eight":
			v.add_child(Kit.section(Tr.s("Ampiezza", "Size")))
			v.add_child(_num("Pan", l, "amp_pan", 0.0, 135.0, 1.0, {"suffix": "°"}))
			v.add_child(_num("Tilt", l, "amp_tilt", 0.0, 90.0, 1.0, {"suffix": "°"}))
		"strobe":
			if l.wave != "const":
				v.add_child(_num(Tr.s("Da", "From"), l, "lo", 0.0, 25.0, 0.5, {"suffix": " Hz"}))
			v.add_child(_num(Tr.s("A", "To") if l.wave != "const" else Tr.s("Lampi", "Flashes"), l, "hi", 0.0, 25.0, 0.5, {"suffix": " Hz"}))
		"gobo_rot":
			if l.wave != "const":
				v.add_child(_num(Tr.s("Da", "From"), l, "lo", -1.0, 1.0, 0.01, {"suffix": Tr.s(" giri/s", " rev/s"), "reset": 0.0}))
			v.add_child(_num(Tr.s("A", "To") if l.wave != "const" else Tr.s("Velocità", "Speed"), l, "hi", -1.0, 1.0, 0.01, {"suffix": Tr.s(" giri/s", " rev/s"), "reset": 0.0}))
		"gobo":
			_fill_gobo(v, l)
		"color":
			_fill_colors(v, l)
		"aim":
			_fill_aim(v, l)
	if l.wave != "const" or p in ["circle", "eight"]:
		v.add_child(Kit.section(Tr.s("Tempo", "Timing")))
		v.add_child(Kit.row(Tr.s("Misura", "Unit"), Kit.segments([["beat", Tr.s("A tempo", "In beats")], ["sec", Tr.s("In secondi", "In seconds")]], l.unit, func(u: String) -> void: _set_field("unit", u))))
		v.add_child(_num(Tr.s("Un ciclo dura", "One cycle lasts"), l, "period", 0.0, 1024.0, 0.05, {"stops": PERIODS, "stop_text": func(x: float) -> String: return period_text(x) + (" beat" if l.unit == "beat" else " s") if x > 0.0 else period_text(x), "tip": Tr.s("Più corto = più veloce. 4 beat = una battuta.", "Shorter = faster. 4 beats = one bar.")}))
		v.add_child(Kit.section(Tr.s("Viaggio tra le luci", "Travel across lights")))
		v.add_child(_num(Tr.s("Onda", "Wave"), l, "spread", 0.0, 12.0, 0.05, {"suffix": "x", "reset": 1.0, "tip": Tr.s("0 = tutte insieme, 1 = un'onda intera da un capo all'altro", "0 = all together, 1 = one full wave end to end")}))
		v.add_child(Kit.row(Tr.s("Verso", "Direction"), Kit.segments([["forward", "→"], ["backward", "←"], ["bounce", "↔"]], l.direction, func(x: String) -> void: _set_field("direction", x))))
		v.add_child(Kit.row(Tr.s("Simmetria", "Symmetry"), Kit.option([["none", Tr.s("Nessuna", "None")], ["mirror", Tr.s("A specchio", "Mirrored")], ["stage", Tr.s("Dal centro del palco", "From centre stage")], ["random", Tr.s("Sparsa, a caso", "Shuffled")]], l.symmetry, func(x: String) -> void: _set_field("symmetry", x)),
			Tr.s("A specchio: due metà uguali, contando le luci del gruppo. Dal centro del palco: due luci alla stessa distanza dal centro si muovono insieme; con il verso ← l'onda si apre in fuori.", "Mirrored: two equal halves, counting the group's lights. From centre stage: two lights at the same distance from the centre move together; with direction ← the wave opens outwards.")))
	_fill_when(v, l)
	var adv := Kit.button(Tr.s("Avanzate", "Advanced"), func() -> void:
		_advanced = not _advanced
		_fill_right.call_deferred(), "down" if _advanced else "right")
	adv.alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(adv)
	if _advanced:
		v.add_child(_num(Tr.s("Fase", "Phase"), l, "offset", -1.0, 1.0, 0.01, {"scale": 100.0, "suffix": "%", "reset": 0.0}))
		if l.wave in ["square", "pulse"]:
			v.add_child(_num(Tr.s("Durata acceso", "On time"), l, "duty", 0.02, 1.0, 0.01, {"scale": 100.0, "suffix": "%"}))
		if l.symmetry != "stage":
			v.add_child(_num(Tr.s("Luci alla volta", "Lights at a time"), l, "block", 1, 16, 1, {"int": true, "tip": Tr.s("Fa muovere le luci a gruppetti", "Makes lights act in small teams")}))
		if l.symmetry == "mirror":
			v.add_child(_num(Tr.s("Specchi", "Mirrors"), l, "wings", 2, 12, 1, {"int": true}))
		if l.symmetry == "random" or l.wave in ["random", "smooth_random"]:
			v.add_child(_num(Tr.s("Variante casuale", "Random variant"), l, "seed", 0, 99, 1, {"int": true}))
		if l.symmetry != "stage":
			v.add_child(Kit.row(Tr.s("Ordine luci", "Light order"), Kit.option([["group", Tr.s("Come nel gruppo", "As in the group")], ["x", Tr.s("Da sinistra a destra", "Left to right")], ["y", Tr.s("Dal basso in alto", "Bottom to top")], ["z", Tr.s("Dal fondo al fronte", "Back to front")], ["center", Tr.s("Dal centro in fuori", "Centre outwards")]], l.order, func(x: String) -> void: _set_field("order", x))))
		if p == "dimmer":
			v.add_child(Kit.row(Tr.s("Con altri effetti", "With other effects"), Kit.option([["auto", Tr.s("Vince il più forte", "Highest wins")], ["override", Tr.s("Sostituisce", "Replaces")], ["multiply", Tr.s("Moltiplica", "Multiplies")]], l.blend, func(x: String) -> void: _set_field("blend", x))))
		if p in ["pan", "tilt"]:
			v.add_child(Kit.check(Tr.s("Angoli assoluti", "Absolute angles"), l.absolute, func(on: bool) -> void: _set_field("absolute", on), Tr.s("Spento: si muove attorno alla direzione di partenza della luce", "Off: moves around the light's home direction")))
		v.add_child(_num(Tr.s("Entra in", "Fade in"), l, "fade_in", 0.0, 32.0, 0.25, {"suffix": " beat", "reset": 0.0}))
		v.add_child(_num(Tr.s("Esce in", "Fade out"), l, "fade_out", 0.0, 32.0, 0.25, {"suffix": " beat", "reset": 0.0}))


func _fill_when(v: VBoxContainer, l: Dictionary) -> void:
	v.add_child(Kit.section(Tr.s("Quando parte", "When it starts")))
	if step > 0:
		v.add_child(Kit.segments([["with", Tr.s("Con il passo sopra", "With the step above")], ["after", Tr.s("Dopo", "After it")]], l.mode, func(x: String) -> void: _set_field("mode", x)))
	v.add_child(_num(Tr.s("Ritardo", "Delay"), l, "delay", 0.0, 64.0, 0.25, {"suffix": " beat", "reset": 0.0}))
	var endless := float(l.dur) <= 0.0
	v.add_child(Kit.check(Tr.s("Dura quanto l'effetto", "Lasts as long as the effect"), endless, func(on: bool) -> void: _set_field("dur", 0.0 if on else 4.0)))
	if not endless:
		v.add_child(_num(Tr.s("Durata", "Duration"), l, "dur", 0.25, 128.0, 0.25, {"suffix": " beat"}))


func _fill_gobo(v: VBoxContainer, l: Dictionary) -> void:
	var fields := ["hi"] if l.wave == "const" else ["lo", "hi"]
	for field: String in fields:
		if fields.size() > 1:
			v.add_child(_num(Tr.s("Dal n.", "From no.") if field == "lo" else Tr.s("Al n.", "To no."), l, field, 0, Fixtures.GOBO_COUNT - 1, 1))
	if fields.size() == 1:
		var g := GridContainer.new()
		g.columns = 4
		var bg := ButtonGroup.new()
		for i in Fixtures.GOBO_COUNT:
			var b := Kit.button("", func() -> void: _set_field("hi", float(i)), "", Tr.s("Aperto", "Open") if i == 0 else "Gobo %d" % i)
			b.icon = load("res://assets/gobos/gobo_%d.png" % i)
			b.expand_icon = true
			b.custom_minimum_size = Vector2(62, 54)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.toggle_mode = true
			b.button_group = bg
			b.set_pressed_no_signal(int(l.hi) == i)
			g.add_child(b)
		v.add_child(g)
	v.add_child(Kit.note(Tr.s("Per i laser il numero sceglie la figura: 0 ventaglio, 1 cono, 2 griglia, 3 onda, 4 croce.", "For lasers the number picks the pattern: 0 fan, 1 cone, 2 grid, 3 wave, 4 cross.")))


func _fill_colors(v: VBoxContainer, l: Dictionary) -> void:
	v.add_child(Kit.section(Tr.s("Colori", "Colours")))
	v.add_child(Kit.segments([["blend", Tr.s("Sfuma", "Blend")], ["step", Tr.s("A scatti", "Step")], ["rainbow", Tr.s("Arcobaleno", "Rainbow")]], l.color_mode, func(m: String) -> void: _set_field("color_mode", m)))
	if l.color_mode == "rainbow":
		return
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	for i in l.colors.size():
		var c := ColorPickerButton.new()
		c.color = Color.from_string(l.colors[i], Color.WHITE)
		c.edit_alpha = false
		c.focus_mode = Control.FOCUS_NONE
		c.custom_minimum_size = Vector2(40, 30)
		c.tooltip_text = Tr.s("Clic: cambia colore. Tasto destro: togli", "Click: change colour. Right-click: remove")
		c.color_changed.connect(func(col: Color) -> void:
			var next: Array = l.colors.duplicate()
			next[i] = "#" + col.to_html(false)
			_set_field("colors", next, true))
		c.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and l.colors.size() > 1:
				var next: Array = l.colors.duplicate()
				next.remove_at(i)
				_set_field.call_deferred("colors", next))
		flow.add_child(c)
	if l.colors.size() < 12:
		flow.add_child(Kit.icon_button("plus", func() -> void: _set_field("colors", l.colors + ["#ffffff"]), Tr.s("Aggiungi colore", "Add colour"), 16))
	v.add_child(flow)
	var quick := HFlowContainer.new()
	quick.add_theme_constant_override("h_separation", 3)
	quick.add_theme_constant_override("v_separation", 3)
	for pal: Array in [["#ff1030", "#1030ff"], ["#ff20a0", "#20d0ff"], ["#ff6000", "#ffc040"], ["#20ff60", "#00c0ff"], ["#ff0000", "#00ff00", "#0000ff"], ["#ffffff", "#60b0ff"], ["#ffffff"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(38, 18)
		b.tooltip_text = Tr.s("Usa questa tavolozza", "Use this palette")
		b.pressed.connect(func() -> void: _set_field("colors", pal.duplicate()))
		b.draw.connect(func() -> void:
			for k in pal.size():
				b.draw_rect(Rect2(b.size.x * k / pal.size(), 0, b.size.x / pal.size(), b.size.y), Color(pal[k])))
		quick.add_child(b)
	v.add_child(quick)


func _fill_aim(v: VBoxContainer, l: Dictionary) -> void:
	var fields := [["b", Tr.s("Punto", "Point")]] if l.wave == "const" else [["a", Tr.s("Da", "From")], ["b", Tr.s("A", "To")]]
	var st: Dictionary = app.doc.data.stage
	for f: Array in fields:
		v.add_child(Kit.section(f[1]))
		var spots := [[[0.0, 0.0, 0.0], Tr.s("Centro palco", "Centre stage")], [[-float(st.width) * 0.3, 0.0, 0.0], Tr.s("Palco a sinistra", "Stage left side")], [[float(st.width) * 0.3, 0.0, 0.0], Tr.s("Palco a destra", "Stage right side")],
			[[0.0, 0.0, float(st.depth) * 0.5 + 8.0], Tr.s("Pubblico", "Crowd")], [[0.0, float(st.clear), 0.0], Tr.s("Soffitto", "Ceiling")]]
		var cur: Variant = null
		for s: Array in spots:
			if Geo.v3(s[0]).distance_to(Geo.v3(l[f[0]])) < 0.05:
				cur = s[0]
		var o := Kit.option(spots + ([] if cur != null else [["", Tr.s("Su misura", "Custom")]]), cur if cur != null else "", func(p: Variant) -> void:
			if typeof(p) == TYPE_ARRAY:
				_set_field(f[0], p.duplicate()))
		v.add_child(o)
		for ax: Array in [[0, Tr.s("Sinistra / destra", "Left / right"), -25.0, 25.0], [1, Tr.s("Altezza", "Height"), -2.0, 15.0], [2, Tr.s("Fondo / fronte", "Back / front"), -15.0, 30.0]]:
			v.add_child(NumField.make(ax[1], l[f[0]][ax[0]], ax[2], ax[3], 0.1, func(x: float) -> void:
				var next: Array = l[f[0]].duplicate()
				next[ax[0]] = x
				_set_field(f[0], next, true), {"suffix": " m"}))
