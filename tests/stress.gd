extends "res://tests/ui_test.gd"
## Casi limite: godot --headless --path . -s tests/stress.gd

const DIR := "user://stress"

func _run() -> void:
	Settings.volatile = true
	root.size = Vector2i(1600, 900)
	app = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await frames(4)
	Settings.values.seen_warning = true
	app.shell.close_modal()
	DirAccess.make_dir_recursive_absolute(DIR)
	await audio()
	await huge()
	await files()
	await autosave()
	await tempo()
	for n in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + n)
	DirAccess.remove_absolute(DIR)
	print("STRESS superati=%d falliti=%d" % [ok, failed])
	await app.quit(1 if failed else 0)

func put(name: String, bytes: PackedByteArray) -> String:
	var f := FileAccess.open(DIR + "/" + name, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return DIR + "/" + name

func wav(rate: int, channels: int, bits: int, secs: float) -> PackedByteArray:
	var n := int(rate * secs)
	var ba := channels * bits / 8
	var o := StreamPeerBuffer.new()
	o.put_data("RIFF".to_ascii_buffer())
	o.put_u32(36 + n * ba)
	o.put_data("WAVEfmt ".to_ascii_buffer())
	o.put_u32(16)
	o.put_u16(1)
	o.put_u16(channels)
	o.put_u32(rate)
	o.put_u32(rate * ba)
	o.put_u16(ba)
	o.put_u16(bits)
	o.put_data("data".to_ascii_buffer())
	o.put_u32(n * ba)
	for i in n:
		# Un colpo ogni mezzo secondo: 120 BPM.
		var t := fmod(i / float(rate), 0.5)
		var v := sin(t * 400.0) * exp(-t * 30.0) * 0.8
		for c in channels:
			if bits == 16:
				o.put_16(int(v * 32000))
			elif bits == 8:
				o.put_u8(int(v * 120) + 128)
			else:
				var k := int(v * 8000000) & 0xFFFFFF
				o.put_u8(k & 255)
				o.put_u8((k >> 8) & 255)
				o.put_u8(k >> 16)
	return o.data_array

func audio() -> void:
	app.new_show(Demo.template("base", {"width": 16.0, "depth": 10.0, "height": 1.2, "clear": 9.0, "closed": true}))
	for t: Array in [[44100, 2, 16], [48000, 1, 16], [22050, 1, 8], [48000, 2, 24]]:
		var p := put("w%d_%d_%d.wav" % t, wav(t[0], t[1], t[2], 3.0))
		check("WAV %s" % [t], app.import_song(p) and absf(app.doc.data.song.length - 3.0) < 0.1, app.doc.data.song.length)
		await frames(3)
	# MP3 minimo: fotogrammi MPEG-1 Layer III muti a 128 kbit/s.
	var mp3 := PackedByteArray()
	for i in 200:
		var fr := PackedByteArray([0xFF, 0xFB, 0x90, 0x00])
		fr.resize(417)
		mp3.append_array(fr)
	check("MP3", app.import_song(put("muto.mp3", mp3)) and app.doc.data.song.length > 4.0, app.doc.data.song.length)
	await frames(3)
	var before: String = app.doc.data.song.file
	check("audio vuoto rifiutato", not app.import_song(put("vuoto.mp3", PackedByteArray())))
	check("WAV troncato gestito", typeof(app.import_song(put("rotto.wav", wav(44100, 2, 16, 0.2).slice(0, 30)))) == TYPE_BOOL)
	check("OGG finto rifiutato", not app.import_song(put("finto.ogg", "non sono audio".to_utf8_buffer())))
	check("formato sconosciuto rifiutato", not app.import_song(put("x.flac", PackedByteArray([1, 2, 3]))))
	check("file mancante rifiutato", not app.import_song(DIR + "/manca.ogg"))
	check("il brano di prima resta", app.doc.data.song.file == before or app.songs.has(app.doc.data.song.file))
	app.transport.play()
	await create_timer(0.5).timeout
	app.transport.stop()
	check("brani in memoria limitati alla cronologia", app.songs.size() <= 7, app.songs.size())

func huge() -> void:
	app.new_show(Demo.template("empty", {"width": 40.0, "depth": 24.0, "height": 2.0, "clear": 18.0, "closed": true}))
	var d := app.doc
	d.edit("all", "stress", func() -> void:
		d.data.universes = 16
		for i in ShowData.MAX_FIXTURES:
			var f := ShowData.new_fixture(d.data, Fixtures.ORDER[i % Fixtures.ORDER.size()])
			f.pos = [(i % 40) - 20.0, 0.0, int(i / 40.0) - 8.0]
			d.data.fixtures.append(f)
		Patch.auto(d.data.fixtures)
		for p in Presets.all():
			d.data.effects.append(Presets.instance(p, ShowData.take_id(d.data)))
		for i in 200:
			d.data.clips.append(ShowData.new_clip(d.data, int(d.data.tracks[i % d.data.tracks.size()].id), int(d.data.effects[i % d.data.effects.size()].id), i * 2.0, 8.0)))
	await frames(5)
	check("600 luci in scena", app.rig.units.size() == ShowData.MAX_FIXTURES, app.rig.units.size())
	check("nessun conflitto", Patch.conflicts(d.data.fixtures, 16).is_empty())
	var worst := 0.0
	app.transport.play()
	for i in 60:
		await frames(1)
		worst = maxf(worst, app.script_ms)
	print("  600 luci: calcolo fino a %.1f ms per fotogramma" % worst)
	for s in ["build", "dmx", "effects", "timeline", "live", "booth"]:
		var t := Time.get_ticks_msec()
		app.go(s)
		await frames(2)
		var took := Time.get_ticks_msec() - t
		check("sezione %s con 600 luci in %d ms" % [s, took], took < 900)
	var t := Time.get_ticks_msec()
	d.edit("rig", "stress", func() -> void: d.data.fixtures[0].pan = 10.0)
	await frames(2)
	print("  modifica con 600 luci: %d ms" % (Time.get_ticks_msec() - t))
	app.go("build")
	await frames(2)
	(app.shell.current as BuildSection)._select_ids("fixture", d.data.fixtures.map(func(f: Dictionary) -> int: return int(f.id)))
	(app.shell.current as BuildSection).duplicate_selection()
	await frames(2)
	check("il limite di luci regge", d.data.fixtures.size() == ShowData.MAX_FIXTURES, d.data.fixtures.size())
	(app.shell.current as BuildSection).delete_selection()
	await frames(3)
	check("eliminate tutte insieme", d.data.fixtures.is_empty(), d.data.fixtures.size())
	app.undo()
	await frames(3)
	check("e recuperate con un Annulla", d.data.fixtures.size() == ShowData.MAX_FIXTURES)

func files() -> void:
	app.open_demo()
	await frames(2)
	var good := DIR + "/a b è ü.arcademx"
	check("nome con spazi e accenti", app._save_to(good, Callable()) and app.open_path(good))
	var bytes := FileAccess.get_file_as_bytes(good)
	for cut: float in [0.0, 0.1, 0.5, 0.98]:
		check("progetto troncato al %d%%" % int(cut * 100), not app.open_path(put("t.arcademx", bytes.slice(0, int(bytes.size() * cut)))))
	check("lo show aperto resta intatto", app.doc.data.fixtures.size() == 120)
	check("cartella inesistente: errore gestito", not app._save_to("Z:/non/esiste/x.arcademx", Callable()))
	check("dopo l'errore il percorso resta quello buono", app.doc.path == good, app.doc.path)

func autosave() -> void:
	app.open_demo()
	await frames(2)
	app.doc.edit("song", "prova", func() -> void: app.doc.data.song.bpm = 99.0)
	app.autosave_now()
	if app._autosave_task >= 0:
		WorkerThreadPool.wait_for_task_completion(app._autosave_task)
		app._autosave_task = -1
	check("salvataggio automatico scritto", app.has_autosave())
	app.new_show(Demo.template("empty", {"width": 16.0, "depth": 10.0, "height": 1.2, "clear": 9.0, "closed": true}))
	app.recover_autosave()
	await frames(2)
	check("recupero dopo un arresto", is_equal_approx(app.doc.data.song.bpm, 99.0) and app.doc.dirty and app.song_bytes().size() > 1000)
	app.drop_autosave()
	check("salvataggio automatico rimosso", not app.has_autosave())

func tempo() -> void:
	app.open_demo()
	var tr := app.transport
	for b: float in [40.0, 220.0, 128.0]:
		app.doc.edit("song", "bpm", func() -> void: app.doc.data.song.bpm = b)
		await frames(2)
		tr.play()
		tr.seek(1e9)
		await frames(3)
		tr.seek(-1e9)
		await frames(3)
		check("salti estremi a %d BPM" % int(b), is_finite(tr.time) and is_finite(tr.beat), tr.time)
	tr.loop_a = 4.0
	tr.loop_b = 4.5
	tr.loop = true
	tr.seek(tr.beat_to_time(4.0))
	tr.play()
	for i in 40:
		await frames(1)
	check("ripetizione cortissima", tr.beat >= 3.9 and tr.beat <= 4.8, tr.beat)
	tr.loop = false
	tr.stop()
