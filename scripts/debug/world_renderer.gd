class_name WorldRenderer
extends Control
## Mapa jugable: iconos reconocibles, movimiento interpolado, modos de colocación.

signal entity_clicked(entity_id: int)
signal cell_clicked(cell: Vector2i)
signal work_clicked(entity_id: int)

enum Tool {
	INSPECT = 0,
	PLACE_ROBOT = 1,
	PLACE_PANEL = 2,
	PLACE_CHARGER = 3,
	PLACE_SMELTER = 4,
	PLACE_FACTORY = 5,
	PLACE_WAREHOUSE = 6,
}

var world: WorldState = null
var selected_id: int = -1
var hovered_id: int = -1
var hovered_cell: Vector2i = Vector2i(-1, -1)
var tool: Tool = Tool.INSPECT
var cell_size: float = 40.0
var grid_width: int = 16
var grid_height: int = 12
var margin: Vector2 = Vector2(16, 16)
var _origin: Vector2 = Vector2(16, 16)
## Duración visual de un paso de celda (s). La ajusta Main según el reloj.
var move_duration: float = 0.12
## Si true, muestra coordenadas y nombres bajo cada icono (modo datos).
var show_debug_labels: bool = false
## Resalta este tipo de entidad (tutorial). -1 = ninguno.
var focus_type: int = -1
var _pulse_t: float = 0.0

## id → {pos: Vector2, from: Vector2, to: Vector2, t: float}
var _visual: Dictionary = {}
## Decoracion fija del mapa (celdas libres).
var _scenery: Array = []
var _sprites: SpritePack = SpritePack.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprites.reload()
	_build_scenery()
	resized.connect(_on_resized)


func _on_resized() -> void:
	_fit_layout()
	queue_redraw()


func clear_visuals() -> void:
	_visual.clear()


func set_tool(t: Tool) -> void:
	tool = t
	queue_redraw()


func set_show_debug_labels(v: bool) -> void:
	show_debug_labels = v
	queue_redraw()


func set_focus_type(t: int) -> void:
	focus_type = t
	queue_redraw()


func _fit_layout() -> void:
	var pad := 10.0
	var avail := size - Vector2(pad * 2.0, pad * 2.0)
	if avail.x < 32.0 or avail.y < 32.0:
		return
	var cs := minf(avail.x / float(grid_width), avail.y / float(grid_height))
	## Múltiplos de 16 = píxeles nítidos al escalar sprites 16x16.
	cs = maxf(floorf(cs / 16.0) * 16.0, 32.0)
	cell_size = cs
	var grid_px := Vector2(float(grid_width), float(grid_height)) * cell_size
	_origin = (size - grid_px) * 0.5
	margin = _origin


func _build_scenery() -> void:
	## Arboles, rocas y montanas en celdas que no chocan con el spawn tipico.
	_scenery.clear()
	var blocked := {
		Vector2i(2, 8): true, Vector2i(8, 6): true, Vector2i(11, 4): true, Vector2i(5, 5): true,
		Vector2i(13, 2): true, Vector2i(4, 2): true, Vector2i(6, 3): true, Vector2i(1, 5): true,
		Vector2i(14, 8): true,
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 9042
	for y in range(grid_height):
		for x in range(grid_width):
			var cell := Vector2i(x, y)
			if blocked.has(cell):
				continue
			var roll := rng.randf()
			## Bordes = mas montanas / arboles.
			var edge := x <= 1 or y <= 1 or x >= grid_width - 2 or y >= grid_height - 2
			if edge and roll < 0.35:
				_scenery.append({"cell": cell, "kind": &"mountain" if roll < 0.18 else &"tree"})
			elif roll < 0.08:
				_scenery.append({"cell": cell, "kind": &"tree"})
			elif roll < 0.11:
				_scenery.append({"cell": cell, "kind": &"pine"})
			elif roll < 0.15:
				_scenery.append({"cell": cell, "kind": &"rock"})
			elif roll < 0.19:
				_scenery.append({"cell": cell, "kind": &"bush"})
			elif roll < 0.22:
				_scenery.append({"cell": cell, "kind": &"log"})


func _process(delta: float) -> void:
	_pulse_t += delta
	_fit_layout()
	_advance_visuals(delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseMotion:
		hovered_cell = _cell_at(event.position)
		hovered_id = _entity_id_at(event.position)
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var cell := _cell_at(event.position)
		if cell.x < 0:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			## Derecho: trabajar (o cancelar herramienta de compra).
			if tool != Tool.INSPECT:
				tool = Tool.INSPECT
				queue_redraw()
				accept_event()
				return
			var work_id := _entity_id_at(event.position)
			if work_id >= 0:
				work_clicked.emit(work_id)
			queue_redraw()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if tool == Tool.INSPECT:
				var id := _entity_id_at(event.position)
				if id >= 0:
					selected_id = id
					entity_clicked.emit(id)
				else:
					## Izquierdo en suelo = mover.
					cell_clicked.emit(cell)
			else:
				cell_clicked.emit(cell)
			queue_redraw()
			accept_event()


func _advance_visuals(delta: float) -> void:
	if world == null:
		return
	var dur := maxf(move_duration, 0.04)
	var alive: Dictionary = {}
	for entity in world.registry.get_all():
		alive[entity.id] = true
		var logical := Vector2(entity.position)
		if not _visual.has(entity.id):
			_visual[entity.id] = {"pos": logical, "from": logical, "to": logical, "t": 1.0}
			continue
		var v: Dictionary = _visual[entity.id]
		var to: Vector2 = v["to"]
		if to.distance_squared_to(logical) > 0.01:
			## Nuevo destino lógico: partir desde la posición visual actual.
			v["from"] = v["pos"]
			v["to"] = logical
			v["t"] = 0.0
		var t: float = float(v["t"])
		if t < 1.0:
			t = minf(t + delta / dur, 1.0)
			v["t"] = t
			var eased := t * t * (3.0 - 2.0 * t) ## smoothstep
			v["pos"] = (v["from"] as Vector2).lerp(v["to"] as Vector2, eased)
		else:
			v["pos"] = logical
	## Limpiar despawned
	var dead: Array = []
	for id in _visual.keys():
		if not alive.has(id):
			dead.append(id)
	for id in dead:
		_visual.erase(id)


func _draw() -> void:
	_fit_layout()
	## Cielo suave + campo
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.68, 0.82, 1))
	draw_circle(Vector2(size.x * 0.18, size.y * 0.08), 34.0, Color(1, 1, 1, 0.22))
	draw_circle(Vector2(size.x * 0.22, size.y * 0.09), 26.0, Color(1, 1, 1, 0.16))
	draw_circle(Vector2(size.x * 0.72, size.y * 0.07), 38.0, Color(1, 1, 1, 0.18))
	draw_rect(Rect2(Vector2(0, size.y * 0.18), Vector2(size.x, size.y * 0.82)), Color(0.3, 0.52, 0.28, 1))

	var origin := _origin
	var board := Rect2(origin - Vector2(8, 8), Vector2(grid_width, grid_height) * cell_size + Vector2(16, 16))
	draw_rect(board, Color(0.05, 0.1, 0.05, 0.35))
	draw_rect(board, Color(0.2, 0.28, 0.16, 0.9), false, 3.0)

	## Césped pixel-art
	for y in range(grid_height):
		for x in range(grid_width):
			var r := Rect2(origin + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size))
			var gtex := _sprites.grass_at(x, y)
			if gtex != null:
				draw_texture_rect(gtex, r, false)
			else:
				draw_rect(r, Color(0.4, 0.6, 0.32))

	draw_rect(Rect2(origin, Vector2(grid_width, grid_height) * cell_size), Color(0.12, 0.2, 0.1, 0.45), false, 2.0)

	_draw_scenery(origin)

	if show_debug_labels:
		for x in range(grid_width):
			draw_string(ThemeDB.fallback_font, origin + Vector2(x * cell_size + 10, -8), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.15, 0.2, 0.15, 0.5))
		for y in range(grid_height):
			draw_string(ThemeDB.fallback_font, origin + Vector2(-16, y * cell_size + 22), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.15, 0.2, 0.15, 0.5))

	if world == null:
		return

	if tool != Tool.INSPECT and hovered_cell.x >= 0:
		var ghost := Rect2(origin + Vector2(hovered_cell) * cell_size + Vector2(2, 2), Vector2(cell_size - 5, cell_size - 5))
		var ok := _cell_buildable(hovered_cell)
		var gc := Color(0.35, 0.95, 0.5, 0.35) if ok else Color(0.95, 0.3, 0.25, 0.35)
		draw_rect(ghost, gc)
		draw_rect(ghost, gc.lightened(0.25), false, 2.0)
		_draw_tool_icon(tool, ghost.get_center(), cell_size * 0.85)

	if selected_id >= 0:
		var sel := world.registry.get_entity(selected_id)
		if sel != null and sel.has_component(ComponentKeys.NAVIGATION):
			var nav: NavigationComponent = sel.get_component(ComponentKeys.NAVIGATION)
			if nav.has_target:
				var from := _entity_center(sel)
				var to := origin + Vector2(nav.target) * cell_size + Vector2(cell_size * 0.5, cell_size * 0.5)
				draw_line(from, to, Color(1, 0.92, 0.35, 0.85), 2.0)
				## Flecha pixel
				draw_rect(Rect2(to - Vector2(4, 4), Vector2(8, 8)), Color(1, 0.9, 0.3, 0.9))

	## Y-sort: edificios luego agentes (arriba = más al fondo).
	var draw_list: Array = []
	for entity in world.registry.get_all():
		draw_list.append(entity)
	draw_list.sort_custom(func(a: Entity, b: Entity) -> bool:
		var ay := a.position.y
		var by := b.position.y
		if ay == by:
			var a_agent := a.entity_type == SimEnums.EntityType.ROBOT or a.entity_type == SimEnums.EntityType.HUMAN
			var b_agent := b.entity_type == SimEnums.EntityType.ROBOT or b.entity_type == SimEnums.EntityType.HUMAN
			if a_agent != b_agent:
				return not a_agent ## edificios primero
			return a.id < b.id
		return ay < by
	)
	for entity in draw_list:
		_draw_entity(entity, origin)

	if hovered_id >= 0 and tool == Tool.INSPECT:
		var h := world.registry.get_entity(hovered_id)
		if h != null:
			_draw_tooltip(h)


func _draw_scenery(origin: Vector2) -> void:
	var occupied: Dictionary = {}
	if world != null:
		for entity in world.registry.get_all():
			occupied[entity.position] = true
	## Orden por Y para profundidad.
	var items: Array = _scenery.duplicate()
	items.sort_custom(func(a, b) -> bool: return int(a["cell"].y) < int(b["cell"].y))
	for item in items:
		var cell: Vector2i = item["cell"]
		if occupied.has(cell):
			continue
		var center := origin + Vector2(cell) * cell_size + Vector2(cell_size * 0.5, cell_size * 0.55)
		var key: StringName = item["kind"]
		var tex := _sprites.get_tex(key)
		if tex != null:
			_blit(tex, center, 1.0)
		else:
			match key:
				&"tree":
					_draw_tree(center)
				&"mountain":
					_draw_mountain(center)
				&"rock":
					_draw_rock(center)
				&"bush":
					_draw_bush(center)


func _blit(tex: Texture2D, center: Vector2, scale_mul: float = 1.0, modulate: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var src := float(tex.get_width())
	var target := cell_size * scale_mul
	var mul := maxi(1, int(round(target / src)))
	var draw_sz := src * float(mul)
	var rect := Rect2(center - Vector2(draw_sz, draw_sz) * 0.5, Vector2(draw_sz, draw_sz))
	draw_texture_rect(tex, rect, false, modulate)


func _draw_tree(c: Vector2) -> void:
	var k := cell_size / 40.0
	draw_rect(Rect2(c + Vector2(-3, 2) * k, Vector2(6, 12) * k), Color(0.4, 0.28, 0.16))
	draw_circle(c + Vector2(0, -4) * k, 11.0 * k, Color(0.18, 0.42, 0.22))
	draw_circle(c + Vector2(-6, 0) * k, 8.0 * k, Color(0.22, 0.48, 0.25))
	draw_circle(c + Vector2(6, 0) * k, 8.0 * k, Color(0.2, 0.45, 0.24))


func _draw_mountain(c: Vector2) -> void:
	var k := cell_size / 40.0
	var pts := PackedVector2Array([
		c + Vector2(0, -16) * k,
		c + Vector2(16, 12) * k,
		c + Vector2(-16, 12) * k,
	])
	draw_colored_polygon(pts, Color(0.48, 0.45, 0.42))
	var snow := PackedVector2Array([
		c + Vector2(0, -16) * k,
		c + Vector2(5, -6) * k,
		c + Vector2(-5, -6) * k,
	])
	draw_colored_polygon(snow, Color(0.92, 0.94, 0.96))


func _draw_rock(c: Vector2) -> void:
	var k := cell_size / 40.0
	draw_circle(c + Vector2(-4, 4) * k, 7.0 * k, Color(0.5, 0.48, 0.46))
	draw_circle(c + Vector2(5, 5) * k, 5.5 * k, Color(0.42, 0.4, 0.38))


func _draw_bush(c: Vector2) -> void:
	var k := cell_size / 40.0
	draw_circle(c + Vector2(-5, 6) * k, 6.0 * k, Color(0.25, 0.5, 0.28))
	draw_circle(c + Vector2(4, 7) * k, 5.5 * k, Color(0.28, 0.55, 0.3))
	draw_circle(c + Vector2(0, 4) * k, 5.0 * k, Color(0.22, 0.48, 0.26))


func _draw_entity(entity: Entity, origin: Vector2) -> void:
	var center := _entity_center(entity)
	var scale := _icon_scale(entity.entity_type)
	var half := cell_size * 0.42 * scale

	## Sombra elíptica pixel
	var shadow_w := cell_size * 0.45 * scale
	draw_rect(Rect2(center + Vector2(-shadow_w * 0.5, half * 0.55), Vector2(shadow_w, cell_size * 0.12)), Color(0, 0, 0, 0.28))

	if focus_type >= 0 and int(entity.entity_type) == focus_type:
		var pulse := 0.45 + 0.35 * sin(_pulse_t * 4.0)
		draw_arc(center, half + 6.0 + pulse * 3.0, 0, TAU, 32, Color(1.0, 0.85, 0.2, pulse), 2.5)

	var tex_key := _sprite_key(entity.entity_type)
	var tex := _sprites.get_tex(tex_key)
	if tex != null:
		_blit(tex, center + Vector2(0, -cell_size * 0.08), scale)
	else:
		_draw_type_icon(entity.entity_type, center, half * 1.85, _color_for(entity))

	if entity.entity_type == SimEnums.EntityType.CHARGING_STATION and entity.has_component(ComponentKeys.ENERGY):
		_draw_station_battery(entity, center, half)

	var border := Color(1, 1, 1, 0.0)
	var bw := 1.5
	match entity.status:
		SimEnums.EntityStatus.WORN:
			border = Color(0.95, 0.75, 0.2, 1)
			bw = 2.2
		SimEnums.EntityStatus.BROKEN:
			border = Color(0.95, 0.3, 0.22, 1)
			bw = 2.4
		SimEnums.EntityStatus.OFFLINE:
			border = Color(0.5, 0.5, 0.55, 1)
			bw = 2.2
	if entity.id == selected_id:
		border = Color(1, 1, 1, 1)
		bw = 2.5
		## Marco selección pixel
		var sel_r := Rect2(center - Vector2(half + 4, half + 4), Vector2((half + 4) * 2, (half + 4) * 2))
		draw_rect(sel_r, Color(1, 1, 1, 0.15))
		draw_rect(sel_r, Color(1, 0.95, 0.55, 0.95), false, 2.0)
	elif entity.id == hovered_id:
		border = Color(0.95, 0.98, 0.7, 1)
		bw = 2.0
		draw_arc(center, half + 2.0, 0, TAU, 24, border, bw)
	elif border.a > 0.01:
		draw_arc(center, half + 1.0, 0, TAU, 24, border, bw)

	if entity.entity_type == SimEnums.EntityType.ROBOT or entity.entity_type == SimEnums.EntityType.HUMAN:
		_draw_robot_status(entity, center, half)

	if show_debug_labels or entity.id == selected_id or entity.id == hovered_id:
		var code := _friendly_name(entity)
		var label_pos := center + Vector2(-cell_size * 0.35, half + 12)
		if entity.entity_type == SimEnums.EntityType.ROBOT or entity.entity_type == SimEnums.EntityType.HUMAN:
			label_pos.y += 6
		## Etiqueta estilo cartelito
		var lw := maxf(code.length() * 7.0, 36.0)
		draw_rect(Rect2(label_pos + Vector2(-2, -11), Vector2(lw, 14)), Color(0.1, 0.12, 0.1, 0.65))
		draw_string(ThemeDB.fallback_font, label_pos, code, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.96, 0.9, 1))


func _sprite_key(t: SimEnums.EntityType) -> StringName:
	match t:
		SimEnums.EntityType.HUMAN:
			return &"human"
		SimEnums.EntityType.ROBOT:
			return &"robot"
		SimEnums.EntityType.TREE:
			return &"tree"
		SimEnums.EntityType.MINE:
			return &"mine"
		SimEnums.EntityType.MARKET:
			return &"market"
		SimEnums.EntityType.SOLAR_PANEL:
			return &"panel"
		SimEnums.EntityType.CHARGING_STATION:
			return &"charger"
		SimEnums.EntityType.SMELTER:
			return &"smelter"
		SimEnums.EntityType.FACTORY:
			return &"factory"
		SimEnums.EntityType.WAREHOUSE:
			return &"warehouse"
		_:
			return &""


func _icon_scale(t: SimEnums.EntityType) -> float:
	match t:
		SimEnums.EntityType.ROBOT:
			return 0.72
		SimEnums.EntityType.HUMAN:
			return 0.9
		SimEnums.EntityType.CHARGING_STATION:
			return 1.05
		SimEnums.EntityType.TREE:
			return 1.0
		SimEnums.EntityType.MARKET, SimEnums.EntityType.MINE, SimEnums.EntityType.FACTORY, SimEnums.EntityType.SMELTER:
			return 1.05
		_:
			return 1.0


func _draw_station_battery(entity: Entity, center: Vector2, half: float) -> void:
	var en: EnergyComponent = entity.get_component(ComponentKeys.ENERGY)
	var ratio := en.ratio()
	var bat_w := maxf(floorf(cell_size * 0.28 / 2.0) * 2.0, 10.0)
	var bat_h := maxf(floorf(cell_size * 0.42 / 2.0) * 2.0, 14.0)
	var bat_pos := center + Vector2(-bat_w * 0.5, -half - bat_h - 4.0)
	draw_rect(Rect2(bat_pos, Vector2(bat_w, bat_h)), Color(0.08, 0.08, 0.1, 1))
	draw_rect(Rect2(bat_pos + Vector2(2, 2), Vector2(bat_w - 4, bat_h - 4)), Color(0.18, 0.2, 0.18, 1))
	draw_rect(Rect2(bat_pos + Vector2(bat_w * 0.3, -3), Vector2(bat_w * 0.4, 3)), Color(0.25, 0.25, 0.28, 1))
	var segs := 4
	var pad := 2.0
	var seg_h := (bat_h - 4.0 - pad * float(segs + 1)) / float(segs)
	for i in range(segs):
		var lo := float(i) / float(segs)
		var hi := float(i + 1) / float(segs)
		var seg_fill := 0.0
		if ratio <= lo:
			seg_fill = 0.0
		elif ratio < hi:
			seg_fill = (ratio - lo) / (hi - lo)
		else:
			seg_fill = 1.0
		var y := bat_pos.y + bat_h - 2.0 - pad - float(i + 1) * (seg_h + pad) + pad
		var bg := Rect2(Vector2(bat_pos.x + 3, y), Vector2(bat_w - 6, seg_h))
		draw_rect(bg, Color(0.12, 0.14, 0.12, 1))
		if seg_fill > 0.0:
			var col := Color(0.35, 0.9, 0.4)
			if ratio < 0.35:
				col = Color(0.95, 0.75, 0.2)
			if ratio < 0.15:
				col = Color(0.95, 0.35, 0.25)
			var fh := maxf(floorf(bg.size.y * seg_fill), 1.0 if seg_fill > 0.05 else 0.0)
			if fh > 0.0:
				draw_rect(Rect2(Vector2(bg.position.x, bg.position.y + bg.size.y - fh), Vector2(bg.size.x, fh)), col)


func _draw_robot_status(entity: Entity, center: Vector2, half: float) -> void:
	var k := cell_size / 40.0
	## Barra de energia debajo
	var bar_w := cell_size * 0.72
	var bar_h := maxf(3.5 * k, 3.0)
	var bar_pos := center + Vector2(-bar_w * 0.5, half + 3.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.08, 0.1, 0.08, 0.7))
	var eratio := 1.0
	if entity.has_component(ComponentKeys.ENERGY):
		eratio = (entity.get_component(ComponentKeys.ENERGY) as EnergyComponent).ratio()
	var ecol := Color(0.35, 0.85, 0.4)
	if eratio <= 0.35:
		ecol = Color(0.95, 0.75, 0.2)
	if eratio <= 0.15:
		ecol = Color(0.95, 0.3, 0.25)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * clampf(eratio, 0.0, 1.0), bar_h)), ecol)

	## Iconos de alerta (arriba-derecha)
	var icon_x := center.x + half * 0.55
	var icon_y := center.y - half * 0.95
	var needs_fix := _robot_needs_repair_visual(entity)
	var low_energy := entity.has_component(ComponentKeys.ENERGY) and (entity.get_component(ComponentKeys.ENERGY) as EnergyComponent).is_low()
	if entity.status == SimEnums.EntityStatus.OFFLINE or not _robot_can_operate(entity):
		_draw_status_badge(Vector2(icon_x, icon_y), Color(0.55, 0.55, 0.58), "X")
		icon_y += 12.0 * k
	elif needs_fix:
		_draw_status_badge(Vector2(icon_x, icon_y), Color(0.9, 0.35, 0.25), "!")
		icon_y += 12.0 * k
	elif entity.status == SimEnums.EntityStatus.WORN:
		_draw_status_badge(Vector2(icon_x, icon_y), Color(0.95, 0.75, 0.2), "!")
		icon_y += 12.0 * k
	if low_energy and entity.status != SimEnums.EntityStatus.OFFLINE:
		_draw_bolt_badge(Vector2(icon_x, icon_y))

	## Inventario encima de la cabeza
	if entity.has_component(ComponentKeys.INVENTORY):
		var inv: InventoryComponent = entity.get_component(ComponentKeys.INVENTORY)
		var chips: Array = []
		for item_id in inv.items.keys():
			var qty: int = inv.available(item_id)
			if qty > 0:
				chips.append({"item": item_id, "qty": qty})
		if not chips.is_empty():
			var start := center + Vector2(-6.0 * float(mini(chips.size(), 3) - 1) * k, -half - 14.0 * k)
			var shown := 0
			for chip in chips:
				if shown >= 3:
					break
				var p := start + Vector2(float(shown) * 14.0 * k, 0)
				_draw_item_chip(p, chip["item"], int(chip["qty"]), k)
				shown += 1
			## Bolsa si lleva algo
			draw_circle(center + Vector2(-half * 0.85, half * 0.35), 4.5 * k, Color(0.45, 0.32, 0.18))
			draw_circle(center + Vector2(-half * 0.85, half * 0.35), 2.2 * k, _item_color(chips[0]["item"]))


func _draw_status_badge(pos: Vector2, col: Color, glyph: String) -> void:
	draw_circle(pos, 7.0, col)
	draw_circle(pos, 7.0, Color(1, 1, 1, 0.35), false, 1.0)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-3.5, 4), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 1))


func _draw_bolt_badge(pos: Vector2) -> void:
	draw_circle(pos, 7.0, Color(0.95, 0.8, 0.2))
	var bolt := PackedVector2Array([
		pos + Vector2(-1, -5),
		pos + Vector2(3, -1),
		pos + Vector2(0, 0),
		pos + Vector2(2, 5),
		pos + Vector2(-3, 1),
		pos + Vector2(0, 0),
	])
	draw_colored_polygon(bolt, Color(1, 1, 0.7))


func _draw_item_chip(pos: Vector2, item_id: StringName, qty: int, k: float) -> void:
	var col := _item_color(item_id)
	draw_circle(pos, 7.5 * k, Color(0.08, 0.1, 0.08, 0.75))
	draw_circle(pos, 6.0 * k, col)
	## Forma segun item
	match item_id:
		ItemIds.IRON:
			draw_colored_polygon(PackedVector2Array([
				pos + Vector2(0, -4) * k, pos + Vector2(4, 3) * k, pos + Vector2(-4, 3) * k
			]), col.lightened(0.2))
		ItemIds.STEEL:
			draw_rect(Rect2(pos - Vector2(3, 3) * k, Vector2(6, 6) * k), col.lightened(0.15))
		_:
			draw_circle(pos, 3.0 * k, col.lightened(0.25))
	var q := str(qty) if qty < 10 else "9+"
	draw_string(ThemeDB.fallback_font, pos + Vector2(4 * k, 8 * k), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.05, 0.05, 0.05, 1))
	draw_string(ThemeDB.fallback_font, pos + Vector2(3.5 * k, 7.5 * k), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 1))


func _item_color(item_id: StringName) -> Color:
	match item_id:
		ItemIds.IRON:
			return Color(0.65, 0.42, 0.25)
		ItemIds.STEEL:
			return Color(0.7, 0.72, 0.75)
		ItemIds.ELECTRONICS:
			return Color(0.3, 0.75, 0.9)
		ItemIds.MOTOR:
			return Color(0.9, 0.5, 0.2)
		ItemIds.ROBOT_ARM:
			return Color(0.7, 0.45, 0.9)
		ItemIds.BATTERY:
			return Color(0.4, 0.85, 0.45)
		ItemIds.VEGETABLES:
			return Color(0.35, 0.75, 0.3)
		ItemIds.WOOD:
			return Color(0.55, 0.38, 0.22)
		_:
			return Color(0.6, 0.6, 0.6)


func _robot_needs_repair_visual(entity: Entity) -> bool:
	if entity.status >= SimEnums.EntityStatus.WORN:
		return true
	if not entity.has_component(ComponentKeys.PARTS):
		return false
	return (entity.get_component(ComponentKeys.PARTS) as PartsComponent).get_priority_damaged_part() != null


func _robot_can_operate(entity: Entity) -> bool:
	if not entity.has_component(ComponentKeys.PARTS):
		return entity.status != SimEnums.EntityStatus.OFFLINE
	return (entity.get_component(ComponentKeys.PARTS) as PartsComponent).can_operate()


func _friendly_name(entity: Entity) -> String:
	match entity.entity_type:
		SimEnums.EntityType.ROBOT:
			return entity.display_name
		SimEnums.EntityType.HUMAN:
			return "Operario"
		SimEnums.EntityType.TREE:
			return "Arbol"
		SimEnums.EntityType.MINE:
			return "Mina"
		SimEnums.EntityType.MARKET:
			return "Mercado"
		SimEnums.EntityType.SMELTER:
			return "Fundicion"
		SimEnums.EntityType.FACTORY:
			return "Fabrica"
		SimEnums.EntityType.SOLAR_PANEL:
			return "Panel"
		SimEnums.EntityType.CHARGING_STATION:
			return "Power"
		SimEnums.EntityType.WAREHOUSE:
			return "Almacen"
		_:
			return entity.display_name


func _draw_type_icon(t: SimEnums.EntityType, center: Vector2, size: float, col: Color) -> void:
	var s := size * 0.5
	match t:
		SimEnums.EntityType.ROBOT:
			## Robot compacto (blanco/azul) — más chico que la estación
			draw_circle(center + Vector2(0, s * 0.15), s * 0.55, Color(0.85, 0.9, 0.95))
			draw_circle(center + Vector2(0, -s * 0.35), s * 0.38, Color(0.75, 0.88, 1.0))
			draw_rect(Rect2(center + Vector2(-s * 0.28, -s * 0.48), Vector2(s * 0.56, s * 0.22)), Color(0.2, 0.55, 0.95))
			draw_line(center + Vector2(0, -s * 0.7), center + Vector2(0, -s * 0.95), Color(0.7, 0.8, 0.9), 1.8)
			draw_circle(center + Vector2(0, -s * 1.0), 2.2, Color(0.4, 0.9, 0.55))
		SimEnums.EntityType.HUMAN:
			## Operario: cabeza + torso + piernas
			draw_circle(center + Vector2(0, -s * 0.55), s * 0.32, Color(0.92, 0.75, 0.58))
			draw_circle(center + Vector2(0, -s * 0.72), s * 0.22, Color(0.45, 0.3, 0.18))
			draw_rect(Rect2(center + Vector2(-s * 0.35, -s * 0.25), Vector2(s * 0.7, s * 0.55)), Color(0.45, 0.32, 0.22))
			draw_rect(Rect2(center + Vector2(-s * 0.32, s * 0.28), Vector2(s * 0.28, s * 0.45)), Color(0.25, 0.4, 0.7))
			draw_rect(Rect2(center + Vector2(s * 0.04, s * 0.28), Vector2(s * 0.28, s * 0.45)), Color(0.25, 0.4, 0.7))
		SimEnums.EntityType.TREE:
			draw_rect(Rect2(center + Vector2(-s * 0.12, s * 0.1), Vector2(s * 0.24, s * 0.7)), Color(0.45, 0.28, 0.14))
			draw_circle(center + Vector2(0, -s * 0.15), s * 0.55, Color(0.2, 0.55, 0.28))
			draw_circle(center + Vector2(-s * 0.28, s * 0.05), s * 0.35, Color(0.18, 0.48, 0.24))
			draw_circle(center + Vector2(s * 0.28, s * 0.05), s * 0.35, Color(0.22, 0.52, 0.26))
		SimEnums.EntityType.MINE:
			## Pico / montículo
			var pts := PackedVector2Array([
				center + Vector2(0, -s * 0.85),
				center + Vector2(s * 0.9, s * 0.7),
				center + Vector2(-s * 0.9, s * 0.7),
			])
			draw_colored_polygon(pts, col)
			draw_rect(Rect2(center + Vector2(-s * 0.15, -s * 0.1), Vector2(s * 0.3, s * 0.85)), col.darkened(0.25))
		SimEnums.EntityType.SMELTER:
			## Horno + llama
			draw_rect(Rect2(center - Vector2(s * 0.7, s * 0.5), Vector2(s * 1.4, s * 1.2)), col)
			draw_rect(Rect2(center + Vector2(-s * 0.25, -s * 1.05), Vector2(s * 0.5, s * 0.55)), col.darkened(0.2))
			var flame := PackedVector2Array([
				center + Vector2(0, -s * 0.15),
				center + Vector2(s * 0.28, s * 0.35),
				center + Vector2(-s * 0.28, s * 0.35),
			])
			draw_colored_polygon(flame, Color(1.0, 0.85, 0.25))
		SimEnums.EntityType.FACTORY:
			## Edificio + engranaje simple
			draw_rect(Rect2(center - Vector2(s * 0.85, s * 0.55), Vector2(s * 1.7, s * 1.2)), col)
			draw_circle(center + Vector2(0, 0.1 * s), s * 0.38, col.lightened(0.2))
			draw_circle(center + Vector2(0, 0.1 * s), s * 0.16, col.darkened(0.35))
			for i in range(4):
				var a := i * PI * 0.5
				var p := center + Vector2(cos(a), sin(a)) * s * 0.52
				draw_circle(p, 3.0, col.lightened(0.15))
		SimEnums.EntityType.SOLAR_PANEL:
			draw_rect(Rect2(center - Vector2(s * 0.85, s * 0.55), Vector2(s * 1.7, s * 1.1)), col)
			draw_line(center + Vector2(-s * 0.85, 0), center + Vector2(s * 0.85, 0), Color(0.15, 0.25, 0.45, 0.7), 1.5)
			draw_line(center + Vector2(0, -s * 0.55), center + Vector2(0, s * 0.55), Color(0.15, 0.25, 0.45, 0.7), 1.5)
			draw_line(center + Vector2(-s * 0.42, -s * 0.55), center + Vector2(-s * 0.42, s * 0.55), Color(0.15, 0.25, 0.45, 0.45), 1.0)
			draw_line(center + Vector2(s * 0.42, -s * 0.55), center + Vector2(s * 0.42, s * 0.55), Color(0.15, 0.25, 0.45, 0.45), 1.0)
		SimEnums.EntityType.CHARGING_STATION:
			## Plataforma + base (más grande que el robot)
			draw_rect(Rect2(center - Vector2(s * 0.9, s * 0.15), Vector2(s * 1.8, s * 0.95)), Color(0.35, 0.38, 0.42))
			draw_rect(Rect2(center - Vector2(s * 0.7, -s * 0.05), Vector2(s * 1.4, s * 0.55)), Color(0.25, 0.28, 0.32))
			draw_circle(center + Vector2(0, -s * 0.35), s * 0.42, col.darkened(0.1))
			var bolt := PackedVector2Array([
				center + Vector2(-s * 0.08, -s * 0.7),
				center + Vector2(s * 0.28, -s * 0.25),
				center + Vector2(s * 0.04, -s * 0.22),
				center + Vector2(s * 0.2, s * 0.15),
				center + Vector2(-s * 0.28, -s * 0.15),
				center + Vector2(-s * 0.04, -s * 0.18),
			])
			draw_colored_polygon(bolt, Color(1, 1, 0.55))
		SimEnums.EntityType.WAREHOUSE:
			## Caja / almacén
			draw_rect(Rect2(center - Vector2(s * 0.8, s * 0.35), Vector2(s * 1.6, s * 1.05)), col)
			var roof := PackedVector2Array([
				center + Vector2(0, -s * 0.9),
				center + Vector2(s * 0.9, -s * 0.25),
				center + Vector2(-s * 0.9, -s * 0.25),
			])
			draw_colored_polygon(roof, col.darkened(0.2))
			draw_rect(Rect2(center + Vector2(-s * 0.22, s * 0.15), Vector2(s * 0.44, s * 0.55)), col.darkened(0.35))
		SimEnums.EntityType.MARKET:
			## Puesto / moneda
			draw_rect(Rect2(center - Vector2(s * 0.75, s * 0.2), Vector2(s * 1.5, s * 0.95)), col)
			var tent := PackedVector2Array([
				center + Vector2(0, -s * 0.95),
				center + Vector2(s * 0.9, -s * 0.15),
				center + Vector2(-s * 0.9, -s * 0.15),
			])
			draw_colored_polygon(tent, Color(0.95, 0.75, 0.25))
			draw_circle(center + Vector2(0, s * 0.25), s * 0.28, Color(1.0, 0.85, 0.2))
			draw_string(ThemeDB.fallback_font, center + Vector2(-4, s * 0.32), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.25, 0.18, 0.05))
		_:
			draw_rect(Rect2(center - Vector2(s, s), Vector2(s * 2, s * 2)), col)


func _draw_tool_icon(t: Tool, center: Vector2, size: float) -> void:
	var key: StringName = &""
	match t:
		Tool.PLACE_ROBOT:
			key = &"robot"
		Tool.PLACE_PANEL:
			key = &"panel"
		Tool.PLACE_CHARGER:
			key = &"charger"
		Tool.PLACE_SMELTER:
			key = &"smelter"
		Tool.PLACE_FACTORY:
			key = &"factory"
		Tool.PLACE_WAREHOUSE:
			key = &"warehouse"
		_:
			return
	var tex := _sprites.get_tex(key)
	if tex != null:
		_blit(tex, center, size / maxf(cell_size, 1.0), Color(1, 1, 1, 0.85))
	else:
		_draw_type_icon(SimEnums.EntityType.ROBOT, center, size, Color(0.45, 0.7, 1, 0.9))


func _draw_tooltip(entity: Entity) -> void:
	var center := _entity_center(entity)
	var pos := center + Vector2(22, -10)
	var lines: PackedStringArray = PackedStringArray()
	lines.append(entity.display_name)
	match entity.status:
		SimEnums.EntityStatus.OPERATIONAL:
			lines.append("Estado: bueno")
		SimEnums.EntityStatus.WORN:
			lines.append("Estado: desgastado")
		SimEnums.EntityStatus.BROKEN:
			lines.append("Estado: roto")
		SimEnums.EntityStatus.OFFLINE:
			lines.append("Estado: fuera de servicio")
	if entity.has_component(ComponentKeys.AI):
		var ai: AIComponent = entity.get_component(ComponentKeys.AI)
		lines.append("%s · %s" % [ai.control_name(), ai.state_name()])
	if entity.has_component(ComponentKeys.ENERGY):
		var en: EnergyComponent = entity.get_component(ComponentKeys.ENERGY)
		lines.append("Energia: %d%%" % int(en.ratio() * 100.0))
	if entity.has_component(ComponentKeys.INVENTORY):
		var inv: InventoryComponent = entity.get_component(ComponentKeys.INVENTORY)
		var cargo: PackedStringArray = PackedStringArray()
		for item_id in inv.items.keys():
			var qty: int = inv.available(item_id)
			if qty > 0:
				cargo.append("%s x%d" % [_item_label(item_id), qty])
		if cargo.is_empty():
			lines.append("Inventario: vacio")
		else:
			lines.append("Lleva: " + ", ".join(cargo))
	if entity.has_component(ComponentKeys.PARTS):
		var parts: PartsComponent = entity.get_component(ComponentKeys.PARTS)
		var damaged := parts.get_priority_damaged_part()
		if damaged != null:
			lines.append("Falta: %s" % _item_label(damaged.replacement_item))
		elif parts.can_operate():
			lines.append("Piezas: OK")
	var w := 170.0
	var h := 18.0 * lines.size() + 10.0
	if pos.x + w > size.x:
		pos.x = center.x - w - 22
	if pos.y + h > size.y:
		pos.y = size.y - h - 4
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.98, 0.97, 0.92, 0.95))
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.25, 0.35, 0.3, 0.55), false, 1.0)
	for i in range(lines.size()):
		draw_string(ThemeDB.fallback_font, pos + Vector2(8, 16 + i * 18), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.12, 0.14, 0.13))


func _item_label(item_id: StringName) -> String:
	match item_id:
		ItemIds.IRON:
			return "hierro"
		ItemIds.STEEL:
			return "acero"
		ItemIds.ELECTRONICS:
			return "electronica"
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


func _entity_center(entity: Entity) -> Vector2:
	var grid_pos := Vector2(entity.position)
	if _visual.has(entity.id):
		grid_pos = _visual[entity.id]["pos"]
	return _origin + grid_pos * cell_size + Vector2(cell_size * 0.5, cell_size * 0.5)


func _entity_id_at(local_pos: Vector2) -> int:
	## Preferir agentes (humano/robot) sobre edificios en la misma celda.
	var best_id := -1
	var best_score := 999999.0
	var max_r := cell_size * 0.58
	for entity in world.registry.get_all():
		var c := _entity_center(entity)
		var d := c.distance_to(local_pos)
		if d > max_r:
			continue
		var score := d
		if entity.entity_type == SimEnums.EntityType.HUMAN:
			score *= 0.55
		elif entity.entity_type == SimEnums.EntityType.ROBOT:
			score *= 0.6
		elif entity.entity_type == SimEnums.EntityType.CHARGING_STATION:
			score *= 1.15
		if score < best_score:
			best_score = score
			best_id = entity.id
	if best_id >= 0:
		return best_id
	var cell := _cell_at(local_pos)
	if cell.x < 0:
		return -1
	var found := -1
	for entity in world.registry.get_all():
		if entity.position == cell:
			if entity.entity_type == SimEnums.EntityType.HUMAN or entity.entity_type == SimEnums.EntityType.ROBOT:
				return entity.id
			found = entity.id
	return found


func _cell_at(local_pos: Vector2) -> Vector2i:
	var p := (local_pos - _origin) / cell_size
	var cell := Vector2i(floori(p.x), floori(p.y))
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_width or cell.y >= grid_height:
		return Vector2i(-1, -1)
	return cell


func _cell_buildable(cell: Vector2i) -> bool:
	if world == null or cell.x < 0:
		return false
	for entity in world.registry.get_all():
		if entity.position == cell:
			if entity.entity_type == SimEnums.EntityType.ROBOT or entity.entity_type == SimEnums.EntityType.HUMAN:
				continue
			return false
	return true


func _short_code(entity: Entity) -> String:
	match entity.entity_type:
		SimEnums.EntityType.ROBOT:
			var digits := entity.display_name.get_slice("-", 1)
			return "R%s" % digits if digits.is_valid_int() else "R"
		SimEnums.EntityType.MINE:
			return "Mina"
		SimEnums.EntityType.SMELTER:
			return "Fund"
		SimEnums.EntityType.FACTORY:
			return "Fab"
		SimEnums.EntityType.SOLAR_PANEL:
			var p := entity.display_name.get_slice("-", 1)
			return "P%s" % p if p.is_valid_int() else "Panel"
		SimEnums.EntityType.CHARGING_STATION:
			return "Carga"
		SimEnums.EntityType.WAREHOUSE:
			return "Almacen"
		SimEnums.EntityType.MARKET:
			return "Mercado"
		_:
			return "?"


func _color_for(entity: Entity) -> Color:
	var base: Color
	match entity.entity_type:
		SimEnums.EntityType.ROBOT:
			base = Color(0.35, 0.65, 0.98)
		SimEnums.EntityType.HUMAN:
			base = Color(0.85, 0.62, 0.4)
		SimEnums.EntityType.TREE:
			base = Color(0.25, 0.55, 0.28)
		SimEnums.EntityType.MINE:
			base = Color(0.62, 0.42, 0.26)
		SimEnums.EntityType.SMELTER:
			base = Color(0.92, 0.48, 0.18)
		SimEnums.EntityType.FACTORY:
			base = Color(0.58, 0.42, 0.88)
		SimEnums.EntityType.SOLAR_PANEL:
			base = Color(0.35, 0.72, 0.95)
		SimEnums.EntityType.CHARGING_STATION:
			base = Color(0.2, 0.78, 0.78)
		SimEnums.EntityType.WAREHOUSE:
			base = Color(0.38, 0.7, 0.42)
		SimEnums.EntityType.MARKET:
			base = Color(0.85, 0.65, 0.2)
		_:
			base = Color(0.5, 0.5, 0.5)
	match entity.status:
		SimEnums.EntityStatus.WORN:
			base = base.darkened(0.18)
		SimEnums.EntityStatus.BROKEN:
			base = base.darkened(0.35).lerp(Color(0.85, 0.2, 0.15), 0.35)
		SimEnums.EntityStatus.OFFLINE:
			base = Color(0.3, 0.3, 0.32)
	return base
