class_name Groups
## Gruppi di luci scelti dall'utente: ordine, divisioni automatiche, dove sono usati.

const SPLITS: Array[String] = ["sides", "alternate", "center", "depth", "structure"]
const ORDERS: Array[String] = ["x", "x_back", "center", "y", "z"]


static func split_name(s: String) -> String:
	match s:
		"sides": return Tr.s("Sinistra e destra", "Left and right")
		"alternate": return Tr.s("Pari e dispari", "Odd and even")
		"center": return Tr.s("Centro ed esterno", "Centre and outer")
		"depth": return Tr.s("Fondo e fronte", "Back and front")
	return Tr.s("Per struttura", "By structure")


static func order_name(o: String) -> String:
	match o:
		"x": return Tr.s("Da sinistra a destra", "Left to right")
		"x_back": return Tr.s("Da destra a sinistra", "Right to left")
		"center": return Tr.s("Dal centro in fuori", "Centre outwards")
		"y": return Tr.s("Dal basso in alto", "Bottom to top")
	return Tr.s("Dal fondo al fronte", "Back to front")


## Posizione di ogni luce nella scena.
static func places(data: Dictionary, ids: Array) -> Dictionary:
	var want := {}
	for id: Variant in ids:
		want[int(id)] = true
	var map := {}
	for s: Dictionary in data.structures:
		map[int(s.id)] = s
	var out := {}
	for f: Dictionary in data.fixtures:
		if want.has(int(f.id)):
			out[int(f.id)] = Geo.mount_transform(f, map).origin
	return out


static func sorted(data: Dictionary, ids: Array, order: String) -> Array:
	var at := places(data, ids)
	var key := func(id: int) -> float:
		var p: Vector3 = at[id]
		match order:
			"x": return p.x
			"x_back": return -p.x
			"center": return absf(p.x)
			"y": return p.y
		return p.z
	var out := at.keys()
	out.sort_custom(func(a: int, b: int) -> bool:
		var ka: float = key.call(a)
		var kb: float = key.call(b)
		if absf(ka - kb) > 0.01:
			return ka < kb
		# A parita' decide la posizione, poi l'id: l'ordine e' sempre lo stesso.
		return at[a].x < at[b].x if absf(at[a].x - at[b].x) > 0.01 else a < b)
	return out


## Come chiamare un insieme di luci: il tipo se e' uno solo.
static func common_name(data: Dictionary, ids: Array) -> String:
	var type := ""
	for f: Dictionary in data.fixtures:
		if ids.has(int(f.id)):
			if type != "" and type != f.type:
				return Tr.s("Luci", "Lights")
			type = f.type
	return Fixtures.label_many(type) if type != "" else Tr.s("Luci", "Lights")


## Divide le luci in piu' gruppi: elenco di [nome, luci]. Meno di due parti =
## non c'e' niente da dividere.
static func split(data: Dictionary, ids: Array, how: String) -> Array:
	var at := places(data, ids)
	var row := sorted(data, ids, "x")
	var parts := {}
	var put := func(name: String, id: int) -> void:
		if not parts.has(name):
			parts[name] = []
		parts[name].append(id)
	match how:
		"sides":
			for id: int in row:
				var x: float = at[id].x
				put.call(Tr.s("centro", "centre") if absf(x) < 0.05 else (Tr.s("sinistra", "left") if x < 0.0 else Tr.s("destra", "right")), id)
		"alternate":
			for i in row.size():
				put.call(Tr.s("dispari", "odd") if i % 2 == 0 else Tr.s("pari", "even"), row[i])
		"center":
			var far := 0.0
			for id: int in row:
				far = maxf(far, absf(at[id].x))
			for id: int in row:
				put.call(Tr.s("centro", "centre") if absf(at[id].x) <= far * 0.5 + 0.01 else Tr.s("esterno", "outer"), id)
		"depth":
			var lo := INF
			var hi := -INF
			for id: int in row:
				lo = minf(lo, at[id].z)
				hi = maxf(hi, at[id].z)
			for id: int in row:
				put.call(Tr.s("fondo", "back") if hi - lo < 0.2 or at[id].z < (lo + hi) * 0.5 else Tr.s("fronte", "front"), id)
		"structure":
			var parent := {}
			for f: Dictionary in data.fixtures:
				parent[int(f.id)] = int(f.parent)
			var names := {0: Tr.s("a terra", "on the floor")}
			for s: Dictionary in data.structures:
				var n: String = s.name if s.name != "" else BuildSection.structure_label(s.kind)
				names[int(s.id)] = n if not names.values().has(n) else "%s %d" % [n, int(s.id)]
			for id: int in row:
				put.call(names.get(parent[id], "?"), id)
	var base := common_name(data, ids)
	var out := []
	for name: String in parts:
		out.append(["%s %s" % [base, name] if how != "structure" else "%s: %s" % [base, name], parts[name]])
	return out


## Aggiunge un gruppo al progetto; va chiamata dentro doc.edit.
static func add(data: Dictionary, name: String, ids: Array) -> int:
	var g := {"id": ShowData.take_id(data), "name": name.left(60), "fixtures": ids.duplicate()}
	data.groups.append(g)
	return g.id


## Toglie un gruppo; chi lo usava torna alla scelta di partenza.
static func remove(data: Dictionary, id: int) -> void:
	data.groups = data.groups.filter(func(g: Dictionary) -> bool: return int(g.id) != id)
	for e: Dictionary in data.effects:
		if int(e.group) == id:
			e.group = 0
		for l: Dictionary in e.layers:
			if int(l.group) == id:
				l.group = 0
	for list: Array in [data.clips, data.pads]:
		for c: Dictionary in list:
			if int(c.group) == id:
				c.group = 0


## Quanti effetti usano il gruppo, da soli o in uno dei passi.
static func used_by(data: Dictionary, id: int) -> int:
	return data.effects.filter(func(e: Dictionary) -> bool:
		return int(e.group) == id or e.layers.any(func(l: Dictionary) -> bool: return int(l.group) == id)).size()
