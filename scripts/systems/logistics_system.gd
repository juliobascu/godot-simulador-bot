class_name LogisticsSystem
extends RefCounted
## Empuja excedentes de facilities hacia el almacén (hub).
## Las reservas se hacen al reclamar un TRANSPORT.

var pushes_created: int = 0
## Umbral: si la facility tiene más que esto de un ítem manufacturado, envía al hub.
const PUSH_THRESHOLD := 3


func tick(world: WorldState) -> void:
	var warehouse := InventoryQuery.find_warehouse(world)
	if warehouse == null or not warehouse.has_component(ComponentKeys.INVENTORY):
		return

	for entity in world.registry.get_all():
		if not entity.has_component(ComponentKeys.PRODUCTION):
			continue
		if not entity.has_component(ComponentKeys.INVENTORY):
			continue
		if entity.id == warehouse.id:
			continue
		_maybe_push_to_hub(world, entity, warehouse)


func _maybe_push_to_hub(world: WorldState, facility: Entity, warehouse: Entity) -> void:
	var inv: InventoryComponent = facility.get_component(ComponentKeys.INVENTORY)
	for item_id in inv.items.keys():
		## No vaciar inputs crudos de la mina hacia hub si son pocos; sí productos.
		var avail := inv.available(item_id)
		if avail < PUSH_THRESHOLD:
			continue
		## Evitar órdenes duplicadas facility→warehouse para el mismo ítem.
		if _has_open_transport(world, facility.id, warehouse.id, item_id):
			continue
		var qty := mini(avail, 5)
		OrderFactory.transport(
			world.orders,
			world.tick_index,
			item_id,
			qty,
			facility.id,
			warehouse.id,
			4.0,
			-1,
			-1
		)
		pushes_created += 1


func _has_open_transport(world: WorldState, from_id: int, to_id: int, item_id: StringName) -> bool:
	for order in world.orders.get_open():
		if order.type != SimOrder.Type.TRANSPORT:
			continue
		if int(order.payload.get("from_id", -1)) != from_id:
			continue
		if int(order.payload.get("to_id", -1)) != to_id:
			continue
		if StringName(order.payload.get("item_id", &"")) != item_id:
			continue
		return true
	return false


## Reserva stock en origen al reclamar transporte. Devuelve false si no hay stock.
static func reserve_for_transport(world: WorldState, order: SimOrder) -> bool:
	if order.type != SimOrder.Type.TRANSPORT:
		return true
	if bool(order.payload.get("reserved", false)):
		return true
	var from_id := int(order.payload.get("from_id", -1))
	var item_id: StringName = order.payload.get("item_id", &"")
	var qty := int(order.payload.get("qty", 1))
	var from_e := world.registry.get_entity(from_id)
	if from_e == null or not from_e.has_component(ComponentKeys.INVENTORY):
		return false
	var inv: InventoryComponent = from_e.get_component(ComponentKeys.INVENTORY)
	if inv.reserve(item_id, qty) < qty:
		return false
	order.payload["reserved"] = true
	return true


static func release_transport_reservation(world: WorldState, order: SimOrder) -> void:
	if order == null or order.type != SimOrder.Type.TRANSPORT:
		return
	if not bool(order.payload.get("reserved", false)):
		return
	if bool(order.payload.get("holding", false)):
		## Ya se retiró del origen.
		order.payload["reserved"] = false
		return
	var from_id := int(order.payload.get("from_id", -1))
	var item_id: StringName = order.payload.get("item_id", &"")
	var qty := int(order.payload.get("qty", 1))
	var from_e := world.registry.get_entity(from_id)
	if from_e != null and from_e.has_component(ComponentKeys.INVENTORY):
		(from_e.get_component(ComponentKeys.INVENTORY) as InventoryComponent).release(item_id, qty)
	order.payload["reserved"] = false
