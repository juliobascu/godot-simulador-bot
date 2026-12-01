class_name SimulationRunner
extends RefCounted
## Juego: operario humano → minar/vender → comprar robot → automatizar.

var world: WorldState
var reactor: OrderReactor
var ai_system: AISystem
var production_system: ProductionSystem
var wear_system: WearSystem
var energy_system: EnergySystem
var logistics_system: LogisticsSystem
var metrics_system: MetricsSystem
var failure_count: int = 0
var robot_serial: int = 0
var panel_serial: int = 0
var charger_serial: int = 0
var smelter_serial: int = 0
var factory_serial: int = 0
var warehouse_serial: int = 0
var mine_serial: int = 0
var market_serial: int = 0
var freeze_on_collapse: bool = false
var _frozen: bool = false
var last_player_message: String = ""


func setup_basic(seed_value: int = 42) -> void:
	EventBus.clear_all()
	_frozen = false
	failure_count = 0
	robot_serial = 0
	panel_serial = 0
	charger_serial = 0
	smelter_serial = 0
	factory_serial = 0
	warehouse_serial = 0
	mine_serial = 0
	market_serial = 0
	last_player_message = "Eres el Operario. Mina hierro o tala arboles, vende, compra panel/robot."

	world = WorldState.new(seed_value)
	reactor = OrderReactor.new(world)
	reactor.bind()
	ai_system = AISystem.new()
	production_system = ProductionSystem.new()
	wear_system = WearSystem.new()
	energy_system = EnergySystem.new()
	logistics_system = LogisticsSystem.new()
	metrics_system = MetricsSystem.new()
	metrics_system.bind(world)
	EventBus.subscribe(EventNames.ENTITY_FAILURE, _on_failure)
	EventBus.subscribe(EventNames.COLLAPSE_DETECTED, _on_collapse_soft)

	_spawn_starter()


func tick(_delta_sim: float = 0.1) -> void:
	if _frozen and freeze_on_collapse:
		return
	energy_system.tick(world)
	for entity in world.registry.get_all():
		entity.tick_components(world, _delta_sim)
	ai_system.tick(world)
	production_system.tick(world)
	logistics_system.tick(world)
	wear_system.tick(world)
	metrics_system.tick(world, energy_system)


func acknowledge_collapse() -> void:
	_frozen = false
	var rep := metrics_system.report
	rep.collapsed = false
	if rep.health == CollapseReport.Health.COLLAPSED:
		rep.health = CollapseReport.Health.RISK
	metrics_system.blocked_high_streak = 0
	metrics_system.energy_deficit_streak = 0
	metrics_system.done_stall_streak = 0
	metrics_system.collapse_grace_ticks = 250


func is_frozen() -> bool:
	return _frozen and freeze_on_collapse


## ——— Control del jugador ———

func set_manual_control(entity_id: int, enabled: bool) -> bool:
	var agent := _get_agent(entity_id)
	if agent == null:
		return false
	if agent.entity_type == SimEnums.EntityType.HUMAN:
		last_player_message = "Tu operario siempre se controla a mano"
		return false
	var ai: AIComponent = agent.get_component(ComponentKeys.AI)
	ai.manual_control = enabled
	if enabled:
		_abort_robot_work(agent, ai)
		last_player_message = "%s en Manual" % agent.display_name
	else:
		ai.clear_player_goto()
		last_player_message = "%s en Auto" % agent.display_name
	return true


func toggle_manual_control(entity_id: int) -> bool:
	var agent := _get_agent(entity_id)
	if agent == null:
		return false
	var ai: AIComponent = agent.get_component(ComponentKeys.AI)
	return set_manual_control(entity_id, not ai.manual_control)


func player_goto(agent_id: int, cell: Vector2i) -> bool:
	var agent := _get_agent(agent_id)
	if agent == null:
		return false
	var ai: AIComponent = agent.get_component(ComponentKeys.AI)
	_abort_robot_work(agent, ai)
	ai.has_player_goto = true
	ai.player_goto = cell
	ai.current_order_id = -1
	var nav: NavigationComponent = agent.get_component(ComponentKeys.NAVIGATION)
	nav.set_target(cell)
	ai.set_state(AIComponent.State.MOVE_TO)
	last_player_message = "%s → (%d,%d)" % [agent.display_name, cell.x, cell.y]
	return true


func player_interact(agent_id: int, target_id: int) -> String:
	var agent := _get_agent(agent_id)
	var target := world.registry.get_entity(target_id)
	if agent == null or target == null:
		last_player_message = "Objetivo invalido"
		return last_player_message
	if target_id == agent_id:
		last_player_message = "%s listo" % agent.display_name
		return last_player_message

	var ai: AIComponent = agent.get_component(ComponentKeys.AI)
	_abort_robot_work(agent, ai)

	match target.entity_type:
		SimEnums.EntityType.MINE:
			return _interact_mine(agent, ai, target)
		SimEnums.EntityType.TREE:
			return _interact_tree(agent, ai, target)
		SimEnums.EntityType.MARKET:
			return _command_sell(agent, ai, target)
		SimEnums.EntityType.SMELTER:
			_deposit_for_craft(agent, target, ItemIds.STEEL)
			var steel_ord := OrderFactory.craft(world.orders, world.tick_index, ItemIds.STEEL, 1, 13.0, agent.id)
			steel_ord.payload["facility_id"] = target.id
			return _assign_order(agent, ai, steel_ord, "Fundir acero")
		SimEnums.EntityType.FACTORY:
			var item := _factory_priority_item()
			_deposit_for_craft(agent, target, item)
			var craft_ord := OrderFactory.craft(world.orders, world.tick_index, item, 1, 14.0, agent.id)
			craft_ord.payload["facility_id"] = target.id
			return _assign_order(agent, ai, craft_ord, "Fabricar %s" % String(item))
		SimEnums.EntityType.CHARGING_STATION:
			if agent.entity_type == SimEnums.EntityType.HUMAN:
				var bat := 0
				if target.has_component(ComponentKeys.ENERGY):
					bat = int((target.get_component(ComponentKeys.ENERGY) as EnergyComponent).ratio() * 100.0)
				last_player_message = "Estacion: bateria %d%% (guarda energia solar para robots)" % bat
				return last_player_message
			return _assign_order(agent, ai, OrderFactory.recharge(
				world.orders, world.tick_index, agent.id, target.id, 18.0
			), "Recargar")
		SimEnums.EntityType.SOLAR_PANEL:
			return _assign_order(agent, ai, OrderFactory.clean(
				world.orders, world.tick_index, target.id, 12.0, agent.id
			), "Limpiar panel")
		SimEnums.EntityType.WAREHOUSE:
			return _command_dump(agent, ai, target)
		SimEnums.EntityType.ROBOT:
			if robot_needs_repair(target):
				return _assign_order(agent, ai, OrderFactory.repair(
					world.orders, world.tick_index, target.id, 16.0, agent.id
				), "Reparar %s" % target.display_name)
			last_player_message = "%s esta operativo" % target.display_name
			return last_player_message
		_:
			player_goto(agent_id, target.position)
			last_player_message = "Mover cerca de %s" % target.display_name
			return last_player_message


func try_buy_place(entity_type: SimEnums.EntityType, pos: Vector2i) -> Entity:
	if not is_cell_buildable(pos):
		last_player_message = "Celda ocupada"
		return null
	var cost := Economy.buy_cost(entity_type)
	if world.credits < cost:
		last_player_message = "Faltan creditos (%d / %d)" % [world.credits, cost]
		return null
	world.credits -= cost
	var e: Entity = null
	match entity_type:
		SimEnums.EntityType.ROBOT:
			e = add_robot(&"general", pos)
		SimEnums.EntityType.SOLAR_PANEL:
			e = add_solar_panel(pos)
		SimEnums.EntityType.CHARGING_STATION:
			e = add_charger(pos)
		SimEnums.EntityType.SMELTER:
			e = add_smelter(pos)
		SimEnums.EntityType.FACTORY:
			e = add_factory(pos)
		SimEnums.EntityType.WAREHOUSE:
			e = add_warehouse(pos)
		SimEnums.EntityType.MINE:
			e = add_mine(pos)
		SimEnums.EntityType.MARKET:
			e = add_market(pos)
		_:
			world.credits += cost
			last_player_message = "No se puede comprar eso"
			return null
	last_player_message = "Comprado %s (-%d creditos)" % [e.display_name, cost]
	return e


func add_robot(role: StringName = &"general", pos: Vector2i = Vector2i(-1, -1)) -> Entity:
	robot_serial += 1
	if pos.x < 0:
		pos = _find_free_near(Vector2i(4, 4))
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.ROBOT, pos, "Robot-%d" % robot_serial)
	EntityAssembler.attach_defaults(entity)
	EntityAssembler.set_robot_role(entity, role)
	if entity.has_component(ComponentKeys.AI):
		(entity.get_component(ComponentKeys.AI) as AIComponent).manual_control = true
	return entity


func add_solar_panel(pos: Vector2i = Vector2i(-1, -1)) -> Entity:
	panel_serial += 1
	if pos.x < 0:
		pos = _find_free_near(Vector2i(12, 2))
	pos = _ensure_free(pos)
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.SOLAR_PANEL, pos, "Panel-%d" % panel_serial)
	EntityAssembler.attach_defaults(entity)
	return entity


func add_charger(pos: Vector2i = Vector2i(-1, -1)) -> Entity:
	charger_serial += 1
	if pos.x < 0:
		pos = _find_free_near(Vector2i(10, 4))
	pos = _ensure_free(pos)
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.CHARGING_STATION, pos, "Carga-%d" % charger_serial)
	EntityAssembler.attach_defaults(entity)
	return entity


func add_smelter(pos: Vector2i) -> Entity:
	smelter_serial += 1
	pos = _ensure_free(pos)
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.SMELTER, pos, "Fundicion-%d" % smelter_serial)
	EntityAssembler.attach_defaults(entity)
	return entity


func add_factory(pos: Vector2i) -> Entity:
	factory_serial += 1
	pos = _ensure_free(pos)
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.FACTORY, pos, "Fabrica-%d" % factory_serial)
	EntityAssembler.attach_defaults(entity)
	return entity


func add_warehouse(pos: Vector2i) -> Entity:
	warehouse_serial += 1
	pos = _ensure_free(pos)
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.WAREHOUSE, pos, "Almacen-%d" % warehouse_serial)
	EntityAssembler.attach_defaults(entity)
	return entity


func add_mine(pos: Vector2i) -> Entity:
	mine_serial += 1
	pos = _ensure_free(pos)
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.MINE, pos, "Mina-%d" % mine_serial)
	EntityAssembler.attach_defaults(entity)
	return entity


func add_market(pos: Vector2i) -> Entity:
	market_serial += 1
	pos = _ensure_free(pos)
	var entity: Entity = world.registry.spawn(SimEnums.EntityType.MARKET, pos, "Mercado-%d" % market_serial)
	EntityAssembler.attach_defaults(entity)
	return entity


func set_robot_role(entity_id: int, role: StringName) -> bool:
	var entity := world.registry.get_entity(entity_id)
	if entity == null or entity.entity_type != SimEnums.EntityType.ROBOT:
		return false
	EntityAssembler.set_robot_role(entity, role)
	return true


func is_cell_buildable(pos: Vector2i) -> bool:
	if pos.x < 0 or pos.y < 0 or pos.x >= 16 or pos.y >= 12:
		return false
	for entity in world.registry.get_all():
		if entity.position == pos:
			## Agentes pueden compartir celda; edificios no.
			if entity.entity_type == SimEnums.EntityType.ROBOT or entity.entity_type == SimEnums.EntityType.HUMAN:
				continue
			return false
	return true


func robot_needs_repair(robot: Entity) -> bool:
	if robot == null:
		return false
	if robot.status >= SimEnums.EntityStatus.WORN:
		return true
	if not robot.has_component(ComponentKeys.PARTS):
		return false
	return (robot.get_component(ComponentKeys.PARTS) as PartsComponent).get_priority_damaged_part() != null


func inject_to_warehouse(item_id: StringName, qty: int) -> int:
	var dest := _find_warehouse()
	if dest == null:
		var markets := world.registry.get_by_type(SimEnums.EntityType.MARKET)
		if markets.is_empty():
			return 0
		dest = markets[0]
	if not dest.has_component(ComponentKeys.INVENTORY):
		return 0
	return (dest.get_component(ComponentKeys.INVENTORY) as InventoryComponent).add_item(item_id, qty)


func _interact_mine(agent: Entity, ai: AIComponent, mine: Entity) -> String:
	if mine.has_component(ComponentKeys.INVENTORY):
		var minv: InventoryComponent = mine.get_component(ComponentKeys.INVENTORY)
		if minv.available(ItemIds.IRON) > 0:
			return _command_loot(agent, ai, mine, ItemIds.IRON, 12)
	var mine_ord := OrderFactory.mine(world.orders, world.tick_index, ItemIds.IRON, 6, mine.id, 14.0, agent.id)
	mine_ord.payload["facility_id"] = mine.id
	return _assign_order(agent, ai, mine_ord, "Minar hierro")


func _interact_tree(agent: Entity, ai: AIComponent, tree: Entity) -> String:
	if tree.has_component(ComponentKeys.INVENTORY):
		var tinv: InventoryComponent = tree.get_component(ComponentKeys.INVENTORY)
		if tinv.available(ItemIds.WOOD) <= 0:
			tinv.add_item(ItemIds.WOOD, 5)
	return _command_loot(agent, ai, tree, ItemIds.WOOD, 5)


func _command_sell(robot: Entity, ai: AIComponent, market: Entity) -> String:
	ai.clear_player_goto()
	ai.has_player_goto = true
	ai.player_goto = market.position
	ai.pending_sell = true
	ai.current_order_id = -1
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	nav.set_target(market.position)
	ai.set_state(AIComponent.State.MOVE_TO)
	last_player_message = "%s va a vender en el Mercado" % robot.display_name
	return last_player_message


func _command_loot(robot: Entity, ai: AIComponent, fac: Entity, item_id: StringName, qty: int) -> String:
	ai.clear_player_goto()
	ai.has_player_goto = true
	ai.player_goto = fac.position
	ai.pending_loot_from_id = fac.id
	ai.pending_loot_item = item_id
	ai.pending_loot_qty = qty
	ai.current_order_id = -1
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	nav.set_target(fac.position)
	ai.set_state(AIComponent.State.MOVE_TO)
	last_player_message = "%s recoge %s" % [robot.display_name, String(item_id)]
	return last_player_message


func _command_dump(robot: Entity, ai: AIComponent, warehouse: Entity) -> String:
	ai.clear_player_goto()
	ai.has_player_goto = true
	ai.player_goto = warehouse.position
	ai.pending_dump = true
	ai.current_order_id = -1
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	nav.set_target(warehouse.position)
	ai.set_state(AIComponent.State.MOVE_TO)
	last_player_message = "%s deja carga en almacen" % robot.display_name
	return last_player_message


func _deposit_for_craft(robot: Entity, facility: Entity, output_item: StringName) -> void:
	if not robot.has_component(ComponentKeys.INVENTORY) or not facility.has_component(ComponentKeys.INVENTORY):
		return
	var recipe := world.recipes.get_recipe_for_output(output_item)
	if recipe == null:
		return
	var from_inv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)
	var to_inv: InventoryComponent = facility.get_component(ComponentKeys.INVENTORY)
	for inp in recipe.inputs:
		var item: StringName = inp["item"]
		var need: int = int(inp["qty"])
		var have_fac := to_inv.available(item)
		var missing := maxi(need - have_fac, 0)
		if missing <= 0:
			continue
		var take := mini(missing, from_inv.available(item))
		if take <= 0:
			continue
		from_inv.remove_item(item, take)
		to_inv.add_item(item, take)


func _assign_order(robot: Entity, ai: AIComponent, order: SimOrder, label: String) -> String:
	ai.clear_player_goto()
	ai.current_order_id = order.id
	if not world.orders.claim(order.id, robot.id, world.tick_index):
		last_player_message = "No se pudo reclamar: %s" % label
		return last_player_message
	if order.type == SimOrder.Type.TRANSPORT:
		if not LogisticsSystem.reserve_for_transport(world, order):
			world.orders.release(order.id, world.tick_index)
			last_player_message = "Sin stock reservable"
			return last_player_message
	world.orders.start(order.id, world.tick_index)
	if order.type == SimOrder.Type.CRAFT or order.type == SimOrder.Type.MINE:
		if int(order.payload.get("facility_id", -1)) < 0:
			var item_id: StringName = order.payload.get("item_id", &"")
			var recipe := world.recipes.get_recipe_for_output(item_id)
			var facility := InventoryQuery.find_facility_for_recipe(world, recipe, robot.position)
			if facility != null:
				order.payload["facility_id"] = facility.id
				if order.type == SimOrder.Type.MINE:
					order.payload["target_id"] = facility.id
	var target := OrderScoring.resolve_target_for_robot(world, robot, order)
	var nav: NavigationComponent = robot.get_component(ComponentKeys.NAVIGATION)
	nav.set_target(target)
	ai.set_state(AIComponent.State.MOVE_TO)
	last_player_message = "%s: %s" % [robot.display_name, label]
	return last_player_message


func _abort_robot_work(robot: Entity, ai: AIComponent) -> void:
	if ai.current_order_id >= 0:
		var order := world.orders.get_order(ai.current_order_id)
		if order != null and order.claimed_by_id == robot.id and order.is_open():
			if order.type == SimOrder.Type.TRANSPORT:
				LogisticsSystem.release_transport_reservation(world, order)
			world.orders.release(order.id, world.tick_index)
	ai.interrupted_order_id = -1
	ai.clear_order()
	ai.clear_player_goto()
	if robot.has_component(ComponentKeys.TASK):
		(robot.get_component(ComponentKeys.TASK) as TaskComponent).clear()


func _factory_priority_item() -> StringName:
	if InventoryQuery.aggregate_item(world, ItemIds.ELECTRONICS) <= 0:
		return ItemIds.ELECTRONICS
	if InventoryQuery.aggregate_item(world, ItemIds.MOTOR) <= 0:
		return ItemIds.MOTOR
	if InventoryQuery.aggregate_item(world, ItemIds.ROBOT_ARM) <= 0:
		return ItemIds.ROBOT_ARM
	return ItemIds.ELECTRONICS


func _get_agent(agent_id: int) -> Entity:
	var e := world.registry.get_entity(agent_id)
	if e == null or not e.has_component(ComponentKeys.AI):
		return null
	if e.entity_type != SimEnums.EntityType.ROBOT and e.entity_type != SimEnums.EntityType.HUMAN:
		return null
	return e


func _get_robot(robot_id: int) -> Entity:
	var e := _get_agent(robot_id)
	if e == null or e.entity_type != SimEnums.EntityType.ROBOT:
		return null
	return e


func _ensure_free(pos: Vector2i) -> Vector2i:
	if is_cell_buildable(pos):
		return pos
	return _find_free_near(pos)


func _find_free_near(origin: Vector2i) -> Vector2i:
	if is_cell_buildable(origin):
		return origin
	for radius in range(1, 8):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var p := origin + Vector2i(dx, dy)
				if is_cell_buildable(p):
					return p
	return origin


func _on_failure(_payload: Dictionary) -> void:
	failure_count += 1


func _on_collapse_soft(_payload: Dictionary) -> void:
	if freeze_on_collapse:
		_frozen = true


func _spawn_starter() -> void:
	## Empiezas TÚ (humano): minar/talar/vender. Luego compras panel, carga y tu primer robot.
	mine_serial = 1
	var mine: Entity = world.registry.spawn(SimEnums.EntityType.MINE, Vector2i(2, 8), "Mina-1")
	EntityAssembler.attach_defaults(mine)

	market_serial = 1
	var market: Entity = world.registry.spawn(SimEnums.EntityType.MARKET, Vector2i(8, 6), "Mercado")
	EntityAssembler.attach_defaults(market)

	panel_serial = 1
	var panel: Entity = world.registry.spawn(SimEnums.EntityType.SOLAR_PANEL, Vector2i(13, 2), "Panel-1")
	EntityAssembler.attach_defaults(panel)

	charger_serial = 1
	var charge: Entity = world.registry.spawn(SimEnums.EntityType.CHARGING_STATION, Vector2i(11, 4), "Power Station")
	EntityAssembler.attach_defaults(charge)

	## Arboles cosechables (madera).
	for cell in [Vector2i(4, 2), Vector2i(6, 3), Vector2i(1, 5), Vector2i(14, 8)]:
		var tree: Entity = world.registry.spawn(SimEnums.EntityType.TREE, cell, "Arbol")
		EntityAssembler.attach_defaults(tree)
		(tree.get_component(ComponentKeys.INVENTORY) as InventoryComponent).add_item(ItemIds.WOOD, 6)

	var human: Entity = world.registry.spawn(SimEnums.EntityType.HUMAN, Vector2i(5, 5), "Operario")
	EntityAssembler.attach_defaults(human)

	world.credits = 0
	world.grid_energy = 80.0
	last_player_message = "Eres el Operario. Mina o tala, vende, y compra tu primer robot."


func _find_warehouse() -> Entity:
	var list := world.registry.get_by_type(SimEnums.EntityType.WAREHOUSE)
	if list.is_empty():
		return null
	return list[0]
