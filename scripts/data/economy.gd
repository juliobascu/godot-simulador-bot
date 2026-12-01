class_name Economy
extends RefCounted
## Precios de venta y costos de compra (créditos).


static func sell_price(item_id: StringName) -> int:
	match item_id:
		ItemIds.IRON:
			return 3
		ItemIds.WOOD:
			return 2
		ItemIds.STEEL:
			return 10
		ItemIds.VEGETABLES:
			return 4
		ItemIds.ELECTRONICS:
			return 14
		ItemIds.MOTOR:
			return 18
		ItemIds.ROBOT_ARM:
			return 22
		ItemIds.BATTERY:
			return 12
		ItemIds.WATER:
			return 1
		_:
			return 0


static func buy_cost(entity_type: SimEnums.EntityType) -> int:
	match entity_type:
		SimEnums.EntityType.ROBOT:
			return 55
		SimEnums.EntityType.SOLAR_PANEL:
			return 30
		SimEnums.EntityType.CHARGING_STATION:
			return 28
		SimEnums.EntityType.SMELTER:
			return 75
		SimEnums.EntityType.FACTORY:
			return 110
		SimEnums.EntityType.WAREHOUSE:
			return 40
		SimEnums.EntityType.MINE:
			return 65
		SimEnums.EntityType.MARKET:
			return 80
		_:
			return 9999
