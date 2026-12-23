class_name Kit
## Tema e mattoni dell'interfaccia: colori, pannelli, bottoni, righe.

const BG := Color("0c0e12")
const PANEL := Color("14171de8")
const PANEL_SOLID := Color("14171d")
const RAISED := Color("1f242d")
const RAISED_HI := Color("2a313d")
const LINE := Color("2b313c")
const TEXT := Color("e9ebf0")
const MUTED := Color("98a1b1")
const FAINT := Color("667080")
const ACCENT := Color("ffb02e")
const ACCENT_DARK := Color("3a2c12")
const SELECT := Color("4fd2ff")
const DANGER := Color("ff5a4f")
const GOOD := Color("52d98a")
const LABEL_W := 104.0

static var _bold: Font
static var _mono: Font


static func font_bold() -> Font:
	if _bold == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Segoe UI Variable Text", "Segoe UI", "Noto Sans", "Arial"])
		f.font_weight = 650
		_bold = f
	return _bold


static func font_mono() -> Font:
	if _mono == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "monospace"])
		_mono = f
	return _mono


static func box(bg: Color, radius := 6, pad := 0.0, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.border_color = border
	s.set_border_width_all(width)
	s.anti_aliasing_size = 0.7
	return s


static func theme() -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI Variable Text", "Segoe UI", "Noto Sans", "Arial"])
	t.default_font = f
	t.default_font_size = 13
	t.set_color("font_color", "Label", TEXT)
	for c in ["Button", "OptionButton", "MenuButton", "CheckBox", "CheckButton"]:
		t.set_color("font_color", c, TEXT)
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_pressed_color", c, ACCENT)
		t.set_color("font_hover_pressed_color", c, ACCENT)
		t.set_color("font_focus_color", c, TEXT)
		t.set_color("font_disabled_color", c, FAINT)
		t.set_color("icon_pressed_color", c, ACCENT)
		t.set_color("icon_hover_pressed_color", c, ACCENT)
		t.set_color("icon_disabled_color", c, FAINT)
	for c in ["Button", "OptionButton", "MenuButton"]:
		var n := box(RAISED, 6, 6)
		n.content_margin_left = 10
		n.content_margin_right = 10
		var h := n.duplicate()
		h.bg_color = RAISED_HI
		var p := n.duplicate()
		p.bg_color = ACCENT_DARK
		var d := n.duplicate()
		d.bg_color = Color(RAISED, 0.4)
		t.set_stylebox("normal", c, n)
		t.set_stylebox("hover", c, h)
		t.set_stylebox("pressed", c, p)
		t.set_stylebox("hover_pressed", c, p)
		t.set_stylebox("disabled", c, d)
		t.set_stylebox("focus", c, box(Color.TRANSPARENT, 6, 0, Color(ACCENT, 0.75), 1))
		t.set_constant("h_separation", c, 7)
	for c in ["CheckBox", "CheckButton"]:
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(s, c, box(Color.TRANSPARENT, 4, 2))
		t.set_stylebox("focus", c, box(Color.TRANSPARENT, 4, 0, Color(ACCENT, 0.6), 1))
		t.set_color("font_pressed_color", c, TEXT)
		t.set_color("font_hover_pressed_color", c, Color.WHITE)
	t.set_stylebox("normal", "LineEdit", box(Color("0f1217"), 5, 5, LINE, 1))
	t.set_stylebox("focus", "LineEdit", box(Color("0f1217"), 5, 5, ACCENT, 1))
	t.set_stylebox("read_only", "LineEdit", box(Color("0f1217"), 5, 5, LINE, 1))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ACCENT, 0.35))
	t.set_constant("minimum_character_width", "LineEdit", 2)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 8, 10))
	t.set_stylebox("panel", "PopupMenu", box(Color("1a1e26"), 6, 6, LINE, 1))
	t.set_stylebox("hover", "PopupMenu", box(RAISED_HI, 4, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_separator_color", "PopupMenu", MUTED)
	t.set_constant("v_separation", "PopupMenu", 7)
	t.set_constant("item_start_padding", "PopupMenu", 8)
	t.set_constant("item_end_padding", "PopupMenu", 10)
	t.set_stylebox("panel", "TooltipPanel", box(Color("05070af2"), 5, 7, LINE, 1))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 12)
	var track := box(Color("0a0c10"), 3)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(Color(ACCENT, 0.75), 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 3))
	t.set_icon("grabber", "HSlider", Icons_dot(12, Color("dfe3ea")))
	t.set_icon("grabber_highlight", "HSlider", Icons_dot(14, Color.WHITE))
	t.set_icon("grabber_disabled", "HSlider", Icons_dot(12, FAINT))
	for c in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", c, box(Color.TRANSPARENT, 4, 3))
		t.set_stylebox("grabber", c, box(Color("353c49"), 4, 3))
		t.set_stylebox("grabber_highlight", c, box(Color("4a5364"), 4, 3))
		t.set_stylebox("grabber_pressed", c, box(ACCENT, 4, 3))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "Tree", box(Color("0f1217"), 6, 4))
	t.set_stylebox("focus", "Tree", StyleBoxEmpty.new())
	t.set_stylebox("selected", "Tree", box(Color("16323f"), 3))
	t.set_stylebox("selected_focus", "Tree", box(Color("16323f"), 3))
	t.set_stylebox("hovered", "Tree", box(RAISED, 3))
	t.set_color("font_color", "Tree", TEXT)
	t.set_color("font_selected_color", "Tree", Color.WHITE)
	t.set_color("guide_color", "Tree", Color(LINE, 0.5))
	t.set_stylebox("title_button_normal", "Tree", box(RAISED, 0, 4))
	t.set_stylebox("title_button_hover", "Tree", box(RAISED_HI, 0, 4))
	t.set_stylebox("title_button_pressed", "Tree", box(RAISED_HI, 0, 4))
	t.set_color("title_button_color", "Tree", MUTED)
	t.set_constant("v_separation", "Tree", 5)
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 6)
	return t


static func Icons_dot(size: int, color: Color) -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><circle cx="8" cy="8" r="7" fill="#%s"/></svg>' % color.to_html(false), size * Icons.density / 16.0)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(size, size))
	return t


# ------------------------------------------------------------------- elementi
static func label(text: String, color := TEXT, size := 13, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	if bold:
		l.add_theme_font_override("font", font_bold())
	return l


static func title(text: String) -> Label:
	return label(text, TEXT, 15, true)


static func section(text: String) -> Label:
	var l := label(text, MUTED, 12, true)
	l.custom_minimum_size.y = 24
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


static func note(text: String, color := MUTED) -> Label:
	var l := label(text, color, 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 60
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, fn: Callable, icon := "", tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	if icon != "":
		b.icon = Icons.tex(icon, 16)
		# Icona e testo restano vicini anche nei pulsanti larghi.
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if text != "" else HORIZONTAL_ALIGNMENT_CENTER
	if fn.is_valid():
		b.pressed.connect(fn)
	return b


static func primary(text: String, fn: Callable, icon := "") -> Button:
	var b := button(text, fn)
	if icon != "":
		b.icon = Icons.tex(icon, 16, Color("1a1204"))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for s: Array in [["normal", ACCENT], ["hover", Color("ffc25c")], ["pressed", Color("e0951a")]]:
		var st := box(s[1], 6, 6)
		st.content_margin_left = 12
		st.content_margin_right = 12
		b.add_theme_stylebox_override(s[0], st)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color("1a1204"))
	b.add_theme_color_override("icon_pressed_color", Color.WHITE)
	b.add_theme_font_override("font", font_bold())
	return b


static func icon_button(icon: String, fn: Callable, tip := "", size := 18.0) -> Button:
	var b := button("", fn, "", tip)
	b.icon = Icons.tex(icon, size)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var st := box({"normal": Color.TRANSPARENT, "hover": RAISED_HI, "pressed": ACCENT_DARK, "hover_pressed": ACCENT_DARK, "disabled": Color.TRANSPARENT}[s], 6, 6)
		b.add_theme_stylebox_override(s, st)
	return b


static func toggle(b: Button, on: bool) -> Button:
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	return b


static func hbox(children: Array = [], sep := 6) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for c: Node in children:
		h.add_child(c)
	return h


static func vbox(children: Array = [], sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for c: Node in children:
		v.add_child(c)
	return v


static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func gap(size := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size == 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func line() -> ColorRect:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size = Vector2(1, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 10)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(child)
	s.add_child(m)
	return s


static func row(text: String, c: Control, tip := "") -> HBoxContainer:
	var l := label(text, MUTED, 12)
	l.custom_minimum_size.x = LABEL_W
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if tip != "":
		l.tooltip_text = tip
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return hbox([l, c], 6)


static func option(items: Array, current: Variant, fn: Callable) -> OptionButton:
	## items: elenco di [valore, testo] oppure testo per un separatore.
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.clip_text = true
	o.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	o.fit_to_longest_item = false
	for it: Variant in items:
		if typeof(it) == TYPE_STRING:
			o.add_separator(it)
		else:
			o.add_item(it[1])
			o.set_item_metadata(o.item_count - 1, it[0])
			if same(it[0], current):
				o.select(o.item_count - 1)
	o.item_selected.connect(func(i: int) -> void: fn.call(o.get_item_metadata(i)))
	return o


## Confronto tra valori di tipo diverso senza errori (numero e testo, lista e testo).
static func same(a: Variant, b: Variant) -> bool:
	var na := typeof(a) in [TYPE_INT, TYPE_FLOAT]
	if na and typeof(b) in [TYPE_INT, TYPE_FLOAT]:
		return is_equal_approx(a, b)
	return typeof(a) == typeof(b) and a == b


static func segments(items: Array, current: Variant, fn: Callable) -> HBoxContainer:
	## items: elenco di [valore, testo, icona?, suggerimento?].
	var h := hbox([], 2)
	var g := ButtonGroup.new()
	for it: Array in items:
		var b := button(it[1], Callable(), it[2] if it.size() > 2 else "", it[3] if it.size() > 3 else "")
		b.toggle_mode = true
		b.button_group = g
		b.set_pressed_no_signal(same(it[0], current))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		b.clip_text = it[1] != ""
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if it[1] == "" else HORIZONTAL_ALIGNMENT_LEFT
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			var st: StyleBoxFlat = box({"normal": RAISED, "hover": RAISED_HI}.get(s, ACCENT_DARK), 4, 5)
			b.add_theme_stylebox_override(s, st)
		b.pressed.connect(func() -> void: fn.call(it[0]))
		h.add_child(b)
	return h


static func check(text: String, on: bool, fn: Callable, tip := "") -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.set_pressed_no_signal(on)
	c.focus_mode = Control.FOCUS_NONE
	c.tooltip_text = tip
	c.add_theme_icon_override("unchecked", check_tex(false))
	c.add_theme_icon_override("checked", check_tex(true))
	c.toggled.connect(fn)
	return c


static func check_tex(on: bool) -> Texture2D:
	var img := Image.new()
	var inner := '<rect x="1" y="1" width="14" height="14" rx="3.5" fill="#ffb02e"/><path d="M4.300 8.300l2.600 2.600 4.800-5.600" stroke="#1a1204" stroke-width="1.900" fill="none" stroke-linecap="round" stroke-linejoin="round"/>' if on else '<rect x="1.500" y="1.500" width="13" height="13" rx="3" fill="#0f1217" stroke="#4a5364"/>'
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">%s</svg>' % inner, Icons.density)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(16, 16))
	return t


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
