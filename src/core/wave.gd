class_name Wave
## Forme d'onda normalizzate: fase in cicli, uscita 0..1.

const SINE := 0
const TRIANGLE := 1
const SQUARE := 2
const RAMP_UP := 3
const RAMP_DOWN := 4
const PULSE := 5
const RANDOM := 6
const SMOOTH_RANDOM := 7
const CURVE := 8
const CONST := 9

const NAMES: Array[String] = ["sine", "triangle", "square", "ramp_up", "ramp_down", "pulse", "random", "smooth_random", "curve", "const"]


static func index(wave_name: String) -> int:
	return maxi(NAMES.find(wave_name), 0)


static func hash01(a: int, b: int) -> float:
	var h := (a * 374761393 + b * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	return float((h ^ (h >> 16)) & 0xFFFFFF) / 16777215.0


## unit distingue le luci tra loro nelle forme casuali.
static func sample(kind: int, phase: float, duty: float, unit: int, curve: PackedVector2Array) -> float:
	match kind:
		SINE:
			return 0.5 - 0.5 * cos(phase * TAU)
		TRIANGLE:
			var f := phase - floorf(phase)
			return 1.0 - absf(f * 2.0 - 1.0)
		SQUARE:
			return 1.0 if phase - floorf(phase) < duty else 0.0
		RAMP_UP:
			return phase - floorf(phase)
		RAMP_DOWN:
			return 1.0 - (phase - floorf(phase))
		PULSE:
			var f := phase - floorf(phase)
			return maxf(0.0, 1.0 - f / maxf(duty, 0.02)) ** 2
		RANDOM:
			return hash01(int(floorf(phase)), unit)
		SMOOTH_RANDOM:
			var c := floorf(phase)
			var f := phase - c
			return lerpf(hash01(int(c), unit), hash01(int(c) + 1, unit), f * f * (3.0 - 2.0 * f))
		CURVE:
			return sample_curve(curve, phase - floorf(phase))
	return 1.0


## Punti ordinati per x in 0..1; fuori dagli estremi raccorda il ciclo.
static func sample_curve(points: PackedVector2Array, x: float) -> float:
	var n := points.size()
	if n == 0:
		return 0.0
	if n == 1:
		return points[0].y
	var a := points[n - 1] - Vector2(1.0, 0.0)
	for i in n:
		var b := points[i]
		if x < b.x:
			var w := b.x - a.x
			return b.y if w < 0.00001 else lerpf(a.y, b.y, (x - a.x) / w)
		a = b
	var c := points[0] + Vector2(1.0, 0.0)
	var span := c.x - a.x
	return a.y if span < 0.00001 else lerpf(a.y, c.y, (x - a.x) / span)
