class_name AuctionErrand
extends GamePart
## The auction in Gävle outside its hall: the catalogue on the bench in the garage from the evening Jocke comes with it, the answer he wants, and the
## player's own page at the back of it. AuctionPlay opens the same catalogue in Gävle, and what comes home is with AuctionThings.
##
## Desk opens the paper as it opens the garage's other things. It shows the state and sends commands.

const THING := "catalogue"
## On the right end of the bench, on top of the paper with the coffee ring, as somebody who stood there put it down: this much askew on it, and this far off.
const LIES_ON := ^"MickeMail"
const ASKEW := 5.5
const OFF := Vector3(-0.012, 0.0045, 0.010)

var sheet: CatalogueSheet
var _paper: CataloguePaper
var _spot: Interactable


func build() -> void:
	sheet = CatalogueSheet.new()
	sheet.answered.connect(_on_answer)
	sheet.limit_requested.connect(_on_limit)
	sheet.read_the_fee.connect(func() -> void: _host.submit(LookAtLotCommand.new(Auction.FEE_LINE)))
	sheet.turned.connect(func() -> void: _sounds.play("paper", -10.0))
	sheet.written.connect(func(with_what: String) -> void: _sounds.play({"price": "pencil_write", "line": "pencil_line", "rubbed": "pencil_rub"}[with_what], -10.0))
	_game._places.add_sheet(sheet)


func its() -> Dictionary:
	return _firm().get("auction", {}) as Dictionary


## It lies there from the evening he comes with it until they have been to Gävle, or are not going.
func _lies_there() -> bool:
	return str(its().get("state", Auction.NONE)) in [Auction.TOLD, Auction.GOING]


## Everybody else's days begin when work is over. That Saturday begins when the doors open in Gävle.
func _is_that_morning() -> bool:
	return str(its().get("state", "")) == Auction.GOING and int(its()["day"]) == int(_firm()["day"])


func on_state() -> void:
	if sheet.is_open:
		if its().is_empty():
			sheet.close_sheet()
		else:
			sheet.refresh(_state)
	if not _game._places.is_garage():
		return
	if str(_state["place"]["at"]) != Auction.SITE:  # it stays light in here until the picture is another one
		_game._season.call("set_morning", _is_that_morning() or RoofThings.is_light(_firm()) or _game._places.race.is_morning())
		_game._season.call("set_clock", int(_firm()["clock"]))
	var there: bool = _lies_there()
	if there and _paper == null:
		_lay_out()
	if _paper == null:
		return
	if there:
		_paper.show_catalogue(its())
	elif _paper.visible and not _game._day_busy:
		_sounds.play_at("paper", _paper.global_position, -8.0)
	_paper.visible = there
	_spot.enabled = there


func _lay_out() -> void:
	_paper = CataloguePaper.new()
	_game.get_node("Firm").add_child(_paper)
	var under := _game.get_node("Firm").get_node(LIES_ON) as Node3D
	_paper.global_transform = under.global_transform.orthonormalized().rotated_local(Vector3.UP, deg_to_rad(ASKEW)).translated(OFF)
	_spot = Interactable.new()
	_spot.name = "ReadCatalogue"
	_spot.kind = "thing"
	_spot.target = THING
	_spot.radius = 0.13
	_spot.reach = 2.4
	_paper.add_child(_spot)
	_spot.position = Vector3(0, 0.01, 0)
	_things[THING] = _paper


## Open the catalogue where it was left: on the page the step is about, or where the player turned it to.
func open(which: String = "") -> void:
	if its().is_empty():
		return
	var side: String = which if which != "" else "back" if _game._guide_step == "auction_limits" else "open"
	sheet.show_catalogue(_state, side)
	_game._desk._show_sheet(sheet)


func _on_answer(yes: bool) -> void:
	var reply: Dictionary = _host.submit(AnswerAuctionCommand.new(yes))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	var said: String = str(Auction.words()["answer"]["said_yes" if yes else "said_no"]).format({"date": str(its()["date"])})
	_game._talk._friend_say(said, 0.4, true)


func _on_limit(lot: String, kr: int) -> void:
	sheet.show_result(lot, _host.submit(SetLimitCommand.new(lot, kr)))
