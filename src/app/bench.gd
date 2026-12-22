class_name Bench
extends Node
## Misura le prestazioni sulla demo: arcaDeMX.exe -- --benchmark
## Scrive il risultato su console e in user://benchmark.txt, poi chiude.

const WARMUP := 2.5
const PARTS := [["drop", 64.0, 7.0], ["pausa", 100.0, 4.0], ["finale", 144.0, 7.0]]

var _part := -1
var _t := 0.0
var _last := 0
var _frames := PackedFloat32Array()
var _all := PackedFloat32Array()
var _gpu := 0.0
var _out := PackedStringArray()


func _ready() -> void:
	Settings.volatile = true
	Settings.values.seen_warning = true
	Settings.use_preset("ultra")
	Settings.values.vsync = false
	Settings.values.fps_limit = 0
	Settings.values.fullscreen = true
	Settings.values.adaptive = OS.get_cmdline_user_args().has("--adaptive")
	App.i.apply_settings()
	App.i.shell.close_modal()
	App.i.go("booth")
	App.i.cam.preset("crowd" if OS.get_cmdline_user_args().has("--close") else "front")
	App.i.booth.visible = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_t = -WARMUP


func _process(dt: float) -> void:
	var a := App.i
	_t += dt
	if _part < 0:
		if _t > 0.0:
			_next()
		return
	var now := Time.get_ticks_usec()
	if _t > 0.4:
		if _last > 0:
			_frames.append((now - _last) / 1000.0)
			_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		_last = now
	if _t > PARTS[_part][2]:
		_out.append(_line(PARTS[_part][0], _frames, _gpu / maxi(_frames.size(), 1)))
		_all.append_array(_frames)
		if _part == PARTS.size() - 1:
			_finish(a)
		else:
			_next()


func _next() -> void:
	_part += 1
	_t = 0.0
	_last = 0
	_gpu = 0.0
	_frames.clear()
	var t := App.i.transport
	t.play()
	t.seek(t.beat_to_time(PARTS[_part][1]))


static func _line(name: String, fr: PackedFloat32Array, gpu: float) -> String:
	var s := Array(fr)
	s.sort()
	var sum := 0.0
	for f: float in s:
		sum += f
	var n := maxi(s.size(), 1)
	# Quota di fotogrammi sotto i 60 fps.
	var slow := s.filter(func(f: float) -> bool: return f > 16.9).size()
	return "%-8s media %.1f fps | 1%% peggiore %.1f fps | sotto 60: %.1f%% | gpu %.1f ms" % [name, 1000.0 * n / maxf(sum, 0.001), 1000.0 / maxf(s[int(n * 0.99)] if not s.is_empty() else 1.0, 0.001), 100.0 * slow / n, gpu]


func _finish(a: App) -> void:
	set_process(false)
	if Settings.values.adaptive:
		_out.append("risoluzione adattiva attiva")
	_out.append(_line("totale", _all, 0.0).get_slice(" | gpu", 0))
	_out.insert(0, "arcaDeMX %s | %s | %s | %d luci | Ultra" % [App.VERSION, RenderingServer.get_video_adapter_name(), get_window().size, a.doc.data.fixtures.size()])
	var text := "\n".join(_out)
	print(text)
	var f := FileAccess.open("user://benchmark.txt", FileAccess.WRITE)
	if f:
		f.store_string(text + "\n")
		f.close()
	a.quit()
