class_name InventoryQuery
extends RefCounted
## Búsquedas de ítems y facilities. Usa stock disponible (no reservado).


static func find_item(world: WorldState, item_id: StringName, qty: int = 1) -> Dictionary:
	## Prefiere almacén, luego mayor stock disponible.
	var best: Dictionary = {}
	var best_score := -999999
	for entity in world.registry.get_all():
		if not entity.has_component(ComponentKeys.INVENTORY):
			continue
		var inv: InventoryComponent = entity.get_component(ComponentKeys.INVENTORY)
		var have := inv.available(item_id)
		if have < qty:
			continue
		var score := have
		if entity.entity_type == SimEnums.EntityType.WAREHOUSE:
			score += 1000
		if score > best_score:
			best_score = score
			best = {"entity_id": entity.id, "available": have}
	return best


static func find_warehouse(world: WorldState) -> Entity:
	var list := world.registry.get_by_type(SimEnums.EntityType.WAREHOUSE)
	if list.is_empty():
		return null
	return list[0]


static func find_facility_for_recipe(world: WorldState, recipe: RecipeDef, near: Vector2i = Vector2i.ZERO) -> Entity:
	if recipe == null:
		return null
	var best: Entity = null
	var best_d := 999999
	for entity in world.registry.get_all():
		if not entity.has_component(ComponentKeys.PRODUCTION):
			continue
		var prod: ProductionComponent = entity.get_component(ComponentKeys.PRODUCTION)
		if not prod.can_accept(recipe):
			continue
		var d := absi(near.x - entity.position.x) + absi(near.y - entity.position.y)
		if d < best_d:
			best_d = d
			best = entity
	return best


static func aggregate_item(world: WorldState, item_id: StringName) -> int:
	var total := 0
	for entity in world.registry.get_all():
		if entity.has_component(ComponentKeys.INVENTORY):
			total += (entity.get_component(ComponentKeys.INVENTORY) as InventoryComponent).count(item_id)
	return total
