class_name EventBus
extends RefCounted
## Bus global pub/sub (estático). No depende de Autoload de Godot.
## Los componentes publican; orders/métricas/UI se suscriben.

static var _listeners: Dictionary = {}


static func subscribe(event_name: StringName, callback: Callable) -> void:
	if not _listeners.has(event_name):
		_listeners[event_name] = []
	var list: Array = _listeners[event_name]
	if not list.has(callback):
		list.append(callback)


static func unsubscribe(event_name: StringName, callback: Callable) -> void:
	if not _listeners.has(event_name):
		return
	var list: Array = _listeners[event_name]
	list.erase(callback)
	if list.is_empty():
		_listeners.erase(event_name)


static func publish(event_name: StringName, payload: Dictionary = {}) -> void:
	if not _listeners.has(event_name):
		return
	var list: Array = _listeners[event_name].duplicate()
	for callback in list:
		if callback.is_valid():
			callback.call(payload)


static func clear_all() -> void:
	_listeners.clear()
