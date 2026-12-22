class_name SelfTest
extends Node
## Prova completa nell'eseguibile: arcaDeMX.exe -- --selftest
## Crea uno show, lo salva, lo riapre e lo suona. Esito in user://selftest.txt
## e nel codice di uscita. Lavora in una cartella sua, che poi elimina.

const DIR := "user://selftest"

var _out := PackedStringArray()
var _failed := 0


func _ready() -> void:
	Settings.volatile = true
	_run.call_deferred()


func _check(what: String, ok: bool, detail := "") -> void:
	if not ok:
		_failed += 1
	_out.append("%s  %s%s" % ["ok    " if ok else "ERRORE", what, "" if detail == "" else "  (" + detail + ")"])


func _run() -> void:
	var a := App.i
	Settings.values.seen_warning = true
	a.shell.close_modal()
	DirAccess.make_dir_recursive_absolute(DIR)
	var song := DIR + "/prova.ogg"
	var file := DIR + "/prova." + ProjectIO.EXT
	var f := FileAccess.open(song, FileAccess.WRITE)
	f.store_buffer(FileAccess.get_file_as_bytes("res://assets/audio/demo.ogg.bin"))
	f.close()

	# Crea.
	a.new_show(Demo.template("full", {"width": 18.0, "depth": 11.0, "height": 1.2, "clear": 9.0, "closed": true}))
	var d := a.doc
	_check("nuovo show con luci", d.data.fixtures.size() >= 40, "%d luci" % d.data.fixtures.size())
	_check("importa brano", a.import_song(song))
	d.edit("effects", "prova", func() -> void:
		for p in Presets.all():
			var e := Presets.instance(p, ShowData.take_id(d.data))
			d.data.effects.append(e))
	var track := int(d.data.tracks[0].id)
	var mover := 0
	for e: Dictionary in d.data.effects:
		if mover == 0 and e.layers.any(func(l: Dictionary) -> bool: return l.param == "circle"):
			mover = int(e.id)
	d.edit("timeline", "prova", func() -> void:
		d.data.clips.append(ShowData.new_clip(d.data, track, mover, 0.0, 64.0)))
	_check("effetti pronti nello show", d.data.effects.size() >= 30, "%d effetti" % d.data.effects.size())
	await _frames(5)

	# Salva e riapre.
	_check("salva", a._save_to(file, Callable()) and FileAccess.file_exists(file))
	var before := JSON.stringify(d.data, "", true)
	a.new_show(Demo.template("empty", {"width": 12.0, "depth": 8.0, "height": 1.0, "clear": 7.0, "closed": false}))
	await _frames(5)
	_check("riapre", a.open_path(file))
	_check("dati identici dopo la riapertura", JSON.stringify(a.doc.data, "", true) == before)
	_check("brano dentro il progetto", a.song_bytes().size() > 100000 and a.transport.song_length > 60.0, "%.1f s" % a.transport.song_length)

	# Suona e controlla luci, DMX e movimento delle teste.
	a.transport.play()
	var peak := 0
	var jump := 0.0
	var moved := 0.0
	var old := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
		var dt := maxf(get_process_delta_time(), 0.0001)
		for b in a.conductor.bus.universes:
			for v in b:
				peak = maxi(peak, v)
		for u in a.rig.units:
			if u.mover:
				if old.has(u.id):
					jump = maxf(jump, absf(u.pan - old[u.id]) / dt)
					moved += absf(u.pan - old[u.id])
				old[u.id] = u.pan
	_check("il brano scorre", a.transport.time > 2.0, "%.1f s" % a.transport.time)
	_check("uscita DMX viva", peak > 200, "picco %d" % peak)
	_check("fasci accesi", a.rig.active_beams > 0, "%d fasci" % a.rig.active_beams)
	_check("le teste si muovono", moved > 10.0)
	_check("nessuno scatto delle teste", jump < 700.0, "massimo %.0f gradi/s" % jump)
	a.transport.stop()

	# Un file rovinato non deve far cadere il programma.
	var bad := FileAccess.open(DIR + "/rotto." + ProjectIO.EXT, FileAccess.WRITE)
	bad.store_string("questo non e' uno show")
	bad.close()
	_check("file rovinato rifiutato", not a.open_path(DIR + "/rotto." + ProjectIO.EXT))
	for s in ["booth", "build", "dmx", "effects", "timeline", "live", "menu"]:
		a.go(s)
		await _frames(4)
	_check("tutte le sezioni si aprono", a.section == "menu")
	_check("nessun nodo orfano", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0.0)

	for n in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + n)
	DirAccess.remove_absolute(DIR)
	_out.append("SELFTEST " + ("superato" if _failed == 0 else "fallito: %d" % _failed))
	var text := "\n".join(_out)
	print(text)
	var r := FileAccess.open("user://selftest.txt", FileAccess.WRITE)
	r.store_string(text + "\n")
	r.close()
	a.quit(0 if _failed == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
