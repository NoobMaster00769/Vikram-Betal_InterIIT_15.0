extends RefCounted
## Keeps the timeline alive without advancing any motion clocks.
var remaining: float = 0.0

func freeze(duration: float) -> void:
	remaining = maxf(remaining, duration)

func consume(delta: float) -> float:
	var used: float = minf(delta, remaining)
	remaining -= used
	return delta - used
