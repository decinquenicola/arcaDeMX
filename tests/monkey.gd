extends "res://tests/ui_test.gd"
## Azioni casuali su tutta l'interfaccia, in cerca di errori e blocchi.
## godot --headless --path . -s tests/monkey.gd -- seed=1 [secs=40]

class Catch:
	extends Logger
	var list := {}
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _bt: Array) -> void:
		if type == 1 or code.contains("Not supported") or rationale.contains("Not supported") or file.contains("display_server"):
			return
		var k := "%s:%d %s | %s %s" % [file, line, function, code, rationale]
		list[k] = int(list.get(k, 0)) + 1

const AVOID := ["Esci", "Quit", "Exit", "Apri…", "Apri...", "Open…", "Open...", "Importa brano…", "Import song…", "Salva", "Save", "Schermo intero (F11)", "Fullscreen (F11)"]
const KEYS := [KEY_ESCAPE, KEY_DELETE, KEY_SPACE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_ENTER, KEY_X, KEY_F, KEY_1, KEY_Q, KEY_A, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_UP, KEY_DOWN]

var rng := RandomNumberGenerator.new()
var errors := Catch.new()
var log_line := PackedStringArray()

func garg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.get_slice("=", 1)
	return d

func _run() -> void:
	OS.add_logger(errors)
	Settings.volatile = true
	rng.seed = int(garg("seed", "1"))
	root.size = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)][rng.randi() % 3]
	app = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	await frames(4)
	Settings.values.seen_warning = true
	app.shell.close_modal()
	app.open_demo()
	var t0 := Time.get_ticks_msec()
	var n := 0
	var slow := 0
	var known := 0
	var seen := {}
	if garg("prova", "") != "":
		# Verifica del rilevatore: questo errore deve comparire nel rapporto.
		var nothing: Variant = null
		app.doc.data.song.bpm = 120.0
		_broken.call_deferred(nothing)
		await frames(2)
	while Time.get_ticks_msec() - t0 < float(garg("secs", "40")) * 1000.0:
		var t := Time.get_ticks_usec()
		seen[app.section] = int(seen.get(app.section, 0)) + 1
		await act()
		n += 1
		if Time.get_ticks_usec() - t > 700000:
			slow += 1
			print("LENTA (%d ms): %s" % [(Time.get_ticks_usec() - t) / 1000, log_line[-1]])
		if errors.list.size() > known:
			known = errors.list.size()
			print("ERRORE dopo: ", " > ".join(log_line.slice(-5)))
		if n % 6 == 0:
			var d := app.doc.data
			var clean := ShowData.sanitize(d.duplicate(true))
			# Il contatore degli id si ricalcola all'apertura: non e' una differenza.
			clean.next_id = d.next_id
			if JSON.stringify(clean, "", true) != JSON.stringify(d, "", true):
				print("DATI NON VALIDI: ", diff(d, clean, ""), "  dopo: ", " > ".join(log_line.slice(-7)))
				failed += 1
				break
	for k: String in errors.list:
		print("  %dx %s" % [errors.list[k], k])
	print("SCIMMIA seme %s: %d azioni, %d errori diversi, %d lente, luci %d, cue %d, orfani %d" % [garg("seed", "1"), n, errors.list.size(), slow, app.doc.data.fixtures.size(), app.doc.data.clips.size(), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	print("  azioni per sezione: ", seen)
	OS.remove_logger(errors)
	await app.quit(1 if failed or not errors.list.is_empty() else 0)

func diff(a: Variant, b: Variant, path: String) -> String:
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		for k: Variant in a:
			if not b.has(k):
				return "%s/%s manca" % [path, k]
			var r := diff(a[k], b[k], "%s/%s" % [path, k])
			if r != "":
				return r
		return ""
	if typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY:
		if a.size() != b.size():
			return "%s: %d elementi contro %d" % [path, a.size(), b.size()]
		for i in a.size():
			var r := diff(a[i], b[i], "%s[%d]" % [path, i])
			if r != "":
				return r
		return ""
	return "" if JSON.stringify(a, "", true) == JSON.stringify(b, "", true) else "%s: %s contro %s" % [path, a, b]

func _broken(x: Variant) -> void:
	x.non_esiste()

func note(s: String) -> void:
	log_line.append("[%s] %s" % [app.section, s])

func spot() -> Vector2:
	var r := root.get_visible_rect().size
	return Vector2(rng.randf() * r.x, rng.randf() * r.y)

func safe(p: Vector2) -> bool:
	mouse(p)
	await frames(1)
	var c: Node = root.gui_get_hovered_control()
	while c and c != app.shell:
		if "text" in c and str(c.text) in AVOID:
			return false
		if c is Control and (c as Control).tooltip_text.contains("Ctrl+S"):
			return false
		c = c.get_parent()
	return true

func act() -> void:
	# Un pulsante a caso, scelto dall'albero: cosi' si toccano anche i piu' piccoli.
	var k := rng.randf()
	if k < 0.42:
		var list: Array[Control] = []
		collect(app.shell, list)
		if list.is_empty():
			return
		var c := list[rng.randi() % list.size()]
		var p := c.get_global_rect().get_center()
		if not root.get_visible_rect().has_point(p) or not await safe(p):
			return
		note("clic %s '%s'" % [c.get_class(), c.get("text") if "text" in c else c.tooltip_text])
		await click(p, {"shift": rng.randf() < 0.05})
	elif k < 0.60:
		var p := spot()
		if not await safe(p):
			return
		note("clic %s" % p)
		await click(p, {"double": rng.randf() < 0.25, "ctrl": rng.randf() < 0.1})
	elif k < 0.76:
		var a := spot()
		if not await safe(a):
			return
		var b := a + Vector2(rng.randf_range(-300, 300), rng.randf_range(-200, 200))
		note("trascina %s %s" % [a, b])
		await drag(a, b, {"shift": rng.randf() < 0.2, "ctrl": rng.randf() < 0.15})
	elif k < 0.80:
		var p := spot()
		note("destro %s" % p)
		mouse(p, MOUSE_BUTTON_RIGHT, true)
		mouse(p, MOUSE_BUTTON_RIGHT, false)
		await frames(2)
		for w in app.shell.find_children("*", "PopupMenu", true, false):
			if (w as PopupMenu).visible and (w as PopupMenu).item_count > 0:
				(w as PopupMenu).id_pressed.emit((w as PopupMenu).get_item_id(rng.randi() % (w as PopupMenu).item_count))
				(w as PopupMenu).hide()
	elif k < 0.85:
		var p := spot()
		note("rotella %s" % p)
		mouse(p, MOUSE_BUTTON_WHEEL_UP if rng.randf() < 0.5 else MOUSE_BUTTON_WHEEL_DOWN, true, {"ctrl": rng.randf() < 0.4})
		await frames(1)
	elif k < 0.95:
		var c: Key = KEYS[rng.randi() % KEYS.size()]
		note("tasto " + OS.get_keycode_string(c))
		await key(c)
	elif k < 0.985:
		var c: Key = [KEY_Z, KEY_Z, KEY_Y, KEY_D, KEY_C, KEY_V, KEY_A][rng.randi() % 7]
		note("ctrl+" + OS.get_keycode_string(c))
		await key(c, {"ctrl": true})
	elif k < 0.993:
		note("scrive")
		var f := root.gui_get_focus_owner()
		if f is LineEdit:
			(f as LineEdit).text = ["", "-5", "1e9", "abc", "0", "99999", "½", "3,5"][rng.randi() % 8]
			(f as LineEdit).release_focus()
		await frames(1)
	else:
		note("nuovo show")
		app.new_show(Demo.template(["empty", "base", "full"][rng.randi() % 3], {"width": rng.randf_range(6, 40), "depth": rng.randf_range(4, 24), "height": rng.randf_range(0, 2.5), "clear": rng.randf_range(4, 18), "closed": rng.randf() < 0.5}))
		await frames(2)
	# Se il menu ha aperto una finestra che esce, si torna dentro.
	if (app.section == "menu" and rng.randf() < 0.3) or rng.randf() < 0.012:
		app.open_demo()

func collect(n: Node, out: Array[Control]) -> void:
	for c in n.get_children():
		if c is Window or (c is Control and not (c as Control).is_visible_in_tree()):
			continue
		if c is BaseButton or c is LineEdit or c is Slider:
			out.append(c)
		collect(c, out)
