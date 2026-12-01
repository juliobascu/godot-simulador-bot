class_name TaskComponent
extends SimComponent
## Progreso del trabajo actual (reparar, craft, minar, ...).

var active: bool = false
var work_ticks_required: int = 0
var work_ticks_done: int = 0
var label: StringName = &""


func begin(p_label: StringName, ticks_required: int) -> void:
	active = true
	label = p_label
	work_ticks_required = maxi(ticks_required, 1)
	work_ticks_done = 0


func advance(steps: int = 1) -> bool:
	if not active:
		return false
	work_ticks_done += steps
	return is_complete()


func is_complete() -> bool:
	return active and work_ticks_done >= work_ticks_required


func progress_ratio() -> float:
	if work_ticks_required <= 0:
		return 0.0
	return clampf(float(work_ticks_done) / float(work_ticks_required), 0.0, 1.0)


func clear() -> void:
	active = false
	work_ticks_required = 0
	work_ticks_done = 0
	label = &""


func debug_summary() -> String:
	if not active:
		return "Task:—"
	return "Task:%s %.0f%%" % [String(label), progress_ratio() * 100.0]
