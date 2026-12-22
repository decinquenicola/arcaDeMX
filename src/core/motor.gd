class_name Motor
## Cinematica di un asse motorizzato: velocita', accelerazione e frenata
## limitate, con aggancio morbido all'arrivo. Funzione pura: riceve posizione e
## velocita' e restituisce Vector2(posizione, velocita') dopo dt secondi.

const GAIN := 14.0
const BRAKE := 0.62
const MAX_STEP := 1.0 / 120.0


static func step(pos: float, vel: float, target: float, target_vel: float, vmax: float, acc: float, dt: float) -> Vector2:
	var left := minf(dt, 0.1)
	while left > 0.000001:
		var h := minf(left, MAX_STEP)
		left -= h
		var err := target - pos
		var mag := absf(err)
		# Frena in tempo: v^2 = 2 a s, poi avvicinamento esponenziale.
		var approach := minf(sqrt(2.0 * acc * BRAKE * mag), GAIN * mag)
		var want := clampf(signf(err) * approach + target_vel, -vmax, vmax)
		vel = move_toward(vel, want, acc * h)
		pos += vel * h
	return Vector2(pos, vel)
