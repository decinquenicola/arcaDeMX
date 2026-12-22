class_name MenuSection
extends Section


func insets() -> Vector4:
	return Vector4(340, 0, 0, 0)


func build() -> void:
	var a := app
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.025, 0.035, 0.94))
	g.set_color(1, Color(0.02, 0.025, 0.035, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 620
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var v := Kit.vbox([], 8)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	v.offset_left = 64
	v.offset_right = 64 + 270
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(v)
	var logo := RichTextLabel.new()
	logo.bbcode_enabled = true
	logo.fit_content = true
	logo.scroll_active = false
	logo.autowrap_mode = TextServer.AUTOWRAP_OFF
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_theme_font_override("normal_font", Kit.font_bold())
	logo.add_theme_font_size_override("normal_font_size", 50)
	logo.text = "arca[color=#ffb02e]DeMX[/color]"
	v.add_child(logo)
	v.add_child(Kit.label(Tr.s("Monta il palco, programma le luci, vai in scena", "Build the stage, program the lights, run the show"), Kit.MUTED, 13))
	v.add_child(Kit.gap(16))
	if a.has_autosave():
		v.add_child(_item(Tr.s("Recupera lavoro non salvato", "Recover unsaved work"), "undo", a.recover_autosave))
	var last: String = Settings.values.last_project
	if last != "" and FileAccess.file_exists(last):
		var c := _item(Tr.s("Continua: ", "Continue: ") + last.get_file().get_basename(), "play", func() -> void: a.open_path(last))
		c.clip_text = true
		c.tooltip_text = last
		v.add_child(c)
	var fresh := Kit.primary(Tr.s("Nuovo show", "New show"), a.shell.open_new_show, "plus")
	_size(fresh)
	v.add_child(fresh)
	v.add_child(_item(Tr.s("Apri…", "Open…"), "open", func() -> void: a.shell.pick_file(false, a.open_path)))
	v.add_child(_item(Tr.s("Guarda la demo", "Watch the demo"), "effects", a.open_demo))
	v.add_child(_item(Tr.s("Impostazioni", "Settings"), "gear", a.shell.open_settings))
	v.add_child(_item(Tr.s("Esci", "Quit"), "close", a.quit))
	var ver := Kit.label("v" + App.VERSION, Kit.FAINT, 11)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position += Vector2(64, -24)
	add_child(ver)
	if not Settings.values.seen_warning:
		_warning.call_deferred()


func _warning() -> void:
	Settings.put("seen_warning", true)
	Settings.save_all()
	app.shell.ask(Tr.s("Luci lampeggianti", "Flashing lights"),
		Tr.s("arcaDeMX mostra strobo e lampi veloci. Se sei sensibile alla luce puoi limitarli: la scelta resta nelle Impostazioni.",
			"arcaDeMX shows strobes and fast flashes. If you are photosensitive you can limit them; the choice stays in Settings."),
		[[Tr.s("Va bene", "OK"), Callable(), true], [Tr.s("Limita i lampeggi", "Limit flashing"), func() -> void:
			Settings.put("calm_strobe", true)
			Settings.save_all()
			app.apply_settings(), false]])


func _size(b: Button) -> void:
	b.custom_minimum_size.y = 40
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 14)


func _item(text: String, icon: String, fn: Callable) -> Button:
	var b := Kit.button(text, fn, icon)
	_size(b)
	return b
