class_name Presets
## Effetti pronti. Ognuno e' un effetto normale: si prova e poi si modifica.

const CATEGORIES: Array[String] = ["dimmer", "color", "move", "strobe", "gobo", "chain"]


static func category_name(c: String) -> String:
	match c:
		"dimmer": return Tr.s("Intensità", "Intensity")
		"color": return Tr.s("Colore", "Colour")
		"move": return Tr.s("Movimento", "Movement")
		"strobe": return Tr.s("Strobo e colpi", "Strobe & hits")
		"gobo": return "Gobo"
	return Tr.s("Concatenati", "Chained")


static func l(param: String, over := {}) -> Dictionary:
	var d := Effects.default_layer(param)
	d.merge(over, true)
	return d


static func fx(cat: String, name: String, color: String, layers: Array, length := 0.0) -> Dictionary:
	return {"cat": cat, "id": 0, "name": name, "color": color, "group": 0, "length": length, "layers": layers}


## Dal centro del palco verso l'esterno, identico a destra e a sinistra.
static func out(param: String, over := {}) -> Dictionary:
	var d := l(param, {"symmetry": "stage", "direction": "backward"})
	d.merge(over, true)
	return d


## Ali: le teste guardano di lato (a sinistra le luci di sinistra, a destra le
## altre) e battono in su e in giu'. L'onda parte dal centro palco.
static func wings(low := 12.0, high := 80.0, over := {}) -> Array:
	var side := out("pan", {"wave": "const", "hi": -72.0, "absolute": true})
	var flap := out("tilt", {"lo": low, "hi": high, "period": 8.0, "spread": 0.5, "absolute": true})
	side.merge(over, true)
	flap.merge(over, true)
	return [side, flap]


static func all() -> Array[Dictionary]:
	# Gruppi automatici per tipo, vedi Fixtures.ORDER.
	var beam := -1 - Fixtures.ORDER.find("beam")
	var spot := -1 - Fixtures.ORDER.find("spot")
	var wash := -1 - Fixtures.ORDER.find("wash")
	var strobe := -1 - Fixtures.ORDER.find("strobe")
	return [
		# ---- intensita'
		fx("dimmer", Tr.s("Onda morbida", "Smooth wave"), "#ffb02e", [l("dimmer", {"period": 4.0, "spread": 1.0})]),
		fx("dimmer", Tr.s("Onda dal centro", "Wave from centre"), "#ffb02e", [l("dimmer", {"period": 4.0, "symmetry": "mirror", "direction": "backward"})]),
		fx("dimmer", Tr.s("Inseguimento", "Chase"), "#ff9340", [l("dimmer", {"wave": "pulse", "duty": 0.35, "period": 2.0})]),
		fx("dimmer", Tr.s("Inseguimento avanti e indietro", "Bouncing chase"), "#ff9340", [l("dimmer", {"wave": "pulse", "duty": 0.3, "period": 2.0, "direction": "bounce"})]),
		fx("dimmer", Tr.s("Pari e dispari", "Odd and even"), "#ff7a50", [l("dimmer", {"wave": "square", "period": 2.0, "spread": 8.0})]),
		fx("dimmer", Tr.s("Respiro", "Breathing"), "#e8c070", [l("dimmer", {"lo": 0.1, "period": 8.0, "spread": 0.0})]),
		fx("dimmer", Tr.s("Battito a tempo", "Beat pulse"), "#ffcf5c", [l("dimmer", {"wave": "pulse", "duty": 0.9, "period": 1.0, "spread": 0.0})]),
		fx("dimmer", Tr.s("Scintille", "Sparkle"), "#ffe6a8", [l("dimmer", {"wave": "random", "period": 0.5, "lo": -1.2, "hi": 1.0, "spread": 0.7, "symmetry": "random"})]),
		fx("dimmer", Tr.s("Si chiude verso il centro", "Closing to centre"), "#ffb02e", [out("dimmer", {"wave": "pulse", "duty": 0.6, "period": 4.0, "direction": "forward"})]),
		fx("dimmer", Tr.s("Cascata dall'alto", "Waterfall"), "#ffc870", [l("dimmer", {"wave": "pulse", "duty": 0.5, "period": 4.0, "order": "y", "direction": "backward"})]),
		fx("dimmer", Tr.s("Inseguimento a coppie", "Chase in pairs"), "#ff9340", [l("dimmer", {"wave": "square", "duty": 0.25, "period": 4.0, "block": 2})]),
		# ---- colore
		fx("color", Tr.s("Arcobaleno", "Rainbow"), "#ff4fa0", [l("color", {"color_mode": "rainbow", "period": 8.0})]),
		fx("color", Tr.s("Due colori che si inseguono", "Two-colour chase"), "#4f7bff", [l("color", {"color_mode": "step", "period": 4.0, "spread": 2.0, "colors": ["#ff2050", "#2050ff"]})]),
		fx("color", Tr.s("Onda di colore", "Colour wave"), "#7a5cff", [l("color", {"wave": "sine", "period": 8.0, "colors": ["#0040ff", "#c020ff", "#ff2080"]})]),
		fx("color", Tr.s("Cambio a ogni battuta", "Change every bar"), "#40c8a0", [l("color", {"color_mode": "step", "period": 16.0, "spread": 0.0, "colors": ["#ff2030", "#ffb000", "#20e060", "#2080ff"]})]),
		fx("color", Tr.s("Fuoco", "Fire"), "#ff5a20", [l("color", {"wave": "smooth_random", "period": 0.75, "spread": 5.0, "colors": ["#ff1800", "#ff6000", "#ffb020"]}), l("dimmer", {"wave": "smooth_random", "period": 0.5, "lo": 0.35, "spread": 7.0})]),
		fx("color", Tr.s("Ghiaccio", "Ice"), "#8fe4ff", [l("color", {"wave": "smooth_random", "period": 3.0, "spread": 3.0, "colors": ["#ffffff", "#80d8ff", "#1060ff"]})]),
		fx("color", Tr.s("Colori dal centro", "Colours from centre"), "#ff5fd0", [out("color", {"color_mode": "step", "period": 8.0, "spread": 1.0, "colors": ["#ff1060", "#ffb000", "#10d0ff", "#7020ff"]})]),
		fx("color", Tr.s("Metà e metà", "Half and half"), "#5f7bff", [l("color", {"wave": "square", "color_mode": "step", "period": 0.0, "offset": 0.999, "order": "x", "colors": ["#ff1050", "#10a0ff"]})]),
		fx("color", Tr.s("Tramonto", "Sunset"), "#ff8a40", [l("color", {"wave": "sine", "period": 24.0, "spread": 0.6, "order": "y", "colors": ["#ff3000", "#ff9020", "#ff2070", "#5010a0"]})]),
		# ---- movimento
		fx("move", Tr.s("Ali", "Wings"), "#6fd8ff", wings()),
		fx("move", Tr.s("Ali veloci e corte", "Fluttering wings"), "#6fd8ff", wings(35.0, 65.0, {"period": 3.0, "spread": 0.75})),
		fx("move", Tr.s("Ali di luce", "Wings of light"), "#8fc4ff", wings() + [
			out("dimmer", {"lo": 0.08, "period": 8.0, "spread": 0.5}),
			out("color", {"wave": "sine", "period": 16.0, "spread": 0.5, "colors": ["#10d8ff", "#3040ff", "#b020ff"]})]),
		fx("move", Tr.s("Onda che si apre", "Wave opening out"), "#4fd2ff", [out("tilt", {"lo": -30.0, "hi": 35.0, "period": 4.0})]),
		fx("move", Tr.s("Ola dello stadio", "Stadium wave"), "#4fd2ff", [l("tilt", {"wave": "curve", "lo": -35.0, "hi": 30.0, "period": 8.0, "order": "x", "curve": [[0.0, 0.0], [0.25, 1.0], [0.5, 0.0]]})]),
		fx("move", Tr.s("Farfalla", "Butterfly"), "#38b6e8", [out("eight", {"period": 8.0, "amp_pan": 50.0, "amp_tilt": 22.0, "spread": 0.35})]),
		fx("move", Tr.s("Forbici", "Scissors"), "#60a8ff", [out("pan", {"lo": -60.0, "hi": 60.0, "period": 8.0, "spread": 0.0, "absolute": true}), l("tilt", {"wave": "const", "hi": 38.0, "absolute": true})]),
		fx("move", Tr.s("Fari in ricerca", "Searchlights"), "#2fd0c0", [l("pan", {"wave": "smooth_random", "lo": -80.0, "hi": 80.0, "period": 8.0, "spread": 9.0}), l("tilt", {"wave": "smooth_random", "lo": -35.0, "hi": 35.0, "period": 8.0, "spread": 11.0, "seed": 5}), l("zoom", {"wave": "const", "hi": 0.1})]),
		fx("move", Tr.s("Onda in verticale", "Tilt wave"), "#4fd2ff", [l("tilt", {"lo": -30.0, "hi": 35.0, "period": 4.0})]),
		fx("move", Tr.s("Onda in orizzontale", "Pan wave"), "#4fd2ff", [l("pan", {"lo": -45.0, "hi": 45.0, "period": 4.0})]),
		fx("move", Tr.s("Cerchi", "Circles"), "#38b6e8", [l("circle", {"period": 4.0, "amp_pan": 32.0, "amp_tilt": 20.0})]),
		fx("move", Tr.s("Otto", "Figure eight"), "#38b6e8", [l("eight", {"period": 8.0, "amp_pan": 45.0, "amp_tilt": 18.0, "spread": 0.5})]),
		fx("move", Tr.s("Ballyhoo", "Ballyhoo"), "#2fd0c0", [l("pan", {"wave": "smooth_random", "lo": -110.0, "hi": 110.0, "period": 2.0, "spread": 9.0}), l("tilt", {"wave": "smooth_random", "lo": -45.0, "hi": 45.0, "period": 2.0, "spread": 11.0, "seed": 3})]),
		fx("move", Tr.s("Ventaglio che respira", "Breathing fan"), "#60a8ff", [l("fan", {"lo": 0.0, "hi": 55.0, "period": 8.0})]),
		fx("move", Tr.s("Apri e chiudi a specchio", "Mirrored open and close"), "#60a8ff", [l("pan", {"lo": -50.0, "hi": 50.0, "period": 8.0, "spread": 0.0, "symmetry": "mirror"})]),
		fx("move", Tr.s("Tutti al centro", "All to centre"), "#a0b8ff", [l("aim", {"b": [0.0, 1.0, 0.0], "a": [0.0, 1.0, 0.0]})]),
		fx("move", Tr.s("Dal palco al pubblico", "Stage to crowd"), "#a0b8ff", [l("aim", {"wave": "sine", "period": 8.0, "spread": 0.25, "a": [0.0, 0.0, 0.0], "b": [0.0, 1.0, 16.0]})]),
		# ---- strobo
		fx("strobe", Tr.s("Strobo", "Strobe"), "#ffffff", [l("strobe", {"hi": 12.0}), l("dimmer", {"wave": "const"})]),
		fx("strobe", Tr.s("Strobo che accelera", "Accelerating strobe"), "#ffffff", [l("strobe", {"wave": "ramp_up", "lo": 2.0, "hi": 20.0, "period": 8.0}), l("dimmer", {"wave": "const"})]),
		fx("strobe", Tr.s("Lampi sparsi", "Scattered flashes"), "#e0e8ff", [l("dimmer", {"wave": "random", "period": 0.125, "lo": -3.0, "hi": 1.0, "symmetry": "random", "spread": 3.0})]),
		fx("strobe", Tr.s("Colpo e coda", "Hit and tail"), "#ffd9a0", [l("dimmer", {"wave": "ramp_down", "period": 2.0, "spread": 0.0, "dur": 2.0})]),
		fx("strobe", Tr.s("Lampi dal centro", "Flashes from centre"), "#fff0c8", [out("dimmer", {"wave": "pulse", "duty": 0.35, "period": 1.0, "spread": 0.75})]),
		# ---- gobo
		fx("gobo", Tr.s("Raggi che ruotano", "Rotating rays"), "#c8a0ff", [l("gobo", {"hi": 2.0}), l("gobo_rot", {"hi": 0.12}), l("zoom", {"wave": "const", "hi": 0.7})]),
		fx("gobo", Tr.s("Foglie al vento", "Leaves in the wind"), "#90d070", [l("gobo", {"hi": 5.0}), l("gobo_rot", {"wave": "sine", "lo": -0.06, "hi": 0.06, "period": 16.0}), l("zoom", {"wave": "const", "hi": 0.9}), l("color", {"wave": "const", "colors": ["#60ff70"]})]),
		fx("gobo", Tr.s("Tunnel laser", "Laser tunnel"), "#50ff90", [l("gobo", {"hi": 1.0}), l("gobo_rot", {"hi": 0.2}), l("zoom", {"wave": "sine", "lo": 0.05, "hi": 0.6, "period": 8.0, "spread": 0.0}), l("color", {"wave": "const", "colors": ["#20ff50"]})]),
		fx("gobo", Tr.s("Caleidoscopio", "Kaleidoscope"), "#c8a0ff", [l("gobo", {"hi": 3.0}), out("gobo_rot", {"wave": "sine", "lo": -0.2, "hi": 0.2, "period": 16.0}), l("zoom", {"wave": "sine", "lo": 0.3, "hi": 0.9, "period": 8.0, "spread": 0.0}), out("circle", {"period": 16.0, "amp_pan": 24.0, "amp_tilt": 14.0, "spread": 0.5}), out("color", {"color_mode": "rainbow", "period": 16.0})]),
		# ---- concatenati
		fx("chain", Tr.s("Ali: apri, batti, chiudi", "Wings: open, flap, close"), "#6fd8ff", [
			out("pan", {"wave": "const", "hi": -72.0, "absolute": true, "dur": 24.0, "fade_in": 3.0, "fade_out": 3.0}),
			out("tilt", {"wave": "const", "hi": 12.0, "absolute": true, "dur": 4.0, "fade_in": 1.0}),
			out("tilt", {"lo": 12.0, "hi": 80.0, "period": 8.0, "spread": 0.5, "absolute": true, "dur": 16.0, "mode": "after", "fade_in": 2.0}),
			l("aim", {"wave": "const", "b": [0.0, 1.0, 0.0], "dur": 4.0, "mode": "after", "fade_in": 2.0})]),
		fx("chain", Tr.s("A ogni tipo la sua parte", "Each type its own part"), "#9fe07a", [
			_for(beam, out("pan", {"wave": "const", "hi": -72.0, "absolute": true})),
			_for(beam, out("tilt", {"lo": 12.0, "hi": 80.0, "period": 8.0, "spread": 0.5, "absolute": true})),
			_for(beam, out("color", {"wave": "sine", "period": 16.0, "colors": ["#10d8ff", "#3040ff"]})),
			_for(spot, l("circle", {"period": 8.0, "amp_pan": 30.0, "amp_tilt": 18.0})),
			_for(spot, l("color", {"wave": "const", "colors": ["#ffd9a0"]})),
			_for(wash, l("dimmer", {"lo": 0.15, "hi": 0.8, "period": 8.0, "spread": 0.0})),
			_for(wash, l("color", {"color_mode": "step", "period": 16.0, "spread": 0.0, "colors": ["#ff1060", "#7020ff"]})),
			_for(strobe, l("dimmer", {"wave": "pulse", "duty": 0.3, "period": 4.0, "spread": 0.0}))]),
		fx("chain", Tr.s("Salita e colpo", "Build and hit"), "#ff6a5a", [
			l("dimmer", {"wave": "pulse", "period": 1.0, "spread": 0.0, "dur": 8.0}),
			l("dimmer", {"wave": "pulse", "period": 0.5, "spread": 0.0, "dur": 4.0, "mode": "after"}),
			l("dimmer", {"wave": "pulse", "period": 0.25, "spread": 0.0, "dur": 3.0, "mode": "after"}),
			l("strobe", {"hi": 18.0, "dur": 4.0, "delay": 1.0, "mode": "after"}),
			l("dimmer", {"wave": "const", "dur": 4.0, "mode": "with"})]),
		fx("chain", Tr.s("Sinistra, destra, tutti", "Left, right, all"), "#ffb36b", [
			l("dimmer", {"wave": "pulse", "duty": 0.4, "period": 2.0, "dur": 2.0}),
			l("dimmer", {"wave": "pulse", "duty": 0.4, "period": 2.0, "dur": 2.0, "direction": "backward", "mode": "after"}),
			l("dimmer", {"wave": "pulse", "duty": 1.0, "period": 2.0, "spread": 0.0, "dur": 4.0, "mode": "after"})]),
		fx("chain", Tr.s("Apri, cerchia, chiudi", "Open, circle, close"), "#6bd0ff", [
			l("fan", {"wave": "const", "hi": 45.0, "dur": 4.0, "fade_in": 1.0}),
			l("circle", {"dur": 8.0, "period": 4.0, "mode": "after", "fade_in": 1.0, "fade_out": 1.0}),
			l("aim", {"wave": "const", "b": [0.0, 1.0, 0.0], "dur": 4.0, "mode": "after"})]),
	]


static func _for(group: int, layer: Dictionary) -> Dictionary:
	layer.group = group
	return layer


## Copia pulita pronta da inserire nel progetto.
static func instance(p: Dictionary, id: int, group := 0) -> Dictionary:
	return {"id": id, "name": p.name, "color": p.color, "group": group, "length": p.length, "layers": (p.layers as Array).duplicate(true)}
