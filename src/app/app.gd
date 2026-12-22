class_name App
extends Node
## Avvio, stato globale e collegamento tra dati, motore, 3D e interfaccia.

signal section_changed(name: String)
signal doc_applied(what: String)

const VERSION := "0.1.0"
const AUTOSAVE := "user://autosave.arcademx"
const AUTOSAVE_EVERY := 45.0
const SECTIONS: Array[String] = ["booth", "build", "dmx", "effects", "timeline", "live"]

static var i: App

var doc := Doc.new()
var conductor := Conductor.new()
var transport := Transport.new()
var venue := Venue.new()
var rig := FixtureRig.new()
var booth := Booth.new()
var cam := CameraRig.new()
var shell: Shell
var section := ""
## Vero mentre si guarda la demo dal menu: non e' il progetto dell'utente.
var showcase := false
## La selezione della sezione Costruisci: {"kind": "", "ids": []}.
var songs := {}
var loaded_song := "?"
var bench: Bench
const ADAPT_STEPS: Array[float] = [1.0, 0.8, 0.65]
const ADAPT_LIMIT_MS := 15.0
var _adapt := 0
var _adapt_hold := 0.0
var _gpu_ms := 0.0
## Tempo speso a calcolare effetti e luci nell'ultimo fotogramma.
var script_ms := 0.0

var _pending := {}
var _autosave_timer := 0.0
var _autosaved_revision := -1
var _autosave_task := -1


func _enter_tree() -> void:
	i = self
	Settings.load_all()
	Tr.english = Settings.values.english


func _ready() -> void:
	get_window().title = "arcaDeMX"
	get_window().min_size = Vector2i(1100, 640)
	add_child(transport)
	add_child(venue)
	add_child(rig)
	add_child(booth)
	add_child(cam)
	cam.venue = venue
	apply_settings()
	shell = Shell.new()
	add_child(shell)
	doc.changed.connect(func(w: String) -> void: _pending[w] = true)
	transport.state_changed.connect(func() -> void: shell.on_transport())
	get_tree().auto_accept_quit = false
	# Anche avviato da Godot deve mostrare il suo logo, non quello del motore.
	if DisplayServer.has_feature(DisplayServer.FEATURE_ICON):
		DisplayServer.set_icon((load("res://assets/icons/icon.png") as Texture2D).get_image())
	get_window().size_changed.connect(update_ui_scale)
	get_window().close_requested.connect(func() -> void: guard_unsaved(quit))
	var args := OS.get_cmdline_user_args()
	open_showcase()
	go("menu")
	for a in args:
		if a == "--benchmark":
			bench = Bench.new()
			add_child(bench)
		elif a == "--selftest":
			add_child(SelfTest.new())
		elif a.ends_with("." + ProjectIO.EXT):
			open_path.call_deferred(a)


func _exit_tree() -> void:
	if _autosave_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_autosave_task)


# --------------------------------------------------------------- impostazioni
func ui_factor() -> float:
	var dpi := DisplayServer.screen_get_dpi(get_window().current_screen)
	var base := clampf(dpi / 96.0, 1.0, 3.0)
	# Lascia sempre almeno 1240x700 pixel logici all'interfaccia.
	var size := Vector2(get_window().size)
	base = minf(base * float(Settings.values.ui_scale), minf(size.x / 1240.0, size.y / 700.0))
	return maxf(base, 0.75)


func apply_settings() -> void:
	var v := Settings.values
	var w := get_window()
	var full := w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	if DisplayServer.get_name() != "headless":
		if v.fullscreen and not full:
			w.mode = Window.MODE_FULLSCREEN
		elif not v.fullscreen and full:
			w.mode = Window.MODE_WINDOWED
			var area := DisplayServer.screen_get_usable_rect(w.current_screen)
			w.size = Vector2i(Vector2(area.size) * 0.85)
			w.position = area.position + (area.size - w.size) / 2
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(v.fps_limit)
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), v.adaptive)
	_adapt = 0
	_adapt_hold = 1.0
	_apply_scale()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(v.msaa)]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if v.smaa else Viewport.SCREEN_SPACE_AA_DISABLED
	venue.env.glow_enabled = v.glow
	rig.apply_quality(v)
	conductor.engine.strobe_limit = 3.0 if v.calm_strobe else Fixtures.STROBE_MAX_HZ
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(v.volume), 0.0001)))
	update_ui_scale()
	if shell:
		shell.fps.visible = v.show_fps


func _apply_scale() -> void:
	var s := float(Settings.values.scale) * ADAPT_STEPS[_adapt]
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = s


## Protegge dai cali bruschi: sopra i 15 ms di GPU scende di un gradino, e
## risale solo quando il conto dice che ci starebbe comodo.
func _adapt_resolution(dt: float) -> void:
	if not Settings.values.adaptive:
		return
	var g := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	_gpu_ms = lerpf(_gpu_ms, g, 1.0 - exp(-10.0 * minf(dt, 0.05)))
	_adapt_hold -= dt
	if _adapt_hold > 0.0:
		return
	if _gpu_ms > ADAPT_LIMIT_MS and _adapt < ADAPT_STEPS.size() - 1:
		_adapt += 1
		_adapt_hold = 0.35
		_apply_scale()
	elif _adapt > 0 and _gpu_ms * pow(ADAPT_STEPS[_adapt - 1] / ADAPT_STEPS[_adapt], 2.0) < ADAPT_LIMIT_MS * 0.8:
		_adapt -= 1
		_adapt_hold = 2.5
		_apply_scale()


func update_ui_scale() -> void:
	var f := ui_factor()
	if not is_equal_approx(get_window().content_scale_factor, f):
		get_window().content_scale_factor = f
	if not is_equal_approx(Icons.density, f):
		Icons.density = f
		Icons.clear()
		if shell:
			shell.rebuild()


func set_language(english: bool) -> void:
	Settings.put("english", english)
	Tr.english = english
	shell.rebuild()


# --------------------------------------------------------------------- sezioni
func go(name: String) -> void:
	if name != "menu" and showcase:
		# Uscendo dal menu la demo diventa un progetto vero.
		showcase = false
	section = name
	conductor.mode = {"build": "build", "effects": "preview"}.get(name, "show")
	conductor.pads_clear()
	venue.set_work_light(name == "build" and shell.work_light)
	booth.visible = true
	shell.show_section(name)
	match name:
		"menu":
			cam.preset("front")
		"booth":
			cam.preset("booth")
		"build":
			cam.preset("front")
			cam.pitch = -14.0
		_:
			cam.preset("front")
	section_changed.emit(name)


func _process(dt: float) -> void:
	_apply_pending()
	if section == "menu":
		cam.yaw = 26.0 * sin(Time.get_ticks_msec() * 0.00006)
	var t0 := Time.get_ticks_usec()
	conductor.evaluate(dt, transport.beat, transport.bpm, true)
	rig.update(dt, conductor.bus)
	script_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_adapt_resolution(dt)
	_autosave(dt)


func _apply_pending() -> void:
	if _pending.is_empty():
		return
	var p := _pending
	_pending = {}
	var d := doc.data
	var all := p.has("all")
	if all or p.has("stage"):
		venue.rebuild(d.stage)
		rig.set_stage(venue)
		rig.set_haze(float(d.stage.haze))
		booth.place(venue)
	if all:
		conductor.compile(d)
		rig.sync(d)
	else:
		if p.has("rig") or p.has("patch"):
			conductor.bus.resize(int(d.universes))
			conductor.engine.compile_rig(d)
			rig.sync(d)
		elif p.has("groups"):
			conductor.engine.compile_groups(d)
		if p.has("effects"):
			conductor.compile_effects(d)
		if p.has("timeline") or p.has("pads"):
			conductor.compile_timeline(d)
	if all or p.has("song"):
		_sync_song()
	transport.show_beats = Conductor.show_length(d)
	for w: String in p:
		doc_applied.emit(w)
	shell.on_doc(p)


func _sync_song() -> void:
	var s: Dictionary = doc.data.song
	transport.bpm = float(s.bpm)
	transport.offset = float(s.offset)
	if s.file != loaded_song:
		loaded_song = s.file
		transport.set_song(songs[s.file].stream if songs.has(s.file) else null)


# ---------------------------------------------------------------------- brano
func import_song(path: String) -> bool:
	var ext := path.get_extension().to_lower()
	if not ProjectIO.AUDIO_EXT.has(ext):
		shell.toast(Tr.s("Formato non supportato: usa MP3, OGG o WAV", "Unsupported format: use MP3, OGG or WAV"), true)
		return false
	var bytes := FileAccess.get_file_as_bytes(path)
	var stream := ProjectIO.decode_song(bytes, ext)
	if stream == null:
		shell.toast(Tr.s("Non riesco a leggere questo file audio", "This audio file can't be read"), true)
		return false
	var key := "%x.%s" % [hash(bytes), ext]
	songs[key] = {"bytes": bytes, "stream": stream}
	# Tiene in memoria solo i brani ancora raggiungibili con Annulla.
	var used := doc.song_files()
	used[key] = true
	for k: String in songs.keys():
		if not used.has(k):
			songs.erase(k)
	var title := path.get_file().get_basename()
	doc.edit("song", Tr.s("importa brano", "import song"), func() -> void:
		doc.data.song.file = key
		doc.data.song.title = title
		doc.data.song.length = stream.get_length())
	return true


func song_bytes() -> PackedByteArray:
	var f: String = doc.data.song.file
	return songs[f].bytes if songs.has(f) else PackedByteArray()


# ------------------------------------------------------------------- progetti
func load_project(data: Dictionary, song: PackedByteArray, path: String) -> void:
	songs.clear()
	loaded_song = "?"
	if song.is_empty():
		data.song.file = ""
	else:
		var stream := ProjectIO.decode_song(song, str(data.song.file).get_extension())
		if stream:
			songs[data.song.file] = {"bytes": song, "stream": stream}
		else:
			data.song.file = ""
	transport.stop()
	conductor.pads_clear()
	conductor.master = 1.0
	conductor.blackout = false
	shell.reset_state()
	doc.reset(data, path)
	_apply_pending()
	rig.settle()
	_autosaved_revision = doc.revision


func open_showcase() -> void:
	showcase = true
	var bytes := FileAccess.get_file_as_bytes("res://assets/audio/demo.ogg.bin")
	load_project(Demo.build(), bytes, "")
	transport.time = transport.beat_to_time(64.0)


func new_show(data: Dictionary) -> void:
	showcase = false
	load_project(data, PackedByteArray(), "")
	go("build")


func open_demo() -> void:
	open_showcase()
	# Da qui la demo e' uno show come gli altri: se la modifichi puoi salvarla.
	showcase = false
	transport.seek(0.0)
	go("booth")
	transport.play()


func open_path(path: String) -> bool:
	var r := ProjectIO.load_file(path)
	if r.is_empty():
		shell.toast(Tr.s("Non è un progetto arcaDeMX leggibile: ", "Not a readable arcaDeMX project: ") + path.get_file(), true)
		return false
	showcase = false
	load_project(r.data, r.song, path)
	if r.data.name == "":
		doc.data.name = path.get_file().get_basename()
	Settings.add_recent(path)
	go("booth")
	return true


func save(as_new := false, then := Callable()) -> void:
	if doc.path == "" or as_new:
		shell.pick_file(true, func(p: String) -> void: _save_to(p, then))
	else:
		_save_to(doc.path, then)


func _save_to(path: String, then: Callable) -> bool:
	if path.get_extension().to_lower() != ProjectIO.EXT:
		path += "." + ProjectIO.EXT
	doc.data.name = path.get_file().get_basename()
	var err := ProjectIO.save(path, doc.data, song_bytes())
	if err != OK:
		shell.toast(Tr.s("Salvataggio non riuscito: ", "Save failed: ") + error_string(err), true)
		return false
	doc.path = path
	doc.dirty = false
	Settings.add_recent(path)
	drop_autosave()
	shell.update_title()
	shell.toast(Tr.s("Salvato: ", "Saved: ") + path.get_file())
	if then.is_valid():
		then.call()
	return true


func guard_unsaved(then: Callable) -> void:
	if not doc.dirty or showcase:
		then.call()
		return
	shell.ask(Tr.s("Vuoi salvare le modifiche?", "Save your changes?"),
		Tr.s("Se non salvi, le ultime modifiche a questo show andranno perse.", "If you don't save, your latest changes to this show will be lost."),
		[[Tr.s("Salva", "Save"), func() -> void: save(false, then), true], [Tr.s("Non salvare", "Don't save"), func() -> void:
			doc.dirty = false
			drop_autosave()
			then.call(), false], [Tr.s("Annulla", "Cancel"), Callable(), false]])


func quit(code := 0) -> void:
	Settings.save_all()
	set_process(false)
	transport.stop()
	transport.set_song(null)
	# L'audio gira su un altro thread: un attimo per lasciare andare il brano.
	await get_tree().create_timer(0.12).timeout
	if shell.picking:
		# Con la finestra dei file di Windows ancora aperta Godot la aspetterebbe
		# per sempre. Impostazioni e salvataggi sono gia' su disco: si esce subito.
		if _autosave_task >= 0:
			WorkerThreadPool.wait_for_task_completion(_autosave_task)
		OS.kill(OS.get_process_id())
	get_tree().quit(code)


# ------------------------------------------------------- salvataggio automatico
func _autosave(dt: float) -> void:
	if _autosave_task >= 0:
		if WorkerThreadPool.is_task_completed(_autosave_task):
			WorkerThreadPool.wait_for_task_completion(_autosave_task)
			_autosave_task = -1
		return
	_autosave_timer += dt
	if _autosave_timer < AUTOSAVE_EVERY:
		return
	_autosave_timer = 0.0
	autosave_now()


func autosave_now() -> void:
	if showcase or not doc.dirty or doc.revision == _autosaved_revision or _autosave_task >= 0:
		return
	_autosaved_revision = doc.revision
	var copy := doc.data.duplicate(true)
	var bytes := song_bytes()
	var path := ProjectSettings.globalize_path(AUTOSAVE)
	_autosave_task = WorkerThreadPool.add_task(func() -> void: ProjectIO.save(path, copy, bytes))


func has_autosave() -> bool:
	return FileAccess.file_exists(AUTOSAVE)


func drop_autosave() -> void:
	if _autosave_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_autosave_task)
		_autosave_task = -1
	if has_autosave():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTOSAVE))


func recover_autosave() -> void:
	var r := ProjectIO.load_file(AUTOSAVE)
	if r.is_empty():
		drop_autosave()
		shell.toast(Tr.s("Il salvataggio automatico non è leggibile", "The autosave can't be read"), true)
		shell.show_section("menu")
		return
	showcase = false
	load_project(r.data, r.song, "")
	doc.dirty = true
	go("booth")


# ----------------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	# I tasti passano da _unhandled_key_input, che arriva prima.
	if e is InputEventKey or shell.modal_open():
		return
	if shell.current and shell.current.handle(e):
		get_viewport().set_input_as_handled()
		return
	if section != "menu" and cam.handle(e):
		get_viewport().set_input_as_handled()


func _input(e: InputEvent) -> void:
	# Il rilascio deve arrivare alla camera anche se il mouse e' su un pannello.
	if e is InputEventMouseButton and not e.pressed and cam._drag == e.button_index:
		cam._drag = 0


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed:
		return
	if k.keycode == KEY_F11 and not k.echo:
		Settings.put("fullscreen", not Settings.values.fullscreen)
		apply_settings()
		Settings.save_all()
		return
	if shell.modal_open():
		if k.keycode == KEY_ESCAPE:
			shell.close_modal()
		return
	if section == "menu":
		return
	if shell.current and shell.current.handle(e):
		get_viewport().set_input_as_handled()
		return
	if k.ctrl_pressed:
		match k.keycode:
			KEY_Z:
				if k.shift_pressed:
					redo()
				else:
					undo()
			KEY_Y:
				redo()
			KEY_S:
				save(k.shift_pressed)
			KEY_O:
				guard_unsaved(func() -> void: shell.pick_file(false, open_path))
			_:
				return
		get_viewport().set_input_as_handled()
		return
	if k.keycode >= KEY_F1 and k.keycode < KEY_F1 + SECTIONS.size() and not k.echo:
		go(SECTIONS[k.keycode - KEY_F1])
	elif k.keycode == KEY_SPACE and not k.echo:
		transport.toggle()
	elif k.keycode == KEY_ESCAPE:
		if section == "booth":
			shell.open_menu()
		else:
			go("booth")
	else:
		return
	get_viewport().set_input_as_handled()


func undo() -> void:
	var l := doc.undo()
	if l != "":
		shell.toast(Tr.s("Annullato: ", "Undone: ") + l)


func redo() -> void:
	var l := doc.redo()
	if l != "":
		shell.toast(Tr.s("Ripetuto: ", "Redone: ") + l)


