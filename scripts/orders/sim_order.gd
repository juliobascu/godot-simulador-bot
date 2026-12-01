class_name SimOrder
extends RefCounted
## Orden de trabajo global. Los agentes la reclaman; nadie recibe órdenes directas.

enum Type {
	REPAIR = 0,
	BUILD = 1,
	TRANSPORT = 2,
	MINE = 3,
	HARVEST = 4,
	CRAFT = 5,
	RECHARGE = 6,
	INSPECT = 7,
}

enum Status {
	PENDING = 0,
	CLAIMED = 1,
	IN_PROGRESS = 2,
	BLOCKED = 3,
	DONE = 4,
	FAILED = 5,
	CANCELLED = 6,
}

var id: int = -1
var type: Type = Type.INSPECT
var priority: float = 1.0
var status: Status = Status.PENDING
## Datos tipados por convención según Type (target_id, item_id, qty, ...).
var payload: Dictionary = {}
var requester_id: int = -1
var claimed_by_id: int = -1
var created_at_tick: int = 0
var updated_at_tick: int = 0
var blocked_reason: StringName = &""
var parent_order_id: int = -1
var child_order_ids: Array[int] = []


static func type_name(t: Type) -> String:
	match t:
		Type.REPAIR:
			return "REPAIR"
		Type.BUILD:
			return "BUILD"
		Type.TRANSPORT:
			return "TRANSPORT"
		Type.MINE:
			return "MINE"
		Type.HARVEST:
			return "HARVEST"
		Type.CRAFT:
			return "CRAFT"
		Type.RECHARGE:
			return "RECHARGE"
		Type.INSPECT:
			return "INSPECT"
		_:
			return "UNKNOWN"


static func status_name(s: Status) -> String:
	match s:
		Status.PENDING:
			return "PENDING"
		Status.CLAIMED:
			return "CLAIMED"
		Status.IN_PROGRESS:
			return "IN_PROGRESS"
		Status.BLOCKED:
			return "BLOCKED"
		Status.DONE:
			return "DONE"
		Status.FAILED:
			return "FAILED"
		Status.CANCELLED:
			return "CANCELLED"
		_:
			return "UNKNOWN"


func is_open() -> bool:
	return status == Status.PENDING \
		or status == Status.CLAIMED \
		or status == Status.IN_PROGRESS \
		or status == Status.BLOCKED


func to_debug_line() -> String:
	var target := int(payload.get("target_id", -1))
	var item := String(payload.get("item_id", ""))
	var part := String(payload.get("part_id", ""))
	var extra := ""
	if target >= 0:
		extra += " target=#%d" % target
	if not part.is_empty():
		extra += " part=%s" % part
	if not item.is_empty():
		extra += " item=%s" % item
	if status == Status.BLOCKED and not String(blocked_reason).is_empty():
		extra += " reason=%s" % String(blocked_reason)
	if parent_order_id >= 0:
		extra += " parent=#%d" % parent_order_id
	if claimed_by_id >= 0:
		extra += " by=#%d" % claimed_by_id
	return "#%d %s [%s] prio=%.1f%s" % [
		id,
		type_name(type),
		status_name(status),
		priority,
		extra,
	]
