class_name BoothSection
extends Section
## Vista dalla regia: gli oggetti sul tavolo portano alle altre sezioni.

var _labels := {}
var _press := Vector2.ZERO


func build() -> void:
	for z: String in Booth.ZONES:
		var b := Kit.button(_text(z), func() -> void: _open(z), _icon(z))
		b.add_theme_font_size_override("font_size", 12)
		for s: Array in [["normal", Color("12151bd8")], ["hover", Kit.ACCENT_DARK], ["pressed", Kit.ACCENT_DARK]]:
			var st := Kit.box(s[1], 6, 6, Kit.ACCENT if s[0] != "normal" else Kit.LINE, 1)
			st.content_margin_left = 10
			st.content_margin_right = 10
			b.add_theme_stylebox_override(s[0], st)
		b.mouse_entered.connect(func() -> void: app.booth.set_hover(z))
		b.mouse_exited.connect(func() -> void: app.booth.set_hover(""))
		add_child(b)
		_labels[z] = b


func leave() -> void:
	app.booth.set_hover("")
	mouse_default_cursor_shape = Control.CURSOR_ARROW


static func _text(z: String) -> String:
	match z:
		"Plan": return Tr.s("Costruisci il palco", "Build the stage")
		"Console": return Tr.s("Programma gli effetti", "Program effects")
		"Pads": return "Live"
		"Laptop": return Tr.s("Brano e timeline", "Song & timeline")
		"Rack": return Tr.s("Universi DMX", "DMX universes")
	return Tr.s("Progetto", "Project")


static func _icon(z: String) -> String:
	return {"Plan": "build", "Console": "effects", "Pads": "live", "Laptop": "timeline", "Rack": "dmx", "Case": "case"}[z]


func _open(z: String) -> void:
	var dest: String = Booth.ZONES[z]
	if dest == "project":
		app.shell.open_menu()
	else:
		app.go(dest)


func _process(_dt: float) -> void:
	var used: Array[Rect2] = []
	for z: String in _labels:
		var b: Button = _labels[z]
		var p := app.booth.label_point(z)
		var on := not app.cam.is_position_behind(p)
		b.visible = on
		if not on:
			continue
		var s := app.cam.unproject_position(p) - global_position
		var want := Rect2(s - Vector2(b.size.x * 0.5, b.size.y), b.size)
		want.position = want.position.clamp(Vector2(8, 8), size - b.size - Vector2(8, 8))
		# Le etichette vicine si impilano invece di coprirsi.
		for k in 6:
			var clash := false
			for r in used:
				if r.grow(3).intersects(want):
					want.position.y = r.position.y - want.size.y - 4
					clash = true
			if not clash:
				break
		used.append(want)
		b.position = want.position.round()


func handle(e: InputEvent) -> bool:
	if e is InputEventMouseMotion:
		var z := _zone(e.position)
		app.booth.set_hover(z)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if z != "" else Input.CURSOR_ARROW)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = e.position
		elif e.position.distance_to(_press) < 8.0:
			var z := _zone(e.position)
			if z != "":
				Input.set_default_cursor_shape(Input.CURSOR_ARROW)
				_open(z)
				return true
	return false


func _zone(p: Vector2) -> String:
	var r := app.cam.ray(p)
	return app.booth.zone_at(r[0], r[1])
