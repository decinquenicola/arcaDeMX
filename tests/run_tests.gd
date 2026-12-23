extends SceneTree
## Test automatici del nucleo. Uso:
## godot --headless --path . -s tests/run_tests.gd [-- nome_gruppo ...]

var passed := 0
var failed := 0
var current := ""


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL [%s] %s" % [current, what])


func near(a: float, b: float, what: String, eps := 0.001) -> void:
	ok(absf(a - b) <= eps, "%s: atteso %s, ottenuto %s" % [what, b, a])


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for m in get_method_list():
		var n: String = m.name
		if n.begins_with("test_") and (only.is_empty() or only.has(n.trim_prefix("test_"))):
			current = n.trim_prefix("test_")
			var before := passed + failed
			call(n)
			ok(passed + failed > before, "il test non ha controllato nulla")
	print("TEST superati=%d falliti=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


# ------------------------------------------------------------------ strumenti
func rig(types: Array, spacing := 1.0) -> Dictionary:
	var d := ShowData.new_show()
	for i in types.size():
		var f := ShowData.new_fixture(d, types[i])
		f.pos = [(i - (types.size() - 1) / 2.0) * spacing, 0.0, 0.0]
		f.tilt = 30.0
		d.fixtures.append(f)
	d.universes = Patch.auto(d.fixtures)
	return d


func effect(d: Dictionary, layers: Array, length := 0.0) -> int:
	var e := Effects.default_effect(ShowData.take_id(d), "e")
	e.layers = layers
	e.length = length
	d.effects.append(e)
	return e.id


func layer(param: String, over := {}) -> Dictionary:
	var l := Effects.default_layer(param)
	l.merge(over, true)
	return l


func run(d: Dictionary, id: int, beat: float, weight := 1.0, gain := 1.0, group := 0) -> FxEngine:
	var e := FxEngine.new()
	e.compile(d)
	e.begin()
	e.apply(id, beat, weight, gain, group)
	return e


# ----------------------------------------------------------------------- onde
func test_wave() -> void:
	var none := PackedVector2Array()
	near(Wave.sample(Wave.SINE, 0.0, 0.5, 0, none), 0.0, "seno a 0")
	near(Wave.sample(Wave.SINE, 0.5, 0.5, 0, none), 1.0, "seno a meta'")
	near(Wave.sample(Wave.TRIANGLE, 0.25, 0.5, 0, none), 0.5, "triangolo")
	near(Wave.sample(Wave.SQUARE, 0.2, 0.25, 0, none), 1.0, "quadra accesa")
	near(Wave.sample(Wave.SQUARE, 0.3, 0.25, 0, none), 0.0, "quadra spenta")
	near(Wave.sample(Wave.RAMP_UP, -0.25, 0.5, 0, none), 0.75, "rampa con fase negativa")
	for kind in Wave.NAMES.size():
		for k in 200:
			var v := Wave.sample(kind, k * 0.0737 - 5.0, 0.3, k, PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.6, 1.0)]))
			if v < -0.0001 or v > 1.0001 or not is_finite(v):
				ok(false, "%s fuori scala: %s" % [Wave.NAMES[kind], v])
	var c := PackedVector2Array([Vector2(0.25, 0.0), Vector2(0.75, 1.0)])
	near(Wave.sample_curve(c, 0.5), 0.5, "curva a meta'")
	near(Wave.sample_curve(c, 0.0), 0.5, "la curva si raccorda tra fine e inizio")
	near(Wave.sample_curve(c, 0.9999), 0.5, "curva continua a fine ciclo", 0.01)
	ok(Wave.hash01(3, 4) == Wave.hash01(3, 4) and Wave.hash01(3, 4) != Wave.hash01(4, 3), "casuale ripetibile")


# -------------------------------------------------------------------- effetti
func test_wave_travels() -> void:
	var d := rig(["par", "par", "par", "par"])
	var id := effect(d, [layer("dimmer", {"period": 4.0, "spread": 1.0})])
	var e := run(d, id, 2.0)
	near(e.dim[0], 1.0, "prima luce al massimo a meta' ciclo")
	near(e.dim[2], 0.0, "terza luce in opposizione")
	e = run(d, id, 3.0)
	near(e.dim[1], 1.0, "l'onda si sposta sulla seconda luce")
	var back := effect(d, [layer("dimmer", {"period": 4.0, "direction": "backward"})])
	near(run(d, back, 1.0).dim[1], 1.0, "direzione inversa")
	var secs := effect(d, [layer("dimmer", {"period": 1.0, "unit": "sec", "spread": 0.0})])
	near(run(d, secs, 1.0).dim[0], 1.0, "periodo in secondi (120 BPM: 1 battuta = 0,5 s)")
	var fixed := effect(d, [layer("dimmer", {"period": 0.0, "wave": "ramp_up"})])
	near(run(d, fixed, 50.0).dim[1], 0.75, "periodo 0 = disegno fermo")


func test_symmetry() -> void:
	for n in [2, 3, 4, 5, 6, 7, 12]:
		var types := []
		for i in n:
			types.append("beam")
		var d := rig(types)
		var id := effect(d, [layer("dimmer", {"symmetry": "mirror"}), layer("pan", {"symmetry": "mirror", "lo": 20.0, "hi": 20.0})])
		var e := run(d, id, 0.7)
		for i in n:
			near(e.dim[i], e.dim[n - 1 - i], "specchio con %d luci, luce %d" % [n, i])
			if i != n - 1 - i:
				near(e.pan[i], -e.pan[n - 1 - i], "pan specchiato con %d luci" % n)


## Ali: destra e sinistra identiche, fasci verso l'esterno, onda dal centro in fuori.
func test_wings() -> void:
	var d := rig(["beam", "beam", "beam", "beam", "beam", "beam", "beam", "beam", "beam", "beam"])
	# Una seconda fila appesa, in ordine sparso: deve muoversi con la prima.
	var s := ShowData.new_structure(d, "straight")
	s.pos = [0.0, 7.0, -2.0]
	s.length = 9.0
	d.structures.append(s)
	for t: float in [9.0, 0.0, 6.0, 3.0]:
		var f := ShowData.new_fixture(d, "beam")
		f.parent = s.id
		f.t = t
		d.fixtures.append(f)
	var preset: Dictionary = Presets.all().filter(func(p: Dictionary) -> bool: return p.name == "Ali")[0]
	d.effects.append(Presets.instance(preset, ShowData.take_id(d)))
	var id: int = d.effects[-1].id
	var peak := {}
	for k in 160:
		var e := run(d, id, 16.0 + k * 0.05)
		for i in 5:
			var a := Geo.beam_dir(e.mounts[i], e.pan[i], e.tilt[i])
			var b := Geo.beam_dir(e.mounts[9 - i], e.pan[9 - i], e.tilt[9 - i])
			ok(a.distance_to(Vector3(-b.x, b.y, b.z)) < 0.001, "ali specchiate, coppia %d" % i)
			ok(a.x < 0.0, "l'ala sinistra guarda a sinistra")
			if e.tilt[i] > peak.get(i, Vector2(-999.0, 0.0)).x:
				peak[i] = Vector2(e.tilt[i], k * 0.05)
		near(e.tilt[10], e.tilt[11], "fila appesa: estremi insieme")
		near(e.tilt[0], e.tilt[10], "file diverse, stessa distanza dal centro: stesso movimento")
	for i in 4:
		ok(fposmod(peak[i].y - peak[i + 1].y, 8.0) > 0.2 and fposmod(peak[i].y - peak[i + 1].y, 8.0) < 2.0, "l'onda arriva prima alla luce piu' al centro (%d)" % i)
	var odd := rig(["beam", "beam", "beam"])
	odd.effects.append(Presets.instance(preset, ShowData.take_id(odd)))
	near(run(odd, odd.effects[0].id, 1.0).pan[1], 0.0, "la luce al centro resta in asse")


## Luci scelte nell'effetto, nel blocco e nel singolo passo.
func test_targets() -> void:
	var d := rig(["beam", "wash", "par", "beam", "bar"])
	var g := {"id": ShowData.take_id(d), "name": "miei", "fixtures": [d.fixtures[2].id, d.fixtures[3].id]}
	d.groups.append(g)
	var on := func(e: FxEngine) -> Array:
		var out := []
		for i in e.count:
			var c := e.cell_start[i]
			if (e.dim[c] if e.dim_set[c] else e.implicit[c]) > 0.01:
				out.append(i)
		return out
	var id := effect(d, [layer("dimmer", {"wave": "const"})])
	ok(on.call(run(d, id, 1.0)) == [0, 1, 2, 3, 4], "senza scelta: tutte le luci")
	d.effects[0].group = -1
	ok(on.call(run(d, id, 1.0)) == [0, 3], "effetto solo per un tipo")
	d.effects[0].group = g.id
	ok(on.call(run(d, id, 1.0)) == [2, 3], "effetto solo per un gruppo")
	ok(on.call(run(d, id, 1.0, 1.0, 1.0, -3)) == [1], "il blocco puo' cambiare le luci")
	ok(on.call(run(d, id, 1.0, 1.0, 1.0, Effects.ALL)) == [0, 1, 2, 3, 4], "il blocco puo' chiedere tutte le luci")
	var split := effect(d, [layer("dimmer", {"wave": "const", "group": -1}), layer("color", {"wave": "const", "group": -3, "colors": ["#ff0000"]})])
	var e := run(d, split, 1.0)
	ok(on.call(e) == [0, 1, 3], "ogni passo accende le sue luci")
	near(e.green[1], 0.0, "colore solo sulle wash")
	near(e.green[0], 1.0, "i beam restano bianchi")
	var move := effect(d, [layer("tilt")])
	ok(on.call(run(d, move, 1.0)) == [0, 1, 3], "un movimento accende solo le teste mobili")
	# Un effetto inserito in un altro porta con se' le sue luci.
	var outer := effect(d, [layer("effect", {"ref": id})])
	ok(on.call(run(d, outer, 1.0)) == [2, 3], "effetto inserito: usa le proprie luci")
	d.effects[-1].layers[0].group = -3
	ok(on.call(run(d, outer, 1.0)) == [1], "il passo ha la precedenza")
	var twice := effect(d, [layer("effect", {"ref": move, "group": -1}), layer("effect", {"ref": move, "group": -3})])
	ok(on.call(run(d, twice, 1.0)) == [0, 1, 3], "stesso effetto inserito due volte su luci diverse")
	# File della 0.1.0: l'effetto non ha luci proprie, il blocco a 0 vale tutte.
	var old := d.duplicate(true)
	old.version = 1
	for x: Dictionary in old.effects:
		x.erase("group")
	old = ShowData.sanitize(old)
	ok(old.effects[0].group == 0 and on.call(run(old, id, 1.0)) == [0, 1, 2, 3, 4], "file vecchi: come prima")
	d.effects[0].group = 987654
	ok(ShowData.sanitize(d).effects[0].group == 0, "gruppo inesistente: tutte le luci")


func test_chain() -> void:
	var d := rig(["par"])
	var a := layer("dimmer", {"wave": "const", "hi": 0.4, "dur": 2.0})
	var b := layer("dimmer", {"wave": "const", "hi": 0.9, "dur": 2.0, "mode": "after"})
	var c := layer("dimmer", {"wave": "const", "hi": 0.6, "dur": 1.0, "mode": "after", "delay": 1.0})
	var id := effect(d, [a, b, c])
	near(Effects.cycle_length(d.effects[0]), 6.0, "durata catena")
	for t: Array in [[0.5, 0.4], [1.99, 0.4], [2.01, 0.9], [4.5, 0.0], [5.5, 0.6], [6.5, 0.4], [8.5, 0.9]]:
		near(run(d, id, t[0]).dim[0], t[1], "catena a %s" % t[0])
	var par := effect(d, [a, layer("strobe", {"dur": 2.0, "delay": 0.5, "hi": 9.0})])
	near(run(d, par, 0.2).strobe[0], 0.0, "passo sfalsato non ancora partito")
	near(run(d, par, 1.0).strobe[0], 9.0, "passo sfalsato in parallelo")
	var fade := effect(d, [layer("dimmer", {"wave": "const", "dur": 4.0, "fade_in": 2.0, "fade_out": 1.0})])
	near(run(d, fade, 1.0).dim[0], 0.5, "dissolvenza in entrata")
	near(run(d, fade, 3.5).dim[0], 0.5, "dissolvenza in uscita")
	var first_after := effect(d, [layer("dimmer", {"wave": "const", "mode": "after", "dur": 1.0})])
	near(run(d, first_after, 0.5).dim[0], 1.0, "primo passo 'dopo' parte da zero")


func test_nested() -> void:
	var d := rig(["par", "beam"])
	var inner := effect(d, [layer("dimmer", {"wave": "const", "hi": 0.5})])
	var outer := effect(d, [layer("effect", {"ref": inner, "dur": 2.0}), layer("dimmer", {"wave": "const", "hi": 1.0, "dur": 2.0, "mode": "after"})])
	near(run(d, outer, 1.0).dim[0], 0.5, "effetto annidato")
	near(run(d, outer, 3.0).dim[0], 1.0, "passo dopo l'effetto annidato")
	near(run(d, outer, 1.0, 1.0, 1.0, -1).dim[0], 0.0, "il gruppo passa all'effetto annidato")
	near(run(d, outer, 1.0, 1.0, 1.0, -1).dim[1], 0.5, "il gruppo per tipo accende i beam")
	var map := {}
	for e in d.effects:
		map[e.id] = e
	ok(Effects.would_cycle(map, inner, outer), "anello rilevato")
	ok(Effects.would_cycle(map, inner, inner), "auto-riferimento rilevato")
	ok(not Effects.would_cycle(map, outer, inner), "annidamento lecito")
	# Anche un anello scritto a mano nel file non deve bloccare il motore.
	d.effects[0].layers.append(layer("effect", {"ref": outer}))
	near(run(d, outer, 1.0).dim[0], 0.5, "anello forzato: nessun blocco")


func test_blending() -> void:
	var d := rig(["par"])
	var red := effect(d, [layer("color", {"wave": "const", "colors": ["#ff0000"]})])
	var e := run(d, red, 0.0)
	near(e.implicit[0], 1.0, "un effetto solo colore accende la luce")
	near(e.green[0], 0.0, "rosso puro")
	var low := effect(d, [layer("dimmer", {"wave": "const", "hi": 0.3})])
	var hi := effect(d, [layer("dimmer", {"wave": "const", "hi": 0.8})])
	e = FxEngine.new()
	e.compile(d)
	e.begin()
	e.apply(hi, 0.0, 1.0, 1.0, 0)
	e.apply(low, 0.0, 1.0, 1.0, 0)
	near(e.dim[0], 0.8, "vince l'intensita' piu' alta")
	e.apply(red, 0.0, 0.5, 1.0, 0)
	near(e.green[0], 0.5, "colore a meta' dissolvenza")
	var mul := effect(d, [layer("dimmer", {"wave": "const", "hi": 0.8}), layer("dimmer", {"wave": "const", "hi": 0.5, "blend": "multiply"})])
	near(run(d, mul, 0.0).dim[0], 0.4, "moltiplica")
	var rainbow := effect(d, [layer("color", {"color_mode": "rainbow", "period": 3.0, "spread": 0.0})])
	e = run(d, rainbow, 1.0)
	near(e.green[0], 1.0, "arcobaleno a un terzo: verde")
	near(e.red[0], 0.0, "arcobaleno a un terzo: niente rosso", 0.01)
	var step := effect(d, [layer("color", {"color_mode": "step", "period": 2.0, "spread": 0.0, "colors": ["#ff0000", "#0000ff"]})])
	near(run(d, step, 0.5).red[0], 1.0, "a scatti: primo colore")
	near(run(d, step, 1.5).blue[0], 1.0, "a scatti: secondo colore")


func test_cells() -> void:
	var d := rig(["bar", "bar"])
	var id := effect(d, [layer("dimmer", {"wave": "square", "duty": 0.0625, "period": 16.0})])
	for k in 16:
		var e := run(d, id, k + 0.5)
		var lit := 0
		for c in 16:
			lit += 1 if e.dim[c] > 0.5 else 0
		ok(lit == 1 and e.dim[k] > 0.5, "inseguimento sul pixel %d" % k)


# ------------------------------------------------------------------ geometria
func test_aim() -> void:
	var d := ShowData.new_show()
	var s := ShowData.new_structure(d, "straight")
	d.structures.append(s)
	var tower := ShowData.new_structure(d, "tower")
	tower.pos = [5.0, 0.0, 1.0]
	d.structures.append(tower)
	var target := Vector3(1.5, 0.3, 2.5)
	for side in Geo.SIDES:
		for p: Array in [[s.id, 2.0], [s.id, 8.5], [tower.id, 3.0], [0, 0.0]]:
			var f := ShowData.new_fixture(d, "beam")
			f.parent = p[0]
			f.t = p[1]
			f.side = side
			f.pos = [-3.0, 0.0, -2.0]
			var m := Geo.mount_transform(f, {s.id: s, tower.id: tower})
			ok(m.basis.is_equal_approx(m.basis.orthonormalized()) and m.basis.determinant() > 0.99, "riferimento valido lato %s" % side)
			var a := Geo.aim(m, Geo.PIVOT.beam, target)
			if absf(a.y) < 134.0:
				var dir := Geo.beam_dir(m, a.x, a.y)
				var want := (target - m * Vector3(0, Geo.PIVOT.beam, 0)).normalized()
				ok(dir.dot(want) > 0.9999, "punta al bersaglio, lato %s genitore %s" % [side, p[0]])
				ok(absf(a.x) <= 90.001, "giro corto")


func test_paths() -> void:
	var d := ShowData.new_show()
	for k in Geo.KINDS:
		var s := ShowData.new_structure(d, k)
		if k == "free":
			s.points = [[0, 0, 0], [3, 0, 0], [3, 0, 4]]
		var pts := Geo.world_points(s)
		var l := Geo.path_length(pts, Geo.is_closed(s))
		ok(l > 1.0, "lunghezza %s" % k)
		var end := Geo.sample_path(pts, Geo.is_closed(s), l * 0.999)
		ok(end[0].is_finite() and end[1].is_normalized(), "campione %s" % k)
		ok(TrussMesh.build(s).get_surface_count() == 1, "mesh %s" % k)
	var c := ShowData.new_structure(d, "free")
	c.points = [[0, 0, 0], [3, 0, 0], [3, 0, 4]]
	near(Geo.path_length(Geo.world_points(c), false), 7.0, "aperta")
	c.closed = true
	near(Geo.path_length(Geo.world_points(c), true), 12.0, "chiusa")
	c.points = [[1, 1, 1], [1, 1, 1]]
	ok(TrussMesh.build(c) != null, "punti coincidenti non bloccano")


# --------------------------------------------------------------------- motori
func test_motor() -> void:
	for t in ["beam", "spot", "wash"]:
		var info: Dictionary = Fixtures.TYPES[t]
		for fps in [30.0, 60.0, 90.0, 144.0]:
			for move in [2.0, 30.0, 180.0, 500.0]:
				var pos := 0.0
				var vel := 0.0
				var over := 0.0
				var time := 0.0
				var peak := 0.0
				var bad_acc := 0.0
				while time < 8.0 and (absf(pos - move) > 0.05 or absf(vel) > 0.5):
					var s := Motor.step(pos, vel, move, 0.0, info.pan_speed, info.pan_acc, 1.0 / fps)
					bad_acc = maxf(bad_acc, absf(s.y - vel) * fps - info.pan_acc)
					pos = s.x
					vel = s.y
					over = maxf(over, pos - move)
					peak = maxf(peak, absf(vel))
					time += 1.0 / fps
				ok(time < 7.9, "%s arriva a %s gradi (%d fps)" % [t, move, fps])
				ok(over < 0.6, "%s non oscilla: %.3f gradi oltre, corsa %s, %d fps" % [t, over, move, fps])
				ok(peak <= info.pan_speed + 0.01, "%s entro la velocita' massima" % t)
				ok(bad_acc < 1.0, "%s entro l'accelerazione massima" % t)
				# Mai uno scatto: il tempo minimo fisico va rispettato.
				ok(time >= move / info.pan_speed, "%s non salta (%.2f s per %s gradi)" % [t, time, move])
	# Cambio di direzione a meta' corsa: nessuna discontinuita' di velocita'.
	var p := 0.0
	var v := 0.0
	for k in 60:
		var s := Motor.step(p, v, 200.0 if k < 30 else -200.0, 0.0, 250.0, 900.0, 1.0 / 60.0)
		if absf(s.y - v) > 900.0 / 60.0 + 0.01:
			ok(false, "inversione troppo brusca")
		p = s.x
		v = s.y
	ok(v < 0.0, "dopo l'inversione torna indietro")


# ------------------------------------------------------------------------ DMX
func test_patch() -> void:
	var types := []
	for i in 60:
		types.append("bar")
	for i in 40:
		types.append("beam")
	var d := rig(types)
	ok(d.universes == 5, "2040 canali senza spezzare luci = 5 universi, ottenuti %d" % d.universes)
	ok(Patch.conflicts(d.fixtures, d.universes).is_empty(), "nessun conflitto in automatico")
	d.fixtures[1].address = int(d.fixtures[0].address) + 5
	d.fixtures[1].universe = d.fixtures[0].universe
	ok(Patch.conflicts(d.fixtures, d.universes).has(d.fixtures[0].id), "sovrapposizione rilevata")
	d.fixtures[2].address = 510
	ok(Patch.conflicts(d.fixtures, d.universes).has(d.fixtures[2].id), "sforamento oltre 512 rilevato")
	d.fixtures[3].universe = 9
	ok(Patch.conflicts(d.fixtures, d.universes).has(d.fixtures[3].id), "universo inesistente rilevato")
	var free := Patch.first_free(rig(["par", "par"]).fixtures, 12)
	ok(free == Vector2i(1, 11), "primo spazio libero: %s" % free)
	ok(Patch.first_free([], 512) == Vector2i(1, 1), "universo vuoto")


func test_dmx_roundtrip() -> void:
	var d := rig(["beam", "wash", "bar", "laser", "profile", "blinder", "strobe", "par", "spot"])
	var id := effect(d, [
		layer("dimmer", {"wave": "const", "hi": 0.6}), layer("color", {"wave": "const", "colors": ["#ff8000"]}),
		layer("pan", {"wave": "const", "hi": 77.7, "absolute": true}), layer("tilt", {"wave": "const", "hi": -33.3, "absolute": true}),
		layer("gobo", {"hi": 5.0}), layer("strobe", {"hi": 10.0})])
	var e := run(d, id, 0.0)
	var bus := DmxBus.new()
	bus.resize(d.universes)
	e.encode(bus, 1.0)
	for f in d.fixtures:
		var a := int(f.address)
		var ch: Array = Fixtures.TYPES[f.type].channels
		if f.type == "beam":
			var pan := (bus.get_value(1, a) * 256 + bus.get_value(1, a + 1)) / 65535.0 * 540.0 - 270.0
			var tilt := (bus.get_value(1, a + 2) * 256 + bus.get_value(1, a + 3)) / 65535.0 * 270.0 - 135.0
			near(pan, 77.7, "pan a 16 bit", 0.01)
			near(tilt, -33.3, "tilt a 16 bit", 0.01)
			near(bus.get_value(1, a + 10) >> 5, 5, "gobo")
		if f.type != "bar":
			near(bus.get_value(1, a + ch.find("dimmer")) / 255.0, 0.6, "dimmer " + f.type, 0.003)
		else:
			near(bus.get_value(1, a + 2) / 255.0, 0.6, "pixel barra", 0.003)
		near(bus.get_value(1, a + ch.find("strobe")) / 255.0 * 25.0, 10.0, "strobo " + f.type, 0.1)
	e.strobe_limit = 3.0
	e.encode(bus, 0.5)
	ok(bus.get_value(1, int(d.fixtures[0].address) + 5) == 31, "limite lampeggi")
	near(bus.get_value(1, int(d.fixtures[0].address) + 4) / 255.0, 0.3, "master", 0.003)
	ok(bus.get_value(0, 1) == 0 and bus.get_value(1, 513) == 0, "letture fuori scala innocue")
	d.fixtures[0].address = 511
	e.compile(d)
	e.begin()
	e.encode(bus, 1.0)
	ok(true, "luce fuori universo non blocca")


# ------------------------------------------------------------------- progetto
func test_undo() -> void:
	var doc := Doc.new()
	var start := JSON.stringify(doc.data)
	for i in 5:
		doc.edit("rig", "aggiungi", func() -> void: doc.data.fixtures.append(ShowData.new_fixture(doc.data, "beam")))
	var full := JSON.stringify(doc.data)
	ok(doc.data.fixtures.size() == 5, "cinque luci")
	while doc.can_undo():
		doc.undo()
	ok(JSON.stringify(doc.data) == start, "annulla tutto torna all'inizio")
	while doc.can_redo():
		doc.redo()
	ok(JSON.stringify(doc.data) == full, "ripeti tutto torna alla fine")
	doc.undo()
	doc.edit("stage", "x", func() -> void: doc.data.stage.width = 20.0)
	ok(not doc.can_redo(), "una modifica nuova cancella il ripeti")
	var steps := doc._undo.size()
	for i in 10:
		doc.edit("stage", "x", func() -> void: doc.data.stage.width = 20.0 + i, "w")
	ok(doc._undo.size() == steps + 1, "trascinare uno slider = un solo passo")
	for i in 300:
		doc.edit("stage", "x", func() -> void: doc.data.stage.width = 10.0 + i)
	ok(doc._undo.size() == Doc.LIMIT, "cronologia limitata")


func test_save_load() -> void:
	var d := rig(["beam", "bar", "laser"])
	d.name = "Prova è ünïcode"
	var id := effect(d, [layer("dimmer"), layer("color", {"colors": ["#123456"]})])
	d.clips.append(ShowData.new_clip(d, d.tracks[0].id, id, 4.0, 8.0))
	d.pads.append(ShowData.new_pad(3, id))
	d.song = {"file": "x.ogg", "title": "x", "bpm": 128.0, "offset": 0.1, "length": 90.0}
	var dir := OS.get_temp_dir().path_join("arcademx_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("prova è.arcademx")
	var song := PackedByteArray()
	for i in 5000:
		song.append((i * 7919) & 255)
	ok(ProjectIO.save(path, d, song) == OK, "salvataggio")
	ok(ProjectIO.save(path, d, song) == OK, "sovrascrittura")
	ok(not FileAccess.file_exists(path + ".tmp") and not FileAccess.file_exists(path + ".bak"), "nessun file di scarto")
	var back := ProjectIO.load_file(path)
	ok(not back.is_empty() and back.song == song, "brano identico")
	ok(ShowData.sanitize(back.data) == back.data, "riparare due volte non cambia nulla")
	ok(JSON.stringify(ShowData.sanitize(d)) == JSON.stringify(back.data), "dati identici")
	# File rovinati: mai un blocco, sempre un rifiuto pulito.
	var bytes := FileAccess.get_file_as_bytes(path)
	var bad := dir.path_join("bad.arcademx")
	for cut in [0, 1, 3, 20, bytes.size() / 2, bytes.size() - 5]:
		var f := FileAccess.open(bad, FileAccess.WRITE)
		f.store_buffer(bytes.slice(0, cut))
		f.close()
		ok(ProjectIO.load_file(bad).is_empty(), "file troncato a %d rifiutato" % cut)
	ok(ProjectIO.load_file(dir.path_join("nonesiste")).is_empty(), "file mancante")
	ok(ProjectIO.save(dir.path_join("no/such/dir/x.arcademx"), d, song) != OK, "cartella inesistente segnalata")
	for n in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(n))
	DirAccess.remove_absolute(dir)


func test_sanitize_fuzz() -> void:
	ok(ShowData.sanitize(null).is_empty() and ShowData.sanitize([]).is_empty() and ShowData.sanitize({}).is_empty(), "dati estranei rifiutati")
	ok(ShowData.sanitize({"format": "arcademx", "version": 99}).is_empty(), "versione futura rifiutata")
	ok(not ShowData.sanitize({"format": "arcademx"}).is_empty(), "progetto minimo riparato")
	var base := rig(["beam", "bar", "par", "laser", "blinder"])
	base.structures.append(ShowData.new_structure(base, "arch"))
	base.groups.append({"id": ShowData.take_id(base), "name": "g", "fixtures": [base.fixtures[0].id]})
	var a := effect(base, [layer("dimmer"), layer("aim"), layer("color"), layer("circle")])
	effect(base, [layer("effect", {"ref": a}), layer("gobo"), layer("fan")])
	base.clips.append(ShowData.new_clip(base, base.tracks[0].id, a, 0.0, 4.0))
	base.format = "arcademx"
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var junk: Array = [null, -1, 1.0e30, NAN, INF, "x", "", [], {}, true, [null], {"id": 1}, -999999, "#zzz"]
	var bus := DmxBus.new()
	for i in 400:
		var d: Dictionary = base.duplicate(true)
		for k in 1 + rng.randi() % 6:
			_corrupt(d, rng, junk)
		d.format = "arcademx"
		var s := ShowData.sanitize(d)
		if s.is_empty():
			continue
		var e := FxEngine.new()
		e.compile(s)
		bus.resize(int(s.universes))
		e.begin()
		for x in s.effects:
			e.apply(x.id, 1.7, 1.0, 1.0, 0)
		e.encode(bus, 1.0)
		for p in e.pan:
			if not is_finite(p):
				ok(false, "pan non finito dopo dati corrotti")
	ok(true, "400 progetti corrotti gestiti")


func _corrupt(d: Dictionary, rng: RandomNumberGenerator, junk: Array) -> void:
	var node: Variant = d
	for depth in 6:
		var key: Variant
		if typeof(node) == TYPE_DICTIONARY and not node.is_empty():
			key = node.keys()[rng.randi() % node.size()]
		elif typeof(node) == TYPE_ARRAY and not node.is_empty():
			key = rng.randi() % node.size()
		else:
			return
		var child: Variant = node[key]
		if rng.randf() < 0.3 or typeof(child) not in [TYPE_DICTIONARY, TYPE_ARRAY] or child.is_empty():
			node[key] = junk[rng.randi() % junk.size()]
			return
		node = child


func _valid(d: Dictionary, what: String) -> void:
	ok(JSON.stringify(ShowData.sanitize(d.duplicate(true)), "", true) == JSON.stringify(d, "", true), what + ": dati gia' validi")
	ok(Patch.conflicts(d.fixtures, int(d.universes)).is_empty(), what + ": nessun conflitto DMX")
	var ids := {}
	for list in ["structures", "fixtures", "groups", "effects", "tracks", "clips"]:
		for x: Dictionary in d[list]:
			ok(not ids.has(int(x.id)), what + ": id unici")
			ids[int(x.id)] = true
	for c: Dictionary in d.clips:
		ok(ids.has(int(c.effect)) and ids.has(int(c.track)), what + ": cue con effetto e traccia esistenti")


func test_ready_made() -> void:
	for english: bool in [false, true]:
		Tr.english = english
		var demo := Demo.build()
		_valid(demo, "demo")
		ok(demo.fixtures.size() == 120, "demo con 120 luci")
		for kind in ["empty", "base", "full"]:
			for closed: bool in [true, false]:
				for size: Array in [[6.0, 4.0, 0.0, 4.0], [16.0, 10.0, 1.2, 9.0], [40.0, 24.0, 2.5, 18.0]]:
					_valid(Demo.template(kind, {"width": size[0], "depth": size[1], "height": size[2], "clear": size[3], "closed": closed}), "modello %s %s" % [kind, size])
		var show := ShowData.new_show()
		for p in Presets.all():
			show.effects.append(Presets.instance(p, ShowData.take_id(show)))
		_valid(show, "effetti pronti")
	Tr.english = false


## Venti secondi di demo: nessuna testa supera velocita' e accelerazione dei motori.
func test_demo_motion() -> void:
	var d := Demo.build()
	var c := Conductor.new()
	c.compile(d)
	var state := {}
	var fast := 0.0
	var jerk := 0.0
	var dt := 1.0 / 60.0
	for i in 1200:
		c.evaluate(dt, 60.0 + i * dt * 128.0 / 60.0, 128.0, true)
		for k in d.fixtures.size():
			var f: Dictionary = d.fixtures[k]
			if not Fixtures.is_mover(f.type):
				continue
			var info: Dictionary = Fixtures.TYPES[f.type]
			var s: Vector2 = state.get(k, Vector2(c.engine.pan[k], 0.0))
			var n := Motor.step(s.x, s.y, c.engine.pan[k], 0.0, info.pan_speed, info.pan_acc, dt)
			fast = maxf(fast, absf(n.x - s.x) / dt / float(info.pan_speed))
			jerk = maxf(jerk, absf(n.y - s.y) / dt / float(info.pan_acc))
			state[k] = n
	ok(fast > 0.2 and fast <= 1.001, "velocita' delle teste entro i motori (%.2f del massimo)" % fast)
	ok(jerk <= 1.001, "accelerazione entro i motori (%.2f del massimo)" % jerk)


func test_num_field() -> void:
	for t: Array in [["12,5", 12.5], ["1/4", 0.25], ["50%", 50.0], ["-3 m", -3.0], ["128 BPM", 128.0]]:
		near(NumField.parse(t[0]), t[1], "legge '%s'" % t[0])
	ok(is_nan(NumField.parse("ciao")), "testo senza numero")
	ok(is_nan(NumField.parse("1/0")), "divisione per zero")
