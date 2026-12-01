class_name PartInstance
extends RefCounted
## Pieza instalada en un robot. Datos tipados (no Entity).

var slot_id: StringName = &""
var display_name: String = ""
var max_durability: float = 100.0
var durability: float = 100.0
var wear_rate: float = 0.02
var energy_cost_per_tick: float = 0.01
var replace_time_ticks: int = 10
## Ítem de inventario necesario para reemplazarla.
var replacement_item: StringName = &""
var status: SimEnums.EntityStatus = SimEnums.EntityStatus.OPERATIONAL


func setup(
	p_slot: StringName,
	p_name: String,
	p_max: float,
	p_wear: float,
	p_energy: float,
	p_replace_ticks: int,
	p_item: StringName
) -> PartInstance:
	slot_id = p_slot
	display_name = p_name
	max_durability = maxf(p_max, 1.0)
	durability = max_durability
	wear_rate = maxf(p_wear, 0.0)
	energy_cost_per_tick = maxf(p_energy, 0.0)
	replace_time_ticks = maxi(p_replace_ticks, 1)
	replacement_item = p_item
	status = SimEnums.EntityStatus.OPERATIONAL
	return self


func ratio() -> float:
	return durability / max_durability


func apply_wear(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var applied := minf(amount, durability)
	durability -= applied
	_refresh_status()
	return applied


func restore_full() -> void:
	durability = max_durability
	status = SimEnums.EntityStatus.OPERATIONAL


func needs_repair() -> bool:
	return status >= SimEnums.EntityStatus.WORN


func _refresh_status() -> void:
	var r := ratio()
	if r <= 0.05:
		status = SimEnums.EntityStatus.OFFLINE
	elif r <= 0.25:
		status = SimEnums.EntityStatus.BROKEN
	elif r <= 0.6:
		status = SimEnums.EntityStatus.WORN
	else:
		status = SimEnums.EntityStatus.OPERATIONAL
