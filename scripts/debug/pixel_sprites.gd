class_name PixelSprites
extends RefCounted
## Genera texturas pixel-art en runtime (nearest). Sin PNGs externos.

var textures: Dictionary = {} ## StringName → Texture2D
var grass: Array = [] ## variantes de césped
var ready: bool = false

const P := {
	".": Color(0, 0, 0, 0),
	"#": Color(0.08, 0.07, 0.1, 1),
	"W": Color(0.95, 0.96, 0.98, 1),
	"w": Color(0.78, 0.82, 0.88, 1),
	"K": Color(0.22, 0.2, 0.24, 1),
	"k": Color(0.35, 0.33, 0.38, 1),
	"R": Color(0.85, 0.28, 0.28, 1),
	"O": Color(0.95, 0.55, 0.2, 1),
	"Y": Color(0.98, 0.85, 0.25, 1),
	"y": Color(0.92, 0.75, 0.35, 1),
	"G": Color(0.18, 0.48, 0.22, 1),
	"g": Color(0.32, 0.68, 0.32, 1),
	"n": Color(0.45, 0.72, 0.38, 1),
	"N": Color(0.28, 0.55, 0.28, 1),
	"B": Color(0.25, 0.45, 0.85, 1),
	"b": Color(0.45, 0.7, 0.95, 1),
	"C": Color(0.2, 0.75, 0.8, 1),
	"c": Color(0.55, 0.9, 0.95, 1),
	"S": Color(0.92, 0.72, 0.55, 1),
	"s": Color(0.78, 0.55, 0.4, 1),
	"H": Color(0.45, 0.28, 0.16, 1),
	"h": Color(0.62, 0.4, 0.22, 1),
	"T": Color(0.55, 0.35, 0.2, 1),
	"t": Color(0.72, 0.5, 0.3, 1),
	"M": Color(0.55, 0.55, 0.58, 1),
	"m": Color(0.7, 0.7, 0.72, 1),
	"P": Color(0.55, 0.35, 0.65, 1),
	"F": Color(0.95, 0.55, 0.7, 1),
	"f": Color(0.98, 0.9, 0.55, 1),
	"L": Color(0.35, 0.85, 0.4, 1),
	"l": Color(0.2, 0.65, 0.3, 1),
	"D": Color(0.15, 0.35, 0.55, 1),
	"d": Color(0.25, 0.55, 0.75, 1),
	"U": Color(0.4, 0.55, 0.85, 1),
	"u": Color(0.3, 0.4, 0.7, 1),
}


func build() -> void:
	if ready:
		return
	grass = [
		_tex("grass0", [
			"nnNnNnNnNnNnNnNn",
			"nNnngnnNnngnnNnN",
			"NnnNnNnNnNnNnNnn",
			"nnnNnnnNnnnNnnnN",
			"NnNnNnNnNnNnNnNn",
			"nNnnngnnNnnngnnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnnNnNnNnNnNnNnn",
			"nnnNnnFnnnNnnnNn",
			"NnNnNnNnNnNnNnNn",
			"nNnngnnNnNnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnnNnNnNnNnNnNnn",
			"nnNnNnNnNnNnNnNn",
		]),
		_tex("grass1", [
			"NnNnNnNnNnNnNnNn",
			"nNnNnNnNnNnNnNnN",
			"NnNnnNnNnNnnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnnNnnFnnNnnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnNnNnNnNnNnNnNn",
			"nNngnnNnNngnnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnnNnNnNnNnNnNnn",
			"nnNnNnNnNnNnNnNn",
			"NnNnNnFNnNnNnNnN",
			"nNnNnNnNnNnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
		]),
		_tex("grass2", [
			"nnNnNnNnNnNnNnNn",
			"NnNnNnNnNnNnNnNn",
			"nNnNnnNnNnNnnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnNngnnNnNngnnNn",
			"nnNnNnNnNnNnNnNn",
			"NnNnNnNnNnNnNnNn",
			"nNnNnNnNnNnNnNnN",
			"NnNnNnFNnNnNnNnN",
			"nnNnNnNnNnNnNnNn",
			"NnNnNnNnNnNnNnNn",
			"nNnnNnNnNnnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnNnNnNnNnNnNnNn",
		]),
		_tex("grass3", [
			"NnNnNnNnNnNnNnNn",
			"nNnNnNnNnNnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNngnnNnNngnnNn",
			"NnNnNnNnNnNnNnNn",
			"nNnNnNnNnNnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
			"NnNnNnNnNnNnNnNn",
			"nNnNnNnNnNnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnFNnNnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nNnNnNnNnNnNnNnN",
			"NnNnNnNnNnNnNnNn",
			"nnNnNnNnNnNnNnNn",
		]),
	]
	textures[&"human"] = _tex("human", [
		"......####......",
		".....######.....",
		"....##HHHH##....",
		"....#HSSSSH#....",
		"....#HS..SH#....",
		".....#SSSS#.....",
		"......#HH#......",
		"....##TTTT##....",
		"...#TTTTTTTT#...",
		"...#TT####TT#...",
		"...#TT#..#TT#...",
		"....##U..U##....",
		"....#UU..UU#....",
		"....#UU..UU#....",
		"....#KK..KK#....",
		"....####.####...",
	])
	textures[&"robot"] = _tex("robot", [
		".......##.......",
		"......#bb#......",
		".....#bCCb#.....",
		".....#b..b#.....",
		"......#bb#......",
		".......##.......",
		".....##WW##.....",
		"...#WWWWWWWW#...",
		"...#WWbCCbWW#...",
		"...#WWWWWWWW#...",
		"....##W##W##....",
		".....#W..W#.....",
		".....#W..W#.....",
		".....#b..b#.....",
		".....##..##.....",
		"................",
	])
	textures[&"tree"] = _tex("tree", [
		"......####......",
		"....##GGGG##....",
		"...#GGggggGG#...",
		"...#GgGGGggG#...",
		"..#GGggGGggGG#..",
		"..#GgGGGGGggG#..",
		"...#GGggggGG#...",
		"....##GGGG##....",
		"......#HH#......",
		"......#hh#......",
		"......#HH#......",
		"......#hh#......",
		".....#HHHH#.....",
		"................",
		"................",
		"................",
	])
	textures[&"pine"] = _tex("pine", [
		".......##.......",
		"......#GG#......",
		".....#GgGG#.....",
		"....#GGggGG#....",
		"...#GgGGGGgG#...",
		"..#GGGgggGGGG#..",
		"...#GGgggGGG#...",
		"....#GgGGgG#....",
		".....#GGGG#.....",
		"......#HH#......",
		"......#hh#......",
		"......#HH#......",
		".....#HHHH#.....",
		"................",
		"................",
		"................",
	])
	textures[&"rock"] = _tex("rock", [
		"................",
		"................",
		".....###mm##....",
		"...##mmMMMMm#...",
		"..#mmMMMMMMmm#..",
		"..#mMMMMMMMMm#..",
		"..#MmMMMMMMmM#..",
		"...#mMMMMMMm#...",
		"....##mmmm##....",
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
	])
	textures[&"bush"] = _tex("bush", [
		"................",
		"................",
		"................",
		".....##gg##.....",
		"...##gGGgGg##...",
		"..#ggGGgGGggg#..",
		"..#gGGgggGGGg#..",
		"...#ggGGgGgg#...",
		"....##gggg##....",
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
	])
	textures[&"mountain"] = _tex("mountain", [
		".......##.......",
		"......#mm#......",
		".....#mWWm#.....",
		"....#mmWWmm#....",
		"...#MmmmmmmM#...",
		"..#MMmmMmmMM#...",
		".#MMMmmmmmMMM#..",
		"#MMMMmmmmmMMMM#.",
		"#MMMMMMMMMMMMM#.",
		".##MMMMMMMMM##..",
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
	])
	textures[&"log"] = _tex("log", [
		"................",
		"................",
		"................",
		"..##############",
		".#hhhhhhhhhhhhh#",
		"#HHhhhhhhhhhhHH#",
		"#HHhhhhhhhhhhHH#",
		".#hhhhhhhhhhhhh#",
		"..##############",
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
	])
	textures[&"mine"] = _tex("mine", [
		"......####......",
		"....##MMMM##....",
		"...#MMmmmmMM#...",
		"..#MMmmKKmmMM#..",
		".#MMmmKKKKmmMM#.",
		"#MMmmKKKKKKmmMM#",
		"#MMmmKKKKKKmmMM#",
		".#MMmmKKKKmmMM#.",
		"..##MMmmmmMM##..",
		"...##HHHHHH##...",
		"...#HHHHHHHH#...",
		"...#HH####HH#...",
		"...#HH#..#HH#...",
		"...####..####...",
		"................",
		"................",
	])
	textures[&"market"] = _tex("market", [
		"......####......",
		"....##YYYY##....",
		"...#YYyyyyYY#...",
		"..#YYyyyyyyYY#..",
		".##############.",
		"#TTTTTTTTTTTTTT#",
		"#T############T#",
		"#T#hhhhhhhhhh#T#",
		"#T#h########h#T#",
		"#T#h#YYYYYY#h#T#",
		"#T#h#Y####Y#h#T#",
		"#T#h#Y#..#Y#h#T#",
		"#T##Y#....#Y##T#",
		"#TTTT......TTTT#",
		"################",
		"................",
	])
	textures[&"panel"] = _tex("panel", [
		"................",
		"..############..",
		".#DDDDDDDDDDDD#.",
		"#DdDdDdDdDdDdDd#",
		"#dDdDdDdDdDdDdD#",
		"#DdDdDdDdDdDdDd#",
		"#dDdDdDdDdDdDdD#",
		"#DdDdDdDdDdDdDd#",
		"#dDdDdDdDdDdDdD#",
		".#DDDDDDDDDDDD#.",
		"..############..",
		".....#KKKK#.....",
		".....#kkkk#.....",
		"....########....",
		"................",
		"................",
	])
	textures[&"charger"] = _tex("charger", [
		"..############..",
		".#kkkkkkkkkkkk#.",
		"#k############k#",
		"#k#..........#k#",
		"#k#.########.#k#",
		"#k##YYYYYYYY##k#",
		"#k#Y########Y#k#",
		"#k#Y#LLLLLL#Y#k#",
		"#k#Y#LLLLLL#Y#k#",
		"#k#Y#LLLLLL#Y#k#",
		"#k#Y#LLLLLL#Y#k#",
		"#k##YYYYYYYY##k#",
		"#k#.########.#k#",
		"#k#..........#k#",
		".#kkCCCCCCCCCCk#",
		"..############..",
	])
	textures[&"smelter"] = _tex("smelter", [
		"......####......",
		".....#kkkk#.....",
		".....#kOOk#.....",
		".....#kOOk#.....",
		"...##########...",
		"..#kkkkkkkkkk#..",
		".#kkOOOOOOOOkk#.",
		"#kkOOOOOOOOOOkk#",
		"#kkOO######OOkk#",
		"#kkOO#YYYY#OOkk#",
		"#kkOO#Y..Y#OOkk#",
		"#kkOO######OOkk#",
		"#kkOOOOOOOOOOkk#",
		".#kkkkkkkkkkkk#.",
		"..############..",
		"................",
	])
	textures[&"factory"] = _tex("factory", [
		"...##......##...",
		"..#kk#....#kk#..",
		".#kkkk####kkkk#.",
		"#kkkkkkkkkkkkkk#",
		"#kk##########kk#",
		"#kk#mmmmmmmm#kk#",
		"#kk#m######m#kk#",
		"#kk#m#YYYY#m#kk#",
		"#kk#m#Y##Y#m#kk#",
		"#kk#m#Y..Y#m#kk#",
		"#kk#m######m#kk#",
		"#kk#mmmmmmmm#kk#",
		"#kk##########kk#",
		"#kkkkkkkkkkkkkk#",
		".##############.",
		"................",
	])
	textures[&"warehouse"] = _tex("warehouse", [
		"......####......",
		"....##hhhh##....",
		"...#hhhhhhhh#...",
		"..#hhhhhhhhhh#..",
		".##############.",
		"#TTTTTTTTTTTTTT#",
		"#T############T#",
		"#T#..........#T#",
		"#T#..######..#T#",
		"#T#..#yyyy#..#T#",
		"#T#..#y..y#..#T#",
		"#T#..######..#T#",
		"#T#..........#T#",
		"#TTTTTTTTTTTTTT#",
		"################",
		"................",
	])
	ready = true


func get_tex(key: StringName) -> Texture2D:
	return textures.get(key, null)


func grass_at(x: int, y: int) -> Texture2D:
	if grass.is_empty():
		return null
	return grass[absi(x * 3 + y * 7) % grass.size()]


func _tex(_name: String, rows: Array) -> ImageTexture:
	var h := rows.size()
	var w := 0
	for row in rows:
		w = maxi(w, String(row).length())
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var row := String(rows[y])
		for x in range(row.length()):
			var ch := row.substr(x, 1)
			var col: Color = P.get(ch, Color(1, 0, 1, 1))
			img.set_pixel(x, y, col)
	## Contorno suave extra donde hay color junto a vacío (más “pixel game”).
	_outline(img)
	var tex := ImageTexture.create_from_image(img)
	return tex


func _outline(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var outline_col := Color(0.06, 0.05, 0.08, 1)
	var marks: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a < 0.1:
				continue
			for d in dirs:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				if img.get_pixel(nx, ny).a < 0.1:
					marks.append(Vector2i(nx, ny))
	for p in marks:
		if img.get_pixel(p.x, p.y).a < 0.1:
			img.set_pixel(p.x, p.y, outline_col)
