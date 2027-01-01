class_name ShopEvening
extends GamePart
## The evening after the last day at Barometerboden, when the player stands in the garage again: the pad with what was said that morning, what it took, and what made a
## difference. It is held up before the eyes, and a click turns the page. It decides nothing.

const AFTER := 1.4                 ## seconds from the light to the pad

var pad: HomePad
var _was: String = ""
var _known: bool = false
var _pages: Array[Dictionary] = []
var _at: float = INF


func on_state() -> void:
	var its: Dictionary = GuideShop.of(_state)
	var now: String = str(its.get("stage", ""))
	if _known and now == ShopDay.OVER and _was != ShopDay.OVER and not (its["pad"] as Array).is_empty():
		_pages = HomePadDrawing.pages_of((its["pad"] as Array).map(func(line: Dictionary) -> String: return str(line["text"])), str(ShopDay.words("pad")["head"]))
		_at = _now() + AFTER
	_was = now
	_known = true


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
	var words: Dictionary = ShopPhone.texts()["pad"]
	return [str(words["read" if pad.at_page() + 1 < pad.page_count() else "evening"]), true, str(words["away"])]


func process(delta: float) -> void:
	if pad != null:
		pad.process(delta)
		if not pad.is_read() and pad.state == HomePad.Is.AWAY:
			pad.queue_free()
			pad = null
	if _at == INF or _now() < _at or _game._day_busy or _game._open_sheet != null or not _game._places.is_garage() or not _game._places.shop.is_quiet():
		return
	_at = INF
	pad = HomePad.new()
	_player.camera().add_child(pad)
	pad.setup(_player.camera())
	pad.turned_page.connect(func() -> void: _sounds.play("page_turn", -9.0))
	pad.show_pages(_pages)
	pad.read(0)
	_sounds.play("paper", -8.0)
