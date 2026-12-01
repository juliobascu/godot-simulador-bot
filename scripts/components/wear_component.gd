class_name WearComponent
extends SimComponent
## Desgaste / vida útil. No destruye la entidad: cambia status.
## La lógica de tick vive en WearSystem (fase 7).

var max_durability: float = 100.0
var durability: float = 100.0
var wear_per_tick: float = 0.01
## Carga acumulada este tick (movimiento, producción, estrés).
var pending_load: float = 0.0
## Cuánto wear extra por unidad de load.
var load_wear_factor: float = 0.04
## Probabilidad base de falla súbita (escala con deterioro).
var base_failure_chance: float = 0.0005
## Umbrales de ratio (durability/max)
var worn_ratio: float = 0.6
var broken_ratio: float = 0.25
var offline_ratio: float = 0.05


func setup(p_max: float, p_wear_per_tick: float = 0.01, p_fail: float = 0.0005) -> WearComponent:
	max_durability = maxf(p_max, 1.0)
	durability = max_durability
	wear_per_tick = maxf(p_wear_per_tick, 0.0)
	base_failure_chance = maxf(p_fail, 0.0)
	return self


func ratio() -> float:
	return durability / max_durability


func add_load(amount: float) -> void:
	if amount > 0.0:
		pending_load += amount


func clear_load() -> void:
	pending_load = 0.0


func apply_wear(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var applied := minf(amount, durability)
	durability -= applied
	return applied


func restore(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var room := max_durability - durability
	var applied := minf(amount, room)
	durability += applied
	return applied


func suggested_status() -> SimEnums.EntityStatus:
	var r := ratio()
	if r <= offline_ratio:
		return SimEnums.EntityStatus.OFFLINE
	if r <= broken_ratio:
		return SimEnums.EntityStatus.BROKEN
	if r <= worn_ratio:
		return SimEnums.EntityStatus.WORN
	return SimEnums.EntityStatus.OPERATIONAL


func sync_owner_status() -> void:
	if owner == null:
		return
	var suggested := suggested_status()
	if suggested > owner.status:
		var old_status := owner.status
		owner.set_status(suggested)
		EventBus.publish(EventNames.ENTITY_STATUS_CHANGED, {
			"entity_id": owner.id,
			"old_status": old_status,
			"new_status": suggested,
		})


func on_sim_tick(_world: WorldState, _delta_sim: float) -> void:
	## WearSystem se encarga del tick.
	pass


func debug_summary() -> String:
	var load_txt := ""
	if pending_load > 0.0:
		load_txt = " L:%.2f" % pending_load
	return "Wear:%.1f/%.0f%s" % [durability, max_durability, load_txt]
