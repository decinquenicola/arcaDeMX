class_name Patch
## Indirizzamento DMX: conflitti e assegnazione automatica.


## Canali occupati da ogni luce. Restituisce {id: true} per le luci in conflitto
## o fuori dall'universo.
static func conflicts(fixtures: Array, universe_count: int) -> Dictionary:
	var used := {}
	var bad := {}
	for f: Dictionary in fixtures:
		var n := Fixtures.channel_count(f.type)
		var u := int(f.universe)
		var a := int(f.address)
		if u < 1 or u > universe_count or a < 1 or a + n - 1 > DmxBus.CHANNELS:
			bad[int(f.id)] = true
			continue
		for c in range(a, a + n):
			var key := u * 1000 + c
			if used.has(key):
				bad[int(f.id)] = true
				bad[used[key]] = true
			else:
				used[key] = int(f.id)
	return bad


## Primo spazio libero per n canali: Vector2i(universo, indirizzo), oppure
## Vector2i.ZERO se non c'e' posto nemmeno aggiungendo universi.
static func first_free(fixtures: Array, n: int, skip := {}) -> Vector2i:
	var busy: Array[PackedByteArray] = []
	for i in DmxBus.MAX_UNIVERSES:
		var b := PackedByteArray()
		b.resize(DmxBus.CHANNELS + 1)
		busy.append(b)
	for f: Dictionary in fixtures:
		if skip.has(int(f.id)):
			continue
		var u := int(f.universe)
		if u < 1 or u > DmxBus.MAX_UNIVERSES:
			continue
		for c in range(int(f.address), int(f.address) + Fixtures.channel_count(f.type)):
			if c >= 1 and c <= DmxBus.CHANNELS:
				busy[u - 1][c] = 1
	for u in DmxBus.MAX_UNIVERSES:
		var run := 0
		for c in range(1, DmxBus.CHANNELS + 1):
			run = 0 if busy[u][c] else run + 1
			if run == n:
				return Vector2i(u + 1, c - n + 1)
	return Vector2i.ZERO


## Riassegna tutte le luci in fila, raggruppate per tipo. Restituisce il numero
## di universi usati, o 0 se le luci non entrano.
static func auto(fixtures: Array) -> int:
	var u := 1
	var a := 1
	var plan := []
	for type in Fixtures.ORDER:
		for f: Dictionary in fixtures:
			if f.type != type:
				continue
			var n := Fixtures.channel_count(type)
			if a + n - 1 > DmxBus.CHANNELS:
				u += 1
				a = 1
			if u > DmxBus.MAX_UNIVERSES:
				return 0
			plan.append([f, u, a])
			a += n
	for p in plan:
		p[0].universe = p[1]
		p[0].address = p[2]
	return u
