class_name InventoryComponent
extends SimComponent
## Inventario local con reservas (reserve / commit / release).

var max_slots: int = 16
## item_id → cantidad total física
var items: Dictionary = {}
## item_id → cantidad reservada (bloqueada para otros)
var reserved: Dictionary = {}


func setup(p_max_slots: int = 16) -> InventoryComponent:
	max_slots = maxi(p_max_slots, 1)
	return self


func count(item_id: StringName) -> int:
	return int(items.get(item_id, 0))


func reserved_count(item_id: StringName) -> int:
	return int(reserved.get(item_id, 0))


func available(item_id: StringName) -> int:
	return maxi(count(item_id) - reserved_count(item_id), 0)


func has_item(item_id: StringName, qty: int = 1) -> bool:
	return available(item_id) >= qty


func unique_item_count() -> int:
	return items.size()


func is_full() -> bool:
	return unique_item_count() >= max_slots


func total_units() -> int:
	var total := 0
	for qty in items.values():
		total += int(qty)
	return total


func add_item(item_id: StringName, qty: int) -> int:
	if qty <= 0:
		return 0
	if not items.has(item_id) and is_full():
		return 0
	items[item_id] = count(item_id) + qty
	return qty


## Quita solo de lo disponible (no toca reservas ajenas).
func remove_item(item_id: StringName, qty: int) -> int:
	if qty <= 0:
		return 0
	var can := available(item_id)
	if can <= 0:
		return 0
	var taken := mini(qty, can)
	_set_count(item_id, count(item_id) - taken)
	return taken


func reserve(item_id: StringName, qty: int) -> int:
	if qty <= 0:
		return 0
	if available(item_id) < qty:
		return 0
	_set_reserved(item_id, reserved_count(item_id) + qty)
	return qty


func release(item_id: StringName, qty: int) -> int:
	if qty <= 0:
		return 0
	var res := reserved_count(item_id)
	var drop := mini(res, qty)
	_set_reserved(item_id, res - drop)
	return drop


## Retira stock previamente reservado (pickup de transporte).
func commit_reserved(item_id: StringName, qty: int) -> int:
	if qty <= 0:
		return 0
	var res := reserved_count(item_id)
	var have := count(item_id)
	var taken := mini(qty, mini(res, have))
	if taken <= 0:
		return 0
	_set_reserved(item_id, res - taken)
	_set_count(item_id, have - taken)
	return taken


func clear_items() -> void:
	items.clear()
	reserved.clear()


func _set_count(item_id: StringName, qty: int) -> void:
	if qty <= 0:
		items.erase(item_id)
		reserved.erase(item_id)
	else:
		items[item_id] = qty


func _set_reserved(item_id: StringName, qty: int) -> void:
	if qty <= 0:
		reserved.erase(item_id)
	else:
		reserved[item_id] = qty


func debug_summary() -> String:
	if items.is_empty():
		return "Inv:vacío"
	var parts: PackedStringArray = PackedStringArray()
	for item_id in items.keys():
		var total := count(item_id)
		var res := reserved_count(item_id)
		if res > 0:
			parts.append("%s:%d(%d)" % [String(item_id), total, res])
		else:
			parts.append("%s:%d" % [String(item_id), total])
	return "Inv[%d/%d]:%s" % [unique_item_count(), max_slots, ",".join(parts)]
