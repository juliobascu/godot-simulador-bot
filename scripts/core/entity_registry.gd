class_name EntityRegistry
extends RefCounted
## Registro global de entidades: spawn, despawn y consultas por id/tipo.

signal entity_spawned(entity: Entity)
signal entity_despawned(entity_id: int)

var _next_id: int = 1
## id → Entity
var _entities: Dictionary = {}
## EntityType (int) → Dictionary[id → true] para altas/bajas O(1)
var _by_type: Dictionary = {}


func spawn(
	entity_type: SimEnums.EntityType,
	grid_pos: Vector2i = Vector2i.ZERO,
	display_name: String = ""
) -> Entity:
	var entity := Entity.new()
	entity.id = _next_id
	_next_id += 1
	entity.entity_type = entity_type
	entity.position = grid_pos
	entity.display_name = display_name
	entity.status = SimEnums.EntityStatus.OPERATIONAL

	_entities[entity.id] = entity
	_index_add(entity)
	entity_spawned.emit(entity)
	return entity


func despawn(entity_id: int) -> bool:
	if not _entities.has(entity_id):
		return false
	var entity: Entity = _entities[entity_id]
	_index_remove(entity)
	_entities.erase(entity_id)
	entity_despawned.emit(entity_id)
	return true


func get_entity(entity_id: int) -> Entity:
	return _entities.get(entity_id, null)


func has_entity(entity_id: int) -> bool:
	return _entities.has(entity_id)


func count() -> int:
	return _entities.size()


func count_by_type(entity_type: SimEnums.EntityType) -> int:
	var bucket: Dictionary = _by_type.get(entity_type, {})
	return bucket.size()


func get_all() -> Array[Entity]:
	var result: Array[Entity] = []
	for entity in _entities.values():
		result.append(entity)
	return result


func get_by_type(entity_type: SimEnums.EntityType) -> Array[Entity]:
	var result: Array[Entity] = []
	var bucket: Dictionary = _by_type.get(entity_type, {})
	for entity_id in bucket.keys():
		var entity: Entity = _entities.get(entity_id, null)
		if entity != null:
			result.append(entity)
	return result


func clear() -> void:
	var ids: Array = _entities.keys()
	for entity_id in ids:
		despawn(entity_id)


func _index_add(entity: Entity) -> void:
	if not _by_type.has(entity.entity_type):
		_by_type[entity.entity_type] = {}
	_by_type[entity.entity_type][entity.id] = true


func _index_remove(entity: Entity) -> void:
	if not _by_type.has(entity.entity_type):
		return
	_by_type[entity.entity_type].erase(entity.id)
	if _by_type[entity.entity_type].is_empty():
		_by_type.erase(entity.entity_type)
