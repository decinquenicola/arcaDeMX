class_name Booth
extends Node3D
## Postazione del light director. Non si suona niente qui: gli oggetti sono
## scorciatoie cliccabili verso le sezioni a schermo.

signal picked(zone: String)
signal hovered(zone: String)

const ZONES := {"Plan": "build", "Console": "effects", "Pads": "live", "Laptop": "timeline", "Rack": "dmx", "Case": "project"}

var current := ""
var _model: Node3D
var _platform := Node3D.new()
var _boxes := {}
var _meshes := {}
var _glow := ShaderMaterial.new()


func _ready() -> void:
	add_child(_platform)
	_model = (load("res://assets/models/booth.glb") as PackedScene).instantiate()
	add_child(_model)
	Mats.dress(_model)
	for p: Array in [["LaptopScreen", 1], ["RackScreen", 2], ["PadsKeys", 3]]:
		var n := _model.find_child(p[0], true, false)
		if n:
			Mats.dress(n, p[1])
	var sh := Shader.new()
	sh.code = "shader_type spatial;render_mode unshaded,blend_add,shadows_disabled;uniform float amount=0.0;void fragment(){float f=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),1.6);ALBEDO=vec3(1.0,0.62,0.16)*(0.16+f*0.9)*amount;}"
	_glow.shader = sh
	for z: String in ZONES:
		var node: Node3D = _model.find_child(z, true, false)
		var list: Array[MeshInstance3D] = []
		_collect(node, list)
		var box := AABB()
		for i in list.size():
			var b := _model.global_transform.affine_inverse() * list[i].global_transform * list[i].get_aabb()
			box = b if i == 0 else box.merge(b)
		_boxes[z] = box.grow(0.04)
		_meshes[z] = list


func _collect(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)


func place(v: Venue) -> void:
	position = Vector3(0, -v.deck + 0.36, v.booth_z)
	Kit.clear(_platform)
	for b: Array in [[Vector3(0, -0.18, 0.55), Vector3(6.4, 0.36, 3.2), Mats.dark()], [Vector3(0, 0.008, 0.55), Vector3(6.3, 0.016, 3.1), Mats.floor_mat("booth", Color(0.13, 0.13, 0.14), 0.7, 0.5)]]:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = b[1]
		mi.mesh = m
		mi.position = b[0]
		mi.material_override = b[2]
		_platform.add_child(mi)


func zone_at(origin: Vector3, dir: Vector3) -> String:
	var inv := _model.global_transform.affine_inverse()
	var o := inv * origin
	var d := inv.basis * dir
	var best := ""
	var near := INF
	for z: String in _boxes:
		var hit: Variant = (_boxes[z] as AABB).intersects_ray(o, d)
		if hit != null:
			var q := o.distance_to(hit)
			if q < near:
				near = q
				best = z
	return best


func label_point(zone: String) -> Vector3:
	var b: AABB = _boxes[zone]
	return _model.global_transform * Vector3(b.get_center().x, b.end.y + 0.10, b.get_center().z)


func set_hover(zone: String) -> void:
	if zone == current:
		return
	for m: MeshInstance3D in _meshes.get(current, []):
		m.material_overlay = null
	current = zone
	for m: MeshInstance3D in _meshes.get(current, []):
		m.material_overlay = _glow
	hovered.emit(zone)


func _process(_dt: float) -> void:
	if current != "":
		_glow.set_shader_parameter("amount", 0.55 + 0.20 * sin(Time.get_ticks_msec() * 0.006))
