class_name SimulationClock
extends Node
## Reloj lógico de la simulación. Emite ticks a tick_hz * time_scale.

signal ticked(tick_index: int, delta_sim: float)

@export var tick_hz: float = 10.0
@export var time_scale: float = 1.0
@export var paused: bool = false

var tick_index: int = 0
var _accumulator: float = 0.0


func _process(delta: float) -> void:
	if paused:
		return
	if tick_hz <= 0.0:
		return

	_accumulator += delta * time_scale
	var step := 1.0 / tick_hz
	## Evita espirales si el frame es muy largo.
	var max_steps := 5
	var steps := 0
	while _accumulator >= step and steps < max_steps:
		_accumulator -= step
		tick_index += 1
		steps += 1
		ticked.emit(tick_index, step)
