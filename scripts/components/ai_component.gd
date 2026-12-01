class_name AIComponent
extends SimComponent
## Máquina de estados del robot. Sin ML: solo FSM + scoring externo.

enum State {
	IDLE = 0,
	CLAIM_ORDER = 1,
	MOVE_TO = 2,
	EXECUTE = 3,
	BLOCKED_WAIT = 4,
	RECHARGE = 5,
}

## Rol para bonus de scoring (&"repairer", &"crafter", &"general", ...).
var role: StringName = &"general"
var state: State = State.IDLE
var current_order_id: int = -1
## Orden interrumpida por recarga crítica (p.ej. REPAIR BLOCKED).
var interrupted_order_id: int = -1
## Ticks en el estado actual (debug / timeouts futuros).
var state_ticks: int = 0
## Si true, no reclama órdenes solo: el jugador manda.
var manual_control: bool = false
## Ir a celda sin orden (comando del jugador).
var has_player_goto: bool = false
var player_goto: Vector2i = Vector2i.ZERO
## Al llegar: vaciar inventario en almacén.
var pending_dump: bool = false
## Al llegar: vender inventario en mercado.
var pending_sell: bool = false
## Al llegar: recoger ítems de una facility.
var pending_loot_from_id: int = -1
var pending_loot_item: StringName = &""
var pending_loot_qty: int = 0


func setup(p_role: StringName = &"general") -> AIComponent:
	role = p_role
	return self


func set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	state_ticks = 0


func clear_order() -> void:
	current_order_id = -1


func clear_player_goto() -> void:
	has_player_goto = false
	pending_dump = false
	pending_sell = false
	pending_loot_from_id = -1
	pending_loot_item = &""
	pending_loot_qty = 0


func debug_summary() -> String:
	var mode := "MAN" if manual_control else "AUTO"
	return "AI:%s/%s/%s ord=%d" % [mode, role_name(), state_name(), current_order_id]


func state_name() -> String:
	match state:
		State.IDLE:
			return "IDLE"
		State.CLAIM_ORDER:
			return "CLAIM"
		State.MOVE_TO:
			return "MOVE"
		State.EXECUTE:
			return "EXEC"
		State.BLOCKED_WAIT:
			return "BLOCKED"
		State.RECHARGE:
			return "RECHARGE"
		_:
			return "?"


func role_name() -> String:
	match role:
		&"repairer":
			return "Reparador"
		&"crafter":
			return "Fabricante"
		&"hauler":
			return "Transportista"
		&"general":
			return "General"
		_:
			return String(role)


func control_name() -> String:
	return "Manual" if manual_control else "Auto"
