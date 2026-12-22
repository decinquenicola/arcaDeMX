class_name DmxSection
extends Section
## Universi e indirizzi: elenco delle luci e mappa viva dei 512 canali.

const WIDTH := 430.0

var universe := 1
var picked := 0

var _tree := Tree.new()
var _grid: DmxGrid
var _tabs: HBoxContainer
var _status: Label
var _edit_box: HBoxContainer
var _skip := false


func insets() -> Vector4:
	return Vector4(WIDTH, Shell.TOP, 0, Shell.BOTTOM + 372)


func build() -> void:
	var lp := dock("left", WIDTH)
	var v := Kit.vbox([], 8)
	lp.add_child(v)
	v.add_child(Kit.hbox([Kit.title(Tr.s("Luci e indirizzi", "Lights and addresses")), Kit.gap(),
		Kit.primary(Tr.s("Indirizza tutto", "Address all"), _auto, "check")]))
	_status = Kit.note("")
	v.add_child(_status)
	_tree.columns = 4
	_tree.hide_root = true
	_tree.column_titles_visible = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for c: Array in [[0, Tr.s("Luce", "Light"), 170], [1, Tr.s("Univ.", "Univ."), 46], [2, Tr.s("Canale", "Channel"), 56], [3, Tr.s("Usa", "Uses"), 50]]:
		_tree.set_column_title(c[0], c[1])
		_tree.set_column_title_alignment(c[0], HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_custom_minimum_width(c[0], c[2])
		_tree.set_column_expand(c[0], c[0] == 0)
	_tree.item_selected.connect(func() -> void: _pick(int(_tree.get_selected().get_metadata(0)), false))
	v.add_child(_tree)
	_edit_box = Kit.hbox([], 6)
	v.add_child(_edit_box)

	var bp := dock("bottom", 372)
	bp.offset_left = WIDTH
	bp.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL, 0, 12))
	var bv := Kit.vbox([], 8)
	bp.add_child(bv)
	_tabs = Kit.hbox([], 4)
	bv.add_child(_tabs)
	_grid = DmxGrid.new()
	_grid.section = self
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_child(_grid)
	refresh()


func refresh() -> void:
	var d := app.doc.data
	universe = clampi(universe, 1, int(d.universes))
	var bad := Patch.conflicts(d.fixtures, int(d.universes))
	Kit.clear(_tabs)
	var used := PackedInt32Array()
	used.resize(int(d.universes) + 1)
	for f: Dictionary in d.fixtures:
		if int(f.universe) <= int(d.universes):
			used[int(f.universe)] += Fixtures.channel_count(f.type)
	var g := ButtonGroup.new()
	for u in range(1, int(d.universes) + 1):
		var b := Kit.button("%s %d  ·  %d/512" % [Tr.s("Universo", "Universe") if int(d.universes) <= 5 else "U", u, used[u]], func() -> void:
			universe = u
			_grid.rebuild())
		b.toggle_mode = true
		b.button_group = g
		b.set_pressed_no_signal(u == universe)
		b.add_theme_font_size_override("font_size", 12)
		_tabs.add_child(b)
	_tabs.add_child(Kit.icon_button("plus", _add_universe, Tr.s("Aggiungi un universo", "Add a universe"), 16))
	if int(d.universes) > 1 and used[int(d.universes)] == 0:
		_tabs.add_child(Kit.icon_button("minus", func() -> void:
			app.doc.edit("patch", Tr.s("togli universo", "remove universe"), func() -> void: d.universes = int(d.universes) - 1), Tr.s("Togli l'ultimo universo (vuoto)", "Remove the last universe (empty)"), 16))
	_tree.clear()
	var root := _tree.create_item()
	var select: TreeItem = null
	for f: Dictionary in d.fixtures:
		var it := _tree.create_item(root)
		var n := Fixtures.channel_count(f.type)
		it.set_metadata(0, f.id)
		it.set_text(0, fixture_name(f))
		it.set_text(1, str(f.universe))
		it.set_text(2, str(f.address))
		it.set_text(3, "%d ch" % n)
		it.set_custom_color(3, Kit.MUTED)
		if bad.has(int(f.id)):
			for c in 4:
				it.set_custom_color(c, Kit.DANGER)
			it.set_icon(0, Icons.tex("warn", 14, Kit.DANGER))
			it.set_tooltip_text(0, Tr.s("Canali sovrapposti o fuori dall'universo", "Channels overlap or exceed the universe"))
		if int(f.id) == picked:
			select = it
	if select:
		_tree.set_block_signals(true)
		select.select(0)
		_tree.scroll_to_item(select)
		_tree.set_block_signals(false)
	if d.fixtures.is_empty():
		_status.text = Tr.s("Nessuna luce: aggiungile dalla sezione Costruisci.", "No lights yet: add them in the Build section.")
		_status.add_theme_color_override("font_color", Kit.MUTED)
	elif bad.is_empty():
		_status.text = Tr.s("Tutto a posto: nessun canale in conflitto.", "All good: no conflicting channels.")
		_status.add_theme_color_override("font_color", Kit.GOOD)
	else:
		_status.text = Tr.plural(bad.size(), "luce in conflitto: non risponderà come previsto.", "luci in conflitto: non risponderanno come previsto.", "light in conflict: it won't respond as expected.", "lights in conflict: they won't respond as expected.")
		_status.add_theme_color_override("font_color", Kit.DANGER)
	_fill_edit()
	_grid.rebuild()


static func fixture_name(f: Dictionary) -> String:
	return f.name if f.name != "" else "%s %d" % [Fixtures.label(f.type), f.id]


func _fill_edit() -> void:
	Kit.clear(_edit_box)
	var f := app.doc.find("fixtures", picked)
	if f.is_empty():
		_edit_box.add_child(Kit.note(Tr.s("Seleziona una luce per cambiarne l'indirizzo, poi clicca un canale nella mappa.", "Select a light to change its address, then click a channel on the map.")))
		return
	var us := []
	for u in range(1, int(app.doc.data.universes) + 1):
		us.append([u, "%s %d" % [Tr.s("Universo", "Universe"), u]])
	_edit_box.add_child(Kit.option(us, int(f.universe), func(u: int) -> void: _move(f, u, int(f.address))))
	var hi := DmxBus.CHANNELS - Fixtures.channel_count(f.type) + 1
	_edit_box.add_child(NumField.make("", f.address, 1, hi, 1, func(a: float) -> void: _move(f, int(f.universe), int(a))))
	_edit_box.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _move(f: Dictionary, u: int, a: int) -> void:
	_skip = true
	universe = u
	app.doc.edit("patch", Tr.s("indirizzo", "address"), func() -> void:
		f.universe = u
		f.address = a, "addr%d" % f.id)


func _pick(id: int, scroll := true) -> void:
	picked = id
	var f := app.doc.find("fixtures", id)
	if not f.is_empty():
		universe = int(f.universe)
	if scroll:
		refresh()
	else:
		for b in _tabs.get_child_count():
			if b < int(app.doc.data.universes):
				(_tabs.get_child(b) as Button).set_pressed_no_signal(b + 1 == universe)
		_fill_edit()
		_grid.rebuild()


func click_channel(ch: int, owner_id: int) -> void:
	if owner_id != 0 and owner_id != picked:
		_pick(owner_id)
		return
	var f := app.doc.find("fixtures", picked)
	if not f.is_empty():
		_move(f, universe, mini(ch, DmxBus.CHANNELS - Fixtures.channel_count(f.type) + 1))


func _add_universe() -> void:
	if int(app.doc.data.universes) >= DmxBus.MAX_UNIVERSES:
		app.shell.toast(Tr.s("Massimo %d universi", "Maximum %d universes") % DmxBus.MAX_UNIVERSES, true)
		return
	app.doc.edit("patch", Tr.s("aggiungi universo", "add universe"), func() -> void:
		app.doc.data.universes = int(app.doc.data.universes) + 1)


func _auto() -> void:
	var probe: Array = app.doc.data.fixtures.duplicate(true)
	var n := Patch.auto(probe)
	if n == 0:
		app.shell.toast(Tr.s("Troppe luci per %d universi", "Too many lights for %d universes") % DmxBus.MAX_UNIVERSES, true)
		return
	app.doc.edit("patch", Tr.s("indirizza tutto", "address all"), func() -> void:
		Patch.auto(app.doc.data.fixtures)
		app.doc.data.universes = maxi(n, 1))
	app.shell.toast(Tr.s("Indirizzi assegnati su %s", "Addresses assigned across %s") % Tr.plural(n, "universo", "universi", "universe", "universes"))


func on_doc(_what: Dictionary) -> void:
	refresh()


func _process(_dt: float) -> void:
	_grid.queue_redraw()


class DmxGrid:
	extends Control
	const COLS := 32
	const ROWS := 16
	var section: DmxSection
	var _owner := PackedInt32Array()
	var _name := PackedStringArray()
	var _tone := PackedColorArray()
	var _clash := PackedByteArray()
	var _hover := -1

	func rebuild() -> void:
		_owner.resize(512)
		_name.resize(512)
		_tone.resize(512)
		_clash.resize(512)
		_owner.fill(0)
		_clash.fill(0)
		_tone.fill(Color("12151b"))
		for i in 512:
			_name[i] = ""
		for f: Dictionary in section.app.doc.data.fixtures:
			if int(f.universe) != section.universe:
				continue
			var ch: Array = Fixtures.TYPES[f.type].channels
			var hue := Fixtures.ORDER.find(f.type) / 9.0
			for k in ch.size():
				var i := int(f.address) - 1 + k
				if i < 0 or i >= 512:
					continue
				if _owner[i] != 0:
					_clash[i] = 1
				_owner[i] = int(f.id)
				_name[i] = "%s\n%s" % [DmxSection.fixture_name(f), channel_name(ch[k])]
				_tone[i] = Color.from_hsv(hue, 0.45, 0.30 if k > 0 else 0.42)
		queue_redraw()

	static func channel_name(c: String) -> String:
		var n := c.rstrip("0123456789")
		var idx := c.trim_prefix(n)
		var base: String = {
			"pan": "Pan", "pan_f": Tr.s("Pan fine", "Pan fine"), "tilt": "Tilt", "tilt_f": Tr.s("Tilt fine", "Tilt fine"), "dimmer": "Dimmer",
			"strobe": Tr.s("Strobo", "Strobe"), "red": Tr.s("Rosso", "Red"), "green": Tr.s("Verde", "Green"), "blue": Tr.s("Blu", "Blue"),
			"zoom": "Zoom", "gobo": "Gobo", "gobo_rot": Tr.s("Rotazione gobo", "Gobo rotation")}.get(n, c)
		if n in ["red", "green", "blue"] and idx != "":
			return "%s, pixel %s" % [base, idx]
		return base

	func _cell() -> Vector2:
		return Vector2(size.x / COLS, size.y / ROWS)

	func _at(p: Vector2) -> int:
		var c := _cell()
		var x := int(p.x / c.x)
		var y := int(p.y / c.y)
		return y * COLS + x if x >= 0 and x < COLS and y >= 0 and y < ROWS else -1

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			_hover = _at(e.position)
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var i := _at(e.position)
			if i >= 0:
				section.click_channel(i + 1, _owner[i])
				accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_hover = -1

	func _get_tooltip(p: Vector2) -> String:
		var i := _at(p)
		if i < 0:
			return ""
		var v := section.app.conductor.bus.get_value(section.universe, i + 1)
		var t := "%s %d: %d" % [Tr.s("Canale", "Channel"), i + 1, v]
		if _name[i] != "":
			t = _name[i] + "\n" + t
		if _clash[i]:
			t += "\n" + Tr.s("In conflitto", "Conflict")
		return t

	func _draw() -> void:
		if _owner.size() < 512 or section.universe > section.app.conductor.bus.universes.size():
			return
		var c := _cell()
		var buf := section.app.conductor.bus.universes[section.universe - 1]
		var f := Kit.font_mono()
		for i in 512:
			var r := Rect2(Vector2(i % COLS, i / COLS) * c, c).grow(-1.0)
			var v := buf[i]
			draw_rect(r, _tone[i])
			if v > 0:
				var h := r.size.y * v / 255.0
				draw_rect(Rect2(r.position + Vector2(0, r.size.y - h), Vector2(r.size.x, h)), Color(Kit.ACCENT, 0.55) if _owner[i] else Kit.FAINT)
			if _clash[i]:
				draw_rect(r, Kit.DANGER, false, 1.5)
			elif _owner[i] == section.picked and section.picked != 0:
				draw_rect(r, Kit.SELECT, false, 1.5)
			if i == _hover:
				draw_rect(r, Color.WHITE, false, 1.0)
			if c.x > 21.0:
				draw_string(f, r.position + Vector2(2, 9), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1, 1, 1, 0.45))
				if v > 0:
					draw_string(f, Vector2(r.position.x, r.end.y - 3), str(v), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 2, 9, Color.WHITE)
