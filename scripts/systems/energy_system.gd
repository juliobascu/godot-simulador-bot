class_name EnergySystem
extends RefCounted
## Consumo, generación solar y distribución a la red / estaciones.
## También solicita limpieza de paneles sucios.

var last_generated: float = 0.0
var last_consumed: float = 0.0
var last_grid: float = 0.0


func tick(world: WorldState) -> void:
	last_generated = 0.0
	last_consumed = 0.0

	_generate(world)
	_drain_entities(world)
	_distribute_to_stations(world)
	_request_cleanings(world)

	last_grid = world.grid_energy


func _generate(world: WorldState) -> void:
	for entity in world.registry.get_all():
		if not entity.has_component(ComponentKeys.POWER_SOURCE):
			continue
		var power: PowerSourceComponent = entity.get_component(ComponentKeys.POWER_SOURCE)
		if not power.enabled:
			continue
		var produced := power.generate()
		last_generated += produced
		world.grid_energy = minf(world.grid_capacity, world.grid_energy + produced)


func _drain_entities(world: WorldState) -> void:
	for entity in world.registry.get_all():
		if not entity.has_component(ComponentKeys.ENERGY):
			continue
		## Las estaciones no drenan solas: son buffers de la red.
		if entity.entity_type == SimEnums.EntityType.CHARGING_STATION:
			continue
		var energy: EnergyComponent = entity.get_component(ComponentKeys.ENERGY)
		if not energy.enabled:
			continue
		var drain := energy.drain_per_tick
		if entity.has_component(ComponentKeys.PARTS):
			var parts: PartsComponent = entity.get_component(ComponentKeys.PARTS)
			drain += parts.total_energy_cost()
		if drain <= 0.0:
			continue
		var used := energy.consume_partial(drain)
		last_consumed += used

		## Si la batería local está baja, intenta tirar de la red.
		if energy.is_low() and world.grid_energy > 0.0:
			var need := minf(energy.max_energy - energy.energy, world.grid_energy)
			need = minf(need, energy.drain_per_tick * 3.0)
			if need > 0.0:
				world.grid_energy -= need
				energy.recharge(need)
				last_consumed += 0.0 ## net from grid, already generated


func _distribute_to_stations(world: WorldState) -> void:
	var stations := world.registry.get_by_type(SimEnums.EntityType.CHARGING_STATION)
	if stations.is_empty() or world.grid_energy <= 0.0:
		return
	## Reparte energía de red a estaciones con hueco.
	for station in stations:
		if not station.has_component(ComponentKeys.ENERGY):
			continue
		if station.status >= SimEnums.EntityStatus.BROKEN:
			continue
		var energy: EnergyComponent = station.get_component(ComponentKeys.ENERGY)
		var room := energy.max_energy - energy.energy
		if room <= 0.0:
			continue
		var give := minf(room, minf(world.grid_energy, 22.0))
		world.grid_energy -= give
		energy.recharge(give)


func _request_cleanings(world: WorldState) -> void:
	for entity in world.registry.get_all():
		if not entity.has_component(ComponentKeys.POWER_SOURCE):
			continue
		var power: PowerSourceComponent = entity.get_component(ComponentKeys.POWER_SOURCE)
		if not power.needs_cleaning():
			continue
		if world.orders.has_open_for_target(SimOrder.Type.INSPECT, entity.id):
			continue
		OrderFactory.clean(world.orders, world.tick_index, entity.id, 7.0, entity.id)
