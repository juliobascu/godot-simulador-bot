class_name RecipeDef
extends RefCounted
## Receta de producción. Datos puros; las facilities las ejecutan vía ProductionComponent.

var id: StringName = &""
var output_item: StringName = &""
var output_qty: int = 1
## Array de { "item": StringName, "qty": int }
var inputs: Array = []
var facility_tag: StringName = &""
var duration_ticks: int = 10
var energy_cost: float = 1.0


func setup(
	p_id: StringName,
	p_output: StringName,
	p_output_qty: int,
	p_inputs: Array,
	p_tag: StringName,
	p_duration: int,
	p_energy: float = 1.0
) -> RecipeDef:
	id = p_id
	output_item = p_output
	output_qty = p_output_qty
	inputs = p_inputs.duplicate(true)
	facility_tag = p_tag
	duration_ticks = maxi(p_duration, 1)
	energy_cost = p_energy
	return self


func missing_inputs(inventory: InventoryComponent) -> Array:
	var missing: Array = []
	if inventory == null:
		for inp in inputs:
			missing.append({"item": inp["item"], "qty": int(inp["qty"])})
		return missing
	for inp in inputs:
		var item: StringName = inp["item"]
		var need := int(inp["qty"])
		var have := inventory.available(item)
		if have < need:
			missing.append({"item": item, "qty": need - have})
	return missing


func can_consume(inventory: InventoryComponent) -> bool:
	return missing_inputs(inventory).is_empty()


func consume(inventory: InventoryComponent) -> bool:
	if not can_consume(inventory):
		return false
	for inp in inputs:
		inventory.remove_item(inp["item"], int(inp["qty"]))
	return true
