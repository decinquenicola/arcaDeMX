class_name FixtureRig
extends Node3D
## Legge i canali DMX, muove le teste con i limiti dei motori e disegna corpi,
## fasci, bagliori, laser e luce sulle superfici.

const STRIDE := 20
const LASER_RAYS := 16


class Unit:
	var id := 0
	var type := ""
	var info: Dictionary
	var node: Node3D
	var yoke: Node3D
	var head: Node3D
	var lenses: Array[MeshInstance3D] = []
	var lens_offset := PackedVector3Array()
	var light: SpotLight3D
	var mount := Transform3D.IDENTITY
	var head_pivot := Vector3.ZERO
	var universe := 0
	var address := 0
	var mover := false
	var speed := 1.0
	var fresh := true
	# Stato fisico (gradi, gradi/s).
	var pan := 0.0
	var pan_v := 0.0
	var pan_goal := 0.0
	var tilt := 0.0
	var tilt_v := 0.0
	var tilt_goal := 0.0
	var zoom := 0.35
	var level := 0.0
	var phase := 0.0
	var gobo_angle := 0.0
	var shown_pan := INF
	var shown_tilt := INF
	var lit := false


var venue: Venue
var units: Array[Unit] = []
var by_id := {}
var time := 0.0
var haze := 0.6
var shadow_budget := 12
var active_beams := 0
var beam_gain := 9.0
var frozen := false

var _scenes := {}
var _structs := {}
var _struct_root := Node3D.new()
var _unit_root := Node3D.new()
var _beam_mm := MultiMesh.new()
var _beam_node := MultiMeshInstance3D.new()
var _mirror_node := MultiMeshInstance3D.new()
var _flare_mm := MultiMesh.new()
var _flare_node := MultiMeshInstance3D.new()
var _laser_mm := MultiMesh.new()
var _laser_node := MultiMeshInstance3D.new()
var _beam_mat := ShaderMaterial.new()
var _mirror_mat := ShaderMaterial.new()
var _flare_mat := ShaderMaterial.new()
var _laser_mat := ShaderMaterial.new()
var _beam_buf := PackedFloat32Array()
var _flare_buf := PackedFloat32Array()
var _laser_buf := PackedFloat32Array()
var _nb := 0
var _nf := 0
var _nl := 0


func _ready() -> void:
	add_child(_struct_root)
	add_child(_unit_root)
	for t in Fixtures.ORDER:
		_scenes[t] = load("res://assets/models/%s.glb" % t)
	var shader: Shader = load("res://src/shaders/beam.gdshader")
	_beam_mat.shader = shader
	var ms := Shader.new()
	ms.code = shader.code.replace("cull_front", "cull_back")
	_mirror_mat.shader = ms
	_mirror_mat.set_shader_parameter("mirrored", true)
	_flare_mat.shader = load("res://src/shaders/flare.gdshader")
	_laser_mat.shader = load("res://src/shaders/laser.gdshader")
	for m: ShaderMaterial in [_beam_mat, _mirror_mat]:
		m.set_shader_parameter("gobos", Mats.gobo_array())
		m.set_shader_parameter("haze_noise", Mats.haze_tex())
	_laser_mat.set_shader_parameter("haze_noise", Mats.haze_tex())
	_setup_mm(_beam_mm, _beam_node, _cone_mesh(), _beam_mat)
	_mirror_node.multimesh = _beam_mm
	_mirror_node.material_override = _mirror_mat
	_mirror_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mirror_node)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_setup_mm(_flare_mm, _flare_node, quad, _flare_mat)
	_setup_mm(_laser_mm, _laser_node, _ribbon_mesh(), _laser_mat)
	_mirror_mat.render_priority = 0
	_beam_mat.render_priority = 1
	_laser_mat.render_priority = 2
	_flare_mat.render_priority = 3


func _setup_mm(mm: MultiMesh, node: MultiMeshInstance3D, mesh: Mesh, mat: Material) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.custom_aabb = AABB(Vector3(-200, -100, -200), Vector3(400, 300, 400))
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static func _cone_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var n := 16
	for i in n:
		var a := TAU * i / n
		v.append(Vector3(cos(a), 0, sin(a)))
		v.append(Vector3(cos(a), 1, sin(a)))
	v.append(Vector3(0, 0, 0))
	v.append(Vector3(0, 1, 0))
	for i in n:
		var p := i * 2
		var q := ((i + 1) % n) * 2
		ix.append_array([p, q, p + 1, q, q + 1, p + 1])
		ix.append_array([n * 2, q, p, n * 2 + 1, p + 1, q + 1])
	return _mesh(v, ix)


static func _ribbon_mesh() -> ArrayMesh:
	return _mesh(PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]), PackedInt32Array([0, 1, 2, 0, 2, 3]))


static func _mesh(v: PackedVector3Array, ix: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# ------------------------------------------------------------------ qualita'
func apply_quality(q: Dictionary) -> void:
	for m: ShaderMaterial in [_beam_mat, _mirror_mat]:
		m.set_shader_parameter("steps_open", int(q.beam_steps))
		m.set_shader_parameter("steps_gobo", int(q.gobo_steps))
		m.set_shader_parameter("use_noise", bool(q.haze_noise))
	_mirror_mat.set_shader_parameter("steps_open", maxi(int(q.beam_steps) / 2, 3))
	_mirror_mat.set_shader_parameter("steps_gobo", maxi(int(q.gobo_steps) / 2, 5))
	_mirror_node.visible = bool(q.reflections)
	shadow_budget = int(q.shadows)
	_assign_shadows()


func set_haze(v: float) -> void:
	haze = v
	for m: ShaderMaterial in [_beam_mat, _mirror_mat, _flare_mat, _laser_mat]:
		m.set_shader_parameter("haze", v)


func set_stage(v: Venue) -> void:
	venue = v
	_mirror_mat.set_shader_parameter("mirror_y", 0.0)
	_mirror_mat.set_shader_parameter("mirror_rect", Vector4(-v.width / 2, -v.depth / 2, v.width / 2, v.depth / 2))


# --------------------------------------------------------------- sincronia dati
func sync(data: Dictionary) -> void:
	_sync_structures(data)
	var structures := {}
	for s: Dictionary in data.structures:
		structures[int(s.id)] = s
	var keep := {}
	units.clear()
	for f: Dictionary in data.fixtures:
		var id := int(f.id)
		var u: Unit = by_id.get(id)
		if u != null and u.type != f.type:
			_drop(u)
			u = null
		if u == null:
			u = _spawn(f)
			by_id[id] = u
		u.mount = Geo.mount_transform(f, structures)
		u.node.transform = u.mount
		u.universe = int(f.universe)
		u.address = int(f.address)
		u.speed = float(f.speed)
		u.pan_goal = float(f.pan)
		u.tilt_goal = float(f.tilt)
		u.shown_pan = INF
		keep[id] = true
		units.append(u)
	for id: int in by_id.keys():
		if not keep.has(id):
			_drop(by_id[id])
			by_id.erase(id)
	_resize_buffers()
	_assign_shadows()


func _sync_structures(data: Dictionary) -> void:
	var keep := {}
	for s: Dictionary in data.structures:
		var id := int(s.id)
		var sig := str([s.kind, s.length, s.height, s.points, s.closed])
		var e: Dictionary = _structs.get(id, {})
		if e.is_empty():
			var mi := MeshInstance3D.new()
			_struct_root.add_child(mi)
			e = {"node": mi, "sig": ""}
			_structs[id] = e
		if e.sig != sig:
			e.sig = sig
			e.node.mesh = TrussMesh.build(s)
		e.node.transform = Geo.structure_transform(s)
		keep[id] = true
	for id: int in _structs.keys():
		if not keep.has(id):
			_structs[id].node.queue_free()
			_structs.erase(id)


func structure_node(id: int) -> MeshInstance3D:
	return _structs[id].node if _structs.has(id) else null


func _spawn(f: Dictionary) -> Unit:
	var u := Unit.new()
	u.id = int(f.id)
	u.type = f.type
	u.info = Fixtures.TYPES[f.type]
	u.mover = u.info.mover
	u.node = (_scenes[f.type] as PackedScene).instantiate()
	_unit_root.add_child(u.node)
	Mats.dress(u.node)
	u.yoke = u.node.find_child("Yoke", true, false)
	u.head = u.node.find_child("Head", true, false)
	for l in u.head.find_children("Lens*", "MeshInstance3D", true, false):
		u.lenses.append(l)
		u.lens_offset.append((l as Node3D).position)
	u.head_pivot = u.head.position + (u.yoke.position if u.yoke else Vector3.ZERO)
	if u.info.light > 0.0:
		var li := SpotLight3D.new()
		li.visible = false
		li.shadow_enabled = false
		li.spot_attenuation = 2.0
		li.spot_range = 45.0
		li.light_specular = 0.6
		li.spot_angle_attenuation = lerpf(9.0, 0.9, u.info.edge)
		_unit_root.add_child(li)
		u.light = li
	return u


func _drop(u: Unit) -> void:
	u.node.queue_free()
	if u.light:
		u.light.queue_free()


func _resize_buffers() -> void:
	var beams := 0
	var flares := 0
	var rays := 0
	for u in units:
		beams += u.lenses.size() if u.type == "bar" else 1
		flares += u.lenses.size() + 1
		if u.type == "laser":
			rays += LASER_RAYS
			flares += LASER_RAYS
	for e: Array in [[_beam_mm, beams], [_flare_mm, flares], [_laser_mm, rays]]:
		var mm: MultiMesh = e[0]
		var need := maxi(e[1], 1)
		if mm.instance_count != need:
			mm.instance_count = need
		mm.visible_instance_count = 0
	_beam_buf.resize(_beam_mm.instance_count * STRIDE)
	_flare_buf.resize(_flare_mm.instance_count * STRIDE)
	_laser_buf.resize(_laser_mm.instance_count * STRIDE)


## Le ombre costano: vanno alle luci che si notano di piu'.
func _assign_shadows() -> void:
	var left := shadow_budget
	for t: String in ["profile", "spot", "wash", "blinder", "par"]:
		for u in units:
			if u.type == t and u.light:
				u.light.shadow_enabled = left > 0
				u.light.shadow_bias = 0.05
				left -= 1


## Porta subito le teste a destinazione: solo per un progetto appena aperto.
func settle() -> void:
	for u in units:
		u.fresh = true


# ------------------------------------------------------------------ fotogramma
func update(dt: float, bus: DmxBus) -> void:
	time += dt
	var drift := Vector3(time * 0.010, time * -0.006, time * 0.013)
	for m: ShaderMaterial in [_beam_mat, _mirror_mat, _laser_mat]:
		m.set_shader_parameter("haze_offset", drift)
	_nb = 0
	_nf = 0
	_nl = 0
	for u in units:
		_update_unit(u, dt, bus)
	active_beams = _nb
	_beam_mm.visible_instance_count = _nb
	_flare_mm.visible_instance_count = _nf
	_laser_mm.visible_instance_count = _nl
	if _nb > 0:
		_beam_mm.buffer = _beam_buf
	if _nf > 0:
		_flare_mm.buffer = _flare_buf
	if _nl > 0:
		_laser_mm.buffer = _laser_buf


func _update_unit(u: Unit, dt: float, bus: DmxBus) -> void:
	var info := u.info
	var buf: PackedByteArray
	var a := u.address - 1
	var valid: bool = u.universe >= 1 and u.universe <= bus.universes.size() and a >= 0 and a + info.channels.size() <= DmxBus.CHANNELS
	var level := 0.0
	var hz := 0.0
	var r := 1.0
	var g := 1.0
	var b := 1.0
	var zoom := 0.0
	var gobo := 0
	var rot := 0.0
	if valid:
		buf = bus.universes[u.universe - 1]
		match u.type:
			"beam", "spot", "wash":
				u.pan_goal = ((buf[a] << 8) | buf[a + 1]) / 65535.0 * 540.0 - 270.0
				u.tilt_goal = ((buf[a + 2] << 8) | buf[a + 3]) / 65535.0 * 270.0 - 135.0
				level = buf[a + 4] / 255.0
				hz = buf[a + 5] / 255.0 * Fixtures.STROBE_MAX_HZ
				r = buf[a + 6] / 255.0
				g = buf[a + 7] / 255.0
				b = buf[a + 8] / 255.0
				zoom = buf[a + 9] / 255.0
				if u.type != "wash":
					gobo = buf[a + 10] >> 5
					rot = (buf[a + 11] - 128) / 127.0 * Fixtures.GOBO_ROT_MAX
			"bar":
				level = buf[a] / 255.0
				hz = buf[a + 1] / 255.0 * Fixtures.STROBE_MAX_HZ
			"blinder":
				level = buf[a] / 255.0
				hz = buf[a + 1] / 255.0 * Fixtures.STROBE_MAX_HZ
				var tint: Color = info.tint
				r = tint.r
				g = tint.g
				b = tint.b
			_:
				level = buf[a] / 255.0
				hz = buf[a + 1] / 255.0 * Fixtures.STROBE_MAX_HZ
				r = buf[a + 2] / 255.0
				g = buf[a + 3] / 255.0
				b = buf[a + 4] / 255.0
				if u.type == "profile":
					zoom = buf[a + 5] / 255.0
					gobo = buf[a + 6] >> 5
				elif u.type == "laser":
					zoom = buf[a + 5] / 255.0
					gobo = buf[a + 6] >> 5
					rot = (buf[a + 7] - 128) / 127.0 * Fixtures.GOBO_ROT_MAX
	# Movimento: motori con accelerazione e frenata, mai salti.
	if u.fresh or not u.mover:
		u.pan = u.pan_goal
		u.tilt = u.tilt_goal
		u.pan_v = 0.0
		u.tilt_v = 0.0
		u.zoom = zoom
		u.fresh = false
	elif dt > 0.0:
		if u.pan != u.pan_goal or u.pan_v != 0.0:
			var s := Motor.step(u.pan, u.pan_v, u.pan_goal, 0.0, info.pan_speed * u.speed, info.pan_acc * u.speed, dt)
			u.pan = s.x
			u.pan_v = s.y
			if absf(u.pan - u.pan_goal) < 0.004 and absf(u.pan_v) < 0.05:
				u.pan = u.pan_goal
				u.pan_v = 0.0
		if u.tilt != u.tilt_goal or u.tilt_v != 0.0:
			var s := Motor.step(u.tilt, u.tilt_v, u.tilt_goal, 0.0, info.tilt_speed * u.speed, info.tilt_acc * u.speed, dt)
			u.tilt = s.x
			u.tilt_v = s.y
			if absf(u.tilt - u.tilt_goal) < 0.004 and absf(u.tilt_v) < 0.05:
				u.tilt = u.tilt_goal
				u.tilt_v = 0.0
	if info.has("zoom_time"):
		u.zoom = move_toward(u.zoom, zoom, dt / info.zoom_time)
	if u.pan != u.shown_pan or u.tilt != u.shown_tilt:
		u.shown_pan = u.pan
		u.shown_tilt = u.tilt
		if u.yoke:
			u.yoke.rotation.y = deg_to_rad(u.pan)
			u.head.rotation.x = deg_to_rad(u.tilt)
		else:
			u.node.transform = u.mount * Transform3D(Basis(Vector3.UP, deg_to_rad(u.pan)), Vector3.ZERO)
			u.head.rotation.x = deg_to_rad(u.tilt)
	u.gobo_angle = fposmod(u.gobo_angle + rot * TAU * dt, TAU)

	if info.lag > 0.0:
		u.level = lerpf(u.level, level, 1.0 - exp(-dt / info.lag))
		if absf(u.level - level) < 0.002:
			u.level = level
	else:
		u.level = level
	var out := u.level
	if hz > 0.05:
		u.phase = fposmod(u.phase + hz * dt, 1.0)
		if u.phase > 0.38:
			out = 0.0
	else:
		u.phase = 0.0

	if u.type == "bar":
		_emit_bar(u, buf, a, out if valid else 0.0)
		return
	var on := out > 0.002 and r + g + b > 0.004
	if not on:
		if u.lit:
			u.lit = false
			for l in u.lenses:
				l.set_instance_shader_parameter("glow", Color(0, 0, 0, 0))
			if u.light:
				u.light.visible = false
		return
	u.lit = true
	# Il dimmer percepito e' quadratico, come sulle luci vere.
	var power := out * out * 0.75 + out * 0.25
	var glow := Color(r, g, b, 6.0 * power)
	for l in u.lenses:
		l.set_instance_shader_parameter("glow", glow)
	var rot_b := Basis(Vector3.UP, deg_to_rad(u.pan)) * Basis(Vector3.RIGHT, deg_to_rad(u.tilt))
	var basis := u.mount.basis * rot_b
	var lens_y := u.lens_offset[0].y
	var origin := u.mount * (u.head_pivot + rot_b * Vector3(0, lens_y, 0))
	var dir := basis.y
	var angle := lerpf(info.angle_min, info.angle_max, u.zoom)
	var tang := tan(deg_to_rad(angle * 0.5))
	var white := maxf(r, maxf(g, b))
	if u.type == "laser":
		_emit_laser(u, basis, origin, r, g, b, power, gobo, angle)
		return
	if info.flux > 0.0:
		var f: float = info.flux * power * beam_gain
		_push(_beam_buf, _nb, _sized(basis, origin, tang, 42.0), origin, r * f, g * f, b * f, tang, info.lens_r, gobo if info.gobos else 0, u.gobo_angle, info.edge)
		_nb += 1
	var fl: float = info.flare * power * 1.5
	var cone := cos(deg_to_rad(maxf(angle * 0.5, 3.0)))
	if u.lenses.size() > 1 and u.type == "blinder":
		for off in u.lens_offset:
			var p := u.mount * (u.head_pivot + rot_b * off)
			_push(_flare_buf, _nf, Basis.IDENTITY, p, r * fl, g * fl, b * fl, 0.09, dir.x, dir.y, dir.z, cone)
			_nf += 1
	else:
		_push(_flare_buf, _nf, Basis.IDENTITY, origin + dir * 0.02, r * fl, g * fl, b * fl, info.lens_r, dir.x, dir.y, dir.z, cone)
		_nf += 1
	if u.light:
		var li := u.light
		li.visible = true
		li.global_transform = Transform3D(Basis(basis.x, basis.z, -basis.y), origin)
		li.spot_angle = clampf(angle * 0.5, 0.6, 85.0)
		li.light_color = Color(r / white, g / white, b / white)
		# Con un gobo il disegno sulle superfici arriva dallo shader del fascio.
		var share := 0.12 if gobo > 0 and info.gobos else 1.0
		li.light_energy = info.light * power * white * share * 3.2 / (tang * tang + 0.012)


func _emit_bar(u: Unit, buf: PackedByteArray, a: int, out: float) -> void:
	var rot_b := Basis(Vector3.UP, deg_to_rad(u.pan)) * Basis(Vector3.RIGHT, deg_to_rad(u.tilt))
	var basis := u.mount.basis * rot_b
	var dir := basis.y
	var tang := tan(deg_to_rad(u.info.angle_min * 0.5))
	var cone := cos(deg_to_rad(14.0))
	var sr := 0.0
	var sg := 0.0
	var sb := 0.0
	var any := false
	var sized := _sized(basis, u.mount * u.head_pivot, tang, 16.0)
	for k in u.lenses.size():
		var r := 0.0
		var g := 0.0
		var b := 0.0
		if out > 0.002:
			r = buf[a + 2 + k * 3] / 255.0
			g = buf[a + 3 + k * 3] / 255.0
			b = buf[a + 4 + k * 3] / 255.0
		var m := maxf(r, maxf(g, b))
		if m * out <= 0.004:
			if u.lit:
				u.lenses[k].set_instance_shader_parameter("glow", Color(0, 0, 0, 0))
			continue
		any = true
		var p := out * (m * 0.75 + 0.25)
		u.lenses[k].set_instance_shader_parameter("glow", Color(r, g, b, 6.0 * p))
		var org := u.mount * (u.head_pivot + rot_b * u.lens_offset[k])
		var f: float = u.info.flux * p * beam_gain
		_push(_beam_buf, _nb, sized, org, r * f, g * f, b * f, tang, u.info.lens_r, 0.0, 0.0, 1.0)
		_nb += 1
		var fl: float = u.info.flare * p * 1.2
		_push(_flare_buf, _nf, Basis.IDENTITY, org + dir * 0.01, r * fl, g * fl, b * fl, 0.05, dir.x, dir.y, dir.z, cone)
		_nf += 1
		sr += r * p / 8.0
		sg += g * p / 8.0
		sb += b * p / 8.0
	u.lit = any
	if u.light:
		u.light.visible = any
		if any:
			var white := maxf(sr, maxf(sg, sb))
			u.light.global_transform = Transform3D(Basis(basis.x, basis.z, -basis.y), u.mount * u.head_pivot)
			u.light.spot_angle = 24.0
			u.light.light_color = Color(sr / white, sg / white, sb / white)
			u.light.light_energy = u.info.light * white * 3.2 / 0.2


func _emit_laser(u: Unit, basis: Basis, origin: Vector3, r: float, g: float, b: float, power: float, pattern: int, angle: float) -> void:
	var half := deg_to_rad(angle * 0.5)
	var ca := cos(u.gobo_angle)
	var sa := sin(u.gobo_angle)
	for k in LASER_RAYS:
		var q := k / float(LASER_RAYS - 1) * 2.0 - 1.0
		var x := 0.0
		var y := 0.0
		match pattern:
			0:
				x = q
			1:
				x = cos(TAU * k / LASER_RAYS)
				y = sin(TAU * k / LASER_RAYS)
			2:
				x = (k % 4) / 1.5 - 1.0
				y = (k / 4) / 1.5 - 1.0
			3:
				x = q
				y = 0.45 * sin(q * PI * 2.0 + time * 3.0)
			_:
				x = q if k % 2 == 0 else 0.0
				y = 0.0 if k % 2 == 0 else q
		var rx := (x * ca - y * sa) * half
		var ry := (x * sa + y * ca) * half
		var d := (basis * Vector3(tan(rx), 1.0, tan(ry))).normalized()
		var len := venue.ray_length(origin, d) if venue else 60.0
		var i := _nl * STRIDE
		_laser_buf[i + 1] = d.x
		_laser_buf[i + 5] = d.y
		_laser_buf[i + 9] = d.z
		_laser_buf[i + 3] = origin.x
		_laser_buf[i + 7] = origin.y
		_laser_buf[i + 11] = origin.z
		_laser_buf[i + 12] = r * power * 2.2
		_laser_buf[i + 13] = g * power * 2.2
		_laser_buf[i + 14] = b * power * 2.2
		_laser_buf[i + 15] = 1.0
		_laser_buf[i + 16] = len
		_nl += 1
		if len < 80.0:
			_push(_flare_buf, _nf, Basis.IDENTITY, origin + d * (len - 0.03), r * power, g * power, b * power, 0.018, 0.0, 1.0, 0.0, -1.2)
			_nf += 1


## Porta e lunghezza del cono viaggiano nella scala della base: il cono finisce
## poco oltre la superficie piu' lontana che puo' toccare.
func _sized(basis: Basis, o: Vector3, tang: float, reach: float) -> Basis:
	var len := reach
	if venue:
		var k := tang * 1.1
		len = 0.0
		for d: Vector3 in [basis.y, basis.y + basis.x * k, basis.y - basis.x * k, basis.y + basis.z * k, basis.y - basis.z * k]:
			# ray_length vuole una direzione unitaria: la componente assiale e' 1/|d|.
			var m := d.length()
			len = maxf(len, venue.ray_length(o, d / m) / m)
		len = minf(len + 0.6 + len * k * 0.5, reach)
	return Basis(basis.x * reach, basis.y * len, basis.z)


func _push(buf: PackedFloat32Array, n: int, bs: Basis, o: Vector3, r: float, g: float, b: float, w: float, c0: float, c1: float, c2: float, c3: float) -> void:
	var i := n * STRIDE
	var x := bs.x
	var y := bs.y
	var z := bs.z
	buf[i] = x.x
	buf[i + 1] = y.x
	buf[i + 2] = z.x
	buf[i + 3] = o.x
	buf[i + 4] = x.y
	buf[i + 5] = y.y
	buf[i + 6] = z.y
	buf[i + 7] = o.y
	buf[i + 8] = x.z
	buf[i + 9] = y.z
	buf[i + 10] = z.z
	buf[i + 11] = o.z
	buf[i + 12] = r
	buf[i + 13] = g
	buf[i + 14] = b
	buf[i + 15] = w
	buf[i + 16] = c0
	buf[i + 17] = c1
	buf[i + 18] = c2
	buf[i + 19] = c3
