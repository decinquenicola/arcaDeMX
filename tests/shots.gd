extends SceneTree
## Fotografa le schermate: godot --path . -s tests/shots.gd -- out=cartella [en] [size=1920x1080] [only=a,b]

var out := ""
var only := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var size := Vector2i(1920, 1080)
	var lang := "it"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a == "en":
			lang = "en"
		elif a.begins_with("size="):
			size = Vector2i(int(a.get_slice("=", 1).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	Settings.volatile = true
	var app: App = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await wait(0.3)
	Settings.values.fullscreen = false
	Settings.values.seen_warning = true
	app.apply_settings()
	app.set_language(lang == "en")
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = size
	root.position = Vector2i(0, 0)
	await wait(0.6)
	app.shell.close_modal()
	app.go("menu")
	await wait(2.0)
	await shot("menu")
	app.open_demo()
	await wait(0.8)
	app.transport.seek(app.transport.beat_to_time(70.0))
	app.transport.play()
	for s in ["booth", "build", "effects", "timeline", "dmx", "live"]:
		if only.is_empty() or only.has(s):
			app.go(s)
			await wait(1.6)
			await shot(s)
	if only.is_empty() or only.has("settings"):
		app.shell.open_settings()
		await wait(0.6)
		await shot("settings")
		app.shell.close_modal()
	if only.is_empty() or only.has("new"):
		app.shell.open_new_show()
		await wait(0.6)
		await shot("new")
		app.shell.close_modal()
	if only.is_empty() or only.has("selected"):
		app.go("build")
		await wait(0.4)
		(app.shell.current as BuildSection)._select_ids("fixture", [int(app.doc.data.fixtures[4].id), int(app.doc.data.fixtures[5].id)])
		await wait(0.6)
		await shot("selected")
	if only.is_empty() or only.has("groups"):
		app.go("build")
		await wait(0.4)
		(app.shell.current as BuildSection)._open_group(int(app.doc.data.groups[0].id))
		await wait(0.6)
		await shot("groups")
	if only.has("presets"):
		# Ogni effetto pronto, a meta' del suo ciclo: fx=nome,nome per sceglierli.
		app.go("effects")
		var s := app.shell.current as EffectsSection
		s._tab = "ready"
		var names := PackedStringArray()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("fx="):
				names = a.trim_prefix("fx=").replace("_", " ").split(",")
		for p in Presets.all():
			if names.is_empty() or names.has(p.name):
				s.preset = p
				s.group = -1 if p.cat == "move" else 0
				s.refresh()
				for k in 3:
					await wait(1.0)
					only.append("fx_%s_%d" % [p.name.replace(" ", "_"), k])
					await shot("fx_%s_%d" % [p.name.replace(" ", "_"), k])
	if only.is_empty() or only.has("placing"):
		app.go("build")
		await wait(0.4)
		(app.shell.current as BuildSection).start_placing("fixture", "spot")
		var m := InputEventMouseMotion.new()
		m.position = Vector2(size) * Vector2(0.5, 0.62)
		m.global_position = m.position
		root.push_input(m)
		await wait(0.5)
		await shot("placing")
		app.go("booth")
	app.transport.stop()
	if only.is_empty() or only.has("ask"):
		app.doc.dirty = true
		app.showcase = false
		app.guard_unsaved(func() -> void: pass)
		await wait(0.4)
		await shot("ask")
		app.shell.close_modal()
	for closed: bool in [false, true]:
		var n := "closed" if closed else "open"
		if only.is_empty() or only.has(n):
			app.new_show(Demo.template("full", {"width": 20.0, "depth": 12.0, "height": 1.4, "clear": 9.0, "closed": closed}))
			app.go("build")
			await wait(1.0)
			await shot(n)
	await wait(0.2)
	await app.quit()

func wait(s: float) -> void:
	await create_timer(s).timeout

func shot(name: String) -> void:
	if not only.is_empty() and not only.has(name):
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
