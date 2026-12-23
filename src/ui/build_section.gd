class_name BuildSection
extends Section
## Costruzione: palco, strutture, luci. Le maniglie sono disegnate in 2D sopra
## il 3D, sempre della stessa misura a schermo.

const LEFT := 256.0
const RIGHT := 306.0
const SNAP := 0.25

var sel_kind := ""  # fixture | structure
var sel: Array[int] = []
## Oggetto in mano da posare: {"kind", "type"} oppure vuoto.
var placing := {}
var aiming := false
var draw_points := PackedVector3Array()
var draw_height := 6.0
var light_all := false
var snap := true

var _tab := "lights"
## Gruppo aperto nella scheda Gruppi.
var _group := 0
var _group_name := ""
var _left: VBoxContainer
var _right: VBoxContainer
var _overlay := Control.new()
var _hint: Label
var _ghost: Node3D
var _ghost_mat := StandardMaterial3D.new()
var _sel_mat := StandardMaterial3D.new()
var _marked: Array[Node] = []
var _hover := {}
var _mouse := Vector2.ZERO
var _press := Vector2.INF
var _drag := ""  # "", item, height, rotate, point, box
var _drag_index := 0
var _drag_origin := Vector3.ZERO
## Distanza a schermo tra il punto afferrato e l'attacco della luce.
var _grab := Vector2.ZERO
var _drag_start := {}
var _moved := false
var _place_cache := {}
var _skip_refresh := false


func insets() -> Vector4:
	return Vector4(LEFT, Shell.TOP, RIGHT, Shell.BOTTOM)


func build() -> void:
	var mem: Dictionary = app.shell.memory.get("build", {})
	_tab = mem.get("tab", "lights")
	_group = mem.get("group", 0)
	for m: StandardMaterial3D in [_ghost_mat, _sel_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ghost_mat.albedo_color = Color(0.30, 0.22, 0.05)
	_sel_mat.albedo_color = Color(0.03, 0.20, 0.30)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	var lp := dock("left", LEFT)
	_left = Kit.vbox([], 8)
	lp.add_child(_left)
	var rp := dock("right", RIGHT)
	_right = Kit.vbox([], 6)
	rp.add_child(_right)
	_build_view_bar()
	_hint = Kit.label("", Kit.TEXT, 12)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_bottom = -12
	_hint.offset_top = -40
	_hint.offset_left = (LEFT - RIGHT) / 2
	_hint.offset_right = (LEFT - RIGHT) / 2
	_hint.add_theme_stylebox_override("normal", Kit.box(Color("0a0c10d0"), 6, 8))
	add_child(_hint)
	_fill_left()
	refresh_right()
	_update_spotlight()
	_update_hint()
	if _tab == "groups" and not app.doc.find("groups", _group).is_empty():
		_open_group.call_deferred(_group)


func leave() -> void:
	app.shell.memory["build"] = {"tab": _tab, "group": _group}
	cancel_tool()
	_mark([])
	app.conductor.spotlight = PackedInt32Array()


func _build_view_bar() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color("0f1217d8"), 7, 3))
	p.position = Vector2(LEFT + 10, 10)
	add_child(p)
	var h := Kit.hbox([], 2)
	p.add_child(h)
	for c: Array in [["front", "cam_front", Tr.s("Vista frontale", "Front view")], ["top", "cam_top", Tr.s("Vista dall'alto", "Top view")],
			["side", "cam_side", Tr.s("Vista di lato", "Side view")], ["crowd", "cam_crowd", Tr.s("Dal pubblico", "From the crowd")]]:
		h.add_child(Kit.icon_button(c[1], func() -> void: app.cam.preset(c[0]), c[2]))
	h.add_child(Kit.gap(6))
	var w := Kit.icon_button("bulb", Callable(), Tr.s("Luci di servizio: illuminano la sala mentre lavori", "Work lights: light the venue while you build"))
	Kit.toggle(w, app.shell.work_light)
	w.toggled.connect(func(on: bool) -> void:
		app.shell.work_light = on
		app.venue.set_work_light(on))
	h.add_child(w)
	var e := Kit.icon_button("eye", Callable(), Tr.s("Accendi tutte le luci (spento: solo quelle selezionate)", "Light every fixture (off: only the selected ones)"))
	Kit.toggle(e, light_all)
	e.toggled.connect(func(on: bool) -> void:
		light_all = on
		_update_spotlight())
	h.add_child(e)
	var m := Kit.icon_button("magnet", Callable(), Tr.s("Aggancia a passi di 25 cm", "Snap to 25 cm steps"))
	Kit.toggle(m, snap)
	m.toggled.connect(func(on: bool) -> void: snap = on)
	h.add_child(m)


# ------------------------------------------------------------ pannello sinistro
func _fill_left() -> void:
	Kit.clear(_left)
	var tabs := Kit.segments([["lights", Tr.s("Luci", "Lights")], ["structures", Tr.s("Strutture", "Structures")], ["groups", Tr.s("Gruppi", "Groups")], ["stage", Tr.s("Palco", "Stage")]], _tab, func(t: String) -> void:
		_tab = t
		cancel_tool()
		refresh_right.call_deferred()
		_fill_left.call_deferred())
	for b: Button in tabs.get_children():
		b.clip_text = false
	_left.add_child(tabs)
	var v := Kit.vbox([], 5)
	match _tab:
		"lights":
			v.add_child(Kit.note(Tr.s("Scegli una luce, poi clicca su una struttura o sul palco.", "Pick a light, then click a structure or the stage.")))
			for t in Fixtures.ORDER:
				v.add_child(_card("res://assets/thumbs/%s.png" % t, Fixtures.label(t), Fixtures.hint(t), func() -> void: start_placing("fixture", t), placing.get("type", "") == t))
		"structures":
			v.add_child(Kit.note(Tr.s("Scegli una struttura, poi clicca sul palco. Le luci si agganciano e la seguono.", "Pick a structure, then click the stage. Lights clip on and follow it.")))
			for k in Geo.KINDS:
				v.add_child(_card(structure_icon(k), structure_label(k), structure_hint(k), func() -> void: start_placing("structure", k), placing.get("type", "") == k))
		"groups":
			_fill_groups(v)
		"stage":
			_fill_stage(v)
	_left.add_child(Kit.scroll(v))


func _card(image: String, title: String, sub: String, fn: Callable, on: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 58
	b.tooltip_text = sub
	b.pressed.connect(fn)
	Kit.toggle(b, on)
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, Kit.box({"normal": Kit.RAISED, "hover": Kit.RAISED_HI}.get(s, Kit.ACCENT_DARK), 6, 0, Kit.ACCENT if s in ["pressed", "hover_pressed"] else Color.TRANSPARENT, 1))
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(48, 48)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if image.begins_with("res://"):
		pic.texture = load(image) if ResourceLoader.exists(image) else null
	else:
		pic.texture = Icons.tex(image, 28, Color("c9d0dc"))
		pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var tx := Kit.vbox([Kit.label(title, Kit.TEXT, 13, true)], 0)
	var d := Kit.label(sub, Kit.MUTED, 10)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.max_lines_visible = 2
	d.add_theme_constant_override("line_spacing", -3)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tx.add_child(d)
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.alignment = BoxContainer.ALIGNMENT_CENTER
	var h := Kit.hbox([pic, tx], 4)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	for c: Control in [h, pic, tx, d, tx.get_child(0)]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	return b


static func structure_icon(k: String) -> String:
	return "ring" if k == "circle" else k


static func structure_label(k: String) -> String:
	match k:
		"straight": return Tr.s("Americana dritta", "Straight truss")
		"corner": return Tr.s("Angolo", "Corner")
		"arch": return Tr.s("Portale", "Goal post")
		"tower": return Tr.s("Torre", "Tower")
		"circle": return Tr.s("Cerchio", "Circle")
	return Tr.s("Forma libera", "Free shape")


static func structure_hint(k: String) -> String:
	match k:
		"straight": return Tr.s("Appesa, lunghezza a scelta", "Flown, any length")
		"corner": return Tr.s("Due bracci ad angolo retto", "Two arms at a right angle")
		"arch": return Tr.s("Due torri e una traversa", "Two towers and a crossbar")
		"tower": return Tr.s("Verticale, con base a terra", "Vertical, on a base plate")
		"circle": return Tr.s("Anello, anche inclinato", "Ring, can be tilted")
	return Tr.s("Disegnala tu, punto per punto", "Draw it yourself, point by point")


func _fill_stage(v: VBoxContainer) -> void:
	var st: Dictionary = app.doc.data.stage
	v.add_child(Kit.row(Tr.s("Luogo", "Venue"), Kit.segments([[true, Tr.s("Chiuso", "Indoor")], [false, Tr.s("Aperto", "Outdoor")]], st.closed, func(c: bool) -> void: _edit_stage("closed", c, ""))))
	for f: Array in [["width", Tr.s("Larghezza", "Width"), 6.0, 40.0, 0.5], ["depth", Tr.s("Profondità", "Depth"), 4.0, 25.0, 0.5], ["height", Tr.s("Altezza palco", "Deck height"), 0.0, 3.0, 0.1], ["clear", Tr.s("Altezza libera", "Headroom"), 5.0, 20.0, 0.5]]:
		var w := NumField.make("", st[f[0]], f[2], f[3], f[4], func(x: float) -> void: _edit_stage(f[0], x, "st_" + f[0]), {"suffix": " m"})
		v.add_child(Kit.vbox([Kit.label(f[1], Kit.MUTED, 12), w], 0))
	v.add_child(Kit.vbox([Kit.label(Tr.s("Fumo nell'aria", "Haze in the air"), Kit.MUTED, 12), NumField.make("", st.haze, 0.0, 1.0, 0.01, func(x: float) -> void: _edit_stage("haze", x, "st_haze"), {"scale": 100.0, "suffix": "%"})], 0))
	v.add_child(Kit.note(Tr.s("Senza fumo i fasci non si vedono nell'aria, come dal vero.", "Without haze beams are invisible in mid-air, just like in real life.")))


func _edit_stage(key: String, v: Variant, merge: String) -> void:
	_quiet(func() -> void: app.doc.edit("stage", Tr.s("palco", "stage"), func() -> void: app.doc.data.stage[key] = v, merge))


## Modifica partita da questo pannello: non va ridisegnato sotto le dita.
func _quiet(fn: Callable) -> void:
	_skip_refresh = true
	fn.call()


# -------------------------------------------------------------- pannello destro
func refresh_right() -> void:
	Kit.clear(_right)
	_prune()
	if sel.is_empty():
		_right.add_child(Kit.title(Tr.s("Niente di selezionato", "Nothing selected")))
		_right.add_child(Kit.note(Tr.s("Clicca una luce o una struttura per modificarla. Trascina un riquadro per prenderne tante.", "Click a light or a structure to edit it. Drag a box to pick several.")))
		_fill_summary()
		return
	if sel_kind == "structure":
		_fill_structure()
	else:
		_fill_fixture()


func _fill_summary() -> void:
	var d := app.doc.data
	var v := Kit.vbox([], 3)
	v.add_child(Kit.section(Tr.s("In scena", "On stage")))
	var count := {}
	var watts := 0
	for f: Dictionary in d.fixtures:
		count[f.type] = count.get(f.type, 0) + 1
		watts += int(Fixtures.TYPES[f.type].watts)
	for t in Fixtures.ORDER:
		if count.has(t):
			var b := Kit.button("%d  %s" % [count[t], Fixtures.label_many(t) if count[t] > 1 else Fixtures.label(t)], func() -> void: _select_type(t), "", Tr.s("Seleziona tutte", "Select all"))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			v.add_child(b)
	v.add_child(Kit.note("%s, %s, %s, %s" % [Tr.plural(d.fixtures.size(), "luce", "luci", "light", "lights"), Tr.plural(d.structures.size(), "struttura", "strutture", "structure", "structures"),
		Tr.plural(int(d.universes), "universo", "universi", "universe", "universes"), Tr.s("circa %.1f kW", "about %.1f kW") % (watts / 1000.0)]))
	if not d.groups.is_empty():
		v.add_child(Kit.section(Tr.s("Gruppi", "Groups")))
		for g: Dictionary in d.groups:
			var b := Kit.button("%s (%d)" % [g.name, g.fixtures.size()], func() -> void: _open_group(int(g.id)), "group")
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(Kit.hbox([b, Kit.icon_button("trash", func() -> void: _delete_group(int(g.id)), Tr.s("Elimina il gruppo (le luci restano)", "Delete the group (lights stay)"), 14)], 2))
	_right.add_child(Kit.scroll(v))


# --------------------------------------------------------------------- gruppi
func _fill_groups(v: VBoxContainer) -> void:
	var d := app.doc.data
	var n := sel.size() if sel_kind == "fixture" else 0
	v.add_child(Kit.note(Tr.s("Un gruppo è un insieme di luci da comandare insieme: ogni effetto può usarne uno.", "A group is a set of lights you control together: every effect can use one.")))
	v.add_child(Kit.section(Tr.s("1. Scegli le luci", "1. Pick the lights")))
	v.add_child(Kit.note(Tr.s("Cliccale nella scena (Maiusc per aggiungerne), trascina un riquadro, oppure parti da un tipo:", "Click them in the scene (Shift to add more), drag a box, or start from a type:")))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	for i in Fixtures.ORDER.size():
		var c := app.doc.group_size(-1 - i)
		if c > 0:
			var t := Fixtures.ORDER[i]
			var b := Kit.button("%s %d" % [Fixtures.label_many(t), c], func() -> void: _select_type(t, Input.is_key_pressed(KEY_SHIFT)), "", Tr.s("Seleziona tutte. Con Maiusc le aggiunge", "Select all. Hold Shift to add them"))
			b.add_theme_font_size_override("font_size", 12)
			flow.add_child(b)
	v.add_child(flow)
	v.add_child(Kit.section(Tr.s("2. Crea il gruppo", "2. Create the group")))
	v.add_child(Kit.label(Tr.plural(n, "luce selezionata", "luci selezionate", "light selected", "lights selected") if n > 0 else Tr.s("Nessuna luce selezionata", "No light selected"), Kit.SELECT if n > 0 else Kit.FAINT, 12))
	var e := LineEdit.new()
	e.text = _group_name
	e.placeholder_text = Tr.s("Nome del gruppo", "Group name")
	e.max_length = 60
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text_changed.connect(func(t: String) -> void: _group_name = t)
	e.text_submitted.connect(func(_t: String) -> void: _create_group())
	var ok := Kit.primary(Tr.s("Crea", "Create"), _create_group, "plus")
	ok.disabled = n == 0
	v.add_child(Kit.hbox([e, ok]))
	var parts := MenuButton.new()
	parts.text = Tr.s("Dividi in più gruppi", "Split into groups")
	parts.icon = Icons.tex("cut", 16)
	parts.flat = false
	parts.alignment = HORIZONTAL_ALIGNMENT_LEFT
	parts.focus_mode = Control.FOCUS_NONE
	parts.disabled = n < 2
	parts.tooltip_text = Tr.s("Crea da solo i gruppi, per esempio metà sinistra e metà destra", "Creates the groups for you, for example left half and right half")
	for i in Groups.SPLITS.size():
		parts.get_popup().add_item(Groups.split_name(Groups.SPLITS[i]), i)
	parts.get_popup().id_pressed.connect(func(i: int) -> void: _split_selection(Groups.SPLITS[i]))
	v.add_child(parts)
	v.add_child(Kit.section(Tr.s("I tuoi gruppi", "Your groups")))
	if d.groups.is_empty():
		v.add_child(Kit.note(Tr.s("Ancora nessuno.", "None yet.")))
	for g: Dictionary in d.groups:
		var open := int(g.id) == _group
		var b := Kit.button("%s (%d)" % [g.name, g.fixtures.size()], func() -> void: _open_group(int(g.id) if not open else 0), "down" if open else "right", Tr.s("Seleziona le sue luci", "Select its lights"))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.x = 60
		Kit.toggle(b, open)
		v.add_child(b)
		if open:
			var box := Kit.vbox([], 5)
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_left", 14)
			m.add_theme_constant_override("margin_bottom", 8)
			m.add_child(box)
			v.add_child(m)
			_fill_group(box, g)


func _fill_group(v: VBoxContainer, g: Dictionary) -> void:
	v.add_child(_name_row(g, Tr.s("Nome del gruppo", "Group name")))
	var same: bool = sel_kind == "fixture" and sel.size() == g.fixtures.size() and sel.all(func(id: int) -> bool: return g.fixtures.any(func(x: Variant) -> bool: return int(x) == id))
	if same or sel.is_empty() or sel_kind != "fixture":
		v.add_child(Kit.note(Tr.s("Per cambiarlo: Maiusc+clic sulle luci da aggiungere o togliere.", "To change it: Shift+click the lights to add or remove.")))
	else:
		var up := Kit.primary(Tr.s("Salva queste %d luci", "Save these %d lights") % sel.size(), func() -> void:
			var ids: Array = sel.duplicate()
			app.doc.edit("groups", Tr.s("cambia gruppo", "change group"), func() -> void: g.fixtures = ids)
			app.shell.toast(Tr.s("Gruppo aggiornato: ", "Group updated: ") + str(g.name)), "group")
		v.add_child(up)
	var order := MenuButton.new()
	order.text = Tr.s("Riordina le luci", "Reorder lights")
	order.icon = Icons.tex("spread", 16)
	order.flat = false
	order.alignment = HORIZONTAL_ALIGNMENT_LEFT
	order.focus_mode = Control.FOCUS_NONE
	order.tooltip_text = Tr.s("L'ordine decide come viaggiano le onde", "The order decides how waves travel")
	for i in Groups.ORDERS.size():
		order.get_popup().add_item(Groups.order_name(Groups.ORDERS[i]), i)
	order.get_popup().id_pressed.connect(func(i: int) -> void:
		app.doc.edit("groups", Tr.s("ordine gruppo", "group order"), func() -> void: g.fixtures = Groups.sorted(app.doc.data, g.fixtures, Groups.ORDERS[i]))
		app.shell.toast("%s: %s" % [g.name, Groups.order_name(Groups.ORDERS[i])]))
	v.add_child(order)
	v.add_child(Kit.button(Tr.s("Usa in un effetto", "Use in an effect"), func() -> void:
		var mem: Dictionary = app.shell.memory.get("effects", {})
		mem.group = int(g.id)
		mem.tab = "ready"
		app.shell.memory["effects"] = mem
		app.go("effects")
		app.shell.toast(Tr.s("Scegli un effetto: userà le luci di ", "Pick an effect: it will use the lights in ") + str(g.name)), "effects"))
	v.add_child(Kit.button(Tr.s("Elimina il gruppo", "Delete the group"), func() -> void: _delete_group(int(g.id)), "trash", Tr.s("Le luci restano in scena", "The lights stay on stage")))


func _open_group(id: int) -> void:
	_group = id
	if _tab != "groups":
		_tab = "groups"
		cancel_tool()
	var g := app.doc.find("groups", id)
	_select_ids("fixture", g.get("fixtures", []))


func _create_group() -> void:
	if sel_kind != "fixture" or sel.is_empty():
		return
	var d := app.doc.data
	var name := _group_name.strip_edges()
	if name == "":
		name = Tr.s("Gruppo %d", "Group %d") % (d.groups.size() + 1)
	var ids: Array = sel.duplicate()
	var made := [0]
	app.doc.edit("groups", Tr.s("crea gruppo", "create group"), func() -> void: made[0] = Groups.add(d, name, ids))
	_group_name = ""
	app.shell.toast(Tr.s("Gruppo creato: ", "Group created: ") + name)
	_open_group(made[0])


func _split_selection(how: String) -> void:
	var d := app.doc.data
	var parts := Groups.split(d, sel, how)
	if parts.size() < 2:
		app.shell.toast(Tr.s("Queste luci non si possono dividere così", "These lights can't be split that way"), true)
		return
	app.doc.edit("groups", Tr.s("dividi in gruppi", "split into groups"), func() -> void:
		for p: Array in parts:
			Groups.add(d, p[0], p[1]))
	app.shell.toast(Tr.s("Gruppi creati: %d", "Groups created: %d") % parts.size())
	_open_group(int(d.groups[-1].id))


func _select_type(t: String, add := false) -> void:
	var ids: Array = sel.duplicate() if add and sel_kind == "fixture" else []
	for f: Dictionary in app.doc.data.fixtures:
		if f.type == t and not ids.has(int(f.id)):
			ids.append(int(f.id))
	_select_ids("fixture", ids)


func _name_row(item: Dictionary, placeholder: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = item.name
	e.placeholder_text = placeholder
	e.max_length = 60
	e.text_submitted.connect(func(_t: String) -> void: e.release_focus())
	e.focus_exited.connect(func() -> void:
		if e.text != item.name:
			_quiet(func() -> void: app.doc.edit("groups", Tr.s("nome", "rename"), func() -> void: item.name = e.text)))
	return e


func _fill_structure() -> void:
	var d := app.doc.data
	var v := Kit.vbox([], 6)
	if sel.size() > 1:
		_right.add_child(Kit.title(Tr.plural(sel.size(), "struttura", "strutture", "structure", "structures")))
		_actions(v)
		_right.add_child(Kit.scroll(v))
		return
	var s := app.doc.find("structures", sel[0])
	_right.add_child(Kit.title(structure_label(s.kind)))
	v.add_child(_name_row(s, structure_label(s.kind)))
	var num := func(text: String, get_v: float, lo: float, hi: float, step: float, suffix: String, set_v: Callable, key: String) -> void:
		v.add_child(NumField.make(text, get_v, lo, hi, step, func(x: float) -> void:
			_quiet(func() -> void: app.doc.edit("rig", Tr.s("struttura", "structure"), func() -> void: set_v.call(x), key)), {"suffix": suffix}))
	match s.kind:
		"straight":
			num.call(Tr.s("Lunghezza", "Length"), s.length, 1.0, 40.0, 0.5, " m", func(x: float) -> void: s.length = x, "s_len")
		"corner":
			num.call(Tr.s("Braccio 1", "Arm 1"), s.length, 1.0, 20.0, 0.5, " m", func(x: float) -> void: s.length = x, "s_len")
			num.call(Tr.s("Braccio 2", "Arm 2"), s.height, 1.0, 20.0, 0.5, " m", func(x: float) -> void: s.height = x, "s_h")
		"arch":
			num.call(Tr.s("Larghezza", "Width"), s.length, 2.0, 40.0, 0.5, " m", func(x: float) -> void: s.length = x, "s_len")
			num.call(Tr.s("Altezza", "Height"), s.height, 2.0, 20.0, 0.5, " m", func(x: float) -> void: s.height = x, "s_h")
		"tower":
			num.call(Tr.s("Altezza", "Height"), s.height, 1.0, 20.0, 0.5, " m", func(x: float) -> void: s.height = x, "s_h")
		"circle":
			num.call(Tr.s("Diametro", "Diameter"), s.length, 1.5, 24.0, 0.5, " m", func(x: float) -> void: s.length = x, "s_len")
		"free":
			v.add_child(Kit.check(Tr.s("Chiudi la forma", "Close the shape"), s.closed, func(on: bool) -> void:
				_quiet(func() -> void: app.doc.edit("rig", Tr.s("forma", "shape"), func() -> void: s.closed = on))))
			v.add_child(Kit.note(Tr.s("Trascina i punti sulla scena. Con Maiusc si alzano e si abbassano.", "Drag the points in the scene. Hold Shift to raise or lower them.")))
	v.add_child(Kit.section(Tr.s("Posizione", "Position")))
	num.call(Tr.s("Sinistra / destra", "Left / right"), s.pos[0], -25.0, 25.0, 0.05, " m", func(x: float) -> void: s.pos[0] = x, "s_x")
	num.call(Tr.s("Altezza da terra", "Height"), s.pos[1], -1.0, 20.0, 0.05, " m", func(x: float) -> void: s.pos[1] = x, "s_y")
	num.call(Tr.s("Fondo / fronte", "Back / front"), s.pos[2], -20.0, 30.0, 0.05, " m", func(x: float) -> void: s.pos[2] = x, "s_z")
	num.call(Tr.s("Rotazione", "Rotation"), s.rot[1], -180.0, 180.0, 1.0, "°", func(x: float) -> void: s.rot[1] = x, "s_ry")
	if s.kind in ["circle", "free", "straight"]:
		num.call(Tr.s("Inclinazione", "Tilt"), s.rot[0], -90.0, 90.0, 1.0, "°", func(x: float) -> void: s.rot[0] = x, "s_rx")
		num.call(Tr.s("Pendenza", "Slope"), s.rot[2], -90.0, 90.0, 1.0, "°", func(x: float) -> void: s.rot[2] = x, "s_rz")
	v.add_child(Kit.section(Tr.s("Aggiungi luci in fila", "Add a row of lights")))
	var row := app.shell.memory.get("row", {"type": "beam", "n": 6, "side": "bottom"}) as Dictionary
	app.shell.memory["row"] = row
	var types := []
	for t in Fixtures.ORDER:
		types.append([t, Fixtures.label(t)])
	v.add_child(Kit.row(Tr.s("Tipo", "Type"), Kit.option(types, row.type, func(t: String) -> void: row.type = t)))
	v.add_child(NumField.make(Tr.s("Quante", "How many"), row.n, 1, 32, 1, func(x: float) -> void: row.n = int(x)))
	v.add_child(Kit.row(Tr.s("Lato", "Side"), Kit.option(_sides(s), row.side, func(x: String) -> void: row.side = x)))
	v.add_child(Kit.primary(Tr.s("Aggiungi", "Add"), func() -> void: _add_row(s, row.type, int(row.n), row.side), "plus"))
	_actions(v)
	_right.add_child(Kit.scroll(v))
	if d.fixtures.any(func(f: Dictionary) -> bool: return int(f.parent) == sel[0]):
		v.add_child(Kit.button(Tr.s("Seleziona le luci montate qui", "Select the lights mounted here"), func() -> void:
			var ids := []
			for f: Dictionary in d.fixtures:
				if int(f.parent) == int(s.id):
					ids.append(f.id)
			_select_ids("fixture", ids)))


static func _sides(s: Dictionary) -> Array:
	if s.kind == "tower":
		return [["bottom", Tr.s("Fronte", "Front")], ["top", Tr.s("Retro", "Back")], ["front", Tr.s("Sinistra", "Left")], ["back", Tr.s("Destra", "Right")]]
	return [["bottom", Tr.s("Sotto", "Below")], ["top", Tr.s("Sopra", "Above")], ["front", Tr.s("Fronte", "Front")], ["back", Tr.s("Retro", "Back")]]


func _fill_fixture() -> void:
	var d := app.doc.data
	var v := Kit.vbox([], 6)
	var list: Array[Dictionary] = []
	for f: Dictionary in d.fixtures:
		if sel.has(int(f.id)):
			list.append(f)
	var first := list[0]
	var same_type := list.all(func(f: Dictionary) -> bool: return f.type == first.type)
	if list.size() == 1:
		_right.add_child(Kit.title(Fixtures.label(first.type)))
		v.add_child(_name_row(first, "%s %d" % [Fixtures.label(first.type), first.id]))
	else:
		_right.add_child(Kit.title("%d %s" % [list.size(), Fixtures.label_many(first.type) if same_type else Tr.s("luci", "lights")]))
	var num := func(text: String, get_v: float, lo: float, hi: float, step: float, suffix: String, field: String) -> void:
		v.add_child(NumField.make(text, get_v, lo, hi, step, func(x: float) -> void:
			_quiet(func() -> void: app.doc.edit("rig", Tr.s("luce", "light"), func() -> void:
				for f in list:
					f[field] = x, "f_" + field)), {"suffix": suffix, "reset": 0.0}))
	v.add_child(Kit.section(Tr.s("Orientamento di partenza", "Home direction")))
	num.call("Pan", first.pan, -180.0, 180.0, 1.0, "°", "pan")
	num.call("Tilt", first.tilt, -130.0, 130.0, 1.0, "°", "tilt")
	var aim := Kit.button(Tr.s("Punta con un clic", "Aim with a click"), func() -> void: _start_aim(), "target", Tr.s("Poi clicca dove devono guardare", "Then click where they should look"))
	v.add_child(aim)
	if list.any(func(f: Dictionary) -> bool: return Fixtures.is_mover(f.type)):
		v.add_child(NumField.make(Tr.s("Velocità motori", "Motor speed"), first.speed, 0.1, 1.0, 0.05, func(x: float) -> void:
			_quiet(func() -> void: app.doc.edit("rig", Tr.s("motori", "motors"), func() -> void:
				for f in list:
					f.speed = x, "f_speed")), {"scale": 100.0, "suffix": "%", "tip": Tr.s("Più bassa = testa più pesante e lenta", "Lower = heavier, slower head")}))
	v.add_child(Kit.section(Tr.s("Montaggio", "Mounting")))
	var parent := int(first.parent)
	if list.all(func(f: Dictionary) -> bool: return int(f.parent) == parent) and parent != 0:
		var s := app.doc.find("structures", parent)
		v.add_child(Kit.row(Tr.s("Lato", "Side"), Kit.option(_sides(s), first.side, func(x: String) -> void:
			_quiet(func() -> void: app.doc.edit("rig", Tr.s("lato", "side"), func() -> void:
				for f in list:
					f.side = x)))))
		if list.size() == 1:
			num.call(Tr.s("Lungo la struttura", "Along structure"), first.t, 0.0, Geo.path_length(Geo.world_points(s), Geo.is_closed(s)), 0.05, " m", "t")
		else:
			v.add_child(Kit.button(Tr.s("Distribuisci in modo uniforme", "Space evenly"), func() -> void: _space_evenly(list), "spread"))
	elif list.size() == 1:
		for a: Array in [[0, Tr.s("Sinistra / destra", "Left / right"), -25.0, 25.0], [1, Tr.s("Altezza da terra", "Height"), -2.0, 15.0], [2, Tr.s("Fondo / fronte", "Back / front"), -20.0, 30.0]]:
			v.add_child(NumField.make(a[1], first.pos[a[0]], a[2], a[3], 0.05, func(x: float) -> void:
				_quiet(func() -> void: app.doc.edit("rig", Tr.s("posizione", "position"), func() -> void: first.pos[a[0]] = x, "f_p%d" % a[0])), {"suffix": " m"}))
	elif list.all(func(f: Dictionary) -> bool: return int(f.parent) == 0):
		v.add_child(Kit.button(Tr.s("Distribuisci in modo uniforme", "Space evenly"), func() -> void: _space_evenly(list), "spread"))
	if list.size() > 1 and _tab != "groups":
		v.add_child(Kit.section(Tr.s("Gruppo", "Group")))
		var e := LineEdit.new()
		e.placeholder_text = Tr.s("Nome del gruppo", "Group name")
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var add := func() -> void:
			var n := e.text.strip_edges()
			if n == "":
				n = Tr.s("Gruppo %d", "Group %d") % (d.groups.size() + 1)
			_group_name = n
			_create_group()
		e.text_submitted.connect(func(_t: String) -> void: add.call())
		v.add_child(Kit.hbox([e, Kit.button(Tr.s("Crea", "Create"), add, "group")]))
		v.add_child(Kit.note(Tr.s("L'ordine del gruppo segue l'ordine di selezione: decide come viaggiano le onde.", "Group order follows selection order: it decides how waves travel.")))
	if list.size() == 1:
		v.add_child(Kit.section("DMX"))
		v.add_child(Kit.note(Tr.s("Universo %d, canali %d-%d", "Universe %d, channels %d-%d") % [first.universe, first.address, int(first.address) + Fixtures.channel_count(first.type) - 1]))
	_actions(v)
	_right.add_child(Kit.scroll(v))


func _actions(v: VBoxContainer) -> void:
	v.add_child(Kit.gap(4))
	v.add_child(Kit.hbox([
		Kit.expand(Kit.button(Tr.s("Duplica", "Duplicate"), duplicate_selection, "copy", "Ctrl+D")),
		Kit.expand(Kit.button(Tr.s("Elimina", "Delete"), delete_selection, "trash", Tr.s("Canc", "Del")))]))


# ------------------------------------------------------------------- selezione
func _prune() -> void:
	var keep: Array[int] = []
	for id in sel:
		if not app.doc.find("fixtures" if sel_kind == "fixture" else "structures", id).is_empty():
			keep.append(id)
	sel = keep


func _select_ids(kind: String, ids: Array) -> void:
	sel_kind = kind
	sel.clear()
	for id in ids:
		sel.append(int(id))
	_selection_changed()


func _selection_changed() -> void:
	app.doc.end_merge()
	refresh_right()
	if _tab == "groups":
		_fill_left()
	_update_spotlight()
	_update_marks()


func _update_marks() -> void:
	var nodes: Array[Node] = []
	for id in sel:
		if sel_kind == "fixture" and app.rig.by_id.has(id):
			nodes.append(app.rig.by_id[id].node)
		elif sel_kind == "structure":
			var n := app.rig.structure_node(id)
			if n:
				nodes.append(n)
	_mark(nodes)


func _mark(nodes: Array[Node]) -> void:
	for n in _marked:
		if is_instance_valid(n):
			_overlay_mat(n, null)
	_marked = nodes
	for n in nodes:
		_overlay_mat(n, _sel_mat)


static func _overlay_mat(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = m
	for c in n.get_children():
		_overlay_mat(c, m)


func _update_spotlight() -> void:
	var list := PackedInt32Array()
	var want := {}
	if sel_kind == "fixture":
		for id in sel:
			want[id] = true
	elif sel_kind == "structure":
		for f: Dictionary in app.doc.data.fixtures:
			if sel.has(int(f.parent)):
				want[int(f.id)] = true
	for k in app.doc.data.fixtures.size():
		if light_all or want.has(int(app.doc.data.fixtures[k].id)):
			list.append(k)
	app.conductor.spotlight = list


func on_doc(what: Dictionary) -> void:
	_update_spotlight()
	_update_marks()
	if _skip_refresh and not what.has("all"):
		_skip_refresh = false
		return
	_skip_refresh = false
	refresh_right()
	if what.has("all") or _tab == "groups":
		_fill_left()


# --------------------------------------------------------------------- azioni
func delete_selection() -> void:
	if sel.is_empty():
		return
	var ids := sel.duplicate()
	var kind := sel_kind
	app.doc.edit("rig", Tr.s("elimina", "delete"), func() -> void:
		var d := app.doc.data
		if kind == "structure":
			# Le luci montate restano dove sono, posate nello stesso punto.
			var map := app.doc.structures_by_id()
			for f: Dictionary in d.fixtures:
				if ids.has(int(f.parent)):
					var p := Geo.mount_transform(f, map).origin
					f.pos = Geo.arr(Vector3(p.x, 0.0, p.z))
					f.parent = 0
			d.structures = d.structures.filter(func(s: Dictionary) -> bool: return not ids.has(int(s.id)))
		else:
			d.fixtures = d.fixtures.filter(func(f: Dictionary) -> bool: return not ids.has(int(f.id)))
			for g: Dictionary in d.groups:
				g.fixtures = g.fixtures.filter(func(x: Variant) -> bool: return not ids.has(int(x))))
	sel.clear()
	_selection_changed()


func _delete_group(id: int) -> void:
	var n := Groups.used_by(app.doc.data, id)
	app.doc.edit("all", Tr.s("elimina gruppo", "delete group"), func() -> void: Groups.remove(app.doc.data, id))
	if n > 0:
		app.shell.toast(Tr.s("%s lo usavano: ora valgono per tutte le luci. Ctrl+Z per tornare indietro.", "%s used it: they now cover every light. Ctrl+Z to go back.") % Tr.plural(n, "effetto", "effetti", "effect", "effects"))


func duplicate_selection() -> void:
	if sel.is_empty():
		return
	var made := []
	var d := app.doc.data
	if sel_kind == "fixture" and d.fixtures.size() + sel.size() > ShowData.MAX_FIXTURES:
		_limit_toast()
		return
	var kind := sel_kind
	var ids := sel.duplicate()
	app.doc.edit("rig", Tr.s("duplica", "duplicate"), func() -> void:
		for id: int in ids:
			var src := app.doc.find("fixtures" if kind == "fixture" else "structures", id)
			var c := src.duplicate(true)
			c.id = ShowData.take_id(d)
			if kind == "fixture":
				if int(c.parent) != 0:
					c.t = float(c.t) + 0.5
				else:
					c.pos[0] = float(c.pos[0]) + 0.5
				_address(c)
				d.fixtures.append(c)
			else:
				c.pos[2] = float(c.pos[2]) + 1.0
				d.structures.append(c)
				for f: Dictionary in d.fixtures.duplicate():
					if int(f.parent) == id and d.fixtures.size() < ShowData.MAX_FIXTURES:
						var g := f.duplicate(true)
						g.id = ShowData.take_id(d)
						g.parent = c.id
						_address(g)
						d.fixtures.append(g)
			made.append(c.id))
	_select_ids(kind, made)


func _limit_toast() -> void:
	app.shell.toast(Tr.s("Limite raggiunto: %d luci", "Limit reached: %d lights") % ShowData.MAX_FIXTURES, true)


## Primo indirizzo libero; se serve aggiunge un universo.
func _address(f: Dictionary) -> void:
	var d := app.doc.data
	var p := Patch.first_free(d.fixtures, Fixtures.channel_count(f.type))
	if p == Vector2i.ZERO:
		p = Vector2i(1, 1)
	f.universe = p.x
	f.address = p.y
	d.universes = maxi(int(d.universes), p.x)


func _add_row(s: Dictionary, type: String, n: int, side: String) -> void:
	var d := app.doc.data
	if d.fixtures.size() + n > ShowData.MAX_FIXTURES:
		_limit_toast()
		return
	var pts := Geo.world_points(s)
	var closed := Geo.is_closed(s)
	var total := Geo.path_length(pts, closed)
	app.doc.edit("rig", Tr.s("aggiungi luci", "add lights"), func() -> void:
		for i in n:
			var f := ShowData.new_fixture(d, type)
			f.parent = s.id
			f.side = side
			f.t = total * i / n if closed else (total * 0.5 if n == 1 else lerpf(minf(0.4, total * 0.1), total - minf(0.4, total * 0.1), i / float(n - 1)))
			_address(f)
			d.fixtures.append(f))
	app.shell.toast(Tr.s("Aggiunte: ", "Added: ") + "%d %s" % [n, Fixtures.label_many(type) if n > 1 else Fixtures.label(type)])


func _space_evenly(list: Array[Dictionary]) -> void:
	var n := list.size()
	if n < 2:
		return
	app.doc.edit("rig", Tr.s("distribuisci", "space evenly"), func() -> void:
		if int(list[0].parent) != 0:
			var by_t := list.duplicate()
			by_t.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
			var a := float(by_t[0].t)
			var b := float(by_t[n - 1].t)
			for i in n:
				by_t[i].t = lerpf(a, b, i / float(n - 1))
		else:
			var by_x := list.duplicate()
			by_x.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.pos[0] < q.pos[0])
			var a := Geo.v3(by_x[0].pos)
			var b := Geo.v3(by_x[n - 1].pos)
			for i in n:
				by_x[i].pos = Geo.arr(a.lerp(b, i / float(n - 1))))


# --------------------------------------------------------------------- attrezzi
func start_placing(kind: String, type: String) -> void:
	var again: bool = placing.get("type", "") == type
	cancel_tool()
	if again:
		_fill_left()
		return
	placing = {"kind": kind, "type": type}
	if type == "free":
		draw_points = PackedVector3Array()
		app.cam.preset("top")
	elif kind == "structure":
		_ghost = MeshInstance3D.new()
		var s := ShowData.new_structure({"next_id": 1}, type)
		(_ghost as MeshInstance3D).mesh = TrussMesh.build(s)
		_place_cache = s
	else:
		_ghost = (load("res://assets/models/%s.glb" % type) as PackedScene).instantiate()
		Mats.dress(_ghost)
		_place_cache = ShowData.new_fixture({"next_id": 1}, type)
	if _ghost:
		_ghost.visible = false
		_overlay_mat(_ghost, _ghost_mat)
		app.add_child(_ghost)
	_fill_left()
	_update_hint()


func _start_aim() -> void:
	cancel_tool()
	aiming = true
	_update_hint()


func cancel_tool() -> void:
	placing = {}
	aiming = false
	draw_points = PackedVector3Array()
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_update_hint()


func _update_hint() -> void:
	if _hint == null:
		return
	var t := Tr.s("Clic: seleziona   ·   Tasto destro: ruota   ·   Rotella: zoom   ·   Centrale: sposta la vista", "Click: select   ·   Right button: orbit   ·   Wheel: zoom   ·   Middle: pan")
	if aiming:
		t = Tr.s("Clicca il punto da illuminare   ·   Esc: annulla", "Click the spot to aim at   ·   Esc: cancel")
	elif placing.get("type", "") == "free":
		t = Tr.s("Clic: aggiungi un punto   ·   Clic sul primo: chiudi la forma   ·   Invio: fine   ·   Rotella: altezza %.1f m", "Click: add a point   ·   Click the first: close   ·   Enter: finish   ·   Wheel: height %.1f m") % draw_height
	elif not placing.is_empty():
		t = Tr.s("Clic: posiziona   ·   Esc: smetti", "Click: place   ·   Esc: stop")
	elif sel_kind == "structure" and sel.size() == 1:
		t = Tr.s("Trascina per spostare   ·   Maiusc: su e giù   ·   Canc: elimina", "Drag to move   ·   Shift: up and down   ·   Del: delete")
	_hint.text = t


# ------------------------------------------------------------------- puntamento
func _ray(p: Vector2) -> Array[Vector3]:
	return app.cam.ray(p)


func _plane(p: Vector2, y: float) -> Variant:
	var r := _ray(p)
	if absf(r[1].y) < 0.0001:
		return null
	var t := (y - r[0].y) / r[1].y
	if t <= 0.0 or t > 150.0:
		return null
	return r[0] + r[1] * t


func _snapped(v: Vector3) -> Vector3:
	if not snap or Input.is_key_pressed(KEY_ALT):
		return v
	return Vector3(snappedf(v.x, SNAP), v.y, snappedf(v.z, SNAP))


## Cosa c'e' sotto il mouse: {"kind", "id"} o vuoto.
func pick(p: Vector2) -> Dictionary:
	var r := _ray(p)
	var best := {}
	var near := INF
	for u in app.rig.units:
		var c := u.mount * (u.head_pivot * 0.6)
		var t := (c - r[0]).dot(r[1])
		if t <= 0.0:
			continue
		var rad := 0.52 if u.type == "bar" else 0.27
		var gap := (r[0] + r[1] * t).distance_to(c)
		if gap < maxf(rad, t * 0.008) and t < near:
			near = t
			best = {"kind": "fixture", "id": u.id}
	if not best.is_empty():
		return best
	near = INF
	for s: Dictionary in app.doc.data.structures:
		var pts := Geo.world_points(s)
		var c := Geo.closest_on_path(pts, Geo.is_closed(s), r[0], r[1])
		var at := Geo.sample_path(pts, Geo.is_closed(s), c.x)[0]
		var t := at.distance_to(r[0])
		if c.y < maxf(0.20, t * 0.010) and t < near:
			near = t
			best = {"kind": "structure", "id": int(s.id)}
	return best


## Dove finirebbe una luce posata qui: struttura vicina o piano del palco.
func _fixture_spot(p: Vector2) -> Dictionary:
	var r := _ray(p)
	var best := {}
	var near := INF
	for s: Dictionary in app.doc.data.structures:
		var pts := Geo.world_points(s)
		var closed := Geo.is_closed(s)
		var c := Geo.closest_on_path(pts, closed, r[0], r[1])
		var smp := Geo.sample_path(pts, closed, c.x)
		var t := smp[0].distance_to(r[0])
		if c.y < maxf(0.30, t * 0.022) and t < near:
			near = t
			var d := c.x
			if snap and not Input.is_key_pressed(KEY_ALT):
				d = snappedf(d, SNAP)
			best = {"parent": int(s.id), "t": clampf(d, 0.0, Geo.path_length(pts, closed))}
	if not best.is_empty():
		return best
	var q: Variant = _plane(p, 0.0)
	if q != null:
		var v := app.venue
		var on := absf(q.x) <= v.width / 2 and absf(q.z) <= v.depth / 2
		if not on:
			q = _plane(p, -v.deck)
		if q != null and absf(q.x) < 30.0 and absf(q.z) < 40.0:
			var w := _snapped(q)
			return {"parent": 0, "pos": Geo.arr(Vector3(w.x, 0.0 if on else -v.deck, w.z))}
	return {}


func _screen(p: Vector3) -> Vector2:
	if app.cam.is_position_behind(p):
		return Vector2.INF
	return app.cam.unproject_position(p) - global_position


func _handles() -> Array:
	## [tipo, indice, punto a schermo]
	var out := []
	if sel_kind != "structure" or sel.size() != 1 or not placing.is_empty() or aiming:
		return out
	var s := app.doc.find("structures", sel[0])
	if s.is_empty():
		return out
	var pts := Geo.world_points(s)
	var mid := Vector3.ZERO
	for p in pts:
		mid += p / pts.size()
	var c := _screen(mid)
	if c != Vector2.INF:
		out.append(["height", 0, c + Vector2(0, -34)])
		out.append(["rotate", 0, c + Vector2(34, 0)])
	if s.kind == "free":
		for i in pts.size():
			var q := _screen(pts[i])
			if q != Vector2.INF:
				out.append(["point", i, q])
	return out


# ----------------------------------------------------------------------- mouse
func handle(e: InputEvent) -> bool:
	if e is InputEventKey:
		return _key(e)
	if e is InputEventMouseMotion:
		_mouse = e.position
		return _motion(e)
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if placing.get("type", "") == "free" and b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			draw_height = clampf(draw_height + (0.25 if b.button_index == MOUSE_BUTTON_WHEEL_UP else -0.25), 0.0, app.venue.clear)
			_update_hint()
			return true
		if b.button_index == MOUSE_BUTTON_LEFT:
			return _press_left(b) if b.pressed else _release_left(b)
	return false


func _key(k: InputEventKey) -> bool:
	if not k.pressed:
		return false
	match k.keycode:
		KEY_ESCAPE:
			if not placing.is_empty() or aiming:
				cancel_tool()
				_fill_left()
				return true
			if not sel.is_empty():
				_select_ids("", [])
				return true
		KEY_ENTER, KEY_KP_ENTER:
			if placing.get("type", "") == "free":
				_finish_free(false)
				return true
		KEY_DELETE, KEY_BACKSPACE:
			delete_selection()
			return true
		KEY_D:
			if k.ctrl_pressed:
				duplicate_selection()
				return true
		KEY_A:
			if k.ctrl_pressed:
				_select_ids("fixture", app.doc.data.fixtures.map(func(f: Dictionary) -> int: return f.id))
				return true
		KEY_F:
			_focus()
			return true
	return false


func _focus() -> void:
	if sel.is_empty():
		app.cam.preset("front")
		return
	var c := Vector3.ZERO
	var map := app.doc.structures_by_id()
	for id in sel:
		if sel_kind == "fixture":
			c += Geo.mount_transform(app.doc.find("fixtures", id), map).origin / sel.size()
		else:
			c += Geo.v3(map[id].pos) / sel.size()
	app.cam.pose(c, app.cam.yaw, app.cam.pitch, 8.0)


func _press_left(b: InputEventMouseButton) -> bool:
	if aiming:
		_aim_at(b.position)
		return true
	if placing.get("type", "") == "free":
		_free_click(b)
		return true
	if not placing.is_empty():
		_place(b.position)
		return true
	_press = b.position
	_moved = false
	for h: Array in _handles():
		if (h[2] as Vector2).distance_to(b.position - global_position) < 13.0:
			_begin_drag(h[0], h[1])
			return true
	var hit := pick(b.position)
	if hit.is_empty():
		_drag = "box"
		return true
	var multi := b.shift_pressed or b.ctrl_pressed
	if hit.kind == sel_kind and sel.has(hit.id):
		if multi:
			sel.erase(hit.id)
			_selection_changed()
			return true
	elif multi and (hit.kind == sel_kind or sel.is_empty()):
		sel_kind = hit.kind
		sel.append(hit.id)
		_selection_changed()
	else:
		_select_ids(hit.kind, [hit.id])
	_drag_index = hit.id
	_begin_drag("item", hit.id)
	return true


func _begin_drag(kind: String, index: int) -> void:
	_drag = kind
	_drag_index = index
	_drag_start = {}
	var y := 0.0
	if sel_kind == "structure":
		for id in sel:
			var s := app.doc.find("structures", id)
			_drag_start[id] = s.duplicate(true)
		y = float(_drag_start[sel[0]].pos[1])
		if kind == "point":
			y = Geo.world_points(_drag_start[sel[0]])[index].y
	else:
		for id in sel:
			_drag_start[id] = app.doc.find("fixtures", id).duplicate(true)
		_grab = Vector2.ZERO
		var u: FixtureRig.Unit = app.rig.by_id.get(index)
		if u and not app.cam.is_position_behind(u.mount.origin):
			_grab = app.cam.unproject_position(u.mount.origin) - _press
	var q: Variant = _plane(_press, y)
	_drag_origin = q if q != null else Vector3.INF
	app.doc.end_merge()


func _motion(e: InputEventMouseMotion) -> bool:
	if not placing.is_empty() and placing.type != "free":
		_move_ghost(e.position)
		return false
	if _drag == "":
		return false
	if not _moved and e.position.distance_to(_press) < 5.0:
		return true
	_moved = true
	if _drag == "box":
		return true
	_quiet(func() -> void: app.doc.edit("rig", Tr.s("sposta", "move"), _apply_drag.bind(e), "drag"))
	return true


func _apply_drag(e: InputEventMouseMotion) -> void:
	var q: Variant = null
	if sel_kind == "structure":
		var y0 := _drag_origin.y if _drag_origin != Vector3.INF else 0.0
		q = _plane(e.position, y0)
		var px := (e.position.y - _press.y)
		var depth := app.cam.global_position.distance_to(Geo.v3(_drag_start[sel[0]].pos))
		var up := -px * depth * 0.0011
		var lift := _drag == "height" or e.shift_pressed
		for id in sel:
			var s := app.doc.find("structures", id)
			var o: Dictionary = _drag_start[id]
			if _drag == "rotate":
				var a := float(o.rot[1]) + (e.position.x - _press.x) * 0.5
				s.rot[1] = wrapf(snappedf(a, 5.0) if snap else a, -180.0, 180.0)
			elif _drag == "point":
				var inv := Geo.structure_transform(o).affine_inverse()
				var w := Geo.structure_transform(o) * Geo.v3(o.points[_drag_index])
				if lift:
					w.y = clampf(w.y + up, 0.0, 25.0)
				elif q != null:
					w = _snapped(Vector3(q.x, w.y, q.z))
				s.points[_drag_index] = Geo.arr(inv * w)
			elif lift:
				var h := float(o.pos[1]) + up
				s.pos[1] = clampf(snappedf(h, SNAP) if snap else h, -app.venue.deck, 25.0)
			elif q != null and _drag_origin != Vector3.INF:
				var delta: Vector3 = q - _drag_origin
				var w := _snapped(Geo.v3(o.pos) + Vector3(delta.x, 0, delta.z))
				s.pos[0] = clampf(w.x, -30.0, 30.0)
				s.pos[2] = clampf(w.z, -30.0, 40.0)
		return
	var spot := _fixture_spot(e.position + _grab)
	if spot.is_empty():
		return
	var lead: Dictionary = _drag_start.get(_drag_index, _drag_start.values()[0])
	if sel.size() == 1:
		var f := app.doc.find("fixtures", sel[0])
		f.parent = spot.parent
		if spot.parent != 0:
			f.t = spot.t
		else:
			f.pos = spot.pos
		return
	# Piu' luci insieme: si spostano della stessa quantita'.
	for id in sel:
		var f := app.doc.find("fixtures", id)
		var o: Dictionary = _drag_start[id]
		if int(o.parent) != 0 and int(o.parent) == int(lead.parent) and spot.parent == int(lead.parent):
			f.t = maxf(0.0, float(o.t) + float(spot.t) - float(lead.t))
		elif int(o.parent) == 0 and int(lead.parent) == 0 and spot.parent == 0:
			f.pos = Geo.arr(Geo.v3(o.pos) + Vector3(spot.pos[0] - lead.pos[0], 0, spot.pos[2] - lead.pos[2]))


func _release_left(b: InputEventMouseButton) -> bool:
	if _drag == "":
		return false
	var was := _drag
	_drag = ""
	if was == "box":
		if _moved:
			_box_select(Rect2(_press, Vector2.ZERO).expand(b.position), b.shift_pressed)
		else:
			_select_ids("", [])
	elif _moved:
		app.doc.end_merge()
		refresh_right()
	_press = Vector2.INF
	_update_hint()
	return true


func _box_select(r: Rect2, add: bool) -> void:
	var ids := sel.duplicate() if add and sel_kind == "fixture" else []
	var found := []
	for u in app.rig.units:
		var c := u.mount * (u.head_pivot * 0.6)
		if not app.cam.is_position_behind(c) and r.has_point(app.cam.unproject_position(c)) and not ids.has(u.id):
			found.append([app.cam.unproject_position(c).x, u.id])
	# Da sinistra a destra, cosi' un gruppo appena creato ha gia' l'ordine giusto.
	found.sort()
	for f: Array in found:
		ids.append(f[1])
	_select_ids("fixture", ids)


func _aim_at(p: Vector2) -> void:
	var q: Variant = _plane(p, 0.0)
	var v := app.venue
	if q == null or absf(q.x) > v.width / 2 or absf(q.z) > v.depth / 2:
		var r := _ray(p)
		q = r[0] + r[1] * minf(v.ray_length(r[0], r[1]), 60.0)
	var target: Vector3 = q
	var map := app.doc.structures_by_id()
	var ids := sel.duplicate()
	app.doc.edit("rig", Tr.s("punta", "aim"), func() -> void:
		for id: int in ids:
			var f := app.doc.find("fixtures", id)
			if f.is_empty():
				continue
			var a := Geo.aim(Geo.mount_transform(f, map), Geo.PIVOT[f.type], target)
			f.pan = snappedf(a.x, 0.1)
			f.tilt = snappedf(a.y, 0.1))
	aiming = false
	_update_hint()


func _move_ghost(p: Vector2) -> void:
	if _ghost == null:
		return
	if placing.kind == "fixture":
		var spot := _fixture_spot(p)
		_ghost.visible = not spot.is_empty()
		if spot.is_empty():
			return
		_place_cache.merge(spot, true)
		_place_cache.side = "bottom"
		_ghost.transform = Geo.mount_transform(_place_cache, app.doc.structures_by_id())
	else:
		var q: Variant = _plane(p, 0.0)
		_ghost.visible = q != null
		if q == null:
			return
		var w := _snapped(q)
		_place_cache.pos = [clampf(w.x, -25.0, 25.0), _place_cache.pos[1], clampf(w.z, -25.0, 35.0)]
		if placing.type in ["straight", "corner", "circle"]:
			_place_cache.pos[1] = app.venue.clear - 1.8
		_ghost.transform = Geo.structure_transform(_place_cache)


func _place(p: Vector2) -> void:
	_move_ghost(p)
	if _ghost == null or not _ghost.visible:
		app.shell.toast(Tr.s("Clicca su una struttura o sul palco", "Click a structure or the stage"), true)
		return
	var d := app.doc.data
	var kind: String = placing.kind
	if kind == "fixture" and d.fixtures.size() >= ShowData.MAX_FIXTURES:
		_limit_toast()
		return
	var item := _place_cache.duplicate(true)
	app.doc.edit("rig", Tr.s("aggiungi", "add"), func() -> void:
		item.id = ShowData.take_id(d)
		if kind == "fixture":
			_address(item)
			d.fixtures.append(item)
		else:
			d.structures.append(item))
	if kind == "structure":
		cancel_tool()
		_fill_left()
	_select_ids(kind, [item.id])


func _free_click(b: InputEventMouseButton) -> void:
	if b.double_click and draw_points.size() >= 2:
		_finish_free(false)
		return
	if draw_points.size() >= 3 and _screen(draw_points[0]).distance_to(b.position - global_position) < 14.0:
		_finish_free(true)
		return
	var q: Variant = _plane(b.position, draw_height)
	if q == null or absf(q.x) > 30.0 or absf(q.z) > 40.0:
		return
	var w := _snapped(q)
	if draw_points.is_empty() or draw_points[draw_points.size() - 1].distance_to(w) > 0.2:
		draw_points.append(w)


func _finish_free(closed: bool) -> void:
	var pts := draw_points.duplicate()
	cancel_tool()
	_fill_left()
	if pts.size() < 2:
		return
	var c := Vector3.ZERO
	for p in pts:
		c += p / pts.size()
	c = Vector3(snappedf(c.x, 0.05), snappedf(c.y, 0.05), snappedf(c.z, 0.05))
	var d := app.doc.data
	var s := ShowData.new_structure({"next_id": 1}, "free")
	s.pos = Geo.arr(c)
	s.closed = closed
	for p in pts:
		s.points.append(Geo.arr(p - c))
	app.doc.edit("rig", Tr.s("disegna forma", "draw shape"), func() -> void:
		s.id = ShowData.take_id(d)
		d.structures.append(s))
	_select_ids("structure", [s.id])


# --------------------------------------------------------------------- disegno
func _process(_dt: float) -> void:
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	var o := _overlay
	if _drag == "box" and _moved:
		var r := Rect2(_press - global_position, Vector2.ZERO).expand(_mouse - global_position)
		o.draw_rect(r, Color(Kit.SELECT, 0.12))
		o.draw_rect(r, Kit.SELECT, false, 1.0)
	if placing.get("type", "") == "free":
		var prev := Vector2.INF
		for i in draw_points.size():
			var s := _screen(draw_points[i])
			if s == Vector2.INF:
				continue
			if prev != Vector2.INF:
				o.draw_line(prev, s, Kit.ACCENT, 3.0, true)
			o.draw_circle(s, 7.0 if i == 0 and draw_points.size() >= 3 else 5.0, Kit.ACCENT, true, -1.0, true)
			prev = s
		if prev != Vector2.INF:
			o.draw_line(prev, _mouse - global_position, Color(Kit.ACCENT, 0.5), 2.0, true)
	elif _ghost and _ghost.visible and placing.kind == "structure":
		var p := _ghost.position
		var a := _screen(p)
		var b := _screen(Vector3(p.x, 0, p.z))
		if a != Vector2.INF and b != Vector2.INF:
			o.draw_dashed_line(a, b, Color(Kit.ACCENT, 0.7), 1.0, 5.0)
			o.draw_circle(b, 4.0, Kit.ACCENT)
	for h: Array in _handles():
		var c: Vector2 = h[2]
		var hot: bool = c.distance_to(_mouse - global_position) < 13.0 or _drag == h[0]
		o.draw_circle(c, 12.0 if h[0] != "point" else 7.0, Color("0a0c10e0"), true, -1.0, true)
		o.draw_circle(c, 12.0 if h[0] != "point" else 7.0, Kit.ACCENT if hot else Kit.SELECT, false, 1.5, true)
		if h[0] != "point":
			var ic := Icons.tex("tilt" if h[0] == "height" else "gobo_rot", 14, Kit.ACCENT if hot else Color.WHITE)
			o.draw_texture_rect(ic, Rect2(c - Vector2(7, 7), Vector2(14, 14)), false)
