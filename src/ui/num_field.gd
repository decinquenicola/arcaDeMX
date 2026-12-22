class_name NumField
extends HBoxContainer
## Etichetta + slider + valore scrivibile. Doppio clic: valore iniziale.

signal changed(v: float)

var value := 0.0
var scale_by := 1.0
var suffix := ""
var decimals := 0
var reset_to := NAN
## Elenco di valori ammessi (es. velocita' musicali); vuoto = continuo.
var stops := PackedFloat32Array()
var stop_text := Callable()

var _slider := HSlider.new()
var _edit := LineEdit.new()
var _lo := 0.0
var _hi := 1.0
var _step := 0.01
## Inizio dello slider; scrivendo il numero si puo' scendere fino a _lo.
var _soft := 0.0


static func make(text: String, v: float, lo: float, hi: float, step: float, fn: Callable, opt := {}) -> NumField:
	var n := NumField.new()
	n._lo = lo
	n._hi = hi
	n._step = step
	n._soft = opt.get("soft_lo", lo)
	n.scale_by = opt.get("scale", 1.0)
	n.suffix = opt.get("suffix", "")
	n.reset_to = opt.get("reset", NAN)
	n.stops = PackedFloat32Array(opt.get("stops", []))
	n.stop_text = opt.get("stop_text", Callable())
	var shown := step * n.scale_by
	n.decimals = 0 if shown >= 0.999 else (1 if shown >= 0.0999 else 2)
	n._build(text, opt.get("tip", ""))
	n.set_value(v)
	n.changed.connect(fn)
	return n


func _build(text: String, tip: String) -> void:
	add_theme_constant_override("separation", 6)
	if text != "":
		var l := Kit.label(text, Kit.MUTED, 12)
		l.custom_minimum_size.x = Kit.LABEL_W
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.tooltip_text = tip
		l.mouse_filter = Control.MOUSE_FILTER_STOP if tip != "" else Control.MOUSE_FILTER_IGNORE
		add_child(l)
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.custom_minimum_size.x = 40
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.scrollable = false
	if stops.is_empty():
		_slider.min_value = _soft
		_slider.max_value = _hi
		_slider.step = _step
	else:
		_slider.min_value = 0
		_slider.max_value = stops.size() - 1
		_slider.step = 1
	_slider.value_changed.connect(_on_slider)
	_slider.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.double_click and not is_nan(reset_to):
			_commit(reset_to))
	add_child(_slider)
	_edit.custom_minimum_size.x = 58
	_edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_edit.add_theme_font_size_override("font_size", 12)
	_edit.select_all_on_focus = true
	_edit.text_submitted.connect(func(_t: String) -> void: _edit.release_focus())
	_edit.focus_exited.connect(_on_text)
	_edit.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and _edit.has_focus():
			_commit(value + _step * (1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1))
			_edit.accept_event())
	add_child(_edit)


func set_value(v: float) -> void:
	value = v
	if stops.is_empty():
		_slider.set_value_no_signal(v)
	else:
		var best := 0
		for i in stops.size():
			if absf(stops[i] - v) < absf(stops[best] - v):
				best = i
		_slider.set_value_no_signal(best)
	if not _edit.has_focus():
		_edit.text = _fmt(v)


func _fmt(v: float) -> String:
	if stop_text.is_valid():
		return stop_text.call(v)
	return String.num(v * scale_by, decimals).trim_suffix(".0") + suffix


func _on_slider(raw: float) -> void:
	_edit.release_focus()
	_commit(raw if stops.is_empty() else stops[int(raw)])


func _on_text() -> void:
	var v := parse(_edit.text)
	if is_nan(v) or _edit.text == _fmt(value):
		_edit.text = _fmt(value)
		return
	_commit(v / scale_by)


## Accetta "12,5", "1/4", "50%"; NAN se non e' un numero.
static func parse(text: String) -> float:
	var t := text.strip_edges().replace(",", ".").replace("−", "-")
	var re := RegEx.create_from_string("^[^0-9.\\-]*(-?[0-9]*\\.?[0-9]+)\\s*(?:/\\s*([0-9]+\\.?[0-9]*))?")
	var m := re.search(t)
	if m == null:
		return NAN
	var v := m.get_string(1).to_float()
	if m.get_string(2) != "":
		var d := m.get_string(2).to_float()
		return NAN if d == 0.0 else v / d
	return v


func _commit(v: float) -> void:
	v = clampf(v, _lo, _hi)
	set_value(v)
	_edit.text = _fmt(v)
	changed.emit(v)
