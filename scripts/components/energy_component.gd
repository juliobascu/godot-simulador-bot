class_name EnergyComponent
extends SimComponent
## Almacén de energía / batería. Consumo pasivo por tick.

var max_energy: float = 100.0
var energy: float = 100.0
var drain_per_tick: float = 0.05
var low_threshold: float = 0.2


func setup(p_max: float, p_drain: float = 0.05, p_low: float = 0.2) -> EnergyComponent:
	max_energy = maxf(p_max, 1.0)
	energy = max_energy
	drain_per_tick = maxf(p_drain, 0.0)
	low_threshold = clampf(p_low, 0.0, 1.0)
	return self


func ratio() -> float:
	return energy / max_energy


func is_low() -> bool:
	return ratio() <= low_threshold


func is_empty() -> bool:
	return energy <= 0.0


func can_afford(cost: float) -> bool:
	return energy >= cost


## Consume energía. Devuelve false si no alcanza (no deja saldo negativo).
func consume(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if energy < amount:
		return false
	energy -= amount
	return true


## Intenta consumir; si no alcanza, vacía a 0 y devuelve lo consumido.
func consume_partial(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var applied := minf(amount, energy)
	energy -= applied
	return applied


func recharge(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var room := max_energy - energy
	var applied := minf(amount, room)
	energy += applied
	return applied


func on_sim_tick(_world: WorldState, _delta_sim: float) -> void:
	## EnergySystem se encarga del drenaje (fase 8).
	pass


func debug_summary() -> String:
	var flag := " LOW" if is_low() else ""
	return "E:%.1f/%.0f%s" % [energy, max_energy, flag]
