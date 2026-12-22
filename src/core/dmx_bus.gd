class_name DmxBus
extends RefCounted
## Universi DMX in memoria. Il motore effetti scrive qui, il rendering legge da
## qui. Una futura uscita Art-Net/sACN dovra' solo spedire questi buffer.

const CHANNELS := 512
const MAX_UNIVERSES := 16

var universes: Array[PackedByteArray] = []


func resize(count: int) -> void:
	count = clampi(count, 1, MAX_UNIVERSES)
	while universes.size() > count:
		universes.pop_back()
	while universes.size() < count:
		var u := PackedByteArray()
		u.resize(CHANNELS)
		universes.append(u)


func clear() -> void:
	for u in universes:
		u.fill(0)


## Universo e canale partono da 1, come sulle console reali.
func get_value(universe: int, channel: int) -> int:
	if universe < 1 or universe > universes.size() or channel < 1 or channel > CHANNELS:
		return 0
	return universes[universe - 1][channel - 1]


func set_value(universe: int, channel: int, value: int) -> void:
	if universe < 1 or universe > universes.size() or channel < 1 or channel > CHANNELS:
		return
	universes[universe - 1][channel - 1] = clampi(value, 0, 255)
