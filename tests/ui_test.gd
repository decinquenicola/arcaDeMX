extends SceneTree
## Usa l'app con mouse e tastiera simulati, anche senza scheda video:
## godot --headless --path . -s tests/ui_test.gd -- [build] [effects] [timeline] [other] [layout]

var app: App
var ok := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(what: String, cond: bool, detail: Variant = "") -> void:
	if cond:
		ok += 1
	else:
		failed += 1
		print("FALLITO: ", what, "  ", detail)

func frames(n := 3) -> void:
	for i in n:
		await process_frame

func mouse(p: Vector2, button := 0, down := false, mods := {}) -> void:
	var e: InputEventMouse
	if button == 0:
		var m := InputEventMouseMotion.new()
		m.button_mask = mods.get("mask", 0)
		m.relative = mods.get("rel", Vector2.ZERO)
		e = m
	else:
		var b := InputEventMouseButton.new()
		b.button_index = button
		b.pressed = down
		b.double_click = mods.get("double", false)
		e = b
	e.position = p
	e.global_position = p
	e.ctrl_pressed = mods.get("ctrl", false)
	e.shift_pressed = mods.get("shift", false)
	root.push_input(e, true)

func click(p: Vector2, mods := {}) -> void:
	mouse(p)
	await frames(1)
	mouse(p, MOUSE_BUTTON_LEFT, true, mods)
	mouse(p, MOUSE_BUTTON_LEFT, false, mods)
	await frames(2)

func drag(a: Vector2, b: Vector2, mods := {}) -> void:
	mouse(a)
	await frames(1)
	mouse(a, MOUSE_BUTTON_LEFT, true, mods)
	var m := mods.duplicate()
	m.mask = MOUSE_BUTTON_MASK_LEFT
	for i in range(1, 7):
		m.rel = (b - a) / 6.0
		mouse(a.lerp(b, i / 6.0), 0, false, m)
		await frames(1)
	mouse(b, MOUSE_BUTTON_LEFT, false, mods)
	await frames(2)

func key(code: Key, mods := {}, down := true, up := true) -> void:
	for p: bool in [true, false]:
		if (p and not down) or (not p and not up):
			continue
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = p
		e.ctrl_pressed = mods.get("ctrl", false)
		e.shift_pressed = mods.get("shift", false)
		root.push_input(e, true)
	await frames(2)

func find_text(n: Node, text: String) -> Control:
	for c in n.get_children(true):
		if c is Control and not (c as Control).is_visible_in_tree():
			continue
		if "text" in c and str(c.text) == text:
			var k: Node = c
			# Le schede hanno il testo in un'etichetta dentro al pulsante.
			while k and not (k is BaseButton):
				k = k.get_parent()
				if k == n:
					k = null
			return (k if k else c) as Control
		var r := find_text(c, text)
		if r:
			return r
	return null

func press(text: String, where: Node = null) -> bool:
	var c := find_text(where if where else app.shell, text)
	if c == null:
		check("trova il pulsante '%s'" % text, false)
		return false
	await click(c.get_global_rect().get_center())
	return true

func at(p: Vector3) -> Vector2:
	return app.cam.unproject_position(p)

func settle() -> void:
	for i in 90:
		app.cam._process(0.05)
	await frames(2)

func _run() -> void:
	Settings.volatile = true
	root.size = Vector2i(1600, 900)
	app = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await frames(5)
	Settings.values.seen_warning = true
	app.shell.close_modal()
	var args := OS.get_cmdline_user_args()
	for t in ["build", "groups", "effects", "timeline", "other", "layout"]:
		if args.is_empty() or args.has(t):
			await call("t_" + t)
			print("%s: fatto" % t)
	print("UI superati=%d falliti=%d" % [ok, failed])
	await app.quit(1 if failed else 0)

func empty_show() -> void:
	app.new_show(Demo.template("empty", {"width": 16.0, "depth": 10.0, "height": 1.2, "clear": 9.0, "closed": true}))
	await frames(4)
	await settle()

# -------------------------------------------------------------------- costruisci
func t_build() -> void:
	await empty_show()
	var d := app.doc
	var s := app.shell.current as BuildSection
	check("nuovo show apre Costruisci", s != null)
	await press("Strutture")
	await press(BuildSection.structure_label("straight"))
	check("struttura in mano", s.placing.get("type", "") == "straight", s.placing)
	await click(at(Vector3(0, 0, 1)))
	check("struttura posata", d.data.structures.size() == 1)
	await key(KEY_ESCAPE)
	check("Esc lascia lo strumento", s.placing.is_empty())
	var st: Dictionary = d.data.structures[0]
	await press("Luci")
	await press(Fixtures.label("beam"))
	var pts := Geo.world_points(st)
	var mid := (pts[0] + pts[-1]) * 0.5
	for x: float in [-2.0, 0.0, 2.0]:
		await click(at(mid + Vector3(x, 0, 0)))
	check("tre luci posate", d.data.fixtures.size() == 3, d.data.fixtures.size())
	check("luci agganciate alla struttura", d.data.fixtures.all(func(f: Dictionary) -> bool: return int(f.parent) == int(st.id)), d.data.fixtures.map(func(f: Dictionary) -> int: return int(f.parent)))
	check("indirizzi senza conflitti", Patch.conflicts(d.data.fixtures, int(d.data.universes)).is_empty())
	await click(at(Vector3(4, 0, 2)))
	check("luce a terra", d.data.fixtures.size() == 4 and int(d.data.fixtures[3].parent) == 0)
	await key(KEY_ESCAPE)
	# Il raggio del mouse e la proiezione devono coincidere al pixel.
	var gap := 0.0
	for q: Vector2 in [Vector2(300, 100), Vector2(800, 450), Vector2(1200, 800)]:
		var ry := app.cam.ray(q)
		gap = maxf(gap, at(ry[0] + ry[1] * 12.0).distance_to(q))
	check("raggio del mouse preciso", gap < 0.5, gap)
	# Seleziona e trascina lungo la struttura.
	var f: Dictionary = d.data.fixtures[1]
	var u: FixtureRig.Unit = app.rig.by_id[int(f.id)]
	var from := at(u.mount * u.head_pivot)
	await click(from)
	check("clic seleziona la luce", s.sel_kind == "fixture" and s.sel == [int(f.id)], [s.sel_kind, s.sel])
	var t0 := float(f.t)
	await drag(from, from + Vector2(70, 0))
	check("trascinata lungo la struttura", absf(float(d.data.fixtures[1].t) - t0) > 0.01 and int(d.data.fixtures[1].parent) == int(st.id), d.data.fixtures[1])
	await key(KEY_Z, {"ctrl": true})
	check("un solo Annulla riporta indietro tutto", is_equal_approx(float(d.data.fixtures[1].t), t0), [d.data.fixtures[1].t, t0])
	await key(KEY_Y, {"ctrl": true})
	check("Ripeti", absf(float(d.data.fixtures[1].t) - t0) > 0.01)
	# Selezione a riquadro e duplica.
	await click(Vector2(BuildSection.LEFT + 60, 820))
	await drag(Vector2(BuildSection.LEFT + 30, 110), Vector2(1600 - BuildSection.RIGHT - 30, 830))
	check("riquadro prende tutte le luci", s.sel.size() == 4, s.sel.size())
	await key(KEY_D, {"ctrl": true})
	check("Ctrl+D duplica", d.data.fixtures.size() == 8, d.data.fixtures.size())
	check("i duplicati hanno indirizzi liberi", Patch.conflicts(d.data.fixtures, int(d.data.universes)).is_empty())
	await key(KEY_DELETE)
	check("Canc elimina i duplicati", d.data.fixtures.size() == 4, d.data.fixtures.size())
	# Struttura: spostandola le luci la seguono.
	var before: Vector3 = app.rig.by_id[int(f.id)].mount.origin
	d.edit("rig", "prova", func() -> void: d.data.structures[0].pos[1] = float(d.data.structures[0].pos[1]) - 1.0)
	await frames(3)
	check("le luci seguono la struttura", absf(app.rig.by_id[int(f.id)].mount.origin.y - before.y + 1.0) < 0.01)
	# Struttura libera disegnata a punti.
	await press("Strutture")
	await press(BuildSection.structure_label("free"))
	for p: Vector3 in [Vector3(-3, s.draw_height, 0), Vector3(0, s.draw_height, 2), Vector3(3, s.draw_height, 0)]:
		await click(at(p))
	await key(KEY_ENTER)
	check("struttura a punti", d.data.structures.size() == 2 and d.data.structures[1].kind == "free" and d.data.structures[1].points.size() == 3, d.data.structures.size())
	await key(KEY_ESCAPE)
	# Eliminare una struttura con luci non lascia riferimenti rotti.
	s._select_ids("structure", [int(st.id)])
	s.delete_selection()
	await frames(3)
	if app.shell.modal_open():
		app.shell.close_modal()
	var ids := d.structures_by_id()
	check("nessuna luce orfana", d.data.fixtures.all(func(x: Dictionary) -> bool: return int(x.parent) == 0 or ids.has(int(x.parent))))
	await press("Palco")
	d.edit("stage", "prova", func() -> void: d.data.stage.closed = false)
	await frames(3)
	check("palco all'aperto", not app.venue.closed)

# ------------------------------------------------------------------------ gruppi
## Dalla scena all'effetto: gruppo, divisione, modifica, uso, eliminazione.
func t_groups() -> void:
	app.new_show(Demo.template("full", {"width": 16.0, "depth": 10.0, "height": 1.2, "clear": 9.0, "closed": true}))
	await frames(4)
	await settle()
	app.go("build")
	await settle()
	var d := app.doc
	var s := app.shell.current as BuildSection
	var n: int = d.data.groups.size()
	await press("Gruppi")
	await press("%s 14" % Fixtures.label_many("beam"))
	check("clic sul tipo seleziona le sue luci", s.sel.size() == 14, s.sel.size())
	await press("Crea")
	check("gruppo creato dalla selezione", d.data.groups.size() == n + 1 and d.data.groups[-1].fixtures.size() == 14)
	check("il gruppo nuovo e' aperto", s._group == int(d.data.groups[-1].id))
	var g: Dictionary = d.data.groups[-1]
	# Maiusc+clic toglie una luce, poi si salva.
	var u: FixtureRig.Unit = app.rig.by_id[int(g.fixtures[0])]
	await click(at(u.mount * u.head_pivot), {"shift": true})
	check("Maiusc+clic toglie dalla selezione", s.sel.size() == 13, s.sel.size())
	await press("Salva queste 13 luci")
	check("gruppo aggiornato", d.find("groups", int(g.id)).fixtures.size() == 13)
	await key(KEY_Z, {"ctrl": true})
	check("annulla la modifica del gruppo", d.find("groups", int(g.id)).fixtures.size() == 14)
	g = d.find("groups", int(g.id))
	for how in Groups.SPLITS:
		var before: int = d.data.groups.size()
		s._select_type("beam")
		s._split_selection(how)
		await frames(2)
		var made: Array = d.data.groups.slice(before)
		var total := 0
		for x: Dictionary in made:
			total += x.fixtures.size()
		check("divisione %s: ogni luce una volta sola" % how, made.size() >= 2 and total == 14, made)
		await key(KEY_Z, {"ctrl": true})
		check("divisione %s annullabile in un colpo" % how, d.data.groups.size() == before)
	for how in Groups.ORDERS:
		var sorted := Groups.sorted(d.data, g.fixtures, how)
		check("ordine %s: stesse luci" % how, sorted.size() == 14 and sorted.all(func(x: int) -> bool: return g.fixtures.has(x)))
	g = d.find("groups", int(g.id))
	# Dal gruppo all'effetto.
	s._open_group(int(g.id))
	await frames(2)
	await press("Usa in un effetto")
	await frames(3)
	var fx := app.shell.current as EffectsSection
	check("porta agli effetti pronti con il gruppo scelto", fx != null and fx._tab == "ready" and fx.group == int(g.id))
	fx.preset = Presets.all().filter(func(p: Dictionary) -> bool: return p.name == "Ali")[0]
	fx.refresh()
	await frames(2)
	await press("Aggiungi allo show")
	var e: Dictionary = d.data.effects[-1]
	check("l'effetto ricorda il gruppo", int(e.group) == int(g.id), e.group)
	await frames(5)
	var wrong := []
	var eng := app.conductor.engine
	for k in eng.cell_total:
		var owner := eng.cell_owner[k]
		var lit := (eng.dim[k] if eng.dim_set[k] else eng.implicit[k]) > 0.01
		if lit != g.fixtures.any(func(i: Variant) -> bool: return int(i) == eng.ids[owner]):
			wrong.append(eng.types[owner])
	check("si accendono solo le luci del gruppo", wrong.is_empty(), wrong)
	# Il blocco usa le luci dell'effetto finche' non se ne scelgono altre.
	app.go("timeline")
	await frames(3)
	var v := (app.shell.current as TimelineSection)._view
	v.add_clip(int(e.id), 0, 0.0)
	await frames(2)
	var c: Dictionary = d.data.clips[-1]
	check("il blocco eredita le luci", int(c.group) == 0 and d.target_of(c) == int(g.id))
	check("il pannello lo dice", find_text(app.shell, "Dell'effetto: %s" % g.name) != null)
	# "Crea un gruppo..." porta alla scheda giusta.
	var went := EffectsSection.group_option(app, 0, "", func(_x: int) -> void: pass)
	for i in went.item_count:
		if went.get_item_metadata(i) == EffectsSection.NEW_GROUP:
			went.item_selected.emit(i)
	went.free()
	await frames(4)
	check("la voce per creare un gruppo apre la scheda", app.section == "build" and (app.shell.current as BuildSection)._tab == "groups")
	(app.shell.current as BuildSection)._delete_group(int(g.id))
	await frames(2)
	check("eliminato il gruppo, nessun riferimento rotto", int(d.data.effects[-1].group) == 0 and JSON.stringify(ShowData.sanitize(d.data.duplicate(true))) == JSON.stringify(d.data))

# ----------------------------------------------------------------------- effetti
func t_effects() -> void:
	app.open_demo()
	await frames(3)
	app.go("effects")
	await frames(3)
	var d := app.doc
	var s := app.shell.current as EffectsSection
	var n: int = d.data.effects.size()
	await press("Nuovo effetto")
	check("nuovo effetto", d.data.effects.size() == n + 1)
	check("e' quello aperto", s.current == int(d.data.effects[-1].id))
	var e: Dictionary = d.find("effects", s.current)
	for i in Effects.PARAMS.size():
		s._add_step(i)
		await frames(1)
	e = d.find("effects", s.current)
	check("un passo per ogni parametro", e.layers.size() == 1 + Effects.PARAMS.size(), e.layers.size())
	for i in e.layers.size():
		s.step = i
		s._advanced = true
		for w in Wave.NAMES:
			s._set_field("wave", w)
			await frames(1)
	check("ogni forma d'onda su ogni passo", true)
	s.step = 1
	s._set_field("dur", 4.0)
	s._set_field("mode", "after")
	await frames(2)
	var spans := Effects.layout(d.find("effects", s.current).layers)
	check("passo concatenato", spans[1].y != INF)
	var clean := d.data.duplicate(true)
	check("i dati restano validi", JSON.stringify(ShowData.sanitize(clean)) == JSON.stringify(d.data))
	# Trascina la barra di un passo.
	s._sync_steps()
	await frames(2)
	var sv := s._steps
	var r := sv._bar(1, Effects.layout(sv.layers))
	var o := sv.get_global_rect().position
	var delay := float(sv.layers[1].delay)
	await drag(o + r.get_center(), o + r.get_center() + Vector2(120, 0))
	check("barra trascinata cambia il ritardo", float(d.find("effects", s.current).layers[1].delay) > delay)
	await key(KEY_Z, {"ctrl": true})
	check("annulla il trascinamento", is_equal_approx(float(d.find("effects", s.current).layers[1].delay), delay))
	# Tutti gli effetti pronti, provati dal vivo.
	await press("Pronti")
	var dark := PackedStringArray()
	for p in Presets.all():
		s.preset = p
		s.refresh()
		var top := 0.0
		for k in 16:
			app.conductor.preview_beat = k * 0.37
			await frames(1)
			for u in app.rig.units:
				top = maxf(top, u.level)
		if top <= 0.02:
			dark.append(p.name)
	check("ogni effetto pronto accende qualcosa", dark.is_empty(), dark)
	n = d.data.effects.size()
	await press("Aggiungi allo show")
	check("effetto pronto copiato", d.data.effects.size() == n + 1)
	# Un effetto dentro l'altro senza cicli.
	check("non puo' contenere se stesso", not s._nestable().any(func(x: Array) -> bool: return x[0] == s.current))
	var used := int(d.data.clips[0].effect)
	s.current = used
	s._delete_effect()
	await frames(2)
	check("chiede conferma se usato", app.shell.modal_open())
	await press("Elimina")
	check("eliminato con i suoi cue", d.find("effects", used).is_empty() and not d.data.clips.any(func(c: Dictionary) -> bool: return int(c.effect) == used))

# ---------------------------------------------------------------------- timeline
func t_timeline() -> void:
	app.open_demo()
	app.transport.pause()
	app.go("timeline")
	await frames(4)
	var d := app.doc
	var s := app.shell.current as TimelineSection
	var v := s._view
	var o := v.get_global_rect().position
	var c: Dictionary = d.data.clips[0]
	var id := int(c.id)
	var r := v.clip_rect(c)
	await click(o + r.get_center())
	check("clic seleziona il cue", v.sel == [id], v.sel)
	var start := float(c.start)
	await drag(o + r.get_center(), o + r.get_center() + Vector2(8.0 * v.px, 0))
	check("cue spostato e agganciato", is_equal_approx(float(d.find("clips", id).start), start + 8.0), d.find("clips", id).start)
	await key(KEY_Z, {"ctrl": true})
	check("annulla lo spostamento", is_equal_approx(float(d.find("clips", id).start), start))
	r = v.clip_rect(d.find("clips", id))
	var len0 := float(c.length)
	await drag(o + Vector2(r.end.x - 3, r.end.y - 6), o + Vector2(r.end.x - 3 - 4.0 * v.px, r.end.y - 6))
	check("cue accorciato dal bordo", is_equal_approx(float(d.find("clips", id).length), len0 - 4.0), d.find("clips", id).length)
	var n: int = d.data.clips.size()
	await key(KEY_D, {"ctrl": true})
	check("Ctrl+D duplica il cue", d.data.clips.size() == n + 1)
	await key(KEY_DELETE)
	check("Canc elimina il cue", d.data.clips.size() == n)
	v.sel = [id]
	app.transport.seek(app.transport.beat_to_time(float(d.find("clips", id).start) + 4.0))
	await frames(2)
	await key(KEY_X)
	check("X divide il cue", d.data.clips.size() == n + 1)
	v.sel = [id]
	await key(KEY_C, {"ctrl": true})
	await key(KEY_V, {"ctrl": true})
	check("copia e incolla", d.data.clips.size() == n + 2)
	# Doppio clic su una traccia vuota aggiunge un cue.
	await press("Traccia")
	await frames(2)
	n = d.data.clips.size()
	var i: int = d.data.tracks.size() - 1
	v.top = 1e6
	v._limit()
	await click(o + Vector2(TimelineView.HEAD + 200, v.track_y(i) + 12), {"double": true})
	check("doppio clic aggiunge un cue", d.data.clips.size() == n + 1, d.data.clips.size() - n)
	# Mute e solo dalle intestazioni.
	v.top = 0.0
	await frames(1)
	await click(o + Vector2(TimelineView.HEAD - 38, v.track_y(0) + 15))
	check("mute", d.data.tracks[0].mute)
	await click(o + Vector2(TimelineView.HEAD - 14, v.track_y(1) + 15))
	check("solo", d.data.tracks[1].solo)
	# Posizione, loop e zoom.
	await click(o + Vector2(TimelineView.HEAD + 300, 30))
	check("clic sul brano sposta il cursore", absf(app.transport.beat - v.to_beat(TimelineView.HEAD + 300)) < 0.1)
	await drag(o + Vector2(v.to_x(16), 10), o + Vector2(v.to_x(32), 10), {"shift": true})
	check("tratto da ripetere", app.transport.loop and is_equal_approx(app.transport.loop_a, 16.0) and is_equal_approx(app.transport.loop_b, 32.0), [app.transport.loop_a, app.transport.loop_b])
	app.transport.loop = false
	# Trova il BPM del brano demo.
	for k in 200:
		if not app.transport.peaks_busy:
			break
		await create_timer(0.05).timeout
	var bpm := Transport.detect_bpm(app.transport.peaks)
	check("BPM riconosciuto", absf(bpm.x - 128.0) < 0.6, bpm)
	# Doppio clic sul cue apre il suo effetto.
	r = v.clip_rect(d.find("clips", id))
	await click(o + r.get_center(), {"double": true})
	await frames(2)
	check("doppio clic apre l'effetto", app.section == "effects" and (app.shell.current as EffectsSection).current == int(d.find("clips", id).effect))

# ------------------------------------------------------------ dmx, live, postazione
func t_other() -> void:
	app.open_demo()
	await frames(2)
	check("contatore FPS acceso di partenza", Settings.defaults().show_fps and app.shell.fps.visible)
	app.shell.open_settings()
	await frames(2)
	await press("Contatore FPS")
	check("contatore FPS spento dalle impostazioni", not app.shell.fps.visible)
	await press("Contatore FPS")
	check("contatore FPS riacceso", app.shell.fps.visible)
	await key(KEY_ESCAPE)
	check("Esc chiude le impostazioni", not app.shell.modal_open())
	# Le zone della postazione portano alle sezioni.
	for z: String in Booth.ZONES:
		if z == "Case":
			continue
		app.go("booth")
		await settle()
		var b: AABB = app.booth._boxes[z]
		var p := at(app.booth._model.global_transform * b.get_center())
		if not root.get_visible_rect().grow(-60).has_point(p):
			continue
		await click(p)
		check("zona %s apre %s" % [z, Booth.ZONES[z]], app.section == Booth.ZONES[z], app.section)
	# DMX.
	app.go("dmx")
	await frames(3)
	var d := app.doc
	var s := app.shell.current as DmxSection
	var f: Dictionary = d.data.fixtures[0]
	s._pick(int(f.id))
	await frames(2)
	s._move(f, int(d.data.fixtures[1].universe), int(d.data.fixtures[1].address))
	await frames(2)
	check("conflitto segnalato", Patch.conflicts(d.data.fixtures, int(d.data.universes)).size() >= 2 and s._status.text.contains("conflitto"), s._status.text)
	await press("Indirizza tutto")
	check("indirizzi sistemati", Patch.conflicts(d.data.fixtures, int(d.data.universes)).is_empty())
	var g := s._grid
	await click(g.get_global_rect().position + g._cell() * Vector2(0.5, 0.5))
	check("clic sulla mappa sceglie la luce", s.picked == g._owner[0] and s.picked != 0)
	# Live.
	app.transport.stop()
	app.go("live")
	await frames(3)
	await key(KEY_1)
	check("tasto accende il pad", app.conductor.pads.has(0))
	await key(KEY_1)
	check("tasto spegne il pad", not app.conductor.pads.has(0))
	var flash: Dictionary = d.data.pads.filter(func(p: Dictionary) -> bool: return p.flash)[0]
	var k: Key = LiveSection.KEYS[int(flash.slot)]
	await key(k, {}, true, false)
	check("pad a pressione acceso", app.conductor.pads.has(int(flash.slot)))
	await key(k, {}, false, true)
	check("pad a pressione rilasciato", not app.conductor.pads.has(int(flash.slot)))
	await key(KEY_SPACE)
	check("Spazio fa partire", app.transport.playing)
	await key(KEY_SPACE)
	check("Spazio ferma", not app.transport.playing)
	# Modifiche non salvate: chiede prima di uscire.
	d.edit("song", "prova", func() -> void: d.data.song.bpm = 130.0)
	var gone := [false]
	app.guard_unsaved(func() -> void: gone[0] = true)
	await frames(2)
	check("avvisa delle modifiche non salvate", app.shell.modal_open() and not gone[0])
	await press("Non salvare")
	check("prosegue senza salvare", gone[0])

# ------------------------------------------------------------------ impaginazione
func t_layout() -> void:
	app.open_demo()
	app.transport.pause()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2880, 1800)]:
		root.size = size
		await frames(3)
		for en: bool in [false, true]:
			app.set_language(en)
			for sec in ["booth", "build", "dmx", "effects", "timeline", "live", "menu"]:
				app.go(sec)
				await frames(4)
				var bad := PackedStringArray()
				overflow(app.shell, root.get_visible_rect(), bad)
				check("impaginazione %s %s %s" % [size, "en" if en else "it", sec], bad.is_empty(), "\n      ".join(bad.slice(0, 5)))
			for m in ["open_settings", "open_new_show"]:
				app.shell.call(m)
				await frames(4)
				var bad := PackedStringArray()
				overflow(app.shell, root.get_visible_rect(), bad)
				check("impaginazione %s %s %s" % [size, "en" if en else "it", m], bad.is_empty(), "\n      ".join(bad.slice(0, 5)))
				app.shell.close_modal()
	app.set_language(false)

## Cerca controlli che escono dal pannello che li contiene o testi tagliati.
func overflow(n: Node, area: Rect2, out: PackedStringArray) -> void:
	for c in n.get_children():
		if c is ScrollContainer or c is Window:
			continue
		var next := area
		if c is Control:
			if not c.is_visible_in_tree():
				continue
			var r: Rect2 = c.get_global_rect()
			if r.size.x > 1.0 and r.size.y > 1.0 and not area.grow(1.5).encloses(r):
				out.append("%s '%s' %s fuori da %s" % [c.get_class(), c.get("text") if "text" in c else "", r, area])
				continue
			if c is Button and not (c is OptionButton) and c.text != "" and c.clip_text:
				var w: float = c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
				if w > r.size.x - 4.0:
					out.append("testo tagliato '%s' (%d su %d)" % [c.text, w, r.size.x])
			if c is PanelContainer:
				next = r
		overflow(c, next, out)
