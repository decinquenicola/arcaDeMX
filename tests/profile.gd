extends SceneTree
## Confronta varianti grafiche sulla demo vera, in un solo processo.
## godot --path . -s tests/profile.gd -- v=base,noshadow,... [rounds=5] [beat=69] [cam=front] [sec=booth] [shot=prefisso]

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
	await create_timer(0.5).timeout
	Settings.values.seen_warning = true
	app.open_demo()
	app.shell.close_modal()
	app.go(arg("sec", "booth"))
	app.cam.preset(arg("cam", "front"))
	var secs := float(arg("secs", "0.5"))
	var rounds := int(arg("rounds", "5"))
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var names := arg("v", "base").split(",")
	var best := {}
	reset()
	await create_timer(1.0).timeout
	for r in rounds:
		for v in names:
			reset()
			apply(v)
			# Carico costante: il tempo e' fermo su un battito.
			app.transport.pause()
			app.transport.seek(app.transport.beat_to_time(float(arg("beat", "69"))))
			await create_timer(0.35 if r > 0 else 0.9).timeout
			if r == 0 and arg("shot", "") != "":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(arg("shot", "") + v + ".png")
			var fr: Array[float] = []
			var gp: Array[float] = []
			var pr: Array[float] = []
			var t0 := Time.get_ticks_usec()
			var last := t0
			while Time.get_ticks_usec() - t0 < secs * 1e6:
				await process_frame
				var now := Time.get_ticks_usec()
				fr.append((now - last) / 1000.0)
				last = now
				gp.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				pr.append(app.script_ms)
			fr.sort()
			gp.sort()
			pr.sort()
			# Un altro programma puo' rubare GPU: vale il giro migliore.
			var m := [gp[gp.size() / 2], fr[fr.size() / 2], pr[pr.size() / 2]]
			if not best.has(v) or m[0] < best[v][0]:
				best[v] = m
	print("beat %s, vista %s, vram %d MB, fasci %d" % [arg("beat", "69"), arg("cam", "front"), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, app.rig.active_beams])
	for v in names:
		print("%-12s gpu %5.1f ms   fotogramma %5.1f ms   script %4.1f ms" % [v, best[v][0], best[v][1], best[v][2]])
	quit()

func reset() -> void:
	Settings.use_preset("ultra")
	Settings.values.vsync = false
	Settings.values.adaptive = false
	Settings.values.fullscreen = true
	app.apply_settings()
	app.rig.visible = true
	app.booth.visible = true
	app.shell.root.visible = true

func apply(v: String) -> void:
	var s := Settings.values
	match v:
		"vsync": s.vsync = true
		"noshadow": s.shadows = 0
		"shadow6": s.shadows = 6
		"noreflect": s.reflections = false
		"nonoise": s.haze_noise = false
		"noglow": s.glow = false
		"noaa": s.msaa = 0
		"smaa":
			s.msaa = 0
			s.smaa = true
		"scale80": s.scale = 0.8
		"scale67": s.scale = 0.67
		"high": Settings.use_preset("high")
		"steps6":
			s.beam_steps = 6
			s.gobo_steps = 12
		"noui": app.shell.root.visible = false
		"nobooth": app.booth.visible = false
		"cap90": s.fps_limit = 90
		"norig": app.rig.visible = false
	app.apply_settings()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	app.rig._beam_node.visible = v != "nobeam"
	app.rig._flare_node.visible = v != "noflare"
	app.rig._laser_node.visible = v != "nolaser"
	app.rig._unit_root.visible = v != "nounits"
	for u in app.rig.units:
		if u.light:
			u.light.light_cull_mask = 0 if v == "nolight" else 0xFFFFF
	app.rig._beam_mat.set_shader_parameter("steps_open", 1 if v == "step1" else 10)
	app.rig._beam_mat.set_shader_parameter("steps_gobo", 1 if v == "step1" else 18)
	if v == "norig":
		app.rig.visible = false
