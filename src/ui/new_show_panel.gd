class_name NewShowPanel
extends VBoxContainer

var stage := {"width": 16.0, "depth": 10.0, "height": 1.2, "clear": 9.0, "closed": true}
var kind := "base"


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(Kit.hbox([Kit.label(Tr.s("Nuovo show", "New show"), Kit.TEXT, 18, true), Kit.gap(), Kit.icon_button("close", App.i.shell.close_modal)]))
	add_child(Kit.section(Tr.s("Punto di partenza", "Starting point")))
	add_child(Kit.segments([
		["empty", Tr.s("Palco vuoto", "Empty stage")],
		["base", Tr.s("Base, 20 luci", "Basic, 20 lights")],
		["full", Tr.s("Completo, 40 luci", "Full, 40 lights")]], kind, func(k: String) -> void: kind = k))
	add_child(Kit.section(Tr.s("Palco", "Stage")))
	add_child(Kit.row(Tr.s("Luogo", "Venue"), Kit.segments([[true, Tr.s("Al chiuso", "Indoor")], [false, Tr.s("All'aperto", "Outdoor")]], true, func(c: bool) -> void: stage.closed = c)))
	for f: Array in [["width", Tr.s("Larghezza", "Width"), 6.0, 40.0], ["depth", Tr.s("Profondità", "Depth"), 4.0, 25.0], ["clear", Tr.s("Altezza libera", "Headroom"), 5.0, 20.0]]:
		add_child(NumField.make(f[1], stage[f[0]], f[2], f[3], 0.5, func(v: float) -> void: stage[f[0]] = v, {"suffix": " m"}))
	add_child(Kit.gap(6))
	add_child(Kit.hbox([Kit.gap(), Kit.button(Tr.s("Annulla", "Cancel"), App.i.shell.close_modal), Kit.primary(Tr.s("Crea show", "Create show"), func() -> void:
		App.i.shell.close_modal()
		App.i.new_show(Demo.template(kind, stage)))], 8))
