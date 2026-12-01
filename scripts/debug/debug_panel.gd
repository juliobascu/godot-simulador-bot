class_name DebugPanel
extends Control
## Panel interactivo: resumen en español + detalle de entidad clicada.

var runner: SimulationRunner = null
var selected_id: int = -1

@onready var _title: Label = $Margin/VBox/Title
@onready var _story: Label = $Margin/VBox/Story
@onready var _metrics: Label = $Margin/VBox/Metrics
@onready var _selected: Label = $Margin/VBox/Selected
@onready var _orders: Label = $Margin/VBox/OrdersScroll/Orders
@onready var _legend: Label = $Margin/VBox/Legend


func _ready() -> void:
	_legend.text = (
		"Izq = mover · Der = trabajar en Mina/Mercado/etc\n"
		+ "Vende hierro ($3) en el Mercado → compra Fund/Fab/robots\n"
		+ "Icono dorado con $ = Mercado"
	)


func set_selected(entity_id: int) -> void:
	selected_id = entity_id
	refresh()


func refresh() -> void:
	if runner == null or runner.world == null:
		return
	var world := runner.world
	var board := world.orders
	var rep: CollapseReport = runner.metrics_system.report
	var net := runner.energy_system.last_generated - runner.energy_system.last_consumed

	var pause_tag := ""
	if rep.collapsed:
		pause_tag = " — pulsa Continuar / Reanudar"
	_title.text = "Salud: %s%s" % [rep.health_name(), pause_tag]

	_story.text = "Ahora: " + _build_story(world, board)
	if runner != null and not runner.last_player_message.is_empty():
		_story.text += "\nTu orden: " + runner.last_player_message

	var ai_states: PackedStringArray = PackedStringArray()
	for robot in world.registry.get_by_type(SimEnums.EntityType.ROBOT):
		if robot.has_component(ComponentKeys.AI):
			var ai: AIComponent = robot.get_component(ComponentKeys.AI)
			var tag := "M" if ai.manual_control else "A"
			ai_states.append("R%s[%s]=%s" % [robot.display_name.replace("Robot-", ""), tag, ai.state_name()])

	_metrics.text = (
		"Tick %d | Creditos %d | Energia red %.0f | Neto %+.1f\n"
		+ "Robots %d | Paneles %d | Ordenes: abiertas %d | hechas %d | bloqueadas %d\n"
		+ "Stock: hierro %d | acero %d | elec %d | motor %d | brazo %d\n"
		+ "Estados: %s"
	) % [
		world.tick_index,
		world.credits,
		world.grid_energy,
		net,
		world.registry.get_by_type(SimEnums.EntityType.ROBOT).size(),
		world.registry.get_by_type(SimEnums.EntityType.SOLAR_PANEL).size(),
		board.get_open().size(),
		board.count_by_status(SimOrder.Status.DONE),
		board.count_by_status(SimOrder.Status.BLOCKED),
		InventoryQuery.aggregate_item(world, ItemIds.IRON),
		InventoryQuery.aggregate_item(world, ItemIds.STEEL),
		InventoryQuery.aggregate_item(world, ItemIds.ELECTRONICS),
		InventoryQuery.aggregate_item(world, ItemIds.MOTOR),
		InventoryQuery.aggregate_item(world, ItemIds.ROBOT_ARM),
		" ".join(ai_states) if not ai_states.is_empty() else "—",
	]

	if not rep.first_cause.is_empty() or rep.health != CollapseReport.Health.STABLE:
		_metrics.text += "\nCausa:%s | Falta:%s | Humano:%s" % [
			rep.first_cause if not rep.first_cause.is_empty() else "—",
			String(rep.missing_resource) if not String(rep.missing_resource).is_empty() else "—",
			rep.human_needed,
		]

	_selected.text = _selected_text(world)

	var order_lines: PackedStringArray = PackedStringArray()
	order_lines.append("Ordenes activas / recientes:")
	var orders := board.get_all()
	orders.sort_custom(func(a: SimOrder, b: SimOrder) -> bool: return a.id > b.id)
	var shown := 0
	for order in orders:
		if order.is_open() or shown < 12:
			order_lines.append(_order_es(order))
			shown += 1
		if shown >= 16:
			break
	if shown == 0:
		order_lines.append("(ninguna)")
	_orders.text = "\n".join(order_lines)


func _selected_text(world: WorldState) -> String:
	if selected_id < 0:
		return "Seleccionado: (clic en el mapa)"
	var e := world.registry.get_entity(selected_id)
	if e == null:
		return "Seleccionado: #%d (ya no existe)" % selected_id

	var lines: PackedStringArray = PackedStringArray()
	lines.append("▶ %s  [#%d]  %s" % [e.display_name, e.id, SimEnums.entity_status_name(e.status)])
	lines.append("Tipo: %s | Posicion: (%d, %d)" % [SimEnums.entity_type_name(e.entity_type), e.position.x, e.position.y])

	if e.has_component(ComponentKeys.AI):
		var ai: AIComponent = e.get_component(ComponentKeys.AI)
		lines.append("IA: modo=%s  rol=%s  estado=%s  orden=#%d" % [
			ai.control_name(), ai.role_name(), ai.state_name(), ai.current_order_id
		])
		if ai.current_order_id >= 0:
			var ord := world.orders.get_order(ai.current_order_id)
			if ord != null:
				lines.append("  → " + _order_es(ord))
		elif ai.has_player_goto:
			lines.append("  → yendo a (%d,%d)" % [ai.player_goto.x, ai.player_goto.y])
	if e.has_component(ComponentKeys.ENERGY):
		var en: EnergyComponent = e.get_component(ComponentKeys.ENERGY)
		lines.append("Energia: %.0f / %.0f%s" % [en.energy, en.max_energy, " (BAJA)" if en.is_low() else ""])
	if e.has_component(ComponentKeys.INVENTORY):
		var inv: InventoryComponent = e.get_component(ComponentKeys.INVENTORY)
		lines.append("Inventario: " + inv.debug_summary())
	if e.has_component(ComponentKeys.PARTS):
		var parts: PartsComponent = e.get_component(ComponentKeys.PARTS)
		lines.append("Piezas danadas:")
		var any := false
		for part in parts.all_parts():
			var p := part as PartInstance
			if p.needs_repair():
				any = true
				lines.append("  · %s %s (%.0f%%) necesita %s" % [
					p.display_name, SimEnums.entity_status_name(p.status), p.ratio() * 100.0, String(p.replacement_item)
				])
		if not any:
			lines.append("  · ninguna")
	if e.has_component(ComponentKeys.POWER_SOURCE):
		var pw: PowerSourceComponent = e.get_component(ComponentKeys.POWER_SOURCE)
		lines.append("Panel: gen %.1f | suciedad %.0f%% | ef %.0f%%" % [pw.last_output, pw.dirt * 100.0, pw.efficiency() * 100.0])
	if e.has_component(ComponentKeys.PRODUCTION):
		var prod: ProductionComponent = e.get_component(ComponentKeys.PRODUCTION)
		lines.append(prod.debug_summary())
	if e.has_component(ComponentKeys.WEAR):
		var wear: WearComponent = e.get_component(ComponentKeys.WEAR)
		lines.append("Desgaste casco: %.0f / %.0f" % [wear.durability, wear.max_durability])
	return "\n".join(lines)


func _build_story(world: WorldState, board: OrderBoard) -> String:
	## Una frase en español sobre lo más importante ahora.
	for order in board.get_open():
		if order.type == SimOrder.Type.REPAIR and order.status == SimOrder.Status.BLOCKED:
			var item := String(order.payload.get("item_id", "pieza"))
			var target := world.registry.get_entity(int(order.payload.get("target_id", -1)))
			var who := target.display_name if target else "#?"
			return "%s espera reparacion: falta %s. El sistema esta fabricando/transportando dependencias." % [who, item]
	for order in board.get_open():
		if order.type == SimOrder.Type.CRAFT and order.status == SimOrder.Status.IN_PROGRESS:
			return "Fabricando %s ahora mismo." % String(order.payload.get("item_id", "item"))
	for order in board.get_open():
		if order.type == SimOrder.Type.TRANSPORT and order.is_open():
			return "Transportando %s de #%d a #%d." % [
				String(order.payload.get("item_id", "?")),
				int(order.payload.get("from_id", -1)),
				int(order.payload.get("to_id", -1)),
			]
	for order in board.get_open():
		if order.type == SimOrder.Type.INSPECT:
			return "Limpiando un panel solar."
	for robot in world.registry.get_by_type(SimEnums.EntityType.ROBOT):
		if robot.has_component(ComponentKeys.AI):
			var ai: AIComponent = robot.get_component(ComponentKeys.AI)
			if ai.state == AIComponent.State.RECHARGE:
				return "%s esta recargando en la estacion." % robot.display_name
	if board.get_open().is_empty():
		return "Todo en calma: sin ordenes abiertas."
	return "Hay actividad en segundo plano (ordenes abiertas: %d)." % board.get_open().size()


func _order_es(order: SimOrder) -> String:
	var st := SimOrder.status_name(order.status)
	match order.type:
		SimOrder.Type.REPAIR:
			return "#%d REPARAR #%d [%s] falta=%s" % [
				order.id, int(order.payload.get("target_id", -1)), st, String(order.payload.get("item_id", ""))
			]
		SimOrder.Type.CRAFT:
			return "#%d FABRICAR %s [%s]" % [order.id, String(order.payload.get("item_id", "")), st]
		SimOrder.Type.TRANSPORT:
			return "#%d LLEVAR %s #%d→#%d [%s]" % [
				order.id,
				String(order.payload.get("item_id", "")),
				int(order.payload.get("from_id", -1)),
				int(order.payload.get("to_id", -1)),
				st,
			]
		SimOrder.Type.MINE:
			return "#%d MINAR %s [%s]" % [order.id, String(order.payload.get("item_id", "")), st]
		SimOrder.Type.INSPECT:
			return "#%d LIMPIAR panel #%d [%s]" % [order.id, int(order.payload.get("target_id", -1)), st]
		SimOrder.Type.RECHARGE:
			return "#%d RECARGAR robot #%d [%s]" % [order.id, int(order.payload.get("target_id", -1)), st]
		_:
			return order.to_debug_line()
