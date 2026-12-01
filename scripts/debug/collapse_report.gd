class_name CollapseReport
extends RefCounted
## Informe de colapso / salud del ecosistema autónomo.

enum Health {
	STABLE = 0,
	RISK = 1,
	COLLAPSED = 2,
}

var health: Health = Health.STABLE
var collapsed: bool = false
var tick_detected: int = -1

## Primera causa registrada (la chispa inicial).
var first_cause: String = ""
var first_cause_tick: int = -1

## Recurso más bloqueante.
var missing_resource: StringName = &""
var missing_resource_count: int = 0

## Cuello de botella humano/robot.
var bottleneck_entity_id: int = -1
var bottleneck_name: String = ""
var bottleneck_role: String = ""

## Qué sigue necesitando intervención humana.
var human_needed: String = ""

## Métricas auxiliares.
var avg_repair_ticks: float = 0.0
var open_blocked: int = 0
var energy_net: float = 0.0
var offline_robots: int = 0
var details: PackedStringArray = PackedStringArray()


func health_name() -> String:
	match health:
		Health.STABLE:
			return "ESTABLE"
		Health.RISK:
			return "RIESGO"
		Health.COLLAPSED:
			return "COLAPSO"
		_:
			return "?"


func to_debug_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("═══ COLLAPSE REPORT ═══")
	lines.append("Estado: %s" % health_name())
	if collapsed:
		lines.append("Detectado en tick: %d" % tick_detected)
	if not first_cause.is_empty():
		lines.append("Primera causa: %s (tick %d)" % [first_cause, first_cause_tick])
	if not String(missing_resource).is_empty():
		lines.append("Recurso faltante top: %s (x%d bloqueos)" % [String(missing_resource), missing_resource_count])
	if bottleneck_entity_id >= 0:
		lines.append("Cuello de botella: #%d %s [%s]" % [bottleneck_entity_id, bottleneck_name, bottleneck_role])
	if not human_needed.is_empty():
		lines.append("Intervencion humana: %s" % human_needed)
	lines.append("Reparacion media: %.1f ticks | BLOCKED:%d | Neto energia:%+.1f | Robots OFF:%d" % [
		avg_repair_ticks, open_blocked, energy_net, offline_robots
	])
	for d in details:
		lines.append("· " + d)
	return "\n".join(lines)
