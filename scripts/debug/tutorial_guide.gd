class_name TutorialGuide
extends RefCounted
## Guía corta: operario manual → vender → comprar robot → Auto.

enum Step {
	WELCOME = 0,
	MOVE = 1,
	MINE = 2,
	SELL = 3,
	BUY = 4,
	AUTO = 5,
	DONE = 6,
}

var step: Step = Step.WELCOME
var _moved: bool = false
var _mined: bool = false
var _sold: bool = false
var _bought: bool = false
var _auto: bool = false


func reset() -> void:
	step = Step.WELCOME
	_moved = false
	_mined = false
	_sold = false
	_bought = false
	_auto = false


func title() -> String:
	match step:
		Step.WELCOME:
			return "Bienvenido"
		Step.MOVE:
			return "Paso 1 · Mover"
		Step.MINE:
			return "Paso 2 · Recolectar"
		Step.SELL:
			return "Paso 3 · Vender"
		Step.BUY:
			return "Paso 4 · Primer robot"
		Step.AUTO:
			return "Paso 5 · Automatizar"
		Step.DONE:
			return "Listo"
		_:
			return ""


func body() -> String:
	match step:
		Step.WELCOME:
			return "Empiezas TU como Operario. Mina o tala a mano, vende, y con creditos compra tu primer robot."
		Step.MOVE:
			return "Clic IZQUIERDO en el cesped (suelo vacio) para mover al operario."
		Step.MINE:
			return "Clic DERECHO en la MINA o en un ARBOL para recolectar hierro o madera."
		Step.SELL:
			return "Con carga, clic DERECHO en el MERCADO para vender y ganar creditos."
		Step.BUY:
			return "Con ~$55 elige Robot arriba y haz clic en una celda vacia. Tambien puedes comprar paneles para cargar la Power Station."
		Step.AUTO:
			return "Selecciona el robot y pulsa «Modo: Manual» para pasar a Auto. Empezara a ayudar solo."
		Step.DONE:
			return "Tutorial completo. Mas adelante: fabricas de partes, CPU e IA para autonomia total. ¡Sigue expandiendo!"
		_:
			return ""


func progress_text() -> String:
	if step == Step.DONE:
		return "5 / 5"
	if step == Step.WELCOME:
		return "0 / 5"
	return "%d / 5" % int(step)


func notify_moved() -> void:
	_moved = true
	_advance()


func notify_mined() -> void:
	_mined = true
	_advance()


func notify_sold() -> void:
	_sold = true
	_advance()


func notify_bought() -> void:
	_bought = true
	_advance()


func notify_auto() -> void:
	_auto = true
	_advance()


func skip() -> void:
	step = Step.DONE


func begin() -> void:
	step = Step.MOVE


func _advance() -> void:
	if step == Step.WELCOME:
		step = Step.MOVE
	if step == Step.MOVE and _moved:
		step = Step.MINE
	if step == Step.MINE and _mined:
		step = Step.SELL
	if step == Step.SELL and _sold:
		step = Step.BUY
	if step == Step.BUY and _bought:
		step = Step.AUTO
	if step == Step.AUTO and _auto:
		step = Step.DONE
