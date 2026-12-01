class_name OrderFactory
extends RefCounted
## Atajos para crear payloads tipados sin hardcodear diccionarios en callers.


static func repair(
	board: OrderBoard,
	tick: int,
	target_id: int,
	priority: float = 10.0,
	requester_id: int = -1,
	part_id: StringName = &"",
	item_id: StringName = &""
) -> SimOrder:
	var payload := {"target_id": target_id}
	if not String(part_id).is_empty():
		payload["part_id"] = part_id
	if not String(item_id).is_empty():
		payload["item_id"] = item_id
	return board.create(SimOrder.Type.REPAIR, priority, payload, tick, requester_id)


static func craft(
	board: OrderBoard,
	tick: int,
	item_id: StringName,
	qty: int = 1,
	priority: float = 8.0,
	requester_id: int = -1,
	parent_order_id: int = -1
) -> SimOrder:
	return board.create(
		SimOrder.Type.CRAFT,
		priority,
		{"item_id": item_id, "qty": qty},
		tick,
		requester_id,
		parent_order_id
	)


static func transport(
	board: OrderBoard,
	tick: int,
	item_id: StringName,
	qty: int,
	from_id: int,
	to_id: int,
	priority: float = 5.0,
	requester_id: int = -1,
	parent_order_id: int = -1
) -> SimOrder:
	return board.create(
		SimOrder.Type.TRANSPORT,
		priority,
		{"item_id": item_id, "qty": qty, "from_id": from_id, "to_id": to_id},
		tick,
		requester_id,
		parent_order_id
	)


static func mine(
	board: OrderBoard,
	tick: int,
	item_id: StringName,
	qty: int,
	mine_id: int,
	priority: float = 6.0,
	requester_id: int = -1,
	parent_order_id: int = -1
) -> SimOrder:
	return board.create(
		SimOrder.Type.MINE,
		priority,
		{"item_id": item_id, "qty": qty, "target_id": mine_id},
		tick,
		requester_id,
		parent_order_id
	)


static func recharge(
	board: OrderBoard,
	tick: int,
	robot_id: int,
	station_id: int = -1,
	priority: float = 12.0
) -> SimOrder:
	return board.create(
		SimOrder.Type.RECHARGE,
		priority,
		{"target_id": robot_id, "station_id": station_id},
		tick,
		robot_id
	)


static func clean(
	board: OrderBoard,
	tick: int,
	target_id: int,
	priority: float = 7.0,
	requester_id: int = -1
) -> SimOrder:
	return board.create(
		SimOrder.Type.INSPECT,
		priority,
		{"target_id": target_id, "action": &"clean"},
		tick,
		requester_id
	)
