class_name NavigationComponent
extends SimComponent
## Movimiento en grid. Sin obstáculos aún: camino greedy Manhattan.

var target: Vector2i = Vector2i.ZERO
var has_target: bool = false
var steps_per_tick: int = 1
var move_energy_cost: float = 0.035


func set_target(pos: Vector2i) -> void:
	target = pos
	has_target = true


func clear_target() -> void:
	has_target = false


func is_at_target(entity: Entity) -> bool:
	return has_target and entity.position == target


## Avanza hacia el target. Devuelve true si llegó (o ya estaba).
func step_toward(entity: Entity, energy: EnergyComponent = null) -> bool:
	if not has_target:
		return true
	if entity.position == target:
		return true

	var steps_left := steps_per_tick
	while steps_left > 0 and entity.position != target:
		if energy != null and not energy.can_afford(move_energy_cost):
			break
		var delta := target - entity.position
		if abs(delta.x) >= abs(delta.y):
			entity.position.x += 1 if delta.x > 0 else -1
		else:
			entity.position.y += 1 if delta.y > 0 else -1
		if energy != null:
			energy.consume_partial(move_energy_cost)
		if entity.has_component(ComponentKeys.WEAR):
			(entity.get_component(ComponentKeys.WEAR) as WearComponent).add_load(0.08)
		steps_left -= 1

	return entity.position == target


func debug_summary() -> String:
	if not has_target:
		return "Nav:—"
	return "Nav→(%d,%d)" % [target.x, target.y]
