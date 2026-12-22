class_name Section
extends Control
## Base delle sezioni a schermo.

var app: App:
	get:
		return App.i


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func build() -> void:
	pass


func leave() -> void:
	pass


## Spazio occupato dai pannelli: sinistra, alto, destra, basso.
func insets() -> Vector4:
	return Vector4(0, Shell.TOP, 0, Shell.BOTTOM)


func on_doc(_what: Dictionary) -> void:
	pass


func on_transport() -> void:
	pass


func handle(_e: InputEvent) -> bool:
	return false


## Pannello ancorato a un lato dell'area di lavoro.
func dock(side: String, size: float, top := 0.0, bottom := 0.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL, 0, 10))
	add_child(p)
	match side:
		"left":
			p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			p.offset_right = size
		"right":
			p.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			p.offset_left = -size
		"bottom":
			p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			p.offset_top = -size
	p.offset_top += top
	if side != "bottom":
		p.offset_bottom -= bottom
	return p
