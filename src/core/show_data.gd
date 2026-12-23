class_name ShowData
## Formato del progetto: creazione, controllo e riparazione dei dati.

const VERSION := 2
const MAX_FIXTURES := 600
const MAX_ITEMS := 2000


static func empty() -> Dictionary:
	return {
		"format": "arcademx", "version": VERSION, "name": "", "next_id": 1, "universes": 1,
		"stage": {"width": 16.0, "depth": 10.0, "height": 1.2, "clear": 9.0, "closed": true, "haze": 0.6},
		"structures": [], "fixtures": [], "groups": [], "effects": [], "pads": [],
		"tracks": [], "clips": [],
		"song": {"file": "", "title": "", "bpm": 120.0, "offset": 0.0, "length": 0.0},
	}


static func new_show() -> Dictionary:
	var d := empty()
	for i in 4:
		d.tracks.append(new_track(d, ""))
	return d


static func take_id(d: Dictionary) -> int:
	var id := int(d.next_id)
	d.next_id = id + 1
	return id


static func new_track(d: Dictionary, title: String) -> Dictionary:
	return {"id": take_id(d), "name": title, "mute": false, "solo": false}


static func new_structure(d: Dictionary, kind: String) -> Dictionary:
	var s := {"id": take_id(d), "kind": kind, "name": "", "pos": [0.0, 7.0, 0.0], "rot": [0.0, 0.0, 0.0],
		"length": 10.0, "height": 6.0, "points": [], "closed": false}
	match kind:
		"corner":
			s.length = 4.0
			s.height = 4.0
		"arch":
			s.length = 12.0
			s.height = 7.0
			s.pos[1] = 0.0
		"tower":
			s.height = 5.0
			s.pos[1] = 0.0
		"circle":
			s.length = 6.0
	return s


static func new_fixture(d: Dictionary, type: String) -> Dictionary:
	var mover := Fixtures.is_mover(type)
	return {"id": take_id(d), "type": type, "name": "", "parent": 0, "t": 0.0, "side": "bottom",
		"pos": [0.0, 0.0, 0.0], "pan": 0.0, "tilt": 30.0 if mover else 20.0, "universe": 1, "address": 1, "speed": 1.0}


static func new_clip(d: Dictionary, track: int, effect: int, start: float, length: float) -> Dictionary:
	return {"id": take_id(d), "track": track, "effect": effect, "group": 0, "start": start, "length": length,
		"fade_in": 0.0, "fade_out": 0.0, "gain": 1.0, "speed": 1.0}


static func new_pad(slot: int, effect: int) -> Dictionary:
	return {"slot": slot, "effect": effect, "group": 0, "flash": false}


# ---------------------------------------------------------------- riparazione
## Ricostruisce un progetto valido da dati qualsiasi. Restituisce {} se il
## contenuto non e' un progetto arcaDeMX.
static func sanitize(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or str(raw.get("format", "")) != "arcademx":
		return {}
	if _num(raw, "version", 1.0, 0.0, 1.0e6) > VERSION:
		return {}
	var d := empty()
	d.name = _str(raw, "name", "")
	d.universes = int(_num(raw, "universes", 1, 1, DmxBus.MAX_UNIVERSES))
	var st: Dictionary = _dict(raw, "stage")
	d.stage = {
		"width": _num(st, "width", 16.0, 4.0, 60.0), "depth": _num(st, "depth", 10.0, 3.0, 40.0),
		"height": _num(st, "height", 1.2, 0.0, 4.0), "clear": _num(st, "clear", 9.0, 4.0, 25.0),
		"closed": bool(st.get("closed", true)) if typeof(st.get("closed", true)) == TYPE_BOOL else true,
		"haze": _num(st, "haze", 0.6, 0.0, 1.0),
	}
	var used := {}
	for r: Dictionary in _list(raw, "structures", MAX_ITEMS):
		var kind := _str(r, "kind", "")
		if not Geo.KINDS.has(kind):
			continue
		var s := {"id": _id(r, used), "kind": kind, "name": _str(r, "name", ""), "pos": _vec(r, "pos"), "rot": _vec(r, "rot", 360.0),
			"length": _num(r, "length", 10.0, 0.5, 80.0), "height": _num(r, "height", 6.0, 0.5, 40.0), "points": [], "closed": _flag(r, "closed", false)}
		var pts: Variant = r.get("points", [])
		if typeof(pts) == TYPE_ARRAY:
			for p in (pts as Array).slice(0, 200):
				s.points.append(_vec({"p": p}, "p"))
		if kind == "free" and s.points.size() < 2:
			continue
		if s.id:
			d.structures.append(s)
	var structure_ids := {}
	for s in d.structures:
		structure_ids[s.id] = true
	for r: Dictionary in _list(raw, "fixtures", MAX_FIXTURES):
		var type := _str(r, "type", "")
		if not Fixtures.has(type):
			continue
		var f := {"id": _id(r, used), "type": type, "name": _str(r, "name", ""), "parent": int(_num(r, "parent", 0, 0, 1.0e9)),
			"t": _num(r, "t", 0.0, 0.0, 1000.0), "side": _pick(r, "side", Geo.SIDES), "pos": _vec(r, "pos"),
			"pan": _num(r, "pan", 0.0, -270.0, 270.0), "tilt": _num(r, "tilt", 30.0, -135.0, 135.0),
			"universe": int(_num(r, "universe", 1, 1, DmxBus.MAX_UNIVERSES)), "address": int(_num(r, "address", 1, 1, DmxBus.CHANNELS)),
			"speed": _num(r, "speed", 1.0, 0.1, 1.0)}
		if not structure_ids.has(f.parent):
			f.parent = 0
		if f.id:
			d.fixtures.append(f)
	var fixture_ids := {}
	for f in d.fixtures:
		fixture_ids[f.id] = true
	for r: Dictionary in _list(raw, "groups", MAX_ITEMS):
		var g := {"id": _id(r, used), "name": _str(r, "name", ""), "fixtures": []}
		var list: Variant = r.get("fixtures", [])
		if typeof(list) == TYPE_ARRAY:
			for i in list:
				if _is_num(i) and fixture_ids.has(int(i)) and not g.fixtures.has(int(i)):
					g.fixtures.append(int(i))
		if g.id:
			d.groups.append(g)
	var group_ids := {0: true, Effects.ALL: true}
	for k in Fixtures.ORDER.size():
		group_ids[-1 - k] = true
	for g in d.groups:
		group_ids[g.id] = true
	for r: Dictionary in _list(raw, "effects", MAX_ITEMS):
		var e := {"id": _id(r, used), "name": _str(r, "name", ""), "color": _hex(r.get("color"), "#35c2ff"),
			"group": int(_num(r, "group", 0, -100, 1.0e9)),
			"length": _num(r, "length", 0.0, 0.0, 4096.0), "layers": []}
		if not group_ids.has(e.group) or e.group == Effects.ALL:
			e.group = 0
		for l: Dictionary in _list(r, "layers", 64):
			var clean := sanitize_layer(l)
			if not clean.is_empty():
				if not group_ids.has(clean.group):
					clean.group = 0
				e.layers.append(clean)
		if e.id:
			d.effects.append(e)
	var effect_map := {}
	for e in d.effects:
		effect_map[e.id] = e
	# Riferimenti rotti o ad anello: il passo viene tolto.
	for e in d.effects:
		var keep := []
		for l in e.layers:
			if l.param != "effect" or (effect_map.has(l.ref) and not Effects.would_cycle(effect_map, e.id, l.ref)):
				keep.append(l)
		e.layers = keep
	for r: Dictionary in _list(raw, "tracks", 64):
		var t := {"id": _id(r, used), "name": _str(r, "name", ""), "mute": _flag(r, "mute", false), "solo": _flag(r, "solo", false)}
		if t.id:
			d.tracks.append(t)
	var track_ids := {}
	for t in d.tracks:
		track_ids[t.id] = true
	for r: Dictionary in _list(raw, "clips", 5000):
		var c := {"id": _id(r, used), "track": int(_num(r, "track", 0, 0, 1.0e9)), "effect": int(_num(r, "effect", 0, 0, 1.0e9)),
			"group": int(_num(r, "group", 0, -100, 1.0e9)), "start": _num(r, "start", 0.0, 0.0, 1.0e5), "length": _num(r, "length", 4.0, 0.0625, 1.0e5),
			"fade_in": _num(r, "fade_in", 0.0, 0.0, 1.0e5), "fade_out": _num(r, "fade_out", 0.0, 0.0, 1.0e5),
			"gain": _num(r, "gain", 1.0, 0.0, 1.0), "speed": _num(r, "speed", 1.0, 0.0625, 16.0)}
		if not group_ids.has(c.group):
			c.group = 0
		if c.id and track_ids.has(c.track) and effect_map.has(c.effect):
			d.clips.append(c)
	var slots := {}
	for r: Dictionary in _list(raw, "pads", 64):
		var p := {"slot": int(_num(r, "slot", 0, 0, 31)), "effect": int(_num(r, "effect", 0, 0, 1.0e9)),
			"group": int(_num(r, "group", 0, -100, 1.0e9)), "flash": _flag(r, "flash", false)}
		if not group_ids.has(p.group):
			p.group = 0
		if effect_map.has(p.effect) and not slots.has(p.slot):
			slots[p.slot] = true
			d.pads.append(p)
	var so: Dictionary = _dict(raw, "song")
	d.song = {"file": _str(so, "file", ""), "title": _str(so, "title", ""), "bpm": _num(so, "bpm", 120.0, 30.0, 300.0),
		"offset": _num(so, "offset", 0.0, -60.0, 60.0), "length": _num(so, "length", 0.0, 0.0, 36000.0)}
	var top := 0
	for id: int in used:
		top = maxi(top, id)
	d.next_id = top + 1
	if d.tracks.is_empty():
		for i in 4:
			d.tracks.append(new_track(d, ""))
	return d


static func sanitize_layer(r: Dictionary) -> Dictionary:
	var param := _str(r, "param", "")
	if not Effects.PARAMS.has(param):
		return {}
	var l := Effects.default_layer(param)
	l.on = _flag(r, "on", true)
	l.group = int(_num(r, "group", 0, -100, 1.0e9))
	l.wave = _pick(r, "wave", Wave.NAMES)
	l.period = _num(r, "period", l.period, 0.0, 1024.0)
	if l.period > 0.0:
		l.period = maxf(l.period, Effects.MIN_PERIOD)
	l.unit = _pick(r, "unit", ["beat", "sec"])
	for k: String in ["lo", "hi"]:
		l[k] = _num(r, k, l[k], -360.0, 360.0)
	l.spread = _num(r, "spread", l.spread, -16.0, 16.0)
	l.offset = _num(r, "offset", 0.0, -16.0, 16.0)
	l.direction = _pick(r, "direction", Effects.DIRECTIONS)
	l.symmetry = _pick(r, "symmetry", Effects.SYMMETRIES)
	l.wings = int(_num(r, "wings", 2, 2, 16))
	l.block = int(_num(r, "block", 1, 1, 64))
	l.order = _pick(r, "order", Effects.ORDERS)
	l.duty = _num(r, "duty", 0.5, 0.01, 1.0)
	l.seed = int(_num(r, "seed", 0, 0, 9999))
	l.blend = _pick(r, "blend", Effects.BLENDS)
	l.absolute = _flag(r, "absolute", false)
	l.mode = _pick(r, "mode", ["with", "after"])
	l.delay = _num(r, "delay", 0.0, -1024.0, 1024.0)
	l.dur = _num(r, "dur", 0.0, 0.0, 4096.0)
	l.fade_in = _num(r, "fade_in", 0.0, 0.0, 4096.0)
	l.fade_out = _num(r, "fade_out", 0.0, 0.0, 4096.0)
	var curve: Variant = r.get("curve", null)
	if typeof(curve) == TYPE_ARRAY:
		var pts := []
		for p in (curve as Array).slice(0, 32):
			if typeof(p) == TYPE_ARRAY and p.size() >= 2 and _is_num(p[0]) and _is_num(p[1]):
				pts.append([clampf(p[0], 0.0, 1.0), clampf(p[1], 0.0, 1.0)])
		pts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		if not pts.is_empty():
			l.curve = pts
	var cols: Variant = r.get("colors", null)
	if typeof(cols) == TYPE_ARRAY and not cols.is_empty():
		var out := []
		for c in (cols as Array).slice(0, 12):
			out.append(_hex(c, "#ffffff"))
		l.colors = out
	l.color_mode = _pick(r, "color_mode", Effects.COLOR_MODES)
	l.amp_pan = _num(r, "amp_pan", l.amp_pan, 0.0, 270.0)
	l.amp_tilt = _num(r, "amp_tilt", l.amp_tilt, 0.0, 135.0)
	l.a = _vec(r, "a")
	l.b = _vec(r, "b") if r.has("b") else l.b
	l.ref = int(_num(r, "ref", 0, 0, 1.0e9))
	return l


static func _is_num(v: Variant) -> bool:
	return (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and is_finite(float(v))


static func _num(d: Dictionary, k: String, def: float, lo: float, hi: float) -> float:
	var v: Variant = d.get(k)
	return clampf(float(v), lo, hi) if _is_num(v) else def


static func _str(d: Dictionary, k: String, def: String) -> String:
	var v: Variant = d.get(k)
	return (v as String).left(200) if typeof(v) == TYPE_STRING else def


static func _flag(d: Dictionary, k: String, def: bool) -> bool:
	var v: Variant = d.get(k)
	return v if typeof(v) == TYPE_BOOL else def


static func _pick(d: Dictionary, k: String, options: Array) -> String:
	var v := _str(d, k, "")
	return v if options.has(v) else options[0]


static func _dict(d: Dictionary, k: String) -> Dictionary:
	var v: Variant = d.get(k)
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func _list(d: Dictionary, k: String, limit: int) -> Array:
	var v: Variant = d.get(k)
	if typeof(v) != TYPE_ARRAY:
		return []
	return (v as Array).slice(0, limit).filter(func(x: Variant) -> bool: return typeof(x) == TYPE_DICTIONARY)


static func _vec(d: Dictionary, k: String, lim := 200.0) -> Array:
	var v: Variant = d.get(k)
	var out := [0.0, 0.0, 0.0]
	if typeof(v) == TYPE_ARRAY and v.size() >= 3:
		for i in 3:
			if _is_num(v[i]):
				out[i] = clampf(float(v[i]), -lim, lim)
	return out


static func _hex(v: Variant, def: String) -> String:
	return v if typeof(v) == TYPE_STRING and (v as String).is_valid_html_color() else def


## Id positivo e unico; 0 se manca o e' doppio (l'elemento viene scartato).
static func _id(r: Dictionary, used: Dictionary) -> int:
	var id := int(_num(r, "id", 0, 0, 1.0e9))
	if id <= 0 or used.has(id):
		return 0
	used[id] = true
	return id
