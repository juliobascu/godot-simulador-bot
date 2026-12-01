class_name WorldState
extends RefCounted
## Estado mutable del mundo de simulación.
## La UI solo lee; los systems escriben.

var registry: EntityRegistry
var orders: OrderBoard
var recipes: RecipeRegistry
var rng: RandomNumberGenerator
var seed_value: int = 42
var tick_index: int = 0
## Red eléctrica compartida (paneles → grid → estaciones/fábricas).
var grid_energy: float = 120.0
var grid_capacity: float = 600.0
## Moneda del jugador (vende mineral en el Mercado).
var credits: int = 0
var last_income: int = 0


func _init(p_seed: int = 42) -> void:
	seed_value = p_seed
	rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	registry = EntityRegistry.new()
	orders = OrderBoard.new()
	recipes = RecipeRegistry.create_default()
	grid_energy = 120.0
	credits = 0


func advance_tick() -> void:
	tick_index += 1


func reset(p_seed: int = -1) -> void:
	if p_seed >= 0:
		seed_value = p_seed
	tick_index = 0
	rng.seed = seed_value
	registry.clear()
	orders = OrderBoard.new()
	recipes = RecipeRegistry.create_default()
	grid_energy = 120.0
	credits = 0
