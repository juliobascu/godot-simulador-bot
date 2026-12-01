class_name SimEnums
extends Object
## Enumeraciones compartidas del dominio de simulación.


enum EntityType {
	UNKNOWN = 0,
	ROBOT = 1,
	FACTORY = 2,
	MINE = 3,
	SOLAR_PANEL = 4,
	CHARGING_STATION = 5,
	WAREHOUSE = 6,
	SERVER = 7,
	CROP = 8,
	SMELTER = 9,
	PRINTER_3D = 10,
	RECYCLING_CENTER = 11,
	MARKET = 12,
	HUMAN = 13,
	TREE = 14,
}

enum EntityStatus {
	OPERATIONAL = 0,
	WORN = 1,
	BROKEN = 2,
	OFFLINE = 3,
}


static func entity_type_name(t: EntityType) -> String:
	match t:
		EntityType.ROBOT:
			return "ROBOT"
		EntityType.FACTORY:
			return "FACTORY"
		EntityType.MINE:
			return "MINE"
		EntityType.SOLAR_PANEL:
			return "SOLAR_PANEL"
		EntityType.CHARGING_STATION:
			return "CHARGING_STATION"
		EntityType.WAREHOUSE:
			return "WAREHOUSE"
		EntityType.SERVER:
			return "SERVER"
		EntityType.CROP:
			return "CROP"
		EntityType.SMELTER:
			return "SMELTER"
		EntityType.PRINTER_3D:
			return "PRINTER_3D"
		EntityType.RECYCLING_CENTER:
			return "RECYCLING_CENTER"
		EntityType.MARKET:
			return "MARKET"
		EntityType.HUMAN:
			return "HUMAN"
		EntityType.TREE:
			return "TREE"
		_:
			return "UNKNOWN"


static func entity_status_name(s: EntityStatus) -> String:
	match s:
		EntityStatus.OPERATIONAL:
			return "OPERATIONAL"
		EntityStatus.WORN:
			return "WORN"
		EntityStatus.BROKEN:
			return "BROKEN"
		EntityStatus.OFFLINE:
			return "OFFLINE"
		_:
			return "UNKNOWN"
