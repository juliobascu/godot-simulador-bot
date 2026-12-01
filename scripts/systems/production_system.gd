class_name ProductionSystem
extends RefCounted
## Avanza colas de ProductionComponent y completa órdenes asociadas.


func tick(world: WorldState) -> void:
	for entity in world.registry.get_all():
		if not entity.has_component(ComponentKeys.PRODUCTION):
			continue
		_tick_facility(world, entity)


func _tick_facility(world: WorldState, entity: Entity) -> void:
	var prod: ProductionComponent = entity.get_component(ComponentKeys.PRODUCTION)
	if prod.queue.is_empty():
		return

	var job: Dictionary = prod.queue[0]
	job["ticks_left"] = int(job["ticks_left"]) - 1
	prod.queue[0] = job
	## Producir desgasta la facility.
	if entity.has_component(ComponentKeys.WEAR):
		(entity.get_component(ComponentKeys.WEAR) as WearComponent).add_load(0.2)

	if int(job["ticks_left"]) > 0:
		return

	prod.queue.pop_front()
	var output_item: StringName = job["output_item"]
	var output_qty := int(job["output_qty"])
	var delivered := output_qty
	## Preferir entregar al robot reclamante si está cerca (loop de venta más fluido).
	var order_id := int(job["order_id"])
	var order := world.orders.get_order(order_id)
	var to_facility := output_qty
	if order != null and order.claimed_by_id >= 0:
		var robot := world.registry.get_entity(order.claimed_by_id)
		if (
			robot != null
			and robot.has_component(ComponentKeys.INVENTORY)
			and _manhattan(robot.position, entity.position) <= 1
		):
			var rinv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)
			var put := rinv.add_item(output_item, output_qty)
			to_facility = output_qty - put
	if to_facility > 0 and entity.has_component(ComponentKeys.INVENTORY):
		var inv: InventoryComponent = entity.get_component(ComponentKeys.INVENTORY)
		inv.add_item(output_item, to_facility)

	if order != null and order.is_open():
		if order.status == SimOrder.Status.IN_PROGRESS or order.status == SimOrder.Status.CLAIMED:
			world.orders.complete(order_id, world.tick_index)

	EventBus.publish(EventNames.PRODUCTION_COMPLETED, {
		"entity_id": entity.id,
		"order_id": order_id,
		"item_id": output_item,
		"qty": output_qty,
	})


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
