class_name PartsComponent
extends SimComponent
## Cuerpo (6 partes) + módulos del torso. Las piezas se desgastan y se reemplazan con ítems.

## slot_id → PartInstance
var parts: Dictionary = {}


func setup_default_robot() -> PartsComponent:
	parts.clear()
	## Costes bajos: una carga debe durar varios minutos de trabajo.
	_add(PartIds.HEAD, "Cabeza", 100.0, 0.015, 0.0008, 8, ItemIds.ELECTRONICS)
	_add(PartIds.TORSO, "Torso", 120.0, 0.012, 0.0015, 12, ItemIds.STEEL)
	_add(PartIds.ARM_LEFT, "Brazo Izq", 90.0, 0.06, 0.002, 10, ItemIds.ROBOT_ARM)
	_add(PartIds.ARM_RIGHT, "Brazo Der", 90.0, 0.06, 0.002, 10, ItemIds.ROBOT_ARM)
	_add(PartIds.LEG_LEFT, "Pierna Izq", 100.0, 0.025, 0.0015, 10, ItemIds.STEEL)
	_add(PartIds.LEG_RIGHT, "Pierna Der", 100.0, 0.025, 0.0015, 10, ItemIds.STEEL)
	_add(PartIds.CPU, "CPU", 80.0, 0.02, 0.0025, 14, ItemIds.ELECTRONICS)
	_add(PartIds.BATTERY_MOD, "Bateria", 100.0, 0.03, 0.0, 12, ItemIds.BATTERY)
	_add(PartIds.MAIN_MOTOR, "Motor", 100.0, 0.05, 0.0025, 12, ItemIds.MOTOR)
	_add(PartIds.SENSORS, "Sensores", 80.0, 0.025, 0.0012, 10, ItemIds.ELECTRONICS)
	_add(PartIds.AI_MODULE, "Modulo IA", 80.0, 0.02, 0.002, 16, ItemIds.ELECTRONICS)
	return self


func _add(
	slot: StringName,
	p_name: String,
	p_max: float,
	p_wear: float,
	p_energy: float,
	p_ticks: int,
	p_item: StringName
) -> void:
	parts[slot] = PartInstance.new().setup(slot, p_name, p_max, p_wear, p_energy, p_ticks, p_item)


func can_operate() -> bool:
	## Sin piernas operativas no se mueve; OFFLINE total no trabaja.
	if owner != null and owner.status == SimEnums.EntityStatus.OFFLINE:
		return false
	var left := get_part(PartIds.LEG_LEFT)
	var right := get_part(PartIds.LEG_RIGHT)
	var legs_ok := false
	if left != null and left.status < SimEnums.EntityStatus.BROKEN:
		legs_ok = true
	if right != null and right.status < SimEnums.EntityStatus.BROKEN:
		legs_ok = true
	return legs_ok


func can_manipulate() -> bool:
	var left := get_part(PartIds.ARM_LEFT)
	var right := get_part(PartIds.ARM_RIGHT)
	if left != null and left.status < SimEnums.EntityStatus.BROKEN:
		return true
	if right != null and right.status < SimEnums.EntityStatus.BROKEN:
		return true
	return false


func get_part(slot: StringName) -> PartInstance:
	return parts.get(slot, null)


func all_parts() -> Array:
	return parts.values()


func total_energy_cost() -> float:
	var total := 0.0
	for part in parts.values():
		var p := part as PartInstance
		if p.status != SimEnums.EntityStatus.OFFLINE:
			total += p.energy_cost_per_tick
	return total


## Pieza más dañada que aún necesita reparación.
func get_priority_damaged_part() -> PartInstance:
	var best: PartInstance = null
	for part in parts.values():
		var p := part as PartInstance
		if not p.needs_repair():
			continue
		if best == null or int(p.status) > int(best.status) or p.ratio() < best.ratio():
			best = p
	return best


func worst_status() -> SimEnums.EntityStatus:
	var worst: SimEnums.EntityStatus = SimEnums.EntityStatus.OPERATIONAL
	for part in parts.values():
		var p := part as PartInstance
		if p.status > worst:
			worst = p.status
	return worst


func replace_part(slot: StringName) -> bool:
	var part := get_part(slot)
	if part == null:
		return false
	part.restore_full()
	return true


func apply_wear_to_all(load_factor: float = 1.0) -> Array:
	## Devuelve slots que cruzaron a WORN/BROKEN en este tick.
	var newly_critical: Array = []
	for part in parts.values():
		var p := part as PartInstance
		var before := p.status
		p.apply_wear(p.wear_rate * load_factor)
		if p.status > before and p.needs_repair():
			newly_critical.append(p.slot_id)
	return newly_critical


func sync_owner_status() -> void:
	if owner == null:
		return
	var suggested := worst_status()
	if suggested > owner.status:
		var old := owner.status
		owner.set_status(suggested)
		EventBus.publish(EventNames.ENTITY_STATUS_CHANGED, {
			"entity_id": owner.id,
			"old_status": old,
			"new_status": suggested,
			"cause": &"part_failure",
		})


func debug_summary() -> String:
	var damaged: PackedStringArray = PackedStringArray()
	for part in parts.values():
		var p := part as PartInstance
		if p.needs_repair():
			damaged.append("%s:%s" % [String(p.slot_id), SimEnums.entity_status_name(p.status)])
	if damaged.is_empty():
		return "Parts:OK"
	return "Parts:!%s" % ",".join(damaged)
