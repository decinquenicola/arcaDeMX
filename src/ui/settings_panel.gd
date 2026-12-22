class_name SettingsPanel
extends VBoxContainer

var _body := VBoxContainer.new()


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var h := Kit.hbox([Kit.label(Tr.s("Impostazioni", "Settings"), Kit.TEXT, 18, true), Kit.gap(), Kit.icon_button("close", App.i.shell.close_modal)])
	add_child(h)
	_body.add_theme_constant_override("separation", 7)
	add_child(_body)
	_fill()


func _put(k: String, v: Variant) -> void:
	Settings.put(k, v)
	App.i.apply_settings()
	Settings.save_all()


func _fill() -> void:
	Kit.clear(_body)
	var v := Settings.values
	var redo := func(k: String, val: Variant) -> void:
		_put(k, val)
		_fill.call_deferred()
	_body.add_child(Kit.section(Tr.s("Grafica", "Graphics")))
	var items := [["low", Tr.s("Basso", "Low")], ["medium", Tr.s("Medio", "Medium")], ["high", Tr.s("Alto", "High")], ["ultra", "Ultra"]]
	_body.add_child(Kit.row(Tr.s("Qualità", "Quality") + (Tr.s(" (su misura)", " (custom)") if v.preset == "custom" else ""), Kit.segments(items, v.preset, func(p: String) -> void:
		Settings.use_preset(p)
		App.i.apply_settings()
		Settings.save_all()
		_fill.call_deferred())))
	var two := GridContainer.new()
	two.columns = 2
	two.add_theme_constant_override("h_separation", 26)
	two.add_theme_constant_override("v_separation", 8)
	_body.add_child(two)
	var add := func(c: Control) -> void:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size.x = 270
		two.add_child(c)
	add.call(NumField.make(Tr.s("Risoluzione 3D", "3D resolution"), v.scale, 0.5, 1.0, 0.01, func(x: float) -> void: _put("scale", x), {"scale": 100.0, "suffix": "%"}))
	add.call(NumField.make(Tr.s("Luci con ombra", "Shadowed lights"), v.shadows, 0, 24, 1, func(x: float) -> void: _put("shadows", int(x))))
	add.call(NumField.make(Tr.s("Qualità fasci", "Beam quality"), v.beam_steps, 3, 20, 1, func(x: float) -> void: _put("beam_steps", int(x))))
	add.call(NumField.make(Tr.s("Qualità gobo", "Gobo quality"), v.gobo_steps, 6, 32, 1, func(x: float) -> void: _put("gobo_steps", int(x))))
	add.call(Kit.row(Tr.s("Bordi", "Edges"), Kit.option([["0", Tr.s("Nessuna correzione", "No smoothing")], ["s", "SMAA"], ["1", "MSAA 2x"], ["2", "MSAA 4x"]],
		"s" if v.smaa else str(v.msaa), func(x: String) -> void:
			Settings.put("smaa", x == "s")
			redo.call("msaa", 0 if x == "s" else int(x)))))
	add.call(Kit.row(Tr.s("Limite FPS", "FPS limit"), Kit.option([[0, Tr.s("Nessuno", "None")], [60, "60"], [90, "90"], [120, "120"], [144, "144"]], int(v.fps_limit), func(x: int) -> void: _put("fps_limit", x))))
	add.call(Kit.check(Tr.s("Fumo irregolare", "Uneven haze"), v.haze_noise, func(x: bool) -> void: redo.call("haze_noise", x)))
	add.call(Kit.check(Tr.s("Riflessi dei fasci sul palco", "Beam reflections on stage"), v.reflections, func(x: bool) -> void: redo.call("reflections", x)))
	add.call(Kit.check(Tr.s("Alone luminoso", "Glow"), v.glow, func(x: bool) -> void: redo.call("glow", x)))
	add.call(Kit.check(Tr.s("Sincronia verticale (V-Sync)", "V-Sync"), v.vsync, func(x: bool) -> void: _put("vsync", x)))
	add.call(Kit.check(Tr.s("Schermo intero (F11)", "Fullscreen (F11)"), v.fullscreen, func(x: bool) -> void: _put("fullscreen", x)))
	add.call(Kit.check(Tr.s("Risoluzione adattiva", "Adaptive resolution"), v.adaptive, func(x: bool) -> void: _put("adaptive", x),
		Tr.s("Se la scheda video va in affanno abbassa per un attimo la risoluzione 3D, invece di scattare", "When the graphics card struggles, briefly lowers the 3D resolution instead of stuttering")))
	add.call(Kit.check(Tr.s("Contatore FPS", "FPS counter"), v.show_fps, func(x: bool) -> void: _put("show_fps", x)))
	_body.add_child(Kit.section(Tr.s("Interfaccia e audio", "Interface and audio")))
	_body.add_child(Kit.row(Tr.s("Lingua", "Language"), Kit.segments([[false, "Italiano"], [true, "English"]], v.english, func(x: bool) -> void:
		App.i.set_language(x)
		Settings.save_all()
		App.i.shell.open_settings.call_deferred())))
	_body.add_child(Kit.row(Tr.s("Dimensione testi", "Text size"), Kit.segments([[0.85, Tr.s("Piccola", "Small")], [1.0, Tr.s("Normale", "Normal")], [1.15, Tr.s("Grande", "Large")], [1.3, Tr.s("Molto grande", "Extra large")]], float(v.ui_scale), func(x: float) -> void: _put("ui_scale", x))))
	_body.add_child(NumField.make(Tr.s("Volume", "Volume"), v.volume, 0.0, 1.0, 0.01, func(x: float) -> void: _put("volume", x), {"scale": 100.0, "suffix": "%"}))
	_body.add_child(Kit.check(Tr.s("Limita i lampeggi a 3 al secondo", "Limit flashing to 3 per second"), v.calm_strobe, func(x: bool) -> void: _put("calm_strobe", x),
		Tr.s("Consigliato a chi è sensibile alla luce", "Recommended for photosensitive people")))
