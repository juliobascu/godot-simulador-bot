class_name OrderBoard
extends RefCounted
## Tablero global de trabajos: crear, reclamar, bloquear, completar.

var _next_id: int = 1
## id → SimOrder
var _orders: Dictionary = {}


func create(
	order_type: SimOrder.Type,
	priority: float,
	payload: Dictionary,
	created_at_tick: int,
	requester_id: int = -1,
	parent_order_id: int = -1
) -> SimOrder:
	var order := SimOrder.new()
	order.id = _next_id
	_next_id += 1
	order.type = order_type
	order.priority = priority
	order.payload = payload.duplicate(true)
	order.requester_id = requester_id
	order.parent_order_id = parent_order_id
	order.created_at_tick = created_at_tick
	order.updated_at_tick = created_at_tick
	order.status = SimOrder.Status.PENDING
	_orders[order.id] = order

	if parent_order_id >= 0 and _orders.has(parent_order_id):
		var parent: SimOrder = _orders[parent_order_id]
		if not parent.child_order_ids.has(order.id):
			parent.child_order_ids.append(order.id)

	EventBus.publish(EventNames.ORDER_CREATED, {"order_id": order.id, "type": order.type})
	return order


func get_order(order_id: int) -> SimOrder:
	return _orders.get(order_id, null)


func has_order(order_id: int) -> bool:
	return _orders.has(order_id)


func count() -> int:
	return _orders.size()


func count_by_status(status: SimOrder.Status) -> int:
	var n := 0
	for order in _orders.values():
		if (order as SimOrder).status == status:
			n += 1
	return n


func get_all() -> Array[SimOrder]:
	var result: Array[SimOrder] = []
	for order in _orders.values():
		result.append(order)
	return result


func get_by_status(status: SimOrder.Status) -> Array[SimOrder]:
	var result: Array[SimOrder] = []
	for order in _orders.values():
		var o := order as SimOrder
		if o.status == status:
			result.append(o)
	return result


func get_open() -> Array[SimOrder]:
	var result: Array[SimOrder] = []
	for order in _orders.values():
		var o := order as SimOrder
		if o.is_open():
			result.append(o)
	return result


func get_claimable() -> Array[SimOrder]:
	return get_by_status(SimOrder.Status.PENDING)


## True si ya hay una orden abierta del mismo tipo sobre el mismo target_id.
func has_open_for_target(order_type: SimOrder.Type, target_id: int) -> bool:
	for order in _orders.values():
		var o := order as SimOrder
		if not o.is_open():
			continue
		if o.type != order_type:
			continue
		if int(o.payload.get("target_id", -1)) == target_id:
			return true
	return false


func claim(order_id: int, agent_id: int, tick: int) -> bool:
	var order := get_order(order_id)
	if order == null or order.status != SimOrder.Status.PENDING:
		return false
	order.status = SimOrder.Status.CLAIMED
	order.claimed_by_id = agent_id
	order.updated_at_tick = tick
	EventBus.publish(EventNames.ORDER_CLAIMED, {
		"order_id": order_id,
		"agent_id": agent_id,
	})
	return true


func start(order_id: int, tick: int) -> bool:
	var order := get_order(order_id)
	if order == null:
		return false
	if order.status != SimOrder.Status.CLAIMED and order.status != SimOrder.Status.BLOCKED:
		return false
	order.status = SimOrder.Status.IN_PROGRESS
	order.blocked_reason = &""
	order.updated_at_tick = tick
	EventBus.publish(EventNames.ORDER_STARTED, {"order_id": order_id})
	return true


func block(order_id: int, reason: StringName, tick: int, extra: Dictionary = {}) -> bool:
	var order := get_order(order_id)
	if order == null:
		return false
	if order.status != SimOrder.Status.IN_PROGRESS and order.status != SimOrder.Status.CLAIMED:
		return false
	order.status = SimOrder.Status.BLOCKED
	order.blocked_reason = reason
	order.updated_at_tick = tick
	var payload := {"order_id": order_id, "reason": reason}
	payload.merge(extra, true)
	EventBus.publish(EventNames.ORDER_BLOCKED, payload)
	return true


func complete(order_id: int, tick: int) -> bool:
	var order := get_order(order_id)
	if order == null:
		return false
	if order.status != SimOrder.Status.IN_PROGRESS and order.status != SimOrder.Status.CLAIMED:
		return false
	order.status = SimOrder.Status.DONE
	order.updated_at_tick = tick
	EventBus.publish(EventNames.ORDER_COMPLETED, {"order_id": order_id})
	_try_unblock_parent(order, tick)
	return true


func fail(order_id: int, tick: int) -> bool:
	var order := get_order(order_id)
	if order == null or not order.is_open():
		return false
	order.status = SimOrder.Status.FAILED
	order.updated_at_tick = tick
	EventBus.publish(EventNames.ORDER_FAILED, {"order_id": order_id})
	return true


func cancel(order_id: int, tick: int) -> bool:
	var order := get_order(order_id)
	if order == null or not order.is_open():
		return false
	order.status = SimOrder.Status.CANCELLED
	order.updated_at_tick = tick
	EventBus.publish(EventNames.ORDER_CANCELLED, {"order_id": order_id})
	return true


## Devuelve una orden CLAIMED/IN_PROGRESS a PENDING (agente abandona).
func release(order_id: int, tick: int) -> bool:
	var order := get_order(order_id)
	if order == null:
		return false
	if order.status != SimOrder.Status.CLAIMED and order.status != SimOrder.Status.IN_PROGRESS:
		return false
	order.status = SimOrder.Status.PENDING
	order.claimed_by_id = -1
	order.updated_at_tick = tick
	return true


func _try_unblock_parent(child: SimOrder, tick: int) -> void:
	if child.parent_order_id < 0:
		return
	var parent := get_order(child.parent_order_id)
	if parent == null or parent.status != SimOrder.Status.BLOCKED:
		return
	## Si todos los hijos abiertos están DONE, desbloquea.
	for child_id in parent.child_order_ids:
		var c := get_order(child_id)
		if c != null and c.is_open():
			return
	parent.status = SimOrder.Status.IN_PROGRESS
	parent.blocked_reason = &""
	parent.updated_at_tick = tick
	EventBus.publish(EventNames.ORDER_UNBLOCKED, {"order_id": parent.id, "by_child": child.id})
