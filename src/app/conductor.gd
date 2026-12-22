class_name Conductor
extends RefCounted
## Decide quali effetti suonano adesso: timeline, pad live, anteprima.

const PREVIEW_ID := -1000

var engine := FxEngine.new()
var bus := DmxBus.new()
var master := 1.0
var blackout := false
## Slot dei pad accesi -> battito di partenza.
var pads := {}
var _pad_level := {}
## Anteprima nell'editor effetti: {id, group} oppure vuoto.
var preview := {}
var preview_beat := 0.0
## Luci accese per vederle mentre si costruisce: indici, o tutte.
var spotlight := PackedInt32Array()
var mode := "show"  # show | build | preview
var free_beat := 0.0

var _tracks: Array = []
var _pad_info := {}
var _solo := false


func compile(data: Dictionary) -> void:
	bus.resize(int(data.universes))
	engine.compile(data)
	_compile_preview()
	compile_timeline(data)


func compile_effects(data: Dictionary) -> void:
	engine.compile_effects(data)
	_compile_preview()
	compile_timeline(data)


func compile_timeline(data: Dictionary) -> void:
	_tracks.clear()
	_solo = false
	var by_track := {}
	for c: Dictionary in data.clips:
		if not by_track.has(int(c.track)):
			by_track[int(c.track)] = []
		by_track[int(c.track)].append(c)
	for t: Dictionary in data.tracks:
		_solo = _solo or bool(t.solo)
		_tracks.append({"mute": bool(t.mute), "solo": bool(t.solo), "clips": by_track.get(int(t.id), [])})
	_pad_info.clear()
	for p: Dictionary in data.pads:
		_pad_info[int(p.slot)] = p
	for slot: int in pads.keys():
		if not _pad_info.has(slot):
			pads.erase(slot)


static func show_length(data: Dictionary) -> float:
	var end := 0.0
	for c: Dictionary in data.clips:
		end = maxf(end, float(c.start) + float(c.length))
	return end


var _preview_effect := {}


func set_preview(effect: Dictionary, group: int) -> void:
	_preview_effect = effect
	preview = {} if effect.is_empty() else {"group": group}
	_compile_preview()


func _compile_preview() -> void:
	engine.effects.erase(PREVIEW_ID)
	if _preview_effect.is_empty():
		return
	var tmp := FxEngine.new()
	var copy := _preview_effect.duplicate(true)
	copy.id = PREVIEW_ID
	tmp.compile_effects({"effects": [copy]})
	var ce: FxEngine.CEffect = tmp.effects[PREVIEW_ID]
	engine.effects[PREVIEW_ID] = ce
	# Il conteggio dei gruppi va rifatto con gli effetti annidati veri.
	var found := {}
	ce.lights_itself = not engine._scan(PREVIEW_ID, 0, {}, found)
	ce.light_groups.assign(found.keys())


func pad_on(slot: int, beat: float) -> void:
	if _pad_info.has(slot):
		pads[slot] = beat


func pad_off(slot: int) -> void:
	pads.erase(slot)


func pads_clear() -> void:
	pads.clear()


## beat: posizione nello show. running: la timeline e' in riproduzione.
func evaluate(dt: float, beat: float, bpm: float, show_clips: bool) -> void:
	engine.seconds_per_beat = 60.0 / bpm
	free_beat += dt * bpm / 60.0
	engine.begin()
	match mode:
		"build":
			for i in spotlight:
				if i < engine.count:
					for c in range(engine.cell_start[i], engine.cell_start[i] + engine.cell_count[i]):
						engine.implicit[c] = 0.85
		"preview":
			preview_beat += dt * bpm / 60.0
			if not preview.is_empty():
				engine.apply(PREVIEW_ID, preview_beat, 1.0, 1.0, int(preview.group))
		_:
			if show_clips:
				_run_timeline(beat)
			_run_pads(dt)
	engine.encode(bus, 0.0 if blackout else master)


func _run_timeline(beat: float) -> void:
	# Dal basso in alto: la traccia piu' in alto ha l'ultima parola.
	for k in range(_tracks.size() - 1, -1, -1):
		var t: Dictionary = _tracks[k]
		if t.mute or (_solo and not t.solo):
			continue
		for c: Dictionary in t.clips:
			var local := beat - float(c.start)
			var len := float(c.length)
			if local < 0.0 or local >= len:
				continue
			engine.apply(int(c.effect), local * float(c.speed), clip_level(c, local), float(c.gain), int(c.group))


static func clip_level(c: Dictionary, local: float) -> float:
	var w := 1.0
	if float(c.fade_in) > 0.0:
		w = minf(w, local / float(c.fade_in))
	if float(c.fade_out) > 0.0:
		w = minf(w, (float(c.length) - local) / float(c.fade_out))
	return clampf(w, 0.0, 1.0)


func _run_pads(dt: float) -> void:
	# Accensione e rilascio in ~80 ms, per non dare scatti secchi ai colori.
	for slot: int in _pad_info:
		var goal := 1.0 if pads.has(slot) else 0.0
		var lv := move_toward(float(_pad_level.get(slot, 0.0)), goal, dt * 12.0)
		_pad_level[slot] = lv
		if lv > 0.0:
			var p: Dictionary = _pad_info[slot]
			engine.apply(int(p.effect), free_beat - float(pads.get(slot, 0.0)), lv, 1.0, int(p.group))
