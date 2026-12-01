class_name HealthComponent
extends SimComponent
## Integridad estructural. Independiente del desgaste (Wear).

var max_hp: float = 100.0
var hp: float = 100.0


func setup(p_max_hp: float) -> HealthComponent:
	max_hp = maxf(p_max_hp, 1.0)
	hp = max_hp
	return self


func ratio() -> float:
	return hp / max_hp


func is_critical(threshold: float = 0.25) -> bool:
	return ratio() <= threshold


func is_destroyed() -> bool:
	return hp <= 0.0


func damage(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var applied := minf(amount, hp)
	hp -= applied
	return applied


func heal(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var room := max_hp - hp
	var applied := minf(amount, room)
	hp += applied
	return applied


func on_sim_tick(_world: WorldState, _delta_sim: float) -> void:
	## Sin lógica pasiva aún; Health reacciona a eventos externos.
	pass


func debug_summary() -> String:
	return "HP:%.0f/%.0f" % [hp, max_hp]
