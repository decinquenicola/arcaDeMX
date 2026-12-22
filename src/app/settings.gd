class_name Settings
## Impostazioni salvate in user://settings.cfg.

const PATH := "user://settings.cfg"

## beam_steps/gobo_steps: campioni per fascio. shadows: luci con ombra.
const PRESETS := {
	"low": {"scale": 0.67, "beam_steps": 4, "gobo_steps": 8, "haze_noise": false, "reflections": false, "shadows": 0, "msaa": 0, "smaa": false, "glow": true},
	"medium": {"scale": 0.85, "beam_steps": 6, "gobo_steps": 10, "haze_noise": true, "reflections": false, "shadows": 4, "msaa": 0, "smaa": true, "glow": true},
	"high": {"scale": 1.0, "beam_steps": 8, "gobo_steps": 14, "haze_noise": true, "reflections": true, "shadows": 8, "msaa": 0, "smaa": true, "glow": true},
	"ultra": {"scale": 1.0, "beam_steps": 10, "gobo_steps": 18, "haze_noise": true, "reflections": true, "shadows": 12, "msaa": 1, "smaa": false, "glow": true},
}
const PRESET_ORDER: Array[String] = ["low", "medium", "high", "ultra"]

static var values := {}
## Nelle prove automatiche le impostazioni non vengono lette né salvate.
static var volatile := false


static func defaults() -> Dictionary:
	var d := {
		"preset": "ultra", "fullscreen": true, "vsync": true, "fps_limit": 0, "show_fps": true, "adaptive": true, "ui_scale": 1.0,
		"volume": 0.8, "english": not OS.get_locale_language().begins_with("it"), "calm_strobe": false,
		"last_project": "", "recent": [], "seen_warning": false,
	}
	d.merge(PRESETS.ultra)
	return d


static func load_all() -> void:
	values = defaults()
	if volatile:
		return
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	for k: String in values:
		var v: Variant = c.get_value("s", k, values[k])
		# Un file modificato a mano con tipi sbagliati non deve rompere l'avvio.
		if typeof(v) == typeof(values[k]) or (typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(values[k]) in [TYPE_INT, TYPE_FLOAT]):
			values[k] = v
	values.scale = clampf(float(values.scale), 0.4, 1.0)
	values.ui_scale = clampf(float(values.ui_scale), 0.7, 1.6)
	values.volume = clampf(float(values.volume), 0.0, 1.0)
	values.beam_steps = clampi(int(values.beam_steps), 2, 24)
	values.gobo_steps = clampi(int(values.gobo_steps), 4, 40)
	values.shadows = clampi(int(values.shadows), 0, 32)
	values.msaa = clampi(int(values.msaa), 0, 2)
	values.fps_limit = clampi(int(values.fps_limit), 0, 360)


static func save_all() -> void:
	if volatile:
		return
	var c := ConfigFile.new()
	for k: String in values:
		c.set_value("s", k, values[k])
	c.save(PATH)


static func get_v(k: String) -> Variant:
	return values.get(k)


static func put(k: String, v: Variant) -> void:
	values[k] = v
	if PRESETS.ultra.has(k):
		values.preset = _matching_preset()


static func use_preset(p: String) -> void:
	values.merge(PRESETS[p], true)
	values.preset = p


static func _matching_preset() -> String:
	for p in PRESET_ORDER:
		var same := true
		for k: String in PRESETS[p]:
			if not is_equal_approx(float(PRESETS[p][k]), float(values[k])):
				same = false
				break
		if same:
			return p
	return "custom"


static func add_recent(path: String) -> void:
	var r: Array = (values.recent as Array).duplicate()
	r.erase(path)
	r.push_front(path)
	values.recent = r.slice(0, 6)
	values.last_project = path
	save_all()
