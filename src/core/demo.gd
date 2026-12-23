class_name Demo
## Show dimostrativo e modelli di partenza, costruiti dal codice.

const BPM := 128.0


static func _truss(d: Dictionary, kind: String, name: String, pos: Array, length: float, height := 6.0, rot: Array = [0.0, 0.0, 0.0]) -> Dictionary:
	var s := ShowData.new_structure(d, kind)
	s.name = name
	s.pos = pos
	s.length = length
	s.height = height
	s.rot = rot
	d.structures.append(s)
	return s


## n luci distribuite tra i due estremi di un tratto della struttura.
static func _hang(d: Dictionary, s: Dictionary, type: String, n: int, from: float, to: float, over := {}) -> Array:
	var out := []
	for i in n:
		var f := ShowData.new_fixture(d, type)
		f.parent = s.id
		f.t = snappedf(lerpf(from, to, i / maxf(1.0, n - 1)), 0.01)
		f.merge(over, true)
		d.fixtures.append(f)
		out.append(f.id)
	return out


static func _ground(d: Dictionary, type: String, n: int, half: float, z: float, over := {}) -> Array:
	var out := []
	for i in n:
		var f := ShowData.new_fixture(d, type)
		f.pos = [snappedf(lerpf(-half, half, i / maxf(1.0, n - 1)), 0.01), 0.0, z]
		f.merge(over, true)
		d.fixtures.append(f)
		out.append(f.id)
	return out


static func _group(d: Dictionary, name: String, ids: Array) -> int:
	var g := {"id": ShowData.take_id(d), "name": name, "fixtures": ids}
	d.groups.append(g)
	return g.id


static func _fx(d: Dictionary, name: String, color: String, layers: Array, length := 0.0) -> int:
	var e := {"id": ShowData.take_id(d), "name": name, "color": color, "group": 0, "length": length, "layers": layers}
	d.effects.append(e)
	return e.id


static func template(kind: String, stage: Dictionary) -> Dictionary:
	var d := ShowData.new_show()
	d.stage.merge(stage, true)
	var w := float(d.stage.width)
	var dp := float(d.stage.depth)
	var y := float(d.stage.clear) - 1.8
	if kind == "base" or kind == "full":
		var back := _truss(d, "straight", Tr.s("Americana dietro", "Back truss"), [0.0, y, -dp * 0.36], w - 1.0)
		var front := _truss(d, "straight", Tr.s("Americana davanti", "Front truss"), [0.0, y, dp * 0.36], w - 1.0)
		var span := w - 2.0
		_group(d, Tr.s("Beam in alto", "Upper beams"), _hang(d, back, "beam", 8, 0.5, 0.5 + span, {"tilt": 25.0}))
		_hang(d, front, "wash", 6, 0.8, 0.2 + span, {"tilt": -25.0})
		_ground(d, "bar", 6, w * 0.38, -dp * 0.40, {"tilt": 6.0})
		if kind == "full":
			_hang(d, front, "spot", 6, 1.7, span - 0.7, {"tilt": -15.0})
			_group(d, Tr.s("Beam a terra", "Floor beams"), _ground(d, "beam", 6, w * 0.44, -dp * 0.30, {"tilt": 20.0}))
			_ground(d, "strobe", 4, w * 0.30, -dp * 0.45, {"tilt": 60.0})
			_hang(d, front, "blinder", 4, 2.6, span - 1.6, {"tilt": 65.0})
		d.universes = Patch.auto(d.fixtures)
		for p in Presets.all():
			if p.layers.size() == 1 and p.cat in ["dimmer", "color", "move"]:
				d.effects.append(Presets.instance(p, ShowData.take_id(d)))
	return d


static func build() -> Dictionary:
	var d := ShowData.empty()
	var L := Presets.l  # scorciatoia: L.call(parametro, modifiche)
	d.name = Tr.s("Demo: Neon Horizon", "Demo: Neon Horizon")
	d.stage = {"width": 18.0, "depth": 11.0, "height": 1.3, "clear": 10.0, "closed": true, "haze": 0.6}
	var arch := _truss(d, "arch", Tr.s("Portale", "Portal"), [0.0, 0.0, -4.3], 17.0, 8.2)
	var mid := _truss(d, "straight", Tr.s("Americana centrale", "Mid truss"), [0.0, 8.4, -0.4], 16.0)
	var front := _truss(d, "straight", Tr.s("Americana frontale", "Front truss"), [0.0, 8.6, 4.4], 17.0)
	var ring := _truss(d, "circle", Tr.s("Anello", "Ring"), [0.0, 6.6, -2.4], 6.4, 6.0, [24.0, 0.0, 0.0])
	var tl := _truss(d, "tower", Tr.s("Torre sinistra", "Left tower"), [-8.3, 0.0, 1.8], 5.0, 5.0)
	var tr := _truss(d, "tower", Tr.s("Torre destra", "Right tower"), [8.3, 0.0, 1.8], 5.0, 5.0)

	var beams_up := _hang(d, arch, "beam", 12, 9.0, 24.4, {"tilt": 22.0})
	_hang(d, arch, "strobe", 4, 10.5, 22.9, {"tilt": 40.0, "side": "front"})
	_hang(d, arch, "laser", 4, 9.7, 23.7, {"tilt": 55.0, "side": "top"})
	_hang(d, mid, "spot", 10, 0.6, 15.4, {"tilt": 12.0})
	_hang(d, mid, "wash", 8, 1.45, 14.55, {"tilt": -8.0})
	_hang(d, front, "spot", 6, 1.0, 16.0, {"tilt": -28.0})
	_hang(d, front, "wash", 6, 2.4, 14.6, {"tilt": -34.0})
	_hang(d, front, "blinder", 8, 0.4, 16.6, {"tilt": 72.0, "side": "front"})
	_hang(d, front, "profile", 4, 5.0, 12.0, {"tilt": -36.0})
	_hang(d, ring, "bar", 6, 0.0, 16.75, {"tilt": 0.0})
	var beams_side := _hang(d, tl, "beam", 3, 1.6, 4.4, {"tilt": 10.0}) + _hang(d, tr, "beam", 3, 1.6, 4.4, {"tilt": 10.0})
	var beams_low := _ground(d, "beam", 10, 8.0, -3.6, {"tilt": 18.0})
	_ground(d, "bar", 8, 6.6, -4.9, {"tilt": 4.0})
	_ground(d, "wash", 6, 7.2, 4.6, {"tilt": -52.0})
	_ground(d, "strobe", 4, 5.0, -2.9, {"tilt": 74.0})
	_ground(d, "par", 14, 8.4, -5.2, {"tilt": 10.0})
	_ground(d, "laser", 4, 6.0, -4.2, {"tilt": 24.0})
	d.universes = Patch.auto(d.fixtures)
	var g_up := _group(d, Tr.s("Beam in alto", "Upper beams"), beams_up)
	var g_low := _group(d, Tr.s("Beam a terra", "Floor beams"), beams_low)
	var g_all_beams := _group(d, Tr.s("Tutti i beam", "Every beam"), beams_low + beams_up + beams_side)
	var spot := -2
	var wash := -3
	var par := -4
	var bar := -5
	var profile := -6
	var strobe := -7
	var blinder := -8
	var laser := -9

	var f_breathe := _fx(d, Tr.s("Respiro notturno", "Night breathing"), "#3f6bff", [
		L.call("dimmer", {"lo": 0.15, "hi": 0.8, "period": 16.0, "spread": 0.5}),
		L.call("color", {"wave": "sine", "period": 32.0, "colors": ["#0828ff", "#5010ff", "#b010e0"]}),
		L.call("zoom", {"wave": "const", "hi": 0.85})])
	var f_gobo := _fx(d, Tr.s("Gobo lenti", "Slow gobos"), "#c8a0ff", [
		L.call("dimmer", {"lo": 0.25, "hi": 0.75, "period": 16.0, "symmetry": "mirror"}),
		L.call("gobo", {"hi": 5.0}), L.call("gobo_rot", {"hi": 0.05}), L.call("zoom", {"wave": "const", "hi": 0.8}),
		L.call("circle", {"period": 32.0, "amp_pan": 22.0, "amp_tilt": 12.0}),
		L.call("color", {"wave": "const", "colors": ["#40a0ff"]})])
	var f_wave := _fx(d, Tr.s("Wave dei beam", "Beam wave"), "#4fd2ff", [
		L.call("tilt", {"lo": -22.0, "hi": 38.0, "period": 8.0, "symmetry": "mirror"}),
		L.call("dimmer", {"lo": 0.05, "period": 8.0, "symmetry": "mirror"}),
		L.call("color", {"wave": "sine", "period": 16.0, "colors": ["#10d0ff", "#2040ff"]})])
	var f_chase := _fx(d, Tr.s("Pixel in corsa", "Pixel run"), "#ff9340", [
		L.call("dimmer", {"wave": "pulse", "duty": 0.28, "period": 4.0, "spread": 2.0}),
		L.call("color", {"wave": "sine", "period": 16.0, "colors": ["#ff20a0", "#20c0ff"]})])
	var f_fan := _fx(d, Tr.s("Ventaglio e chiusura", "Fan and close"), "#60a8ff", [
		L.call("fan", {"lo": 5.0, "hi": 60.0, "period": 8.0}),
		L.call("tilt", {"lo": 0.0, "hi": 25.0, "period": 16.0, "spread": 0.0}),
		L.call("dimmer", {"wave": "const", "hi": 0.9}),
		L.call("color", {"color_mode": "step", "period": 16.0, "spread": 0.0, "colors": ["#ff1050", "#ffa000", "#10e0ff", "#a020ff"]})])
	var f_bally := _fx(d, "Ballyhoo", "#2fd0c0", [
		L.call("pan", {"wave": "smooth_random", "lo": -95.0, "hi": 95.0, "period": 4.0, "spread": 9.0}),
		L.call("tilt", {"wave": "smooth_random", "lo": -30.0, "hi": 40.0, "period": 4.0, "spread": 11.0, "seed": 3}),
		L.call("dimmer", {"wave": "pulse", "duty": 1.0, "period": 1.0, "spread": 0.0, "lo": 0.25}),
		L.call("color", {"color_mode": "rainbow", "period": 16.0})])
	var f_spotdrop := _fx(d, Tr.s("Spot sul pubblico", "Spots on crowd"), "#ff5fa0", [
		L.call("aim", {"wave": "sine", "period": 8.0, "spread": 0.5, "a": [0.0, 0.0, 6.0], "b": [0.0, 0.5, 17.0]}),
		L.call("fan", {"lo": 10.0, "hi": 30.0, "period": 8.0}),
		L.call("gobo", {"hi": 2.0}), L.call("gobo_rot", {"hi": 0.22}), L.call("zoom", {"wave": "sine", "lo": 0.2, "hi": 0.8, "period": 8.0, "spread": 0.0}),
		L.call("dimmer", {"wave": "square", "period": 2.0, "spread": 5.0, "lo": 0.15}),
		L.call("color", {"color_mode": "step", "period": 8.0, "spread": 1.0, "colors": ["#ff1060", "#1060ff", "#ffffff"]})])
	var f_washhit := _fx(d, Tr.s("Wash a tempo", "Wash on the beat"), "#ff4060", [
		L.call("dimmer", {"wave": "pulse", "duty": 1.0, "period": 2.0, "spread": 0.5, "lo": 0.2}),
		L.call("color", {"color_mode": "step", "period": 16.0, "spread": 1.0, "colors": ["#ff0838", "#7010ff", "#0850ff", "#ff20c0"]}),
		L.call("zoom", {"wave": "pulse", "lo": 0.45, "hi": 1.0, "period": 2.0, "spread": 0.0})])
	var f_parw := _fx(d, Tr.s("Fondale a onde", "Backdrop waves"), "#7a5cff", [
		L.call("dimmer", {"lo": 0.1, "hi": 0.8, "period": 4.0, "symmetry": "mirror"}),
		L.call("color", {"wave": "ramp_up", "period": 16.0, "colors": ["#ff1070", "#5020ff", "#0090ff"]})])
	var f_key := _fx(d, Tr.s("Luce sul palco", "Key light"), "#fff0d0", [
		L.call("dimmer", {"wave": "const", "hi": 0.35}), L.call("color", {"wave": "const", "colors": ["#ffe2c0"]}), L.call("zoom", {"wave": "const", "hi": 0.3})])
	var f_blind := _fx(d, Tr.s("Blinder sul due", "Blinders on two"), "#ffd9a0", [
		L.call("dimmer", {"wave": "ramp_down", "period": 4.0, "spread": 0.0, "dur": 4.0, "delay": 0.0, "hi": 0.85})], 16.0)
	var f_strobe := _fx(d, Tr.s("Colpi di strobo", "Strobe hits"), "#ffffff", [
		L.call("dimmer", {"wave": "const", "dur": 1.0}), L.call("strobe", {"hi": 14.0, "dur": 1.0}),
		L.call("dimmer", {"wave": "const", "dur": 0.5, "mode": "after", "delay": 2.0}), L.call("strobe", {"hi": 20.0, "dur": 0.5})], 8.0)
	var f_rise := _fx(d, Tr.s("Salita", "Riser"), "#ff6a5a", [
		L.call("dimmer", {"wave": "pulse", "period": 1.0, "spread": 0.0, "dur": 8.0}),
		L.call("dimmer", {"wave": "pulse", "period": 0.5, "spread": 0.0, "dur": 4.0, "mode": "after"}),
		L.call("dimmer", {"wave": "pulse", "period": 0.25, "spread": 0.0, "dur": 4.0, "mode": "after"}),
		L.call("strobe", {"wave": "ramp_up", "lo": 4.0, "hi": 20.0, "period": 4.0, "spread": 0.0, "dur": 4.0})])
	var f_laser := _fx(d, Tr.s("Ventagli laser", "Laser fans"), "#50ff90", [
		L.call("gobo", {"hi": 0.0}), L.call("gobo_rot", {"wave": "sine", "lo": -0.10, "hi": 0.10, "period": 8.0}),
		L.call("zoom", {"wave": "sine", "lo": 0.1, "hi": 0.9, "period": 8.0, "spread": 0.0}),
		L.call("dimmer", {"wave": "square", "duty": 0.75, "period": 2.0, "spread": 1.0}),
		L.call("color", {"wave": "sine", "period": 16.0, "colors": ["#10ff40", "#10d0ff"]})])
	var f_tunnel := _fx(d, Tr.s("Tunnel laser", "Laser tunnel"), "#30e0c0", [
		L.call("gobo", {"hi": 1.0}), L.call("gobo_rot", {"hi": 0.15}),
		L.call("zoom", {"wave": "sine", "lo": 0.1, "hi": 0.5, "period": 16.0, "spread": 0.0}),
		L.call("dimmer", {"wave": "const", "hi": 0.6}), L.call("color", {"wave": "const", "colors": ["#2060ff"]})])
	var f_center := _fx(d, Tr.s("Raggi al centro", "Rays to centre"), "#e8f0ff", [
		L.call("aim", {"a": [0.0, 1.5, 0.0], "b": [0.0, 1.5, 0.0]}),
		L.call("dimmer", {"lo": 0.2, "hi": 0.9, "period": 8.0, "symmetry": "mirror"}),
		L.call("color", {"wave": "const", "colors": ["#ffffff"]})])
	var f_circle := _fx(d, Tr.s("Cerchi sincronizzati", "Synced circles"), "#38b6e8", [
		L.call("circle", {"period": 8.0, "amp_pan": 38.0, "amp_tilt": 24.0, "symmetry": "mirror"}),
		L.call("dimmer", {"wave": "const"}),
		L.call("color", {"wave": "ramp_up", "period": 16.0, "colors": ["#ff20a0", "#ffb000", "#20c0ff"]})])
	var f_wings := _fx(d, Tr.s("Ali di luce", "Wings of light"), "#6fd8ff", Presets.wings() + [
		Presets.out("dimmer", {"lo": 0.12, "period": 8.0, "spread": 0.5}),
		Presets.out("color", {"wave": "sine", "period": 16.0, "spread": 0.5, "colors": ["#10d8ff", "#3040ff", "#ff20c0"]})])

	var names := [Tr.s("Colpi", "Hits"), "Laser", "Beam", "Spot", "Wash", Tr.s("Barre", "Bars"), Tr.s("Fondale", "Backdrop"), Tr.s("Luce palco", "Key light")]
	for n: String in names:
		d.tracks.append(ShowData.new_track(d, n))
	var clip := func(track: int, fx: int, group: int, start: float, length: float, over := {}) -> void:
		var c := ShowData.new_clip(d, d.tracks[track].id, fx, start, length)
		c.group = group
		c.merge(over, true)
		d.clips.append(c)
	# Intro
	clip.call(4, f_breathe, wash, 0.0, 32.0, {"fade_in": 8.0})
	clip.call(3, f_gobo, spot, 8.0, 48.0, {"fade_in": 8.0, "fade_out": 4.0})
	clip.call(6, f_breathe, par, 0.0, 32.0, {"fade_in": 12.0, "gain": 0.7})
	clip.call(2, f_center, g_low, 16.0, 16.0, {"fade_in": 8.0, "fade_out": 2.0})
	# Salita
	clip.call(2, f_wave, g_all_beams, 32.0, 24.0, {"fade_in": 2.0})
	clip.call(4, f_breathe, wash, 32.0, 24.0, {"speed": 2.0})
	clip.call(5, f_chase, bar, 32.0, 32.0, {"fade_in": 4.0})
	clip.call(6, f_parw, par, 32.0, 32.0)
	clip.call(0, f_rise, strobe, 48.0, 16.0)
	clip.call(2, f_rise, g_all_beams, 56.0, 8.0, {"speed": 2.0})
	# Drop
	clip.call(0, f_strobe, strobe, 64.0, 32.0)
	clip.call(0, f_blind, blinder, 64.0, 32.0)
	clip.call(1, f_laser, laser, 64.0, 32.0)
	clip.call(2, f_bally, g_all_beams, 64.0, 16.0)
	clip.call(2, f_fan, g_all_beams, 80.0, 16.0)
	clip.call(3, f_spotdrop, spot, 64.0, 32.0)
	clip.call(4, f_washhit, wash, 64.0, 32.0)
	clip.call(5, f_chase, bar, 64.0, 32.0, {"speed": 2.0})
	clip.call(6, f_parw, par, 64.0, 32.0, {"speed": 2.0})
	# Pausa
	clip.call(1, f_tunnel, laser, 96.0, 32.0, {"fade_in": 4.0, "fade_out": 4.0})
	clip.call(2, f_center, g_up, 96.0, 24.0, {"fade_in": 2.0, "fade_out": 2.0})
	clip.call(3, f_gobo, spot, 100.0, 24.0, {"fade_in": 4.0, "fade_out": 4.0})
	clip.call(4, f_breathe, wash, 96.0, 28.0, {"fade_in": 2.0, "gain": 0.8})
	clip.call(6, f_breathe, par, 96.0, 28.0)
	clip.call(0, f_rise, strobe, 112.0, 16.0)
	clip.call(5, f_chase, bar, 112.0, 16.0, {"fade_in": 8.0})
	# Finale
	clip.call(0, f_strobe, strobe, 128.0, 60.0)
	clip.call(0, f_blind, blinder, 128.0, 60.0)
	clip.call(1, f_laser, laser, 128.0, 60.0)
	clip.call(2, f_circle, g_all_beams, 128.0, 16.0)
	clip.call(2, f_wings, g_all_beams, 144.0, 16.0)
	clip.call(2, f_fan, g_all_beams, 160.0, 12.0)
	clip.call(2, f_bally, g_all_beams, 172.0, 16.0)
	clip.call(3, f_spotdrop, spot, 128.0, 60.0)
	clip.call(4, f_washhit, wash, 128.0, 60.0)
	clip.call(5, f_chase, bar, 128.0, 60.0, {"speed": 2.0})
	clip.call(6, f_parw, par, 128.0, 60.0, {"speed": 2.0})
	# Coda
	clip.call(4, f_breathe, wash, 188.0, 8.0, {"fade_out": 7.0})
	clip.call(2, f_center, g_all_beams, 188.0, 8.0, {"fade_out": 6.0})
	clip.call(7, f_key, profile, 0.0, 192.0, {"fade_in": 8.0, "fade_out": 4.0})

	var pads := [f_wave, f_fan, f_bally, f_circle, f_center, f_chase, f_parw, f_breathe, f_strobe, f_blind, f_laser, f_tunnel, f_washhit, f_spotdrop, f_gobo, f_key, f_wings]
	var target := [g_all_beams, g_all_beams, g_all_beams, g_all_beams, g_all_beams, bar, par, wash, strobe, blinder, laser, laser, wash, spot, spot, profile, g_all_beams]
	for k in pads.size():
		var p := ShowData.new_pad(k, pads[k])
		p.group = target[k]
		p.flash = k in [8, 9]
		d.pads.append(p)
		d.effects.filter(func(e: Dictionary) -> bool: return e.id == pads[k])[0].group = target[k]
	# Ogni effetto sa gia' quali luci usare: i blocchi e i pad lo scrivono solo
	# quando ne vogliono altre.
	for list: Array in [d.clips, d.pads]:
		for c: Dictionary in list:
			if c.group == d.effects.filter(func(e: Dictionary) -> bool: return e.id == c.effect)[0].group:
				c.group = 0
	d.song = {"file": "demo.ogg", "title": "Neon Horizon", "bpm": BPM, "offset": 0.0, "length": 92.5}
	return d
