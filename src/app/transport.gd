class_name Transport
extends Node
## Orologio dello show: segue il brano se c'e', altrimenti conta da solo.

signal state_changed
signal peaks_ready

const PEAK_RATE := 100.0  # picchi al secondo

var playing := false
var time := 0.0
var bpm := 120.0
var offset := 0.0
var song_length := 0.0
var show_beats := 0.0
var loop := false
var loop_a := 0.0
var loop_b := 0.0
var peaks := PackedFloat32Array()
var peaks_busy := false
var stream: AudioStream

var _player := AudioStreamPlayer.new()
var _job := 0
var _task := -1


func _ready() -> void:
	add_child(_player)


func _exit_tree() -> void:
	_job += 1
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


var beat: float:
	get:
		return (time - offset) * bpm / 60.0


func beat_to_time(b: float) -> float:
	return offset + b * 60.0 / bpm


## Fine dello show in secondi: il brano, oppure l'ultimo blocco.
func end_time() -> float:
	return maxf(song_length, beat_to_time(show_beats)) if song_length > 0.0 or show_beats > 0.0 else 0.0


func set_song(s: AudioStream) -> void:
	stop()
	stream = s
	_player.stream = s
	song_length = s.get_length() if s else 0.0
	peaks = PackedFloat32Array()
	_job += 1
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if s:
		peaks_busy = true
		_task = WorkerThreadPool.add_task(_scan_peaks.bind(s, _job))
	state_changed.emit()


func play() -> void:
	if playing:
		return
	var end := end_time()
	if end > 0.0 and time >= end - 0.02:
		time = 0.0
	playing = true
	_sync_player()
	state_changed.emit()


func pause() -> void:
	if not playing:
		return
	playing = false
	_player.stop()
	state_changed.emit()


func toggle() -> void:
	if playing:
		pause()
	else:
		play()


func stop() -> void:
	playing = false
	_player.stop()
	time = 0.0
	state_changed.emit()


func seek(t: float) -> void:
	time = clampf(t, minf(offset, 0.0), maxf(end_time(), 36000.0 if end_time() <= 0.0 else end_time()))
	if playing:
		_sync_player()


func _sync_player() -> void:
	if stream and time >= 0.0 and time < song_length - 0.01:
		_player.play(time)
	else:
		_player.stop()


func _process(dt: float) -> void:
	if not playing:
		return
	var before := time
	time += dt
	if stream:
		if _player.playing:
			var heard := _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
			var err := heard - time
			# Correzione dolce: niente scatti nelle luci per il jitter del mixer.
			if absf(err) > 0.12:
				if heard > 0.05:
					time = heard
			else:
				time += err * minf(dt * 6.0, 1.0)
			time = maxf(time, before)
		elif time >= 0.0 and time < song_length - 0.05:
			_player.play(time)
	if loop and loop_b > loop_a:
		var tb := beat_to_time(loop_b)
		if before < tb and time >= tb:
			seek(beat_to_time(loop_a) + (time - tb))
			return
	var end := end_time()
	if end > 0.0 and time >= end:
		time = end
		pause()


# --------------------------------------------------------------- forma d'onda
func _scan_peaks(s: AudioStream, job: int) -> void:
	var out := PackedFloat32Array()
	var pb := s.instantiate_playback()
	if pb:
		var rate := AudioServer.get_mix_rate()
		var win := int(rate / PEAK_RATE)
		var chunk := win * 50
		var total := int(ceil(s.get_length() * PEAK_RATE))
		pb.start(0.0)
		while out.size() < total and job == _job:
			var fr := pb.mix_audio(1.0, chunk)
			if fr.is_empty():
				break
			var full := fr.size()
			var i := 0
			while i + win <= full and out.size() < total:
				var m := 0.0
				var j := i
				while j < i + win:
					var v := fr[j]
					m = maxf(m, maxf(absf(v.x), absf(v.y)))
					j += 7
				out.append(minf(m, 1.0))
				i += win
			if full < chunk:
				break
	_peaks_done.call_deferred(out, job)


func _peaks_done(p: PackedFloat32Array, job: int) -> void:
	if job != _job:
		return
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	peaks = p
	peaks_busy = false
	peaks_ready.emit()


## Stima BPM e primo battito dagli attacchi del suono: Vector2(bpm, offset),
## Vector2.ZERO se il brano non ha un ritmo riconoscibile.
static func detect_bpm(p: PackedFloat32Array) -> Vector2:
	var n := p.size()
	if n < int(PEAK_RATE * 8.0):
		return Vector2.ZERO
	var on := PackedFloat32Array()
	on.resize(n)
	var mean := 0.0
	for i in range(1, n):
		on[i] = maxf(p[i] - p[i - 1], 0.0)
		mean += on[i] / n
	var energy := 0.0
	for i in n:
		on[i] -= mean
		energy += on[i] * on[i]
	if energy < 0.0001:
		return Vector2.ZERO
	# Autocorrelazione rada, poi un pettine preciso attorno ai candidati.
	var step := maxi(n / 9000, 1)
	var best_bpm := 0.0
	var best := -INF
	var bpm := 70.0
	while bpm <= 180.0:
		var lag := 60.0 / bpm * PEAK_RATE
		var sum := 0.0
		for m in [1, 2, 4]:
			var l := int(round(lag * m))
			var i := 0
			while i + l + 1 < n:
				sum += on[i] * maxf(on[i + l], on[i + l + 1])
				i += step
		# Preferenza leggera per i tempi piu' comuni.
		sum *= exp(-pow(log(bpm / 122.0) / log(2.0), 2.0) * 0.8)
		if sum > best:
			best = sum
			best_bpm = bpm
		bpm += 0.5
	var refined := best_bpm
	var top := -INF
	var phase := 0.0
	bpm = best_bpm - 1.0
	while bpm <= best_bpm + 1.0:
		var lag := 60.0 / bpm * PEAK_RATE
		for k in 24:
			var ph := lag * k / 24.0
			var sum := 0.0
			var x := ph
			while x < n - 1:
				sum += on[int(x)] + on[int(x) + 1]
				x += lag
			if sum > top:
				top = sum
				refined = bpm
				phase = ph
		bpm += 0.05
	var rounded := roundf(refined)
	if absf(refined - rounded) < 0.12:
		refined = rounded
	return Vector2(refined, phase / PEAK_RATE)
