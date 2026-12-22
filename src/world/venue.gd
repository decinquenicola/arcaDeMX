class_name Venue
extends Node3D
## Palco, sala (o piazza all'aperto), ambiente e luci di servizio.
## L'origine e' al centro del palco, a livello del piano di calpestio.

const SIDE_GAP := 7.0
const BACK_GAP := 2.0

var env := Environment.new()
var world_env := WorldEnvironment.new()
var work_light := DirectionalLight3D.new()
var fill_light := DirectionalLight3D.new()
var booth_light := OmniLight3D.new()

var width := 16.0
var depth := 10.0
var deck := 1.2
var clear := 9.0
var closed := true
var booth_z := 22.0
## Limiti interni della sala: usati da laser e camera.
var bounds := AABB()

var _holder := Node3D.new()
var _work := 0.0
var _work_target := 0.0


func _ready() -> void:
	add_child(_holder)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.002, 0.002, 0.004)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.95)
	env.ambient_light_energy = 0.03
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
	for i in 7:
		env.set_glow_level(i, [0.0, 0.6, 0.8, 0.8, 0.6, 0.35, 0.0][i])
	world_env.environment = env
	add_child(world_env)
	work_light.rotation_degrees = Vector3(-58, 28, 0)
	work_light.light_color = Color(1.0, 0.96, 0.90)
	fill_light.rotation_degrees = Vector3(-30, -150, 0)
	fill_light.light_color = Color(0.75, 0.85, 1.0)
	# Niente riflessi speculari: con la luce di servizio serve solo vederci.
	work_light.light_specular = 0.05
	fill_light.light_specular = 0.05
	add_child(work_light)
	add_child(fill_light)
	booth_light.light_color = Color(0.55, 0.75, 1.0)
	booth_light.omni_range = 4.0
	booth_light.light_energy = 1.6
	add_child(booth_light)
	_apply_work()


func set_work_light(on: bool, instant := false) -> void:
	_work_target = 1.0 if on else 0.0
	if instant:
		_work = _work_target
		_apply_work()


func _process(dt: float) -> void:
	if _work != _work_target:
		_work = move_toward(_work, _work_target, dt * 2.5)
		_apply_work()


func _apply_work() -> void:
	work_light.visible = _work > 0.001
	fill_light.visible = _work > 0.001
	work_light.light_energy = 3.2 * _work
	fill_light.light_energy = 1.5 * _work
	env.ambient_light_energy = lerpf(0.03, 1.5, _work)


func rebuild(stage: Dictionary) -> void:
	width = float(stage.width)
	depth = float(stage.depth)
	deck = float(stage.height)
	clear = float(stage.clear)
	closed = bool(stage.closed)
	booth_z = depth / 2.0 + clampf(width * 0.95, 13.0, 30.0)
	for c in _holder.get_children():
		c.queue_free()
	var floor_y := -deck
	# Piano del palco e pedana.
	_box(Vector3(0, -0.06, 0), Vector3(width, 0.12, depth), Mats.floor_mat("deck", Color(0.085, 0.085, 0.095), 0.42, 0.18))
	if deck > 0.15:
		_box(Vector3(0, (-0.12 - deck) / 2.0, 0), Vector3(width - 0.12, deck - 0.12, depth - 0.12), Mats.dark())
		_box(Vector3(0, -0.06, depth / 2.0 + 0.012), Vector3(width, 0.06, 0.02), Mats.metal())
		for i in clampi(int(width / 2.0), 2, 24):
			var x := -width / 2.0 + (i + 0.5) * width / clampi(int(width / 2.0), 2, 24)
			_box(Vector3(x, (-0.12 - deck) / 2.0, depth / 2.0 - 0.05), Vector3(0.06, deck - 0.12, 0.03), Mats.metal())
		# Scalette laterali.
		for sx: float in [-1.0, 1.0]:
			var steps := maxi(int(deck / 0.2), 1)
			for k in steps:
				var hh := deck * (k + 1) / (steps + 1)
				_box(Vector3(sx * (width / 2.0 + 0.28 * (steps - k)), floor_y + hh / 2.0, -depth / 2.0 + 0.8), Vector3(0.28, hh, 1.0), Mats.dark())
	# Transenne davanti al palco: danno la scala.
	var bar_z := depth / 2.0 + 1.9
	var nb := int((width + 4.0) / 1.2)
	for i in nb:
		var x := (i - (nb - 1) / 2.0) * 1.2
		_box(Vector3(x, floor_y + 0.60, bar_z), Vector3(1.12, 1.05, 0.035), Mats.barrier())
		_box(Vector3(x, floor_y + 0.03, bar_z + 0.35), Vector3(1.12, 0.04, 0.75), Mats.barrier())
	var hw := width / 2.0 + SIDE_GAP
	var z0 := -depth / 2.0 - BACK_GAP
	var z1 := booth_z + 7.0
	var ground := Mats.floor_mat("ground", Color(0.15, 0.15, 0.16), 0.62, 0.10)
	if closed:
		var top := clear + 1.5
		var h := top - floor_y
		var mid := (top + floor_y) / 2.0
		_box(Vector3(0, floor_y - 0.1, (z0 + z1) / 2.0), Vector3(hw * 2, 0.2, z1 - z0), ground)
		_box(Vector3(0, mid, z0 - 0.1), Vector3(hw * 2, h, 0.2), Mats.wall())
		_box(Vector3(0, mid, z1 + 0.1), Vector3(hw * 2, h, 0.2), Mats.wall())
		_box(Vector3(-hw - 0.1, mid, (z0 + z1) / 2.0), Vector3(0.2, h, z1 - z0), Mats.wall())
		_box(Vector3(hw + 0.1, mid, (z0 + z1) / 2.0), Vector3(0.2, h, z1 - z0), Mats.wall())
		_box(Vector3(0, top + 0.1, (z0 + z1) / 2.0), Vector3(hw * 2, 0.2, z1 - z0), Mats.wall())
		# Lesene e travi, cosi' le pareti non sono piatte.
		var n := int((z1 - z0) / 5.0)
		for i in n + 1:
			var z := z0 + (z1 - z0) * i / maxf(n, 1.0)
			for sx: float in [-1.0, 1.0]:
				_box(Vector3(sx * (hw - 0.12), mid, z), Vector3(0.24, h, 0.45), Mats.wall())
			_box(Vector3(0, top - 0.16, z), Vector3(hw * 2, 0.32, 0.28), Mats.dark())
		bounds = AABB(Vector3(-hw, floor_y, z0), Vector3(hw * 2, h, z1 - z0))
		env.background_mode = Environment.BG_COLOR
	else:
		_box(Vector3(0, floor_y - 0.1, 0), Vector3(580, 0.2, 580), ground)
		bounds = AABB(Vector3(-60, floor_y, -60), Vector3(120, 60, 150))
		if env.sky == null:
			var sm := ShaderMaterial.new()
			sm.shader = load("res://src/shaders/night_sky.gdshader")
			var sky := Sky.new()
			sky.sky_material = sm
			sky.radiance_size = Sky.RADIANCE_SIZE_32
			env.sky = sky
		env.background_mode = Environment.BG_SKY
	booth_light.position = Vector3(0, floor_y + 2.5, booth_z + 0.25)


func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat == Mats.wall() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_holder.add_child(mi)


## Distanza fino alla prima superficie della sala, per i raggi laser.
func ray_length(o: Vector3, d: Vector3) -> float:
	var best := 90.0
	if d.y < -0.0001:
		var t := -o.y / d.y
		if t > 0.0:
			var p := o + d * t
			if absf(p.x) <= width / 2.0 and absf(p.z) <= depth / 2.0:
				best = minf(best, t)
		t = (-deck - o.y) / d.y
		if t > 0.0:
			best = minf(best, t)
	if closed:
		var e := bounds.position + bounds.size
		for ax in 3:
			if d[ax] > 0.0001:
				best = minf(best, maxf((e[ax] - o[ax]) / d[ax], 0.0))
			elif d[ax] < -0.0001 and ax != 1:
				best = minf(best, maxf((bounds.position[ax] - o[ax]) / d[ax], 0.0))
	return best
