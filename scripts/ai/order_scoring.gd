class_name OrderScoring
extends RefCounted
## Puntuación para decidir qué orden reclamar.
## score = prioridad - distancia - penalización energía + bonus de rol.

const DISTANCE_WEIGHT := 0.35
const ENERGY_LOW_PENALTY := 8.0
const ROLE_MATCH_BONUS := 6.0


static func score(world: WorldState, robot: Entity, order: SimOrder) -> float:
	var ai: AIComponent = robot.get_component(ComponentKeys.AI)
	var target_pos := resolve_target_for_robot(world, robot, order)
	var dist := _manhattan(robot.position, target_pos)

	var result := order.priority
	result -= DISTANCE_WEIGHT * float(dist)

	if robot.has_component(ComponentKeys.ENERGY):
		var energy: EnergyComponent = robot.get_component(ComponentKeys.ENERGY)
		if energy.is_low():
			result -= ENERGY_LOW_PENALTY
		if order.type == SimOrder.Type.RECHARGE:
			result += 15.0

	if ai != null:
		result += _role_bonus(ai.role, order.type)

	return result


static func resolve_target_for_robot(world: WorldState, robot: Entity, order: SimOrder) -> Vector2i:
	match order.type:
		SimOrder.Type.REPAIR, SimOrder.Type.INSPECT:
			var target_id := int(order.payload.get("target_id", -1))
			var target := world.registry.get_entity(target_id)
			if target != null:
				return target.position
		SimOrder.Type.MINE:
			var mine_id := int(order.payload.get("facility_id", order.payload.get("target_id", -1)))
			var mine := world.registry.get_entity(mine_id)
			if mine != null:
				return mine.position
		SimOrder.Type.CRAFT:
			var fac_id := int(order.payload.get("facility_id", -1))
			if fac_id >= 0:
				var fac := world.registry.get_entity(fac_id)
				if fac != null:
					return fac.position
			var item_id: StringName = order.payload.get("item_id", &"")
			var recipe := world.recipes.get_recipe_for_output(item_id)
			var facility := InventoryQuery.find_facility_for_recipe(world, recipe, robot.position)
			if facility != null:
				return facility.position
		SimOrder.Type.RECHARGE:
			var station_id := int(order.payload.get("station_id", -1))
			if station_id >= 0:
				var station := world.registry.get_entity(station_id)
				if station != null:
					return station.position
			var nearest := _nearest_of_types(world, robot.position, [
				SimEnums.EntityType.CHARGING_STATION,
			])
			if nearest != null:
				return nearest.position
		SimOrder.Type.TRANSPORT:
			if bool(order.payload.get("holding", false)):
				var to_id := int(order.payload.get("to_id", -1))
				var to_e := world.registry.get_entity(to_id)
				if to_e != null:
					return to_e.position
			var from_id := int(order.payload.get("from_id", -1))
			var from_e := world.registry.get_entity(from_id)
			if from_e != null:
				return from_e.position
	return Vector2i.ZERO


static func _role_bonus(role: StringName, order_type: SimOrder.Type) -> float:
	match role:
		&"repairer":
			return ROLE_MATCH_BONUS if order_type == SimOrder.Type.REPAIR else 0.0
		&"crafter":
			return ROLE_MATCH_BONUS if order_type == SimOrder.Type.CRAFT else 0.0
		&"miner":
			return ROLE_MATCH_BONUS if order_type == SimOrder.Type.MINE else 0.0
		&"hauler":
			return ROLE_MATCH_BONUS if order_type == SimOrder.Type.TRANSPORT else 0.0
		&"cleaner":
			return ROLE_MATCH_BONUS if order_type == SimOrder.Type.INSPECT else 0.0
		_:
			return 1.0


static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func _nearest_of_types(world: WorldState, from: Vector2i, types: Array) -> Entity:
	var best: Entity = null
	var best_d := 999999
	for t in types:
		for entity in world.registry.get_by_type(t):
			var d := _manhattan(from, entity.position)
			if d < best_d:
				best_d = d
				best = entity
	return best
