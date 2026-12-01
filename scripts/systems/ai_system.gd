class_name AISystem
extends RefCounted
## Orquesta la FSM de todos los robots con AIComponent.

const REPAIR_WORK_TICKS := 8
const TRANSPORT_WORK_TICKS := 4
const CLEAN_WORK_TICKS := 6
const RECHARGE_PER_TICK := 8.0


func tick(world: WorldState) -> void:
	for robot in world.registry.get_by_type(SimEnums.EntityType.ROBOT):
		if not robot.has_component(ComponentKeys.AI):
			continue
		if not _robot_can_act(robot):
			continue
		_tick_robot(world, robot)
	## El operario humano usa la misma FSM (siempre manual).
	for human in world.registry.get_by_type(SimEnums.EntityType.HUMAN):
		if not human.has_component(ComponentKeys.AI):
			continue
		if human.status == SimEnums.EntityStatus.OFFLINE:
			continue
		_tick_robot(world, human)


func _robot_can_act(robot: Entity) -> bool:
	if robot.status == SimEnums.EntityStatus.OFFLINE:
		return false
	if robot.has_component(ComponentKeys.PARTS):
		var parts: PartsComponent = robot.get_component(ComponentKeys.PARTS)
		if not parts.can_operate():
			return false
	return true


func _tick_robot(world: WorldState, robot: Entity) -> void:
	var ai: AIComponent = robot.get_component(ComponentKeys.AI)
	ai.state_ticks += 1

	## Humanos no buscan estación solos; solo robots con batería crítica.
	if robot.entity_type == SimEnums.EntityType.ROBOT \
			and ai.state != AIComponent.State.RECHARGE and _energy_is_critical(robot):
		_begin_recharge(world, robot, ai)
		return

	match ai.state:
		AIComponent.State.IDLE:
			_state_idle(world, robot, ai)
		AIComponent.State.CLAIM_ORDER:
			_state_claim(world, robot, ai)
		AIComponent.State.MOVE_TO:
			_state_move(world, robot, ai)
		AIComponent.State.EXECUTE:
			_state_execute(world, robot, ai)
		AIComponent.State.BLOCKED_WAIT:
			_state_blocked_wait(world, robot, ai)
		AIComponent.State.RECHARGE:
			_state_recharge(world, robot, ai)


func _energy_is_critical(robot: Entity) -> bool:
	if not robot.has_component(ComponentKeys.ENERGY):
		return false
	var energy: EnergyComponent = robot.get_component(ComponentKeys.ENERGY)
	return energy.ratio() <= 0.12


func _state_idle(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	if ai.interrupted_order_id >= 0:
		var interrupted := world.orders.get_order(ai.interrupted_order_id)
		if interrupted != null and interrupted.is_open() and interrupted.claimed_by_id == robot.id:
			ai.current_order_id = ai.interrupted_order_id
			ai.interrupted_order_id = -1
			if interrupted.status == SimOrder.Status.BLOCKED:
				ai.set_state(AIComponent.State.BLOCKED_WAIT)
			else:
				var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
				nav.set_target(OrderScoring.resolve_target_for_robot(world, robot, interrupted))
				ai.set_state(AIComponent.State.MOVE_TO)
			return
		ai.interrupted_order_id = -1

	## Modo manual: solo obedece goto del jugador (no caza órdenes solo).
	if ai.manual_control:
		if ai.has_player_goto:
			var nav_m: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
			nav_m.set_target(ai.player_goto)
			ai.set_state(AIComponent.State.MOVE_TO)
		return

	var best_order: SimOrder = null
	var best_score := -INF
	for order in world.orders.get_claimable():
		var s := OrderScoring.score(world, robot, order)
		if s > best_score:
			best_score = s
			best_order = order
	if best_order == null:
		return
	ai.current_order_id = best_order.id
	_state_claim(world, robot, ai)


func _state_claim(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	var order := world.orders.get_order(ai.current_order_id)
	if order == null or order.status != SimOrder.Status.PENDING:
		_go_idle(robot, ai)
		return
	if not world.orders.claim(order.id, robot.id, world.tick_index):
		_go_idle(robot, ai)
		return
	if order.type == SimOrder.Type.TRANSPORT:
		if not LogisticsSystem.reserve_for_transport(world, order):
			world.orders.release(order.id, world.tick_index)
			_go_idle(robot, ai)
			return
	## Sin brazos no puede craft/repair/transport manipulación.
	if robot.has_component(ComponentKeys.PARTS):
		var parts: PartsComponent = robot.get_component(ComponentKeys.PARTS)
		if not parts.can_manipulate() and order.type != SimOrder.Type.RECHARGE and order.type != SimOrder.Type.INSPECT:
			if order.type == SimOrder.Type.TRANSPORT:
				LogisticsSystem.release_transport_reservation(world, order)
			world.orders.release(order.id, world.tick_index)
			_go_idle(robot, ai)
			return
	world.orders.start(order.id, world.tick_index)
	_ensure_facility_on_order(world, robot, order)
	var target := OrderScoring.resolve_target_for_robot(world, robot, order)
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	nav.set_target(target)
	ai.set_state(AIComponent.State.MOVE_TO)


func _ensure_facility_on_order(world: WorldState, robot: Entity, order: SimOrder) -> void:
	if order.type == SimOrder.Type.CRAFT or order.type == SimOrder.Type.MINE:
		if int(order.payload.get("facility_id", -1)) >= 0:
			return
		var item_id: StringName = order.payload.get("item_id", &"")
		var recipe := world.recipes.get_recipe_for_output(item_id)
		var facility := InventoryQuery.find_facility_for_recipe(world, recipe, robot.position)
		if facility != null:
			order.payload["facility_id"] = facility.id
			if order.type == SimOrder.Type.MINE:
				order.payload["target_id"] = facility.id


func _state_move(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	## Comando de movimiento del jugador (sin orden).
	if ai.current_order_id < 0 and ai.has_player_goto:
		var nav_goto: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
		var energy_goto: EnergyComponent = robot.get_component(ComponentKeys.ENERGY)
		if not nav_goto.has_target:
			nav_goto.set_target(ai.player_goto)
		if nav_goto.step_toward(robot, energy_goto):
			nav_goto.clear_target()
			if ai.pending_dump:
				_dump_inventory_to_nearest_warehouse(world, robot)
			if ai.pending_sell:
				_sell_inventory_at_market(world, robot)
			if ai.pending_loot_from_id >= 0:
				_loot_from_facility(world, robot, ai)
			ai.clear_player_goto()
			_go_idle(robot, ai)
		return

	var order := world.orders.get_order(ai.current_order_id)
	if order == null or not order.is_open():
		_go_idle(robot, ai)
		return
	if order.status == SimOrder.Status.BLOCKED:
		ai.set_state(AIComponent.State.BLOCKED_WAIT)
		return

	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	var energy: EnergyComponent = robot.get_component(ComponentKeys.ENERGY)
	if nav.step_toward(robot, energy):
		nav.clear_target()
		_begin_execute(world, robot, ai, order)


func _begin_execute(world: WorldState, robot: Entity, ai: AIComponent, order: SimOrder) -> void:
	var task: TaskComponent = robot.get_component(ComponentKeys.TASK)
	match order.type:
		SimOrder.Type.REPAIR:
			var ticks := REPAIR_WORK_TICKS
			_ensure_repair_payload(world, order)
			var target := world.registry.get_entity(int(order.payload.get("target_id", -1)))
			if target != null and target.has_component(ComponentKeys.PARTS):
				var parts: PartsComponent = target.get_component(ComponentKeys.PARTS)
				var part := parts.get_part(order.payload.get("part_id", &""))
				if part != null:
					ticks = part.replace_time_ticks
			task.begin(&"repair", ticks)
		SimOrder.Type.INSPECT:
			task.begin(&"clean", CLEAN_WORK_TICKS)
		SimOrder.Type.TRANSPORT:
			if bool(order.payload.get("holding", false)):
				task.begin(&"transport_drop", TRANSPORT_WORK_TICKS)
			else:
				task.begin(&"transport_pick", TRANSPORT_WORK_TICKS)
		SimOrder.Type.CRAFT, SimOrder.Type.MINE:
			task.begin(&"produce", 1)
		SimOrder.Type.RECHARGE:
			task.begin(&"recharge", 1)
		_:
			task.begin(&"work", 10)
	ai.set_state(AIComponent.State.EXECUTE)


func _state_execute(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	var order := world.orders.get_order(ai.current_order_id)
	if order == null or not order.is_open():
		_go_idle(robot, ai)
		return

	if order.status == SimOrder.Status.BLOCKED:
		ai.set_state(AIComponent.State.BLOCKED_WAIT)
		return

	match order.type:
		SimOrder.Type.CRAFT, SimOrder.Type.MINE:
			_execute_production(world, robot, ai, order)
		SimOrder.Type.TRANSPORT:
			_execute_transport(world, robot, ai, order)
		SimOrder.Type.REPAIR:
			_execute_repair(world, robot, ai, order)
		SimOrder.Type.INSPECT:
			_execute_clean(world, robot, ai, order)
		_:
			var task: TaskComponent = robot.get_component(ComponentKeys.TASK)
			if task.advance(1):
				world.orders.complete(order.id, world.tick_index)
				_go_idle(robot, ai)


func _execute_production(world: WorldState, robot: Entity, ai: AIComponent, order: SimOrder) -> void:
	var facility_id := int(order.payload.get("facility_id", -1))
	if facility_id < 0:
		facility_id = int(order.payload.get("target_id", -1))
	var facility := world.registry.get_entity(facility_id)
	if facility == null or not facility.has_component(ComponentKeys.PRODUCTION):
		world.orders.fail(order.id, world.tick_index)
		_go_idle(robot, ai)
		return

	var prod: ProductionComponent = facility.get_component(ComponentKeys.PRODUCTION)
	if prod.has_job_for_order(order.id):
		## ProductionSystem completará la orden; el robot espera.
		return

	var item_id: StringName = order.payload.get("item_id", &"")
	var recipe := world.recipes.get_recipe_for_output(item_id)
	if recipe == null:
		world.orders.fail(order.id, world.tick_index)
		_go_idle(robot, ai)
		return

	var inv: InventoryComponent = facility.get_component(ComponentKeys.INVENTORY)
	var energy: EnergyComponent = null
	if facility.has_component(ComponentKeys.ENERGY):
		energy = facility.get_component(ComponentKeys.ENERGY)

	var result := prod.try_start(recipe, order.id, inv, energy)
	if result["ok"]:
		return

	if result["reason"] == &"missing_item":
		var missing: Array = result["missing"]
		if missing.is_empty():
			return
		var first: Dictionary = missing[0]
		world.orders.block(order.id, &"missing_item", world.tick_index, {
			"item_id": first["item"],
			"qty": int(first["qty"]),
			"facility_id": facility.id,
		})
		order.payload["facility_id"] = facility.id
		ai.set_state(AIComponent.State.BLOCKED_WAIT)
		return

	## Cola llena u otro: esperar.
	pass


func _execute_transport(world: WorldState, robot: Entity, ai: AIComponent, order: SimOrder) -> void:
	var task: TaskComponent = robot.get_component(ComponentKeys.TASK)
	if not task.advance(1):
		return

	var item_id: StringName = order.payload.get("item_id", &"")
	var qty := int(order.payload.get("qty", 1))
	var robot_inv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)

	if task.label == &"transport_pick":
		var from_id := int(order.payload.get("from_id", -1))
		var from_e := world.registry.get_entity(from_id)
		if from_e != null and from_e.has_component(ComponentKeys.INVENTORY):
			var from_inv: InventoryComponent = from_e.get_component(ComponentKeys.INVENTORY)
			var taken := 0
			if bool(order.payload.get("reserved", false)):
				taken = from_inv.commit_reserved(item_id, qty)
			else:
				taken = from_inv.remove_item(item_id, qty)
			order.payload["reserved"] = false
			robot_inv.add_item(item_id, taken)
			order.payload["holding"] = true
			order.payload["holding_qty"] = taken
		var to_id := int(order.payload.get("to_id", -1))
		var to_e := world.registry.get_entity(to_id)
		var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
		if to_e != null:
			nav.set_target(to_e.position)
			ai.set_state(AIComponent.State.MOVE_TO)
		else:
			LogisticsSystem.release_transport_reservation(world, order)
			world.orders.fail(order.id, world.tick_index)
			_go_idle(robot, ai)
		return

	## Drop
	var to_id2 := int(order.payload.get("to_id", -1))
	var to_e2 := world.registry.get_entity(to_id2)
	var hold_qty := int(order.payload.get("holding_qty", qty))
	if to_e2 != null and to_e2.has_component(ComponentKeys.INVENTORY):
		var to_inv: InventoryComponent = to_e2.get_component(ComponentKeys.INVENTORY)
		var given := robot_inv.remove_item(item_id, hold_qty)
		to_inv.add_item(item_id, given)
	world.orders.complete(order.id, world.tick_index)
	_go_idle(robot, ai)


func _execute_clean(world: WorldState, robot: Entity, ai: AIComponent, order: SimOrder) -> void:
	var task: TaskComponent = robot.get_component(ComponentKeys.TASK)
	if not task.advance(1):
		return
	var target_id := int(order.payload.get("target_id", -1))
	var target := world.registry.get_entity(target_id)
	if target != null and target.has_component(ComponentKeys.POWER_SOURCE):
		var power: PowerSourceComponent = target.get_component(ComponentKeys.POWER_SOURCE)
		power.clean()
		if target.has_component(ComponentKeys.WEAR):
			(target.get_component(ComponentKeys.WEAR) as WearComponent).add_load(0.05)
	world.orders.complete(order.id, world.tick_index)
	_go_idle(robot, ai)


func _execute_repair(world: WorldState, robot: Entity, ai: AIComponent, order: SimOrder) -> void:
	_ensure_repair_payload(world, order)
	var needed: StringName = order.payload.get("item_id", ItemIds.ELECTRONICS)
	var robot_inv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)

	## Sin repuesto en inventario del reparador → bloquea (emerge craft/transport).
	if not robot_inv.has_item(needed, 1):
		if order.child_order_ids.is_empty() or _no_open_child_for_item(world, order, needed):
			world.orders.block(order.id, &"missing_item", world.tick_index, {
				"item_id": needed,
				"qty": 1,
				"facility_id": robot.id,
			})
			ai.set_state(AIComponent.State.BLOCKED_WAIT)
			return
		## Hijos en curso: esperar.
		ai.set_state(AIComponent.State.BLOCKED_WAIT)
		return

	var task: TaskComponent = robot.get_component(ComponentKeys.TASK)
	if not task.advance(1):
		return

	robot_inv.remove_item(needed, 1)
	_apply_repair(world, order)
	world.orders.complete(order.id, world.tick_index)
	_go_idle(robot, ai)


func _no_open_child_for_item(world: WorldState, order: SimOrder, item_id: StringName) -> bool:
	for child_id in order.child_order_ids:
		var child := world.orders.get_order(child_id)
		if child != null and child.is_open() and StringName(child.payload.get("item_id", &"")) == item_id:
			return false
	return true


func _ensure_repair_payload(world: WorldState, order: SimOrder) -> void:
	var target_id := int(order.payload.get("target_id", -1))
	var target := world.registry.get_entity(target_id)
	if target == null:
		return
	if String(order.payload.get("item_id", "")).is_empty():
		if target.has_component(ComponentKeys.PARTS):
			var parts: PartsComponent = target.get_component(ComponentKeys.PARTS)
			var damaged := parts.get_priority_damaged_part()
			if damaged != null:
				order.payload["part_id"] = damaged.slot_id
				order.payload["item_id"] = damaged.replacement_item
		else:
			order.payload["item_id"] = ItemIds.ELECTRONICS
	if String(order.payload.get("part_id", "")).is_empty() and target.has_component(ComponentKeys.PARTS):
		var parts2: PartsComponent = target.get_component(ComponentKeys.PARTS)
		var damaged2 := parts2.get_priority_damaged_part()
		if damaged2 != null:
			order.payload["part_id"] = damaged2.slot_id


func _state_blocked_wait(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	var order := world.orders.get_order(ai.current_order_id)
	if order == null or not order.is_open():
		_go_idle(robot, ai)
		return

	## Hijos listos: la orden padre volvió a IN_PROGRESS.
	if order.status == SimOrder.Status.IN_PROGRESS:
		match order.type:
			SimOrder.Type.REPAIR:
				_ensure_repair_payload(world, order)
				var ticks := REPAIR_WORK_TICKS
				var target := world.registry.get_entity(int(order.payload.get("target_id", -1)))
				if target != null and target.has_component(ComponentKeys.PARTS):
					var parts: PartsComponent = target.get_component(ComponentKeys.PARTS)
					var part := parts.get_part(order.payload.get("part_id", &""))
					if part != null:
						ticks = part.replace_time_ticks
				var task: TaskComponent = robot.get_component(ComponentKeys.TASK)
				task.begin(&"repair_install", ticks)
				ai.set_state(AIComponent.State.EXECUTE)
			SimOrder.Type.CRAFT, SimOrder.Type.MINE:
				ai.set_state(AIComponent.State.EXECUTE)
			_:
				ai.set_state(AIComponent.State.EXECUTE)
		return

	## Sigue BLOCKED: en Auto puede ayudar; en Manual el jugador decide.
	if ai.manual_control:
		return
	_try_claim_helper_order(world, robot, ai, order)


## Un robot bloqueado puede reclamar trabajo que desbloquee la cadena.
func _try_claim_helper_order(
	world: WorldState,
	robot: Entity,
	ai: AIComponent,
	blocked: SimOrder
) -> bool:
	var helper := _find_helper_order(world, robot, blocked)
	if helper == null:
		return false

	ai.interrupted_order_id = blocked.id
	ai.current_order_id = helper.id
	if not world.orders.claim(helper.id, robot.id, world.tick_index):
		ai.current_order_id = blocked.id
		return false

	world.orders.start(helper.id, world.tick_index)
	_ensure_facility_on_order(world, robot, helper)
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	nav.set_target(OrderScoring.resolve_target_for_robot(world, robot, helper))
	ai.set_state(AIComponent.State.MOVE_TO)
	return true


func _find_helper_order(world: WorldState, robot: Entity, blocked: SimOrder) -> SimOrder:
	var candidates: Array[SimOrder] = []

	## 1) Hijos PENDING de la orden bloqueada (prioridad).
	for child_id in blocked.child_order_ids:
		var child := world.orders.get_order(child_id)
		if child != null and child.status == SimOrder.Status.PENDING:
			candidates.append(child)

	## 2) Si no hay hijos libres, cualquier PENDING (rompe deadlocks globales).
	if candidates.is_empty():
		candidates = world.orders.get_claimable()

	if candidates.is_empty():
		return null

	var best: SimOrder = null
	var best_score := -INF
	for order in candidates:
		var s := OrderScoring.score(world, robot, order)
		if blocked.child_order_ids.has(order.id):
			s += 20.0
		if s > best_score:
			best_score = s
			best = order
	return best


func _state_recharge(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	var energy: EnergyComponent = robot.get_component(ComponentKeys.ENERGY)
	if nav.has_target:
		if not nav.step_toward(robot, energy):
			return
		nav.clear_target()

	## La estación debe tener energía (viene de la red / paneles).
	var order := world.orders.get_order(ai.current_order_id)
	var station_id := -1
	if order != null:
		station_id = int(order.payload.get("station_id", -1))
	var station := world.registry.get_entity(station_id)
	if station == null:
		station = _nearest_station(world, robot.position)

	var transferred := 0.0
	if station != null and station.has_component(ComponentKeys.ENERGY):
		var station_energy: EnergyComponent = station.get_component(ComponentKeys.ENERGY)
		transferred = station_energy.consume_partial(RECHARGE_PER_TICK)
		energy.recharge(transferred)
	else:
		## Sin estación: recarga mínima de emergencia (casi nada).
		energy.recharge(0.2)

	if energy.ratio() >= 0.85:
		if order != null and order.type == SimOrder.Type.RECHARGE and order.is_open():
			world.orders.complete(order.id, world.tick_index)
		ai.clear_order()
		ai.set_state(AIComponent.State.IDLE)
		if robot.has_component(ComponentKeys.TASK):
			(robot.get_component(ComponentKeys.TASK) as TaskComponent).clear()
	elif transferred <= 0.0 and energy.is_low():
		## Estación seca: esperar un poco; la red puede rellenar.
		pass


func _begin_recharge(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	if ai.current_order_id >= 0:
		var current := world.orders.get_order(ai.current_order_id)
		if current != null and current.claimed_by_id == robot.id and current.is_open():
			if current.status == SimOrder.Status.BLOCKED:
				ai.interrupted_order_id = current.id
			else:
				if current.type == SimOrder.Type.TRANSPORT:
					LogisticsSystem.release_transport_reservation(world, current)
				world.orders.release(current.id, world.tick_index)

	var station := _nearest_station(world, robot.position)
	var station_id := station.id if station != null else -1
	var order := OrderFactory.recharge(world.orders, world.tick_index, robot.id, station_id, 20.0)
	world.orders.claim(order.id, robot.id, world.tick_index)
	world.orders.start(order.id, world.tick_index)
	ai.current_order_id = order.id
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	if station != null:
		nav.set_target(station.position)
	else:
		nav.clear_target()
	ai.set_state(AIComponent.State.RECHARGE)


func _apply_repair(world: WorldState, order: SimOrder) -> void:
	var target_id := int(order.payload.get("target_id", -1))
	var target := world.registry.get_entity(target_id)
	if target == null:
		return
	var old_status := target.status
	var part_id: StringName = order.payload.get("part_id", &"")

	if target.has_component(ComponentKeys.PARTS) and not String(part_id).is_empty():
		var parts: PartsComponent = target.get_component(ComponentKeys.PARTS)
		parts.replace_part(part_id)
		## Status = peor pieza restante (puede seguir dañado en otra).
		var worst := parts.worst_status()
		target.set_status(worst)
	else:
		if target.has_component(ComponentKeys.WEAR):
			var wear: WearComponent = target.get_component(ComponentKeys.WEAR)
			wear.durability = wear.max_durability
		target.set_status(SimEnums.EntityStatus.OPERATIONAL)

	if target.has_component(ComponentKeys.POWER_SOURCE):
		(target.get_component(ComponentKeys.POWER_SOURCE) as PowerSourceComponent).clean()

	if target.status != old_status:
		EventBus.publish(EventNames.ENTITY_STATUS_CHANGED, {
			"entity_id": target.id,
			"old_status": old_status,
			"new_status": target.status,
		})


func _go_idle(robot: Entity, ai: AIComponent) -> void:
	ai.clear_order()
	ai.set_state(AIComponent.State.IDLE)
	if robot.has_component(ComponentKeys.TASK):
		(robot.get_component(ComponentKeys.TASK) as TaskComponent).clear()
	if robot.has_component(ComponentKeys.NAVIGATION):
		(robot.get_component(ComponentKeys.NAVIGATION) as NavigationComponent).clear_target()


func _dump_inventory_to_nearest_warehouse(world: WorldState, robot: Entity) -> void:
	if not robot.has_component(ComponentKeys.INVENTORY):
		return
	var whs := world.registry.get_by_type(SimEnums.EntityType.WAREHOUSE)
	if whs.is_empty():
		whs = world.registry.get_by_type(SimEnums.EntityType.MARKET)
	if whs.is_empty():
		return
	var wh: Entity = whs[0]
	var best_d := 999999
	for candidate in whs:
		var d := absi(robot.position.x - candidate.position.x) + absi(robot.position.y - candidate.position.y)
		if d < best_d:
			best_d = d
			wh = candidate
	if not wh.has_component(ComponentKeys.INVENTORY):
		return
	var from_inv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)
	var to_inv: InventoryComponent = wh.get_component(ComponentKeys.INVENTORY)
	var keys: Array = from_inv.items.keys()
	for item_id in keys:
		var qty: int = from_inv.available(item_id)
		if qty <= 0:
			continue
		var taken := from_inv.remove_item(item_id, qty)
		var put := to_inv.add_item(item_id, taken)
		if put < taken:
			from_inv.add_item(item_id, taken - put)


func _sell_inventory_at_market(world: WorldState, robot: Entity) -> void:
	if not robot.has_component(ComponentKeys.INVENTORY):
		return
	var inv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)
	var gained := 0
	var keys: Array = inv.items.keys()
	for item_id in keys:
		var price := Economy.sell_price(item_id)
		if price <= 0:
			continue
		var qty: int = inv.available(item_id)
		if qty <= 0:
			continue
		inv.remove_item(item_id, qty)
		gained += price * qty
	world.credits += gained
	world.last_income = gained


func _loot_from_facility(world: WorldState, robot: Entity, ai: AIComponent) -> void:
	var fac := world.registry.get_entity(ai.pending_loot_from_id)
	if fac == null or not fac.has_component(ComponentKeys.INVENTORY):
		return
	if not robot.has_component(ComponentKeys.INVENTORY):
		return
	var from_inv: InventoryComponent = fac.get_component(ComponentKeys.INVENTORY)
	var to_inv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)
	var item_id := ai.pending_loot_item
	var want := ai.pending_loot_qty
	if String(item_id).is_empty():
		## Recoger todo lo disponible.
		var keys: Array = from_inv.items.keys()
		for k in keys:
			var qty: int = from_inv.available(k)
			if qty <= 0:
				continue
			var taken := from_inv.remove_item(k, qty)
			var put := to_inv.add_item(k, taken)
			if put < taken:
				from_inv.add_item(k, taken - put)
		return
	var have := from_inv.available(item_id)
	var take_n := have if want <= 0 else mini(have, want)
	if take_n <= 0:
		return
	var taken2 := from_inv.remove_item(item_id, take_n)
	var put2 := to_inv.add_item(item_id, taken2)
	if put2 < taken2:
		from_inv.add_item(item_id, taken2 - put2)


func _nearest_station(world: WorldState, from: Vector2i) -> Entity:
	var best: Entity = null
	var best_d := 999999
	for station in world.registry.get_by_type(SimEnums.EntityType.CHARGING_STATION):
		var d := absi(from.x - station.position.x) + absi(from.y - station.position.y)
		if d < best_d:
			best_d = d
			best = station
	return best
