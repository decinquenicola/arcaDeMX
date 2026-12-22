extends SceneTree
## Suona pezzi della demo e cerca scatti. Per ogni fotogramma lungo dice se il
## tempo e' andato in GPU, negli script o altrove (compilazioni, sistema).
## godot --path . -s tests/hitches.gd -- [from=0,60,96,140] [secs=8] [cam=front]
##   scan=1  invece misura il costo GPU ogni 6 battiti, col brano fermo

var app: App

func _initialize() -> void:
	_run.call_deferred()

func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.get_slice("=", 1)
	return d

func _run() -> void:
	Settings.volatile = true
	app = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(0.3).timeout
	Settings.values.seen_warning = true
	Settings.values.vsync = false
	Settings.values.adaptive = arg("adaptive", "") != ""
	app.apply_settings()
	app.shell.close_modal()
	app.open_demo()
	app.go("booth")
	app.cam.preset(arg("cam", "front"))
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	if arg("scan", "") != "":
		await scan(vp)
		quit()
		return
	for b in arg("from", "0,60,96,140").split(","):
		app.transport.play()
		app.transport.seek(app.transport.beat_to_time(float(b)))
		var all: Array[float] = []
		var bad := PackedStringArray()
		var t0 := Time.get_ticks_usec()
		var last := t0
		var counts := {"gpu": 0, "script": 0, "altro": 0}
		while Time.get_ticks_usec() - t0 < float(arg("secs", "8")) * 1e6:
			await process_frame
			var now := Time.get_ticks_usec()
			var f := (now - last) / 1000.0
			last = now
			all.append(f)
			var g := RenderingServer.viewport_get_measured_render_time_gpu(vp)
			if f > 22.0:
				var why := "gpu" if g > f * 0.6 else ("script" if app.script_ms > f * 0.5 else "altro")
				counts[why] += 1
				if why != "gpu" and bad.size() < 6:
					bad.append("battito %.1f: %.0f ms (gpu %.1f, script %.1f) %s" % [app.transport.beat, f, g, app.script_ms, why])
		all.sort()
		var sum := 0.0
		for f in all:
			sum += f
		print("da %s: media %.1f fps, mediana %.1f ms, p99 %.1f ms, massimo %.1f ms | oltre 22 ms: %s" % [b, 1000.0 * all.size() / sum, all[all.size() / 2], all[int(all.size() * 0.99)], all[-1], counts])
		for x in bad:
			print("   ", x)
	quit()

func scan(vp: RID) -> void:
	await create_timer(1.5).timeout
	var out: Array = []
	for b in range(0, 196, 6):
		app.transport.pause()
		app.transport.seek(app.transport.beat_to_time(b))
		await create_timer(0.35).timeout
		var g: Array[float] = []
		for i in 24:
			await process_frame
			g.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		g.sort()
		out.append([b, g[4], app.rig.active_beams, app.script_ms])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
	for k in out.slice(0, 8):
		print("battito %3d  gpu %5.1f ms  fasci %d  script %.1f ms" % k)
