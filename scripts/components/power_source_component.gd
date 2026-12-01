class_name PowerSourceComponent
extends SimComponent
## Generación de energía (paneles solares). Eficiencia baja con suciedad, wear y status.

var base_output: float = 4.0
## 0 limpio → 1 sucio.
var dirt: float = 0.0
var dirt_per_tick: float = 0.004
var clean_threshold: float = 0.45
var last_output: float = 0.0


func setup(p_output: float = 4.0, p_dirt_rate: float = 0.004) -> PowerSourceComponent:
	base_output = maxf(p_output, 0.0)
	dirt_per_tick = maxf(p_dirt_rate, 0.0)
	return self


func efficiency() -> float:
	var e := 1.0 - dirt * 0.75
	if owner != null:
		if owner.has_component(ComponentKeys.WEAR):
			var wear: WearComponent = owner.get_component(ComponentKeys.WEAR)
			## A ratio 0 → 25% eficiencia mínima por wear.
			e *= lerpf(0.25, 1.0, wear.ratio())
		match owner.status:
			SimEnums.EntityStatus.WORN:
				e *= 0.7
			SimEnums.EntityStatus.BROKEN:
				e *= 0.1
			SimEnums.EntityStatus.OFFLINE:
				e = 0.0
	return clampf(e, 0.0, 1.0)


func needs_cleaning() -> bool:
	return dirt >= clean_threshold


func clean() -> void:
	dirt = 0.0


## Suciedad + generación de este tick.
func generate() -> float:
	dirt = minf(1.0, dirt + dirt_per_tick)
	last_output = base_output * efficiency()
	return last_output


func debug_summary() -> String:
	return "Gen:%.1f Dirt:%.0f%%" % [last_output, dirt * 100.0]
