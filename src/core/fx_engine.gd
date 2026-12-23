class_name FxEngine
extends RefCounted
## Valuta gli effetti e scrive i canali DMX. E' una funzione del tempo: lo
## stesso istante della timeline produce sempre gli stessi valori.

const K_CELLS := 0
const K_MOVERS := 1
const K_ZOOM := 2
const K_GOBO := 3
const K_ALL := 4

const P_DIMMER := 0
const P_COLOR := 1
const P_PAN := 2
const P_TILT := 3
const P_CIRCLE := 4
const P_EIGHT := 5
const P_FAN := 6
const P_AIM := 7
const P_ZOOM := 8
const P_GOBO := 9
const P_GOBO_ROT := 10
const P_STROBE := 11
const P_EFFECT := 12

const PARAM_KIND: Array[int] = [K_CELLS, K_CELLS, K_MOVERS, K_MOVERS, K_MOVERS, K_MOVERS, K_MOVERS, K_MOVERS, K_ZOOM, K_GOBO, K_GOBO, K_ALL, K_ALL]


class Spread:
	var units: PackedInt32Array
	var xs: PackedFloat32Array      # posizione 0..1 nell'onda
	var signs: PackedFloat32Array   # -1 nelle ali specchiate
	var fan: PackedFloat32Array     # -1..1 da un estremo all'altro


class CLayer:
	var param := 0
	var group := 0
	var wave := 0
	var period := 4.0
	var seconds := false
	var lo := 0.0
	var hi := 1.0
	var spread := 0.0
	var offset := 0.0
	var backward := false
	var bounce := false
	var symmetry := 0
	var wings := 2
	var block := 1
	var order := 0
	var duty := 0.5
	var rnd := 0
	var blend := 0
	var absolute := false
	var start := 0.0
	var end := INF
	var fade_in := 0.0
	var fade_out := 0.0
	var curve := PackedVector2Array()
	var colors := PackedColorArray()
	var color_mode := 0
	var amp_pan := 0.0
	var amp_tilt := 0.0
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var ref := 0
	var cache := {}


class CEffect:
	var layers: Array[CLayer] = []
	var cycle := 0.0
	var group := 0
	## Luci accese dall'effetto senza un livello d'intensita', per gruppo.
	var lit := {}


var count := 0
var cell_total := 0
var ids := PackedInt32Array()
var index_of := {}
var types: Array[String] = []
var universe := PackedInt32Array()
var address := PackedInt32Array()
var home_pan := PackedFloat32Array()
var home_tilt := PackedFloat32Array()
var pan_signs := PackedFloat32Array()
var pivots := PackedFloat32Array()
var mounts: Array[Transform3D] = []
var cell_start := PackedInt32Array()
var cell_count := PackedInt32Array()
var cell_owner := PackedInt32Array()

var pan := PackedFloat32Array()
var tilt := PackedFloat32Array()
var zoom := PackedFloat32Array()
var gobo := PackedFloat32Array()
var gobo_rot := PackedFloat32Array()
var strobe := PackedFloat32Array()
var dim := PackedFloat32Array()
var dim_set := PackedByteArray()
var implicit := PackedFloat32Array()
var red := PackedFloat32Array()
var green := PackedFloat32Array()
var blue := PackedFloat32Array()

var effects := {}
var groups := {}
var seconds_per_beat := 0.5
var strobe_limit := Fixtures.STROBE_MAX_HZ


# ---------------------------------------------------------------- compilazione
func compile(data: Dictionary) -> void:
	compile_rig(data)
	compile_effects(data)


func compile_rig(data: Dictionary) -> void:
	var structures := {}
	for s: Dictionary in data.structures:
		structures[int(s.id)] = s
	count = data.fixtures.size()
	ids.resize(count)
	types.resize(count)
	universe.resize(count)
	address.resize(count)
	home_pan.resize(count)
	home_tilt.resize(count)
	pan_signs.resize(count)
	pivots.resize(count)
	mounts.resize(count)
	cell_start.resize(count)
	cell_count.resize(count)
	index_of.clear()
	var cells := 0
	for i in count:
		var f: Dictionary = data.fixtures[i]
		ids[i] = int(f.id)
		index_of[int(f.id)] = i
		types[i] = f.type
		universe[i] = int(f.universe)
		address[i] = int(f.address)
		home_pan[i] = float(f.pan)
		home_tilt[i] = float(f.tilt)
		mounts[i] = Geo.mount_transform(f, structures)
		pan_signs[i] = Geo.pan_sign(mounts[i])
		pivots[i] = Geo.PIVOT[f.type]
		cell_start[i] = cells
		cell_count[i] = Fixtures.cells(f.type)
		cells += cell_count[i]
	cell_total = cells
	cell_owner.resize(cells)
	for i in count:
		for c in cell_count[i]:
			cell_owner[cell_start[i] + c] = i
	pan.resize(count)
	tilt.resize(count)
	zoom.resize(count)
	gobo.resize(count)
	gobo_rot.resize(count)
	strobe.resize(count)
	dim.resize(cells)
	dim_set.resize(cells)
	implicit.resize(cells)
	red.resize(cells)
	green.resize(cells)
	blue.resize(cells)
	compile_groups(data)


func compile_groups(data: Dictionary) -> void:
	groups.clear()
	var all := PackedInt32Array()
	for i in count:
		all.append(i)
	groups[0] = _by_axis(all, 0)
	groups[Effects.ALL] = groups[0]
	# Gruppi automatici per tipo: -1 = beam, -2 = spot, ...
	for k in Fixtures.ORDER.size():
		var list := PackedInt32Array()
		for i in count:
			if types[i] == Fixtures.ORDER[k]:
				list.append(i)
		groups[-1 - k] = _by_axis(list, 0)
	for g: Dictionary in data.groups:
		var list := PackedInt32Array()
		for id in g.fixtures:
			if index_of.has(int(id)):
				list.append(index_of[int(id)])
		groups[int(g.id)] = list
	for e: CEffect in effects.values():
		e.lit.clear()
		for l in e.layers:
			l.cache.clear()


func _by_axis(list: PackedInt32Array, axis: int) -> PackedInt32Array:
	var a := Array(list)
	var key := func(i: int) -> float:
		var p := mounts[i].origin
		return p.x if axis == 0 else (p.y if axis == 1 else p.z)
	a.sort_custom(func(m: int, n: int) -> bool:
		var km: float = key.call(m)
		var kn: float = key.call(n)
		return km < kn if absf(km - kn) > 0.01 else m < n)
	return PackedInt32Array(a)


func compile_effects(data: Dictionary) -> void:
	effects.clear()
	for e: Dictionary in data.effects:
		var ce := CEffect.new()
		ce.cycle = Effects.cycle_length(e)
		ce.group = int(e.group)
		var spans := Effects.layout(e.layers)
		for i in e.layers.size():
			if bool(e.layers[i].on):
				ce.layers.append(_compile_layer(e.layers[i], spans[i]))
		effects[int(e.id)] = ce


## Un effetto inserito usa le luci scelte nel passo, poi le proprie, poi quelle
## di chi lo contiene.
func _layer_group(l: CLayer, inherited: int) -> int:
	if l.group != 0:
		return l.group
	if l.param == P_EFFECT and effects.has(l.ref) and effects[l.ref].group != 0:
		return effects[l.ref].group
	return inherited


## Celle toccate dall'effetto ma mai da un passo d'intensita': vanno accese qui,
## altrimenti un effetto di solo colore o movimento resterebbe al buio.
func _lit_cells(id: int, group: int) -> PackedInt32Array:
	var touched := {}
	var dimmed := {}
	_scan(id, group, {}, touched, dimmed)
	var out := PackedInt32Array()
	for c: int in touched:
		if not dimmed.has(c):
			out.append(c)
	return out


func _scan(id: int, group: int, seen: Dictionary, touched: Dictionary, dimmed: Dictionary) -> void:
	var key := Vector2i(id, group)
	if seen.has(key) or not effects.has(id):
		return
	seen[key] = true
	for l: CLayer in effects[id].layers:
		var g := _layer_group(l, group)
		if l.param == P_EFFECT:
			_scan(l.ref, g, seen, touched, dimmed)
			continue
		var units := _spread_for(l, g).units
		if PARAM_KIND[l.param] == K_CELLS:
			var into := dimmed if l.param == P_DIMMER else touched
			for c in units:
				into[c] = true
		else:
			for i in units:
				for c in range(cell_start[i], cell_start[i] + cell_count[i]):
					touched[c] = true


func _compile_layer(l: Dictionary, span: Vector2) -> CLayer:
	var c := CLayer.new()
	c.param = maxi(Effects.PARAMS.find(l.param), 0)
	c.group = int(l.group)
	c.wave = Wave.index(l.wave)
	c.period = float(l.period)
	c.seconds = l.unit == "sec"
	c.lo = float(l.lo)
	c.hi = float(l.hi)
	c.spread = float(l.spread)
	c.offset = float(l.offset)
	c.backward = l.direction == "backward"
	c.bounce = l.direction == "bounce"
	c.symmetry = maxi(Effects.SYMMETRIES.find(l.symmetry), 0)
	c.wings = maxi(int(l.wings), 2)
	c.block = maxi(int(l.block), 1)
	c.order = maxi(Effects.ORDERS.find(l.order), 0)
	c.duty = float(l.duty)
	c.rnd = int(l.seed)
	c.blend = maxi(Effects.BLENDS.find(l.blend), 0)
	c.absolute = bool(l.absolute)
	c.start = span.x
	c.end = span.y
	c.fade_in = float(l.fade_in)
	c.fade_out = float(l.fade_out)
	for p: Array in l.curve:
		c.curve.append(Vector2(p[0], p[1]))
	for h: String in l.colors:
		c.colors.append(Color.from_string(h, Color.WHITE))
	if c.colors.is_empty():
		c.colors.append(Color.WHITE)
	c.color_mode = maxi(Effects.COLOR_MODES.find(l.color_mode), 0)
	c.amp_pan = float(l.amp_pan)
	c.amp_tilt = float(l.amp_tilt)
	c.a = Geo.v3(l.a)
	c.b = Geo.v3(l.b)
	c.ref = int(l.ref)
	return c


func _spread_for(l: CLayer, group: int) -> Spread:
	if l.cache.has(group):
		return l.cache[group]
	var s := Spread.new()
	var src: PackedInt32Array = groups.get(group, PackedInt32Array())
	var kind := PARAM_KIND[l.param]
	var list := PackedInt32Array()
	for i in src:
		var t := types[i]
		var ok := true
		if kind == K_MOVERS:
			ok = Fixtures.is_mover(t)
		elif kind == K_ZOOM:
			ok = Fixtures.has_zoom(t)
		elif kind == K_GOBO:
			ok = Fixtures.TYPES[t].channels.has("gobo")
		if ok:
			list.append(i)
	if l.order >= 1 and l.order <= 3:
		list = _by_axis(list, l.order - 1)
	elif l.order == 4:
		var mid := Vector3.ZERO
		for i in list:
			mid += mounts[i].origin / list.size()
		var tmp := Array(list)
		tmp.sort_custom(func(m: int, n: int) -> bool:
			return mounts[m].origin.distance_squared_to(mid) < mounts[n].origin.distance_squared_to(mid))
		list = PackedInt32Array(tmp)
	if kind == K_CELLS:
		for i in list:
			for c in cell_count[i]:
				s.units.append(cell_start[i] + c)
	else:
		s.units = list
	var total := s.units.size()
	if l.symmetry == 3:
		_spread_from_stage(l, s, kind)
		l.cache[group] = s
		return s
	var blocks := ceili(float(total) / l.block)
	var wing := maxi(ceili(float(blocks) / l.wings), 1)
	for u in total:
		var b := u / l.block
		var x := 0.0
		var sgn := 1.0
		if l.symmetry == 1:
			var w := b / wing
			var p := b % wing
			if w % 2 == 1:
				p = wing - 1 - p
				# L'ultima ala puo' essere piu' corta: resta allineata al bordo.
				if blocks % 2 == 1 and l.wings == 2:
					p = mini(p, blocks - 1 - b)
				sgn = -1.0
			elif l.param == P_PAN and l.wings == 2 and blocks % 2 == 1 and b == blocks / 2:
				# La luce esatta al centro non ha un lato: resta in asse.
				sgn = 0.0
			x = float(p) / wing
		elif l.symmetry == 2:
			x = Wave.hash01(b, l.rnd + 17)
		else:
			x = float(b) / maxi(blocks, 1)
		s.xs.append(-x if l.backward else x)
		s.signs.append(sgn)
		s.fan.append(0.0 if blocks < 2 else 2.0 * b / (blocks - 1) - 1.0)
	l.cache[group] = s
	return s


## Simmetria misurata dal centro del palco: due luci alla stessa distanza si
## muovono insieme, anche se stanno su strutture diverse. 0 = esterno, 1 = centro.
func _spread_from_stage(l: CLayer, s: Spread, kind: int) -> void:
	var px := PackedFloat32Array()
	var far := 0.01
	for u in s.units:
		var i := cell_owner[u] if kind == K_CELLS else u
		var p := mounts[i].origin.x
		if kind == K_CELLS and cell_count[i] > 1:
			p += mounts[i].basis.x.x * ((u - cell_start[i] + 0.5) / cell_count[i] - 0.5)
		px.append(p)
		far = maxf(far, absf(p))
	for p in px:
		var x := 1.0 - absf(p) / far
		s.xs.append(-x if l.backward else x)
		s.fan.append(p / far)
		if absf(p) < 0.05:
			s.signs.append(0.0 if l.param == P_PAN else 1.0)
		else:
			s.signs.append(1.0 if p < 0.0 else -1.0)


# ------------------------------------------------------------------ esecuzione
func begin() -> void:
	for i in count:
		pan[i] = home_pan[i]
		tilt[i] = home_tilt[i]
	zoom.fill(0.35)
	gobo.fill(0.0)
	gobo_rot.fill(0.0)
	strobe.fill(0.0)
	dim.fill(0.0)
	dim_set.fill(0)
	implicit.fill(0.0)
	red.fill(1.0)
	green.fill(1.0)
	blue.fill(1.0)


## group 0 = le luci scelte nell'effetto. beats: tempo locale dell'effetto. weight: dissolvenza. gain: intensita'.
func apply(effect_id: int, beats: float, weight: float, gain: float, group: int, depth := 0) -> void:
	var e: CEffect = effects.get(effect_id)
	if e == null or weight <= 0.0 or depth > Effects.MAX_DEPTH or beats < 0.0:
		return
	if depth == 0:
		if group == 0:
			group = e.group
		if not e.lit.has(group):
			e.lit[group] = _lit_cells(effect_id, group)
		var level := weight * gain
		for c: int in e.lit[group]:
			implicit[c] = maxf(implicit[c], level)
	var t := fposmod(beats, e.cycle) if e.cycle > 0.0 else beats
	for l in e.layers:
		if t < l.start or t >= l.end:
			continue
		var w := weight
		if l.fade_in > 0.0:
			w *= clampf((t - l.start) / l.fade_in, 0.0, 1.0)
		if l.fade_out > 0.0 and l.end != INF:
			w *= clampf((l.end - t) / l.fade_out, 0.0, 1.0)
		if w <= 0.0:
			continue
		# I livelli continui non ripartono quando il ciclo ricomincia.
		var local := beats - l.start if l.end == INF else t - l.start
		var g := _layer_group(l, group)
		if l.param == P_EFFECT:
			apply(l.ref, local, w, gain, g, depth + 1)
		else:
			_run(l, local, w, gain, g)


func _run(l: CLayer, local: float, w: float, gain: float, group: int) -> void:
	var s := _spread_for(l, group)
	var n := s.units.size()
	if n == 0:
		return
	var units := s.units
	var xs := s.xs
	var cyc := 0.0
	if l.period > 0.0:
		cyc = (local * seconds_per_beat if l.seconds else local) / l.period
	if l.bounce:
		cyc = pingpong(cyc, 1.0)
	cyc += l.offset
	var lo := l.lo
	var span := l.hi - l.lo
	var wave := l.wave
	var duty := l.duty
	var sp := l.spread
	var curve := l.curve
	match l.param:
		P_DIMMER:
			for k in n:
				var c := units[k]
				var v := clampf(lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve), 0.0, 1.0)
				match l.blend:
					1:
						dim[c] = lerpf(dim[c], v * gain, w)
					3:
						# Da solo si comporta come un dimmer normale.
						dim[c] = (dim[c] if dim_set[c] else gain) * lerpf(1.0, v, w)
					_:
						dim[c] = maxf(dim[c], v * gain * w)
				dim_set[c] = 1
		P_COLOR:
			_run_color(l, s, cyc, w)
		P_PAN:
			for k in n:
				var i := units[k]
				var v := (lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve)) * pan_signs[i] * s.signs[k]
				pan[i] = lerpf(pan[i], v, w) if l.absolute else pan[i] + v * w
		P_TILT:
			for k in n:
				var i := units[k]
				var v := lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve)
				tilt[i] = lerpf(tilt[i], v, w) if l.absolute else tilt[i] + v * w
		P_CIRCLE:
			for k in n:
				var i := units[k]
				var ph := (cyc - xs[k] * sp) * TAU
				pan[i] += l.amp_pan * cos(ph) * w * pan_signs[i] * s.signs[k]
				tilt[i] += l.amp_tilt * sin(ph) * w
		P_EIGHT:
			for k in n:
				var i := units[k]
				var ph := (cyc - xs[k] * sp) * TAU
				pan[i] += l.amp_pan * sin(ph) * w * pan_signs[i] * s.signs[k]
				tilt[i] += l.amp_tilt * sin(ph * 2.0) * w
		P_FAN:
			for k in n:
				var i := units[k]
				var v := lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve)
				pan[i] += v * s.fan[k] * w * pan_signs[i]
		P_AIM:
			for k in n:
				var i := units[k]
				var v := Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve)
				var q := Geo.aim(mounts[i], pivots[i], l.a.lerp(l.b, v))
				pan[i] = lerpf(pan[i], q.x, w)
				tilt[i] = lerpf(tilt[i], q.y, w)
		P_ZOOM:
			for k in n:
				var i := units[k]
				zoom[i] = lerpf(zoom[i], clampf(lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve), 0.0, 1.0), w)
		P_GOBO:
			if w >= 0.5:
				for k in n:
					gobo[units[k]] = clampf(roundf(lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve)), 0.0, Fixtures.GOBO_COUNT - 1)
		P_GOBO_ROT:
			for k in n:
				var i := units[k]
				gobo_rot[i] = lerpf(gobo_rot[i], lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve), w)
		P_STROBE:
			for k in n:
				var i := units[k]
				strobe[i] = maxf(strobe[i], (lo + span * Wave.sample(wave, cyc - xs[k] * sp, duty, k + l.rnd * 131, curve)) * w)


func _run_color(l: CLayer, s: Spread, cyc: float, w: float) -> void:
	var cols := l.colors
	var m := cols.size()
	var ramp := l.wave == Wave.RAMP_UP or l.wave == Wave.RAMP_DOWN
	var back := l.wave == Wave.RAMP_DOWN
	for k in s.units.size():
		var c := s.units[k]
		var ph := cyc - s.xs[k] * l.spread
		var v := 0.0
		if ramp:
			v = -ph if back else ph
			v -= floorf(v)
		elif l.wave != Wave.CONST:
			v = Wave.sample(l.wave, ph, l.duty, k + l.rnd * 131, l.curve)
		var col: Color
		if l.color_mode == 2:
			col = Color.from_hsv(fposmod(v, 1.0), 1.0, 1.0)
		elif m == 1:
			col = cols[0]
		else:
			# Le rampe girano in tondo sulla tavolozza, le altre vanno e tornano.
			var pos := v * m if ramp else v * (m - 1)
			if l.color_mode == 1:
				pos = floorf(pos + 0.0001) if ramp else roundf(pos)
			var i0 := int(pos) % m
			var fr := pos - floorf(pos)
			col = cols[i0] if fr < 0.0001 else cols[i0].lerp(cols[(i0 + 1) % m], fr)
		red[c] = lerpf(red[c], col.r, w)
		green[c] = lerpf(green[c], col.g, w)
		blue[c] = lerpf(blue[c], col.b, w)


# ------------------------------------------------------------------------ DMX
func encode(bus: DmxBus, master: float) -> void:
	bus.clear()
	var unis := bus.universes
	var total := unis.size()
	for i in count:
		var u := universe[i] - 1
		var a := address[i] - 1
		var t := types[i]
		if u < 0 or u >= total or a < 0 or a + Fixtures.TYPES[t].channels.size() > DmxBus.CHANNELS:
			continue
		var buf := unis[u]
		var c := cell_start[i]
		var hz := minf(strobe[i], strobe_limit)
		var stro := 0 if hz <= 0.05 else clampi(int(roundf(hz / Fixtures.STROBE_MAX_HZ * 255.0)), 1, 255)
		var level := (dim[c] if dim_set[c] else implicit[c]) * master
		match t:
			"beam", "spot", "wash":
				var p := clampi(int(roundf((pan[i] + 270.0) / 540.0 * 65535.0)), 0, 65535)
				var q := clampi(int(roundf((tilt[i] + 135.0) / 270.0 * 65535.0)), 0, 65535)
				buf[a] = p >> 8
				buf[a + 1] = p & 255
				buf[a + 2] = q >> 8
				buf[a + 3] = q & 255
				buf[a + 4] = _b(level)
				buf[a + 5] = stro
				buf[a + 6] = _b(red[c])
				buf[a + 7] = _b(green[c])
				buf[a + 8] = _b(blue[c])
				buf[a + 9] = _b(zoom[i])
				if t != "wash":
					buf[a + 10] = int(gobo[i]) * 32
					buf[a + 11] = _rot(gobo_rot[i])
			"bar":
				buf[a] = _b(master)
				buf[a + 1] = stro
				for k in 8:
					var lv: float = dim[c + k] if dim_set[c + k] else implicit[c + k]
					buf[a + 2 + k * 3] = _b(red[c + k] * lv)
					buf[a + 3 + k * 3] = _b(green[c + k] * lv)
					buf[a + 4 + k * 3] = _b(blue[c + k] * lv)
			"blinder":
				buf[a] = _b(level)
				buf[a + 1] = stro
			_:
				buf[a] = _b(level)
				buf[a + 1] = stro
				buf[a + 2] = _b(red[c])
				buf[a + 3] = _b(green[c])
				buf[a + 4] = _b(blue[c])
				if t == "profile":
					buf[a + 5] = _b(zoom[i])
					buf[a + 6] = int(gobo[i]) * 32
				elif t == "laser":
					buf[a + 5] = _b(zoom[i])
					buf[a + 6] = int(gobo[i]) * 32
					buf[a + 7] = _rot(gobo_rot[i])
		unis[u] = buf


static func _b(v: float) -> int:
	return clampi(int(v * 255.0 + 0.5), 0, 255)


static func _rot(turns: float) -> int:
	return clampi(int(roundf(turns / Fixtures.GOBO_ROT_MAX * 127.0)) + 128, 1, 255)
