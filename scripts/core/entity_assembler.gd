class_name EntityAssembler
extends RefCounted
## Adjunta componentes por tipo de entidad (composición por datos, no herencia).


static func attach_defaults(entity: Entity) -> void:
	match entity.entity_type:
		SimEnums.EntityType.ROBOT:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(100.0))
			## Drenaje bajo: las piezas ya suman coste; base casi idle.
			_attach(entity, ComponentKeys.ENERGY, EnergyComponent.new().setup(100.0, 0.006, 0.18))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(8))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(100.0, 0.008, 0.0003))
			_attach(entity, ComponentKeys.PARTS, PartsComponent.new().setup_default_robot())
			_attach(entity, ComponentKeys.AI, AIComponent.new().setup(&"general"))
			_attach(entity, ComponentKeys.TASK, TaskComponent.new())
			_attach(entity, ComponentKeys.NAVIGATION, NavigationComponent.new())
		SimEnums.EntityType.HUMAN:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(100.0))
			_attach(entity, ComponentKeys.ENERGY, EnergyComponent.new().setup(100.0, 0.004, 0.12))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(12))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(200.0, 0.001, 0.00005))
			var hai := AIComponent.new().setup(&"general")
			hai.manual_control = true
			_attach(entity, ComponentKeys.AI, hai)
			_attach(entity, ComponentKeys.TASK, TaskComponent.new())
			_attach(entity, ComponentKeys.NAVIGATION, NavigationComponent.new())
		SimEnums.EntityType.TREE:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(60.0))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(8))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(80.0, 0.0, 0.0))
		SimEnums.EntityType.SOLAR_PANEL:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(80.0))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(100.0, 0.12, 0.0008))
			_attach(entity, ComponentKeys.POWER_SOURCE, PowerSourceComponent.new().setup(7.5, 0.003))
		SimEnums.EntityType.MINE:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(200.0))
			_attach(entity, ComponentKeys.ENERGY, EnergyComponent.new().setup(200.0, 0.02, 0.15))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(32))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(200.0, 0.006, 0.0002))
			_attach(entity, ComponentKeys.PRODUCTION, ProductionComponent.new().setup([&"mine"]))
		SimEnums.EntityType.SMELTER:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(200.0))
			_attach(entity, ComponentKeys.ENERGY, EnergyComponent.new().setup(200.0, 0.02, 0.15))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(32))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(200.0, 0.006, 0.0003))
			_attach(entity, ComponentKeys.PRODUCTION, ProductionComponent.new().setup([&"smelter"]))
		SimEnums.EntityType.FACTORY:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(200.0))
			_attach(entity, ComponentKeys.ENERGY, EnergyComponent.new().setup(200.0, 0.02, 0.15))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(32))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(200.0, 0.006, 0.0003))
			_attach(entity, ComponentKeys.PRODUCTION, ProductionComponent.new().setup([&"parts_factory"]))
		SimEnums.EntityType.WAREHOUSE:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(150.0))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(64))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(150.0, 0.002, 0.0001))
		SimEnums.EntityType.MARKET:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(150.0))
			_attach(entity, ComponentKeys.INVENTORY, InventoryComponent.new().setup(32))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(150.0, 0.001, 0.0001))
		SimEnums.EntityType.CHARGING_STATION:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(120.0))
			## Bateria local: ~4 recargas completas de un robot (100 x 4).
			var station_energy := EnergyComponent.new().setup(400.0, 0.0, 0.05)
			station_energy.energy = 120.0
			_attach(entity, ComponentKeys.ENERGY, station_energy)
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(120.0, 0.003, 0.00015))
		_:
			_attach(entity, ComponentKeys.HEALTH, HealthComponent.new().setup(100.0))
			_attach(entity, ComponentKeys.WEAR, WearComponent.new().setup(100.0, 0.01, 0.0005))


static func set_robot_role(entity: Entity, role: StringName) -> void:
	if entity == null or not entity.has_component(ComponentKeys.AI):
		return
	var ai: AIComponent = entity.get_component(ComponentKeys.AI)
	ai.role = role


static func _attach(entity: Entity, key: StringName, component: SimComponent) -> void:
	entity.add_component(key, component)
