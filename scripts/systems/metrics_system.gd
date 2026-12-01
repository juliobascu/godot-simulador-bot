class_name MetricsSystem
extends RefCounted
## Observa el mundo, detecta riesgo/colapso y construye CollapseReport.

signal collapse_detected(report: CollapseReport)

var report: CollapseReport = CollapseReport.new()
var _world: WorldState = null

var energy_deficit_streak: int = 0
var blocked_high_streak: int = 0
var prev_done_count: int = 0
var done_stall_streak: int = 0
## Tras Continuar, no re-colapsar de inmediato (tiempo para intervenir).
var collapse_grace_ticks: int = 0

var missing_counts: Dictionary = {}
var claim_counts: Dictionary = {}
var repair_durations: Array[float] = []
var _listening: bool = false


func bind(world: WorldState) -> void:
	_world = world
	_listening = false
	EventBus.subscribe(EventNames.ORDER_BLOCKED, _on_order_blocked)
	EventBus.subscribe(EventNames.ORDER_CLAIMED, _on_order_claimed)
	EventBus.subscribe(EventNames.ORDER_COMPLETED, _on_order_completed)
	_listening = true


func tick(world: WorldState, energy_system: EnergySystem) -> void:
	_world = world
	if report.collapsed:
		_refresh_snapshot(world, energy_system)
		return

	_refresh_snapshot(world, energy_system)

	if collapse_grace_ticks > 0:
		collapse_grace_ticks -= 1
		_refresh_missing_top()
		_refresh_bottleneck(world)
		_refresh_repair_avg()
		report.human_needed = _infer_human_need(world)
		if report.health == CollapseReport.Health.COLLAPSED:
			report.health = CollapseReport.Health.RISK
		return

	var net := report.energy_net
	if net < 0.0 and world.grid_energy < world.grid_capacity * 0.25:
		energy_deficit_streak += 1
		_note_first_cause(world, "deficit_energetico", "Generacion < consumo con red baja")
	else:
		energy_deficit_streak = maxi(energy_deficit_streak - 1, 0)

	if report.open_blocked >= 4:
		blocked_high_streak += 1
		_note_first_cause(world, "cascada_de_bloqueos", "Muchas ordenes BLOCKED simultaneas")
	else:
		blocked_high_streak = 0

	var done_now := world.orders.count_by_status(SimOrder.Status.DONE)
	if done_now <= prev_done_count and report.open_blocked > 0:
		done_stall_streak += 1
	else:
		done_stall_streak = 0
	prev_done_count = done_now

	var robots := world.registry.get_by_type(SimEnums.EntityType.ROBOT)
	var can_act := _count_can_act(robots)
	if can_act == 0 and not robots.is_empty():
		_note_first_cause(world, "fuerza_laboral_inutilizada", "Ningun robot puede operar/manipular")

	_refresh_missing_top()
	_refresh_bottleneck(world)
	_refresh_repair_avg()
	report.human_needed = _infer_human_need(world)

	## Umbrales más permisivos: con 1 robot es normal tener bloqueos; colapso = aviso, no fin.
	var risk := energy_deficit_streak > 45 or blocked_high_streak > 60 or report.offline_robots >= 2
	if can_act <= 1 and report.open_blocked >= 4 and robots.size() >= 2:
		risk = true

	var collapse := false
	var collapse_why := ""
	if energy_deficit_streak > 200 and world.grid_energy < 5.0:
		collapse = true
		collapse_why = "colapso_energetico"
	elif (
		can_act == 0
		and report.offline_robots >= robots.size()
		and robots.size() >= 2
		and done_stall_streak > 50
	):
		collapse = true
		collapse_why = "colapso_laboral"
	elif blocked_high_streak > 280 and done_stall_streak > 160:
		collapse = true
		collapse_why = "colapso_por_deadlock_productivo"
	elif can_act == 0 and report.open_blocked >= 5 and robots.size() >= 2:
		collapse = true
		collapse_why = "colapso_sin_manos_habiles"

	if collapse:
		report.collapsed = true
		report.health = CollapseReport.Health.COLLAPSED
		report.tick_detected = world.tick_index
		if report.first_cause.is_empty():
			report.first_cause = collapse_why
			report.first_cause_tick = world.tick_index
		report.details.append("Trigger final: %s" % collapse_why)
		EventBus.publish(EventNames.COLLAPSE_DETECTED, {
			"tick": world.tick_index,
			"cause": report.first_cause,
		})
		collapse_detected.emit(report)
		print(report.to_debug_text())
	elif risk:
		report.health = CollapseReport.Health.RISK
	else:
		report.health = CollapseReport.Health.STABLE


func _refresh_snapshot(world: WorldState, energy_system: EnergySystem) -> void:
	report.energy_net = energy_system.last_generated - energy_system.last_consumed
	report.open_blocked = world.orders.count_by_status(SimOrder.Status.BLOCKED)
	var offline := 0
	for robot in world.registry.get_by_type(SimEnums.EntityType.ROBOT):
		if robot.status == SimEnums.EntityStatus.OFFLINE:
			offline += 1
	report.offline_robots = offline


func _count_can_act(robots: Array) -> int:
	var can_act := 0
	for robot in robots:
		if robot.status == SimEnums.EntityStatus.OFFLINE:
			continue
		if robot.has_component(ComponentKeys.PARTS):
			var parts: PartsComponent = robot.get_component(ComponentKeys.PARTS)
			if parts.can_operate() and parts.can_manipulate():
				can_act += 1
		else:
			can_act += 1
	return can_act


func _note_first_cause(world: WorldState, cause: String, detail: String) -> void:
	if report.first_cause.is_empty():
		report.first_cause = cause
		report.first_cause_tick = world.tick_index
		if report.details.size() < 8:
			report.details.append("t=%d %s" % [world.tick_index, detail])


func _refresh_missing_top() -> void:
	var best_item: StringName = &""
	var best_n := 0
	for item_id in missing_counts.keys():
		var n: int = int(missing_counts[item_id])
		if n > best_n:
			best_n = n
			best_item = item_id
	report.missing_resource = best_item
	report.missing_resource_count = best_n


func _refresh_bottleneck(world: WorldState) -> void:
	var best_id := -1
	var best_n := 0
	for robot_id in claim_counts.keys():
		var n: int = int(claim_counts[robot_id])
		if n > best_n:
			best_n = n
			best_id = int(robot_id)
	report.bottleneck_entity_id = best_id
	if best_id >= 0:
		var e := world.registry.get_entity(best_id)
		if e != null:
			report.bottleneck_name = e.display_name
			if e.has_component(ComponentKeys.AI):
				report.bottleneck_role = String((e.get_component(ComponentKeys.AI) as AIComponent).role)


func _refresh_repair_avg() -> void:
	if repair_durations.is_empty():
		report.avg_repair_ticks = 0.0
		return
	var sum := 0.0
	for d in repair_durations:
		sum += float(d)
	report.avg_repair_ticks = sum / float(repair_durations.size())


func _infer_human_need(world: WorldState) -> String:
	if report.collapsed:
		if report.first_cause.find("energetico") >= 0:
			return "Reponer/reparar paneles o aportar energia externa"
		if report.first_cause.find("laboral") >= 0 or report.first_cause.find("manos") >= 0:
			return "Aportar robot_arm / spawnear robot de reserva"
		if not String(report.missing_resource).is_empty():
			return "Aportar '%s' desde fuera del sistema" % String(report.missing_resource)
		return "Reiniciar con mas stock o desbloquear ordenes manualmente"
	if not String(report.missing_resource).is_empty() and report.missing_resource_count >= 3:
		if world.recipes.get_provider(report.missing_resource) == RecipeRegistry.ProviderKind.NONE:
			return "Sin proveedor auto para '%s'" % String(report.missing_resource)
		return "Cadena de '%s' bajo tension" % String(report.missing_resource)
	if report.health == CollapseReport.Health.RISK:
		return "Vigilar energia y piezas; margen bajo"
	return "Ninguna (reglas cubren la cadena actual)"


func _on_order_blocked(payload: Dictionary) -> void:
	if payload.get("reason", &"") != &"missing_item":
		return
	var item_id: StringName = payload.get("item_id", &"")
	if String(item_id).is_empty():
		return
	missing_counts[item_id] = int(missing_counts.get(item_id, 0)) + 1


func _on_order_claimed(payload: Dictionary) -> void:
	var agent_id := int(payload.get("agent_id", -1))
	if agent_id < 0:
		return
	claim_counts[agent_id] = int(claim_counts.get(agent_id, 0)) + 1


func _on_order_completed(payload: Dictionary) -> void:
	if _world == null:
		return
	var order_id := int(payload.get("order_id", -1))
	var order := _world.orders.get_order(order_id)
	if order == null or order.type != SimOrder.Type.REPAIR:
		return
	var dur := float(order.updated_at_tick - order.created_at_tick)
	if dur >= 0.0:
		repair_durations.append(dur)
