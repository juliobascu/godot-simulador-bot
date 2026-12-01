class_name WearSystem
extends RefCounted
## Desgaste de entidades + piezas de robots.


func tick(world: WorldState) -> void:
	for entity in world.registry.get_all():
		if entity.has_component(ComponentKeys.PARTS):
			_tick_parts(world, entity)
		if entity.has_component(ComponentKeys.WEAR):
			_tick_entity_wear(world, entity)


func _tick_parts(world: WorldState, entity: Entity) -> void:
	var parts: PartsComponent = entity.get_component(ComponentKeys.PARTS)
	if not parts.enabled:
		return
	var load_factor := 1.0
	if entity.has_component(ComponentKeys.AI):
		var ai: AIComponent = entity.get_component(ComponentKeys.AI)
		if ai.state == AIComponent.State.MOVE_TO or ai.state == AIComponent.State.EXECUTE:
			load_factor = 1.6
	if entity.has_component(ComponentKeys.ENERGY):
		var energy: EnergyComponent = entity.get_component(ComponentKeys.ENERGY)
		if energy.is_low():
			load_factor *= 1.25

	var newly := parts.apply_wear_to_all(load_factor)
	for slot in newly:
		var part: PartInstance = parts.get_part(slot)
		if part == null:
			continue
		EventBus.publish(EventNames.PART_DAMAGED, {
			"entity_id": entity.id,
			"part_id": part.slot_id,
			"item_id": part.replacement_item,
			"part_status": part.status,
		})
	parts.sync_owner_status()


func _tick_entity_wear(world: WorldState, entity: Entity) -> void:
	var wear: WearComponent = entity.get_component(ComponentKeys.WEAR)
	if not wear.enabled:
		wear.clear_load()
		return
	if entity.status == SimEnums.EntityStatus.OFFLINE:
		wear.clear_load()
		return

	## Robots: el desgaste fino vive en Parts; el Wear es casco ligero.
	var amount := wear.wear_per_tick
	if entity.has_component(ComponentKeys.PARTS):
		amount *= 0.25

	amount += wear.pending_load * wear.load_wear_factor

	if entity.has_component(ComponentKeys.ENERGY):
		var energy: EnergyComponent = entity.get_component(ComponentKeys.ENERGY)
		if energy.is_low():
			amount *= 1.35
		if energy.is_empty():
			amount *= 1.2

	if entity.status == SimEnums.EntityStatus.WORN:
		amount *= 1.15
	elif entity.status == SimEnums.EntityStatus.BROKEN:
		amount *= 1.4

	wear.apply_wear(amount)

	var degrade := 1.0 - wear.ratio()
	var fail_chance := wear.base_failure_chance * degrade * degrade
	if wear.pending_load > 0.5:
		fail_chance *= 2.5
	if entity.status >= SimEnums.EntityStatus.WORN:
		fail_chance *= 2.0

	if fail_chance > 0.0 and world.rng.randf() < fail_chance:
		var spike := wear.max_durability * (0.08 + world.rng.randf() * 0.12)
		wear.apply_wear(spike)
		EventBus.publish(EventNames.ENTITY_FAILURE, {
			"entity_id": entity.id,
			"damage": spike,
			"wear_ratio": wear.ratio(),
		})

	wear.clear_load()
	wear.sync_owner_status()
