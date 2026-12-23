class_name Effects
## Struttura di un effetto: elenco di passi concatenabili.
##
## Ogni passo parte "con" il precedente o "dopo" il precedente, piu' un ritardo.
## dur = 0 significa "per tutta la durata dell'effetto".

const PARAMS: Array[String] = ["dimmer", "color", "pan", "tilt", "circle", "eight", "fan", "aim", "zoom", "gobo", "gobo_rot", "strobe", "effect"]
const BLENDS: Array[String] = ["auto", "override", "max", "multiply"]
const SYMMETRIES: Array[String] = ["none", "mirror", "random", "stage"]
const DIRECTIONS: Array[String] = ["forward", "backward", "bounce"]
const ORDERS: Array[String] = ["group", "x", "y", "z", "center"]
const COLOR_MODES: Array[String] = ["blend", "step", "rainbow"]
const MAX_DEPTH := 5
const MIN_PERIOD := 0.0625
## Gruppi: 0 = decide chi contiene (il blocco usa le luci dell'effetto, il passo
## anche), ALL = proprio tutte, negativi = per tipo, positivi = gruppi dell'utente.
const ALL := -100


static func default_layer(param := "dimmer") -> Dictionary:
	var l := {
		"param": param, "on": true, "group": 0, "wave": "sine", "period": 4.0, "unit": "beat",
		"lo": 0.0, "hi": 1.0, "spread": 1.0, "offset": 0.0, "direction": "forward", "symmetry": "none", "wings": 2,
		"block": 1, "order": "group", "duty": 0.5, "seed": 0, "blend": "auto", "absolute": false,
		"mode": "with", "delay": 0.0, "dur": 0.0, "fade_in": 0.0, "fade_out": 0.0,
		"curve": [[0.0, 0.0], [0.5, 1.0]], "colors": ["#ff2040", "#2060ff"], "color_mode": "blend",
		"amp_pan": 30.0, "amp_tilt": 20.0, "a": [0.0, 0.0, 0.0], "b": [0.0, 0.0, 0.0], "ref": 0,
	}
	match param:
		"pan":
			l.lo = -45.0
			l.hi = 45.0
		"tilt":
			l.lo = -30.0
			l.hi = 30.0
		"circle", "eight":
			l.wave = "const"
			l.period = 8.0
		"fan":
			l.lo = 0.0
			l.hi = 40.0
			l.spread = 0.0
			l.period = 8.0
		"aim":
			l.wave = "const"
			l.spread = 0.0
			l.b = [0.0, 0.0, 12.0]
		"zoom":
			l.lo = 0.0
			l.hi = 1.0
		"gobo":
			l.wave = "const"
			l.hi = 1.0
			l.spread = 0.0
		"gobo_rot":
			l.wave = "const"
			l.lo = -0.25
			l.hi = 0.25
			l.spread = 0.0
		"strobe":
			l.wave = "const"
			l.hi = 10.0
			l.spread = 0.0
		"color":
			l.wave = "ramp_up"
		"effect":
			l.wave = "const"
	return l


static func default_effect(id: int, title: String) -> Dictionary:
	return {"id": id, "name": title, "color": "#35c2ff", "group": 0, "length": 0.0, "layers": []}


## Inizio e fine di ogni passo, in battute. fine = INF per i passi continui.
static func layout(layers: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var prev_start := 0.0
	var last_end := 0.0
	for l: Dictionary in layers:
		var base: float = last_end if l.mode == "after" else prev_start
		var start := maxf(0.0, base + float(l.delay))
		var end := INF if float(l.dur) <= 0.0 else start + float(l.dur)
		out.append(Vector2(start, end))
		prev_start = start
		if end != INF:
			last_end = maxf(last_end, end)
	return out


## Durata del ciclo in battute; 0 = l'effetto e' continuo.
static func cycle_length(effect: Dictionary) -> float:
	if float(effect.length) > 0.0:
		return float(effect.length)
	var m := 0.0
	for v in layout(effect.layers):
		if v.y != INF:
			m = maxf(m, v.y)
	return m


## True se inserire child dentro parent creerebbe un anello.
static func would_cycle(effects: Dictionary, parent: int, child: int) -> bool:
	if parent == child:
		return true
	var seen := {}
	var stack: Array[int] = [child]
	while not stack.is_empty():
		var id: int = stack.pop_back()
		if id == parent:
			return true
		if seen.has(id) or not effects.has(id):
			continue
		seen[id] = true
		for l: Dictionary in effects[id].layers:
			if l.param == "effect":
				stack.append(int(l.ref))
	return false
