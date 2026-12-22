class_name Mats
## Materiali condivisi, creati una volta sola.

static var _cache := {}


static func _std(key: String, albedo: Color, metal: float, rough: float) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metal
	m.roughness = rough
	_cache[key] = m
	return m


static func body() -> Material: return _std("body", Color(0.105, 0.11, 0.125), 0.1, 0.46)
static func dark() -> Material: return _std("dark", Color(0.05, 0.05, 0.056), 0.0, 0.75)
static func metal() -> Material: return _std("metal", Color(0.55, 0.56, 0.60), 0.85, 0.36)
static func truss() -> Material: return _std("truss", Color(0.62, 0.63, 0.66), 0.75, 0.38)
static func accent() -> Material: return _std("accent", Color(0.05, 0.50, 0.62), 0.2, 0.4)
static func key() -> Material: return _std("key", Color(0.32, 0.33, 0.38), 0.0, 0.5)
static func wood() -> Material: return _std("wood", Color(0.20, 0.145, 0.10), 0.0, 0.55)
static func wall() -> Material: return _std("wall", Color(0.17, 0.17, 0.185), 0.0, 0.92)
static func barrier() -> Material: return _std("barrier", Color(0.22, 0.23, 0.25), 0.6, 0.5)


static func floor_mat(key_name: String, albedo: Color, rough: float, scale: float) -> StandardMaterial3D:
	var m := _std(key_name, albedo, 0.0, rough)
	if m.roughness_texture == null:
		m.roughness_texture = noise_tex()
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.albedo_texture = noise_tex()
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
	return m


static func noise_tex() -> Texture2D:
	if not _cache.has("noise2d"):
		var n := FastNoiseLite.new()
		n.frequency = 0.012
		n.fractal_octaves = 5
		var g := Gradient.new()
		g.set_color(0, Color(0.55, 0.55, 0.55))
		g.set_color(1, Color(1.0, 1.0, 1.0))
		var t := NoiseTexture2D.new()
		t.width = 512
		t.height = 512
		t.seamless = true
		t.generate_mipmaps = true
		t.noise = n
		t.color_ramp = g
		_cache["noise2d"] = t
	return _cache["noise2d"]


static func haze_tex() -> Texture3D:
	if not _cache.has("haze"):
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.035
		n.fractal_octaves = 3
		var t := NoiseTexture3D.new()
		t.width = 64
		t.height = 64
		t.depth = 64
		t.seamless = true
		t.normalize = true
		t.noise = n
		_cache["haze"] = t
	return _cache["haze"]


static func gobo_array() -> Texture2DArray:
	if not _cache.has("gobos"):
		var imgs: Array[Image] = []
		for i in Fixtures.GOBO_COUNT:
			var img: Image = (load("res://assets/gobos/gobo_%d.png" % i) as Texture2D).get_image()
			img.decompress()
			img.convert(Image.FORMAT_L8)
			img.generate_mipmaps()
			imgs.append(img)
		var a := Texture2DArray.new()
		a.create_from_images(imgs)
		_cache["gobos"] = a
	return _cache["gobos"]


static func lens() -> ShaderMaterial:
	if not _cache.has("lens"):
		var m := ShaderMaterial.new()
		m.shader = load("res://src/shaders/lens.gdshader")
		_cache["lens"] = m
	return _cache["lens"]


static func screen(kind: int) -> ShaderMaterial:
	var k := "screen%d" % kind
	if not _cache.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://src/shaders/screen.gdshader")
		m.set_shader_parameter("kind", kind)
		_cache[k] = m
	return _cache[k]


## Sostituisce i materiali del glTF con quelli condivisi, in base al nome.
static func dress(node: Node, screen_kind := 0) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var m: Material = body()
			match src.resource_name if src else "":
				"Dark": m = dark()
				"Metal": m = metal()
				"Accent": m = accent()
				"Lens": m = lens()
				"Key": m = key()
				"Wood": m = wood()
				"Screen": m = screen(screen_kind)
			mi.set_surface_override_material(i, m)
	for c in node.get_children():
		dress(c, screen_kind)
