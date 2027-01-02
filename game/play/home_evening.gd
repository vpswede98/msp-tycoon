class_name HomeEvening
extends GamePart
## The evening after the last day at Sippbacken, when the player stands in the garage again: the pad with what the price said, what it took, and what would have made
## it shorter. It is held up before the eyes, and a click turns the page. It decides nothing.

const AFTER := 1.2                 ## seconds from the light to the pad

var pad: HomePad
var _pages: Array[Dictionary] = []
var _at: float = INF
var _w: Dictionary = {}


func show_pad(lines: Array) -> void:
	if lines.is_empty():
		return
	_w = GarageGame._read_data("res://data/home_day_hands.json")["pad"]
	_pages = HomePadDrawing.pages_of(lines, str(_w["drove"]))
	_at = _now() + AFTER


func is_held() -> bool:
	return pad != null and pad.is_read()


func click() -> bool:
	if not is_held():
		return false
	if pad.is_up():
		if pad.at_page() + 1 < pad.page_count():
			pad.turn()
		else:
			pad.put_down()
	return true


func put_back() -> bool:
	if not is_held():
		return false
	pad.put_down()
	return true


func paper_prompt() -> Array:
	if not is_held():
		return []
	return [str(_w["read"]) if pad.at_page() + 1 < pad.page_count() else str(_w["evening"]), true, str(_w["away"])]


func process(delta: float) -> void:
	if pad != null:
		pad.process(delta)
		if not pad.is_read() and pad.state == HomePad.Is.AWAY:
			pad.queue_free()
			pad = null
	if _at == INF or _now() < _at or _game._day_busy or _game._open_sheet != null or not _game._places.is_garage():
		return
	_at = INF
	pad = HomePad.new()
	_player.camera().add_child(pad)
	pad.setup(_player.camera())
	pad.turned_page.connect(func() -> void: _sounds.play("page_turn", -9.0))
	pad.show_pages(_pages)
	pad.read(0)
	_sounds.play("paper", -8.0)
