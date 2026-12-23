extends SceneTree
## Cerca perdite di memoria ripetendo le azioni dell'app e confrontando i cicli.
## godot --path . -s tests/memory.gd -- [cycles=8] [what=all|sections|groups|shows|edit|ui|play]
## Con --verbose Godot elenca anche cio' che resta alla chiusura.

var app: App
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.get_slice("=", 1)
	return d

func frames(n: int) -> void:
	for i in n:
		await process_frame

func snap() -> Dictionary:
	# Lascia finire messaggi a comparsa e code audio prima di contare.
	await create_timer(2.6).timeout
	await frames(6)
	return {
		"oggetti": Performance.get_monitor(Performance.OBJECT_COUNT),
		"nodi": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orfani": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"risorse": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"ram_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"vram_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"tex_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		"buf_mb": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
	}

func _run() -> void:
	Settings.volatile = true
	app = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(0.3).timeout
	Settings.values.seen_warning = true
	Settings.values.vsync = false
	app.apply_settings()
	app.shell.close_modal()
	app.open_demo()
	await frames(10)
	var cycles := int(arg("cycles", "8"))
	var what := arg("what", "all")
	var kinds := ["sections", "groups", "shows", "edit", "ui", "play"] if what == "all" else [what]
	for k: String in kinds:
		# Due giri a vuoto riempiono le cache (icone, font, shader).
		for i in 2:
			await call("do_" + k)
		for i in cycles:
			await call("do_" + k)
		# Confronta due serie: le code interne si assestano, una perdita no.
		var a := await snap()
		for i in cycles:
			await call("do_" + k)
		var b := await snap()
		var line := "%-9s" % k
		for m: String in a:
			var d: float = b[m] - a[m]
			line += "  %s %+.1f (%.0f)" % [m, d, b[m]]
		# Una perdita vera cresce a ogni ciclo.
		var bad: bool = b.orfani > 0 or b.oggetti - a.oggetti >= cycles or b.nodi - a.nodi >= cycles or b.risorse - a.risorse >= cycles or b.vram_mb - a.vram_mb > cycles * 0.5 or b.ram_mb - a.ram_mb > cycles * 0.5
		failed = failed or bad
		print(("PERDITA  " if bad else "ok       ") + line)
	print("MEMORIA ", "da rivedere" if failed else "stabile")
	await app.quit(1 if failed else 0)

func do_sections() -> void:
	for s in ["booth", "build", "dmx", "effects", "timeline", "live", "menu", "booth"]:
		app.go(s)
		await frames(3)

## Crea, divide, apre ed elimina gruppi, poi torna al punto di partenza.
func do_groups() -> void:
	app.go("build")
	await frames(2)
	var s := app.shell.current as BuildSection
	s._select_type("beam")
	s._split_selection("sides")
	await frames(2)
	var g: Dictionary = app.doc.data.groups[-1]
	app.go("effects")
	await frames(2)
	app.go("build")
	await frames(2)
	(app.shell.current as BuildSection)._delete_group(int(g.id))
	await frames(2)
	app.undo()
	app.undo()
	app.doc.reset(app.doc.data, "")
	await frames(3)

func do_shows() -> void:
	app.new_show(Demo.template("full", {"width": 20.0, "depth": 12.0, "height": 1.2, "clear": 10.0, "closed": false}))
	await frames(4)
	app.open_demo()
	await frames(4)

func do_edit() -> void:
	var d := app.doc
	for i in 12:
		d.edit("rig", "prova", func() -> void: d.data.fixtures.remove_at(d.data.fixtures.size() - 1))
		await frames(1)
	for i in 12:
		app.undo()
	await frames(2)
	for i in 12:
		app.redo()
	await frames(2)
	for i in 12:
		app.undo()
	d.reset(d.data, "")
	await frames(3)

func do_ui() -> void:
	app.set_language(true)
	await frames(2)
	app.set_language(false)
	await frames(2)
	app.shell.open_settings()
	await frames(2)
	app.shell.close_modal()
	app.shell.open_new_show()
	await frames(2)
	app.shell.close_modal()
	app.shell.toast("prova")
	await create_timer(0.1).timeout

func do_play() -> void:
	app.go("booth")
	app.transport.play()
	app.transport.seek(randf() * 60.0)
	await frames(30)
	app.conductor.pad_on(0, app.conductor.free_beat)
	await frames(10)
	app.conductor.pad_off(0)
	app.transport.stop()
	await frames(3)
