class_name OrderReactor
extends RefCounted
## Reacciona a eventos del mundo creando órdenes (NeedsSystem semilla).

var _world: WorldState


func _init(world: WorldState) -> void:
	_world = world


func bind() -> void:
	EventBus.subscribe(EventNames.ENTITY_STATUS_CHANGED, _on_entity_status_changed)
	EventBus.subscribe(EventNames.ORDER_BLOCKED, _on_order_blocked)
	EventBus.subscribe(EventNames.PART_DAMAGED, _on_part_damaged)


func unbind() -> void:
	EventBus.unsubscribe(EventNames.ENTITY_STATUS_CHANGED, _on_entity_status_changed)
	EventBus.unsubscribe(EventNames.ORDER_BLOCKED, _on_order_blocked)
	EventBus.unsubscribe(EventNames.PART_DAMAGED, _on_part_damaged)


func _on_part_damaged(payload: Dictionary) -> void:
	var entity_id := int(payload.get("entity_id", -1))
	var part_id: StringName = payload.get("part_id", &"")
	var item_id: StringName = payload.get("item_id", &"")
	if entity_id < 0:
		return
	if _world.orders.has_open_for_target(SimOrder.Type.REPAIR, entity_id):
		## Si ya hay repair, enriquecer payload si falta part_id.
		_enrich_open_repair(entity_id, part_id, item_id)
		return
	var priority := 12.0
	var status := int(payload.get("part_status", SimEnums.EntityStatus.WORN))
	if status >= SimEnums.EntityStatus.BROKEN:
		priority = 22.0
	OrderFactory.repair(
		_world.orders, _world.tick_index, entity_id, priority, entity_id, part_id, item_id
	)


func _enrich_open_repair(entity_id: int, part_id: StringName, item_id: StringName) -> void:
	for order in _world.orders.get_open():
		if order.type != SimOrder.Type.REPAIR:
			continue
		if int(order.payload.get("target_id", -1)) != entity_id:
			continue
		if String(order.payload.get("part_id", "")).is_empty() and not String(part_id).is_empty():
			order.payload["part_id"] = part_id
		if String(order.payload.get("item_id", "")).is_empty() and not String(item_id).is_empty():
			order.payload["item_id"] = item_id
		return


func _on_entity_status_changed(payload: Dictionary) -> void:
	var entity_id := int(payload.get("entity_id", -1))
	var new_status: int = int(payload.get("new_status", 0))
	if entity_id < 0:
		return
	if new_status < SimEnums.EntityStatus.WORN:
		return
	if _world.orders.has_open_for_target(SimOrder.Type.REPAIR, entity_id):
		return

	var entity := _world.registry.get_entity(entity_id)
	var part_id: StringName = &""
	var item_id: StringName = ItemIds.ELECTRONICS
	if entity != null and entity.has_component(ComponentKeys.PARTS):
		var parts: PartsComponent = entity.get_component(ComponentKeys.PARTS)
		var damaged := parts.get_priority_damaged_part()
		if damaged != null:
			part_id = damaged.slot_id
			item_id = damaged.replacement_item
	elif entity != null and entity.entity_type == SimEnums.EntityType.SOLAR_PANEL:
		item_id = ItemIds.ELECTRONICS

	var priority := 10.0
	if new_status >= SimEnums.EntityStatus.BROKEN:
		priority = 20.0
	if new_status >= SimEnums.EntityStatus.OFFLINE:
		priority = 30.0
	OrderFactory.repair(
		_world.orders, _world.tick_index, entity_id, priority, entity_id, part_id, item_id
	)


func _on_order_blocked(payload: Dictionary) -> void:
	var order_id := int(payload.get("order_id", -1))
	var reason: StringName = payload.get("reason", &"")
	var order := _world.orders.get_order(order_id)
	if order == null:
		return
	if reason != &"missing_item":
		return

	var item_id: StringName = payload.get("item_id", &"")
	var qty := int(payload.get("qty", 1))
	if String(item_id).is_empty():
		return

	for child_id in order.child_order_ids:
		var child := _world.orders.get_order(child_id)
		if child == null or not child.is_open():
			continue
		if StringName(child.payload.get("item_id", &"")) == item_id:
			return

	var dest_id := int(payload.get("facility_id", -1))
	if dest_id < 0:
		dest_id = int(order.payload.get("facility_id", -1))
	## Reparación: entregar pieza de repuesto al robot reparador.
	if dest_id < 0 and order.type == SimOrder.Type.REPAIR and order.claimed_by_id >= 0:
		dest_id = order.claimed_by_id

	var found := InventoryQuery.find_item(_world, item_id, qty)
	if not found.is_empty() and dest_id >= 0:
		var from_id := int(found["entity_id"])
		if from_id != dest_id:
			OrderFactory.transport(
				_world.orders, _world.tick_index, item_id, qty, from_id, dest_id,
				8.0, order.claimed_by_id, order.id
			)
			return

	var kind: int = _world.recipes.get_provider(item_id)
	match kind:
		RecipeRegistry.ProviderKind.MINE:
			var mine := InventoryQuery.find_facility_for_recipe(
				_world, _world.recipes.get_recipe_for_output(item_id)
			)
			var mine_id := mine.id if mine != null else -1
			OrderFactory.mine(
				_world.orders, _world.tick_index, item_id, qty, mine_id,
				9.0, order.claimed_by_id, order.id
			)
		RecipeRegistry.ProviderKind.CRAFT, RecipeRegistry.ProviderKind.HARVEST:
			OrderFactory.craft(
				_world.orders, _world.tick_index, item_id, qty,
				9.0, order.claimed_by_id, order.id
			)
		_:
			if _world.recipes.get_recipe_for_output(item_id) != null:
				OrderFactory.craft(
					_world.orders, _world.tick_index, item_id, qty,
					9.0, order.claimed_by_id, order.id
				)
