class_name GamePart
extends RefCounted
## One job of the garage's, in a file of its own. A part keeps nothing itself: it is given the
## game, and what it knows and changes stands there, where the other parts can see it too.

var _game: GarageGame
var _host: GameHost:
	get:
		return _game._host
var _state: Dictionary:
	get:
		return _game._state
var _devices: Dictionary[String, DeviceView]:
	get:
		return _game._devices
var _things: Dictionary[String, Node3D]:
	get:
		return _game._things
var _player: Player:
	get:
		return _game._player
var _sounds: SoundBank:
	get:
		return _game._sounds
var _hud: Hud:
	get:
		return _game._hud
var _night: NightScene:
	get:
		return _game._night
var _friend_data: Dictionary:
	get:
		return _game._friend_data
var _letters: Dictionary:
	get:
		return _game._letters


func _init(game: GarageGame) -> void:
	_game = game


func _firm() -> Dictionary:
	return _game._firm()


func _now() -> float:
	return _game._now()
