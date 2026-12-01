extends Control
## Vista amigable: mapa con paisaje, datos a la derecha, tutorial hasta Auto.

@onready var _renderer: WorldRenderer = $VBox/Body/GridHost/WorldRenderer
@onready var _debug_host: Control = $VBox/Body/DebugHost
@onready var _debug: DebugPanel = $VBox/Body/DebugHost/DebugPanel
@onready var _btn_pause: Button = $VBox/Toolbar/BtnPause
@onready var _btn_05: Button = $VBox/Toolbar/Btn05
@onready var _btn_1: Button = $VBox/Toolbar/Btn1
@onready var _btn_2: Button = $VBox/Toolbar/Btn2
@onready var _btn_5: Button = $VBox/Toolbar/Btn5
@onready var _btn_step: Button = $VBox/Toolbar/BtnStep
@onready var _speed_label: Label = $VBox/Toolbar/SpeedLabel
@onready var _credits_label: Label = $VBox/Toolbar/CreditsLabel
@onready var _btn_toggle_data: Button = $VBox/Toolbar/BtnToggleData

@onready var _btn_inspect: Button = $VBox/BuildBar/BtnInspect
@onready var _btn_place_robot: Button = $VBox/BuildBar/BtnPlaceRobot
@onready var _btn_place_panel: Button = $VBox/BuildBar/BtnPlacePanel
@onready var _btn_place_charger: Button = $VBox/BuildBar/BtnPlaceCharger
@onready var _btn_place_smelter: Button = $VBox/BuildBar/BtnPlaceSmelter
@onready var _btn_place_factory: Button = $VBox/BuildBar/BtnPlaceFactory
@onready var _btn_place_warehouse: Button = $VBox/BuildBar/BtnPlaceWarehouse
@onready var _btn_continue: Button = $VBox/BuildBar/BtnContinue
@onready var _btn_restart: Button = $VBox/BuildBar/BtnRestart

@onready var _btn_manual: Button = $VBox/RoleBar/BtnManual
@onready var _btn_role_gen: Button = $VBox/RoleBar/BtnRoleGen
@onready var _btn_role_rep: Button = $VBox/RoleBar/BtnRoleRep
@onready var _btn_role_haul: Button = $VBox/RoleBar/BtnRoleHaul
@onready var _btn_role_craft: Button = $VBox/RoleBar/BtnRoleCraft
@onready var _role_hint: Label = $VBox/RoleBar/RoleHint

@onready var _tutorial_bar: Control = $VBox/TutorialBar
@onready var _tut_title: Label = $VBox/TutorialBar/TutMargin/TutHBox/TutText/TutTitle
@onready var _tut_body: Label = $VBox/TutorialBar/TutMargin/TutHBox/TutText/TutBody
@onready var _btn_tut_next: Button = $VBox/TutorialBar/TutMargin/TutHBox/TutButtons/BtnTutNext
@onready var _btn_tut_skip: Button = $VBox/TutorialBar/TutMargin/TutHBox/TutButtons/BtnTutSkip

var _runner: SimulationRunner
var _clock: SimulationClock
var _collapse_hint: bool = false
var _prev_credits: int = -1
var _data_open: bool = false
var _tutorial: TutorialGuide = TutorialGuide.new()
var _tutorial_dismissed: bool = false


func _ready() -> void:
	_clock = SimulationClock.new()
	_clock.name = "SimulationClock"
	_clock.tick_hz = 10.0
	_clock.time_scale = 1.0
	add_child(_clock)
	_clock.ticked.connect(_on_ticked)

	_start_new_game()
	_renderer.entity_clicked.connect(_on_entity_clicked)
	_renderer.cell_clicked.connect(_on_cell_clicked)
	_renderer.work_clicked.connect(_on_work_clicked)

	_btn_pause.pressed.connect(_toggle_pause)
	_btn_05.pressed.connect(func(): _set_speed(0.5))
	_btn_1.pressed.connect(func(): _set_speed(1.0))
	_btn_2.pressed.connect(func(): _set_speed(2.0))
	_btn_5.pressed.connect(func(): _set_speed(5.0))
	_btn_step.pressed.connect(_step_once)
	_btn_toggle_data.pressed.connect(_toggle_data_panel)

	_btn_inspect.pressed.connect(func(): _set_tool(WorldRenderer.Tool.INSPECT))
	_btn_place_robot.pressed.connect(func(): _set_tool(WorldRenderer.Tool.PLACE_ROBOT))
	_btn_place_panel.pressed.connect(func(): _set_tool(WorldRenderer.Tool.PLACE_PANEL))
	_btn_place_charger.pressed.connect(func(): _set_tool(WorldRenderer.Tool.PLACE_CHARGER))
	_btn_place_smelter.pressed.connect(func(): _set_tool(WorldRenderer.Tool.PLACE_SMELTER))
	_btn_place_factory.pressed.connect(func(): _set_tool(WorldRenderer.Tool.PLACE_FACTORY))
	_btn_place_warehouse.pressed.connect(func(): _set_tool(WorldRenderer.Tool.PLACE_WAREHOUSE))
	_btn_continue.pressed.connect(_continue_after_collapse)
	_btn_restart.pressed.connect(_restart)

	_btn_manual.pressed.connect(_toggle_manual)
	_btn_role_gen.pressed.connect(func(): _assign_role(&"general"))
	_btn_role_rep.pressed.connect(func(): _assign_role(&"repairer"))
	_btn_role_haul.pressed.connect(func(): _assign_role(&"hauler"))
	_btn_role_craft.pressed.connect(func(): _assign_role(&"crafter"))

	_btn_tut_next.pressed.connect(_on_tut_next)
	_btn_tut_skip.pressed.connect(_on_tut_skip)

	_btn_place_robot.text = "Robot $%d" % Economy.buy_cost(SimEnums.EntityType.ROBOT)
	_btn_place_panel.text = "Panel $%d" % Economy.buy_cost(SimEnums.EntityType.SOLAR_PANEL)
	_btn_place_charger.text = "Carga $%d" % Economy.buy_cost(SimEnums.EntityType.CHARGING_STATION)
	_btn_place_smelter.text = "Fund $%d" % Economy.buy_cost(SimEnums.EntityType.SMELTER)
	_btn_place_factory.text = "Fab $%d" % Economy.buy_cost(SimEnums.EntityType.FACTORY)
	_btn_place_warehouse.text = "Alm $%d" % Economy.buy_cost(SimEnums.EntityType.WAREHOUSE)

	_set_data_open(false)
	_set_tool(WorldRenderer.Tool.INSPECT)
	_refresh_tutorial_ui()
	_update_hud()
	_debug.refresh()


func _process(_delta: float) -> void:
	if _clock != null and _renderer != null:
		var rate := maxf(_clock.tick_hz * maxf(_clock.time_scale, 0.2), 2.0)
		_renderer.move_duration = 1.0 / rate
	if _runner != null and _runner.world.credits != _prev_credits:
		_prev_credits = _runner.world.credits
		_update_hud()


func _start_new_game() -> void:
	_collapse_hint = false
	_tutorial.reset()
	_tutorial_dismissed = false
	_tutorial_bar.visible = true
	_runner = SimulationRunner.new()
	_runner.setup_basic(42)
	_runner.last_player_message = ""
	_renderer.world = _runner.world
	_renderer.clear_visuals()
	_debug.runner = _runner
	## Empiezas controlando al humano; si no hay, al primer robot.
	var humans := _runner.world.registry.get_by_type(SimEnums.EntityType.HUMAN)
	var robots := _runner.world.registry.get_by_type(SimEnums.EntityType.ROBOT)
	if not humans.is_empty():
		_renderer.selected_id = humans[0].id
		_debug.set_selected(humans[0].id)
	elif not robots.is_empty():
		_renderer.selected_id = robots[0].id
		_debug.set_selected(robots[0].id)
	else:
		_renderer.selected_id = -1
		_debug.set_selected(-1)
	EventBus.subscribe(EventNames.COLLAPSE_DETECTED, _on_collapse)
	_prev_credits = -1
	_update_role_bar()
	_refresh_tutorial_ui()
	_update_hud()


func _on_ticked(tick_index: int, delta_sim: float) -> void:
	_runner.world.tick_index = tick_index
	_runner.tick(delta_sim)
	if _runner.world.last_income > 0:
		_runner.last_player_message = "Venta +%d" % _runner.world.last_income
		_tutorial.notify_sold()
		_runner.world.last_income = 0
		_refresh_tutorial_ui()
	if _data_open:
		_debug.refresh()
	_update_role_bar()
	_update_hud()


func _controlled_agent() -> Entity:
	var id := _renderer.selected_id
	if id < 0 or _runner == null:
		return null
	var e := _runner.world.registry.get_entity(id)
	if e == null:
		return null
	if e.entity_type != SimEnums.EntityType.ROBOT and e.entity_type != SimEnums.EntityType.HUMAN:
		return null
	if not e.has_component(ComponentKeys.AI):
		return null
	return e


func _is_manual(agent: Entity) -> bool:
	return agent != null and agent.has_component(ComponentKeys.AI) and (agent.get_component(ComponentKeys.AI) as AIComponent).manual_control


func _on_entity_clicked(entity_id: int) -> void:
	_renderer.selected_id = entity_id
	_debug.set_selected(entity_id)
	_update_role_bar()
	_update_hud()


func _on_work_clicked(entity_id: int) -> void:
	var controlled := _controlled_agent()
	if controlled == null:
		_runner.last_player_message = "Selecciona al operario o un robot"
		_update_hud()
		return
	if not _is_manual(controlled):
		_runner.last_player_message = "Pasa a Manual para ordenarle"
		_update_hud()
		return
	if entity_id == controlled.id:
		return
	var target := _runner.world.registry.get_entity(entity_id)
	_runner.player_interact(controlled.id, entity_id)
	if target != null and (target.entity_type == SimEnums.EntityType.MINE or target.entity_type == SimEnums.EntityType.TREE):
		_tutorial.notify_mined()
		_refresh_tutorial_ui()
	if _data_open:
		_debug.refresh()
	_update_role_bar()
	_update_hud()


func _on_cell_clicked(cell: Vector2i) -> void:
	var place_type := _tool_to_type(_renderer.tool)
	if place_type != SimEnums.EntityType.UNKNOWN:
		var e := _runner.try_buy_place(place_type, cell)
		if e != null:
			## Tras comprar un robot, céntrate en él; si no, mantén al agente.
			if e.entity_type == SimEnums.EntityType.ROBOT:
				_renderer.selected_id = e.id
				_debug.set_selected(e.id)
				_tutorial.notify_bought()
				_refresh_tutorial_ui()
			_update_role_bar()
		if _data_open:
			_debug.refresh()
		_update_hud()
		return

	var controlled := _controlled_agent()
	if controlled != null and _is_manual(controlled):
		_runner.player_goto(controlled.id, cell)
		_tutorial.notify_moved()
		_refresh_tutorial_ui()
		if _data_open:
			_debug.refresh()
		_update_hud()


func _tool_to_type(t: WorldRenderer.Tool) -> SimEnums.EntityType:
	match t:
		WorldRenderer.Tool.PLACE_ROBOT:
			return SimEnums.EntityType.ROBOT
		WorldRenderer.Tool.PLACE_PANEL:
			return SimEnums.EntityType.SOLAR_PANEL
		WorldRenderer.Tool.PLACE_CHARGER:
			return SimEnums.EntityType.CHARGING_STATION
		WorldRenderer.Tool.PLACE_SMELTER:
			return SimEnums.EntityType.SMELTER
		WorldRenderer.Tool.PLACE_FACTORY:
			return SimEnums.EntityType.FACTORY
		WorldRenderer.Tool.PLACE_WAREHOUSE:
			return SimEnums.EntityType.WAREHOUSE
		_:
			return SimEnums.EntityType.UNKNOWN


func _set_tool(t: WorldRenderer.Tool) -> void:
	_renderer.set_tool(t)
	_btn_inspect.disabled = t == WorldRenderer.Tool.INSPECT
	_btn_place_robot.disabled = t == WorldRenderer.Tool.PLACE_ROBOT
	_btn_place_panel.disabled = t == WorldRenderer.Tool.PLACE_PANEL
	_btn_place_charger.disabled = t == WorldRenderer.Tool.PLACE_CHARGER
	_btn_place_smelter.disabled = t == WorldRenderer.Tool.PLACE_SMELTER
	_btn_place_factory.disabled = t == WorldRenderer.Tool.PLACE_FACTORY
	_btn_place_warehouse.disabled = t == WorldRenderer.Tool.PLACE_WAREHOUSE


func _toggle_manual() -> void:
	var agent := _controlled_agent()
	if agent == null:
		_runner.last_player_message = "Selecciona un robot"
		_update_hud()
		return
	if agent.entity_type == SimEnums.EntityType.HUMAN:
		_runner.last_player_message = "Tu operario siempre se controla a mano"
		_update_hud()
		return
	_runner.toggle_manual_control(agent.id)
	var ai: AIComponent = agent.get_component(ComponentKeys.AI)
	if not ai.manual_control:
		_tutorial.notify_auto()
		_refresh_tutorial_ui()
	if _data_open:
		_debug.refresh()
	_update_role_bar()
	_update_hud()


func _assign_role(role: StringName) -> void:
	var agent := _controlled_agent()
	if agent == null or agent.entity_type != SimEnums.EntityType.ROBOT:
		return
	_runner.set_robot_role(agent.id, role)
	if _data_open:
		_debug.refresh()
	_update_role_bar()


func _update_role_bar() -> void:
	var agent := _controlled_agent()
	var is_robot := agent != null and agent.entity_type == SimEnums.EntityType.ROBOT
	var is_human := agent != null and agent.entity_type == SimEnums.EntityType.HUMAN
	_btn_manual.disabled = not is_robot
	_btn_role_gen.disabled = not is_robot
	_btn_role_rep.disabled = not is_robot
	_btn_role_haul.disabled = not is_robot
	_btn_role_craft.disabled = not is_robot
	if is_human:
		_btn_manual.text = "Modo: Manual"
		_role_hint.text = _robot_status_line(agent)
	elif is_robot:
		var ai: AIComponent = agent.get_component(ComponentKeys.AI)
		_btn_manual.text = "Modo: %s" % ai.control_name()
		_role_hint.text = _robot_status_line(agent)
	else:
		_btn_manual.text = "Modo: —"
		_role_hint.text = "Selecciona al operario o un robot"


func _robot_status_line(robot: Entity) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(robot.display_name)
	## Carga
	if robot.has_component(ComponentKeys.INVENTORY):
		var inv: InventoryComponent = robot.get_component(ComponentKeys.INVENTORY)
		var cargo: PackedStringArray = PackedStringArray()
		for item_id in inv.items.keys():
			var qty: int = inv.available(item_id)
			if qty > 0:
				cargo.append("%s×%d" % [_item_es(item_id), qty])
		if cargo.is_empty():
			parts.append("sin carga")
		else:
			parts.append("lleva " + ", ".join(cargo))
	## Energia
	if robot.has_component(ComponentKeys.ENERGY):
		var en: EnergyComponent = robot.get_component(ComponentKeys.ENERGY)
		parts.append("energia %d%%" % int(en.ratio() * 100.0))
	## Salud
	if robot.status == SimEnums.EntityStatus.OFFLINE:
		parts.append("FUERA DE SERVICIO")
	elif robot.entity_type == SimEnums.EntityType.ROBOT and _runner.robot_needs_repair(robot):
		var need := "reparacion"
		if robot.has_component(ComponentKeys.PARTS):
			var pcomp: PartsComponent = robot.get_component(ComponentKeys.PARTS)
			var damaged := pcomp.get_priority_damaged_part()
			if damaged != null:
				need = "falta %s" % String(damaged.replacement_item)
		parts.append(need)
	elif robot.status == SimEnums.EntityStatus.WORN:
		parts.append("desgastado")
	else:
		parts.append("OK")
	return " · ".join(parts)


func _item_es(item_id: StringName) -> String:
	match item_id:
		ItemIds.IRON:
			return "hierro"
		ItemIds.STEEL:
			return "acero"
		ItemIds.ELECTRONICS:
			return "elec"
		ItemIds.MOTOR:
			return "motor"
		ItemIds.ROBOT_ARM:
			return "brazo"
		ItemIds.BATTERY:
			return "bateria"
		ItemIds.VEGETABLES:
			return "verdura"
		ItemIds.WOOD:
			return "madera"
		_:
			return String(item_id)


func _toggle_data_panel() -> void:
	_set_data_open(not _data_open)


func _set_data_open(open: bool) -> void:
	_data_open = open
	_debug_host.visible = open
	if open:
		_debug_host.custom_minimum_size = Vector2(420, 0)
		_debug_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_debug_host.size_flags_stretch_ratio = 0.9
		_btn_toggle_data.text = "Datos ◂"
		_renderer.set_show_debug_labels(true)
		_btn_role_gen.visible = true
		_btn_role_rep.visible = true
		_btn_role_haul.visible = true
		_btn_role_craft.visible = true
		_debug.refresh()
	else:
		_debug_host.custom_minimum_size = Vector2(0, 0)
		_debug_host.size_flags_horizontal = 0
		_debug_host.size_flags_stretch_ratio = 0.0
		_btn_toggle_data.text = "Datos ▸"
		_renderer.set_show_debug_labels(false)
		_btn_role_gen.visible = false
		_btn_role_rep.visible = false
		_btn_role_haul.visible = false
		_btn_role_craft.visible = false


func _on_tut_next() -> void:
	if _tutorial.step == TutorialGuide.Step.WELCOME:
		_tutorial.begin()
	elif _tutorial.step == TutorialGuide.Step.DONE:
		_tutorial_dismissed = true
		_tutorial_bar.visible = false
		_renderer.set_focus_type(-1)
	_refresh_tutorial_ui()


func _on_tut_skip() -> void:
	_tutorial.skip()
	_tutorial_dismissed = true
	_tutorial_bar.visible = false
	_renderer.set_focus_type(-1)
	_refresh_tutorial_ui()


func _refresh_tutorial_ui() -> void:
	_update_tutorial_focus()
	if _tutorial_dismissed:
		_tutorial_bar.visible = false
		return
	if _tutorial.step == TutorialGuide.Step.DONE:
		_tutorial_bar.visible = true
		_tut_title.text = "%s · %s" % [_tutorial.title(), _tutorial.progress_text()]
		_tut_body.text = _tutorial.body()
		_btn_tut_next.text = "Cerrar"
		_btn_tut_next.disabled = false
		_btn_tut_skip.visible = false
		return
	_tutorial_bar.visible = true
	_btn_tut_skip.visible = true
	_btn_tut_next.disabled = false
	_tut_title.text = "%s · %s" % [_tutorial.title(), _tutorial.progress_text()]
	_tut_body.text = _tutorial.body()
	if _tutorial.step == TutorialGuide.Step.WELCOME:
		_btn_tut_next.text = "Empezar"
	else:
		_btn_tut_next.text = _tutorial.progress_text()
		_btn_tut_next.disabled = true


func _update_tutorial_focus() -> void:
	if _tutorial_dismissed or _renderer == null:
		return
	match _tutorial.step:
		TutorialGuide.Step.MINE:
			_renderer.set_focus_type(int(SimEnums.EntityType.MINE))
		TutorialGuide.Step.SELL:
			_renderer.set_focus_type(int(SimEnums.EntityType.MARKET))
		TutorialGuide.Step.BUY:
			_renderer.set_focus_type(-1)
		TutorialGuide.Step.AUTO:
			_renderer.set_focus_type(int(SimEnums.EntityType.ROBOT))
		_:
			_renderer.set_focus_type(-1)


func _toggle_pause() -> void:
	if _clock.paused and (_collapse_hint or _runner.metrics_system.report.collapsed):
		_runner.acknowledge_collapse()
		_collapse_hint = false
	_clock.paused = not _clock.paused
	_btn_pause.text = "Reanudar" if _clock.paused else "Pausa"
	_update_hud()


func _continue_after_collapse() -> void:
	_runner.acknowledge_collapse()
	_collapse_hint = false
	_clock.paused = false
	_btn_pause.text = "Pausa"
	_update_hud()


func _set_speed(scale: float) -> void:
	if _collapse_hint or _runner.metrics_system.report.collapsed:
		_runner.acknowledge_collapse()
		_collapse_hint = false
	_clock.paused = false
	_btn_pause.text = "Pausa"
	_clock.time_scale = scale
	_update_hud()


func _step_once() -> void:
	if _runner.metrics_system.report.collapsed:
		_runner.acknowledge_collapse()
		_collapse_hint = false
	_clock.tick_index += 1
	_runner.world.tick_index = _clock.tick_index
	_runner.tick(1.0 / maxf(_clock.tick_hz, 1.0))
	if _data_open:
		_debug.refresh()
	_update_hud()


func _restart() -> void:
	_clock.paused = true
	_btn_pause.text = "Reanudar"
	_start_new_game()
	_clock.tick_index = 0
	_runner.world.tick_index = 0
	_clock.paused = false
	_btn_pause.text = "Pausa"
	_set_tool(WorldRenderer.Tool.INSPECT)
	_tutorial_bar.visible = true
	_update_hud()


func _update_hud() -> void:
	if _runner == null:
		return
	_credits_label.text = "$ %d" % _runner.world.credits
	var msg := _runner.last_player_message
	if _clock == null:
		_speed_label.text = msg
		return
	if _collapse_hint or (_runner.metrics_system.report.collapsed and _clock.paused):
		_speed_label.text = "COLAPSO — pulsa Continuar"
	elif _clock.paused:
		_speed_label.text = "Pausado" + ((" · " + msg) if not msg.is_empty() else "")
	elif not msg.is_empty():
		_speed_label.text = msg
	else:
		_speed_label.text = ""


func _on_collapse(payload: Dictionary) -> void:
	_collapse_hint = true
	_clock.paused = true
	_btn_pause.text = "Reanudar"
	_update_hud()
	print("[COLAPSO] ", payload)
