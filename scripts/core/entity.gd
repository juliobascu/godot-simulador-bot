class_name Entity
extends RefCounted
## Unidad básica del mundo. Datos puros (sin Node).
## Los comportamientos viven en Components y Systems.

var id: int = -1
var entity_type: SimEnums.EntityType = SimEnums.EntityType.UNKNOWN
var display_name: String = ""
var position: Vector2i = Vector2i.ZERO
var status: SimEnums.EntityStatus = SimEnums.EntityStatus.OPERATIONAL
## StringName → SimComponent
var components: Dictionary = {}


func has_component(key: StringName) -> bool:
	return components.has(key)


func get_component(key: StringName) -> Variant:
	return components.get(key, null)


func add_component(key: StringName, component: Variant) -> void:
	if has_component(key):
		var old: Variant = components[key]
		if old is SimComponent:
			(old as SimComponent).on_detached()
	components[key] = component
	if component is SimComponent:
		(component as SimComponent).on_attached(self)


func remove_component(key: StringName) -> bool:
	if not components.has(key):
		return false
	var old: Variant = components[key]
	if old is SimComponent:
		(old as SimComponent).on_detached()
	return components.erase(key)


func set_status(new_status: SimEnums.EntityStatus) -> void:
	status = new_status


func tick_components(world: WorldState, delta_sim: float) -> void:
	for component in components.values():
		if component is SimComponent:
			var sim_comp := component as SimComponent
			if sim_comp.enabled:
				sim_comp.on_sim_tick(world, delta_sim)


func components_debug_summary() -> String:
	if components.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for key in components.keys():
		var component: Variant = components[key]
		if component is SimComponent:
			var summary: String = (component as SimComponent).debug_summary()
			if not summary.is_empty():
				parts.append(summary)
	return " | ".join(parts)


func to_debug_line() -> String:
	var base := "#%d %s [%s] @(%d,%d) %s" % [
		id,
		display_name if not display_name.is_empty() else SimEnums.entity_type_name(entity_type),
		SimEnums.entity_type_name(entity_type),
		position.x,
		position.y,
		SimEnums.entity_status_name(status),
	]
	var comps := components_debug_summary()
	if comps.is_empty():
		return base
	return "%s  %s" % [base, comps]
