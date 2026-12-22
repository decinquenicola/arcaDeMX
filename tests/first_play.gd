extends SceneTree
## Scatti nei momenti in cui si nota di piu': apertura, primo Play, cambio sezione.
## godot --path . -s tests/first_play.gd

var app: App
var worst := {}
var phase := "avvio"
var last := 0

func _initialize() -> void:
	run.call_deferred()

func _process(_dt: float) -> bool:
	var t := Time.get_ticks_usec()
	if last > 0:
		var ms := (t - last) / 1000.0
		if ms > 25.0:
			(worst.get_or_add(phase, []) as Array).append(snappedf(ms, 0.1))
	last = t
	return false

func wait(s: float) -> void:
	await create_timer(s).timeout

func run() -> void:
	Settings.volatile = true
	Settings.values.vsync = false
	Settings.values.fullscreen = true
	Settings.values.seen_warning = true
	app = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await wait(2.0)
	phase = "menu"
	await wait(2.0)
	phase = "apre la demo"
	app.open_demo()
	await wait(1.5)
	phase = "primo play"
	app.transport.play()
	await wait(4.0)
	phase = "salto al drop"
	app.transport.seek(app.transport.beat_to_time(64.0))
	await wait(3.0)
	for s in ["build", "dmx", "effects", "timeline", "live", "booth"]:
		phase = "sezione " + s
		app.go(s)
		await wait(0.7)
	for s in ["build", "effects", "timeline"]:
		phase = "di nuovo " + s
		app.go(s)
		await wait(0.7)
	for c in ["front", "crowd", "side", "top"]:
		phase = "vista " + c
		if app.cam.has_method("preset"):
			app.cam.call("preset", c)
		await wait(0.7)
	for k: String in worst:
		print("%s: %s ms" % [k, worst[k]])
	print("FINE")
	app.quit()
