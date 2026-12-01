class_name SimComponent
extends RefCounted
## Base de todos los componentes. Datos + API mínima.
## No conoce UI ni robots concretos. Los Systems orquestan el tick.

var owner: Entity = null
var enabled: bool = true


func on_attached(entity: Entity) -> void:
	owner = entity


func on_detached() -> void:
	owner = null


## Llamado por systems / host de simulación. Override en hijos.
func on_sim_tick(_world: WorldState, _delta_sim: float) -> void:
	pass


func debug_summary() -> String:
	return ""
