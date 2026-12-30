class_name Pointer
extends RefCounted
## Whether the mouse turns the head or points at something on the screen.
##
## A game that is played by a script must not take the mouse from whoever sits at the computer. The
## script sets `is_real` to false, and then this is only remembered.

static var is_real: bool = true

static var _held: bool = false


static func hold() -> void:
	_keep(true)


static func let_go() -> void:
	_keep(false)


## Something else on the screen shows where the mouse is, such as a pencil.
static func hide_arrow() -> void:
	_held = false
	if is_real:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


static func is_held() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED if is_real else _held


static func _keep(held: bool) -> void:
	_held = held
	if is_real:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if held else Input.MOUSE_MODE_VISIBLE
