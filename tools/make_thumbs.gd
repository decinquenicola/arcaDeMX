extends SceneTree
## Miniature delle luci per il pannello di costruzione.
## godot --path . -s tools/make_thumbs.gd

var frame := 0
var vps := {}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/thumbs")
	for t in Fixtures.ORDER:
		var vp := SubViewport.new()
		vp.size = Vector2i(192, 192)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_8X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var n: Node3D = (load("res://assets/models/%s.glb" % t) as PackedScene).instantiate()
		Mats.dress(n)
		vp.add_child(n)
		var head: Node3D = n.find_child("Head", true, false)
		head.rotation.x = deg_to_rad(42.0 if t != "bar" else 30.0)
		for l in n.find_children("Lens*", "MeshInstance3D", true, false):
			(l as MeshInstance3D).set_instance_shader_parameter("glow", Color(1.0, 0.72, 0.30, 1.6))
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0, 0, 0, 0)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.7, 0.8, 1.0)
		env.environment.ambient_light_energy = 1.1
		vp.add_child(env)
		for r: Array in [[Vector3(-35, 40, 0), 3.2, Color(1, 0.95, 0.9)], [Vector3(-10, -130, 0), 3.5, Color(0.45, 0.7, 1.0)]]:
			var d := DirectionalLight3D.new()
			d.rotation_degrees = r[0]
			d.light_energy = r[1]
			d.light_color = r[2]
			vp.add_child(d)
		var c := Camera3D.new()
		c.fov = 24.0
		vp.add_child(c)
		var dist := 1.78
		var mid := Vector3(0, Geo.PIVOT[t] * 0.80, 0)
		if t == "bar":
			dist = 2.55
			mid.y = 0.10
		elif t in ["par", "laser", "blinder", "profile", "strobe"]:
			dist = 1.30
			mid.y = Geo.PIVOT[t] * 0.9
		c.look_at_from_position(mid + Vector3(0.45, 0.28, 0.85).normalized() * dist, mid)
		vps[t] = vp

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 12:
		return false
	for t: String in vps:
		(vps[t] as SubViewport).get_texture().get_image().save_png("res://assets/thumbs/%s.png" % t)
	return true
