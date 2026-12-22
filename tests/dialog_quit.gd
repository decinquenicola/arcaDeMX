extends SceneTree
## Il programma deve chiudersi anche con la finestra dei file di Windows aperta.
## godot --path . -s tests/dialog_quit.gd   (serve lo schermo: headless non ha dialoghi)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Settings.volatile = true
	var app: App = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(0.8).timeout
	app.open_demo()
	app.save(true)
	app.save(true)
	await create_timer(2.0).timeout
	print("dialogo aperto: ", app.shell.picking)
	if OS.get_cmdline_user_args().has("cancel"):
		# Qui qualcuno (o uno script) annulla il dialogo: deve potersi riaprire.
		await create_timer(5.0).timeout
		print("dopo l'annullamento: ", app.shell.picking)
	app.quit()
