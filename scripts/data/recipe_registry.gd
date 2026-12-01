class_name RecipeRegistry
extends RefCounted
## Catálogo de recetas + proveedores (quién puede obtener cada ítem).

enum ProviderKind {
	NONE = 0,
	MINE = 1,
	CRAFT = 2,
	HARVEST = 3,
}

## id → RecipeDef
var _recipes: Dictionary = {}
## output_item → RecipeDef (una receta primaria por ítem)
var _by_output: Dictionary = {}
## item_id → ProviderKind
var _providers: Dictionary = {}


func register_recipe(recipe: RecipeDef) -> void:
	_recipes[recipe.id] = recipe
	_by_output[recipe.output_item] = recipe
	## No pisar MINE/HARVEST si ya estaba registrado.
	if not _providers.has(recipe.output_item):
		_providers[recipe.output_item] = ProviderKind.CRAFT


func register_mineable(item_id: StringName) -> void:
	_providers[item_id] = ProviderKind.MINE


func register_harvestable(item_id: StringName) -> void:
	_providers[item_id] = ProviderKind.HARVEST


func get_recipe(recipe_id: StringName) -> RecipeDef:
	return _recipes.get(recipe_id, null)


func get_recipe_for_output(item_id: StringName) -> RecipeDef:
	return _by_output.get(item_id, null)


func get_provider(item_id: StringName) -> ProviderKind:
	return _providers.get(item_id, ProviderKind.NONE)


func all_recipes() -> Array:
	return _recipes.values()


## Datos iniciales del ecosistema (luego pueden venir de .tres).
static func create_default() -> RecipeRegistry:
	var reg := RecipeRegistry.new()
	reg.register_mineable(ItemIds.IRON)
	reg.register_harvestable(ItemIds.VEGETABLES)
	reg.register_harvestable(ItemIds.WATER)

	reg.register_recipe(RecipeDef.new().setup(
		&"smelt_steel", ItemIds.STEEL, 1,
		[{"item": ItemIds.IRON, "qty": 2}],
		&"smelter", 15, 2.0
	))
	reg.register_recipe(RecipeDef.new().setup(
		&"craft_electronics", ItemIds.ELECTRONICS, 1,
		[{"item": ItemIds.IRON, "qty": 1}],
		&"parts_factory", 12, 1.5
	))
	reg.register_recipe(RecipeDef.new().setup(
		&"craft_motor", ItemIds.MOTOR, 1,
		[{"item": ItemIds.STEEL, "qty": 1}, {"item": ItemIds.ELECTRONICS, "qty": 1}],
		&"parts_factory", 20, 2.5
	))
	reg.register_recipe(RecipeDef.new().setup(
		&"craft_battery", ItemIds.BATTERY, 1,
		[{"item": ItemIds.ELECTRONICS, "qty": 1}, {"item": ItemIds.IRON, "qty": 1}],
		&"parts_factory", 18, 2.0
	))
	reg.register_recipe(RecipeDef.new().setup(
		&"craft_robot_arm", ItemIds.ROBOT_ARM, 1,
		[{"item": ItemIds.STEEL, "qty": 2}, {"item": ItemIds.MOTOR, "qty": 1}],
		&"parts_factory", 25, 3.0
	))
	## Extracción modelada como receta sin inputs en la mina.
	reg.register_recipe(RecipeDef.new().setup(
		&"mine_iron", ItemIds.IRON, 5,
		[],
		&"mine", 12, 1.0
	))
	return reg
