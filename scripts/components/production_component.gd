class_name ProductionComponent
extends SimComponent
## Cola de producción de una facility. Consume inputs del inventario local.

var facility_tags: Array[StringName] = []
## Trabajos activos/en cola: Dictionary con recipe_id, order_id, ticks_left, output_item, output_qty
var queue: Array = []
var max_queue: int = 4


func setup(tags: Array) -> ProductionComponent:
	facility_tags.clear()
	for tag in tags:
		facility_tags.append(tag as StringName)
	return self


func has_tag(tag: StringName) -> bool:
	return facility_tags.has(tag)


func is_busy() -> bool:
	return not queue.is_empty()


func queue_size() -> int:
	return queue.size()


func can_accept(recipe: RecipeDef) -> bool:
	if recipe == null:
		return false
	if not has_tag(recipe.facility_tag):
		return false
	return queue.size() < max_queue


## Intenta empezar producción: consume inputs ahora. Devuelve {ok, missing}.
func try_start(recipe: RecipeDef, order_id: int, inventory: InventoryComponent, energy: EnergyComponent = null) -> Dictionary:
	if owner != null and owner.status >= SimEnums.EntityStatus.BROKEN:
		return {"ok": false, "missing": [], "reason": &"facility_broken"}
	if not can_accept(recipe):
		return {"ok": false, "missing": [], "reason": &"cannot_accept"}
	var missing := recipe.missing_inputs(inventory)
	if not missing.is_empty():
		return {"ok": false, "missing": missing, "reason": &"missing_item"}
	if energy != null and recipe.energy_cost > 0.0 and not energy.can_afford(recipe.energy_cost):
		return {"ok": false, "missing": [], "reason": &"no_energy"}
	if not recipe.consume(inventory):
		return {"ok": false, "missing": recipe.missing_inputs(inventory), "reason": &"missing_item"}
	if energy != null and recipe.energy_cost > 0.0:
		energy.consume(recipe.energy_cost)
	queue.append({
		"recipe_id": recipe.id,
		"order_id": order_id,
		"ticks_left": recipe.duration_ticks,
		"output_item": recipe.output_item,
		"output_qty": recipe.output_qty,
	})
	return {"ok": true, "missing": [], "reason": &""}


func has_job_for_order(order_id: int) -> bool:
	for job in queue:
		if int(job["order_id"]) == order_id:
			return true
	return false


func debug_summary() -> String:
	if queue.is_empty():
		return "Prod:idle"
	var job: Dictionary = queue[0]
	return "Prod:%s t=%d q=%d" % [String(job["output_item"]), int(job["ticks_left"]), queue.size()]
