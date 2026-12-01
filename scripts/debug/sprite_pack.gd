class_name SpritePack
extends RefCounted
## Carga packs PNG desde el proyecto (solo Godot, no en runtime del jugador).
##
## 1) Crea: res://assets/sprites/packs/<nombre>/
## 2) Pon ahi: human.png, robot.png, tree.png, ...
## 3) Edita: res://assets/sprites/active_pack.txt  →  una linea con <nombre>
## 4) Reinicia la escena / Play
##
## "builtin" = sprites procedurales.

const RES_ROOT := "res://assets/sprites"

const KEYS: Array[StringName] = [
	&"human", &"robot", &"tree", &"pine", &"rock", &"bush", &"mountain", &"log",
	&"mine", &"market", &"panel", &"charger", &"smelter", &"factory", &"warehouse",
]
const GRASS_KEYS: Array[StringName] = [&"grass_0", &"grass_1", &"grass_2", &"grass_3"]

var textures: Dictionary = {}
var grass: Array = []
var active_name: String = "builtin"
var last_message: String = ""

var _builtin: PixelSprites = PixelSprites.new()


func reload() -> void:
	textures.clear()
	grass.clear()
	_builtin.ready = false
	_builtin.build()

	active_name = _read_active_name()
	var pack_dir := ""
	if active_name != "builtin":
		pack_dir = RES_ROOT.path_join("packs").path_join(active_name)

	if active_name == "builtin" or not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(pack_dir)):
		_fill_from_builtin()
		last_message = "Sprites: builtin"
		if active_name != "builtin":
			push_warning("SpritePack: no existe packs/%s → builtin" % active_name)
			last_message = "Pack '%s' no encontrado → builtin" % active_name
		return

	var loaded := 0
	var missing := 0
	for key in KEYS:
		var tex := _try_load_png(pack_dir, String(key))
		if tex != null:
			textures[key] = tex
			loaded += 1
		else:
			textures[key] = _builtin.get_tex(key)
			missing += 1

	grass.clear()
	for i in range(GRASS_KEYS.size()):
		var gkey: StringName = GRASS_KEYS[i]
		var gtex := _try_load_png(pack_dir, String(gkey))
		if gtex != null:
			grass.append(gtex)
			loaded += 1
		else:
			if i < _builtin.grass.size():
				grass.append(_builtin.grass[i])
			missing += 1

	if grass.is_empty():
		grass = _builtin.grass.duplicate()

	last_message = "Pack '%s': %d PNG, %d fallback" % [active_name, loaded, missing]
	print("[SpritePack] ", last_message)


func get_tex(key: StringName) -> Texture2D:
	if textures.has(key):
		return textures[key]
	return _builtin.get_tex(key)


func grass_at(x: int, y: int) -> Texture2D:
	if grass.is_empty():
		return _builtin.grass_at(x, y)
	return grass[absi(x * 3 + y * 7) % grass.size()]


func _fill_from_builtin() -> void:
	for key in KEYS:
		textures[key] = _builtin.get_tex(key)
	grass = _builtin.grass.duplicate()


func _read_active_name() -> String:
	var path := RES_ROOT.path_join("active_pack.txt")
	if not FileAccess.file_exists(path):
		return "builtin"
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "builtin"
	var line := f.get_line().strip_edges()
	f.close()
	return line if not line.is_empty() else "builtin"


func _try_load_png(pack_dir: String, file_stem: String) -> Texture2D:
	var rel := pack_dir.path_join(file_stem + ".png")
	if ResourceLoader.exists(rel):
		var res := load(rel)
		if res is Texture2D:
			return res
	if FileAccess.file_exists(rel):
		var img := Image.new()
		if img.load(rel) == OK:
			return ImageTexture.create_from_image(img)
	return null
