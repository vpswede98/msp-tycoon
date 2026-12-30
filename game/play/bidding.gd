class_name Bidding
extends GamePart
## Five lots, one after the other, with the player among the others and a hand to raise. AuctionPlay has one of these.
##
## The host decides everything at once: whoever answers a bid has done so when the reply comes. Here it takes the time it takes. She calls, somebody
## answers after a second or two, and when nobody does she says first, second, and lets the hammer fall. `shown` is what the room has seen so far, which
## may be behind what the host knows. The seconds stand still while a page or the pause menu is open.

const QUIET := 3.0                ## nobody has answered for so long: "First."
const BETWEEN := 2.0              ## from first to second, and from second to the hammer
const HURRY := 1.25               ## the same when the player has let it go
const ANSWER := Vector2(0.8, 2.0) ## until one of the others raises a hand
const AFTER_SOLD := 4.6          ## long enough to read on the slip who has it, and for how much
const SAME_AGAIN := 1.4           ## seconds before she says again that it is the player's already
enum Phase { OFF, CALLS, OPEN, ANSWERS, FALLS, SOLD, ENDS }

var shown: Dictionary = {}        ## {"by", "kr", "next"}, as in the state
var hand: BidHand
var _play: AuctionPlay
var _phase: Phase = Phase.OFF
var _lot: String = ""
var _left: float = 0.0            ## seconds until what comes next
var _count: int = 0               ## 0 nothing said, 1 "First.", 2 "Second."
var _replies: Array = []          ## bids the host has told of and nobody has seen
var _result: Dictionary = {}      ## how it went, before the hammer has fallen
var _out: bool = false            ## the player has let it go
var _ways: int = 0                ## which of her ways to say a price comes next
var _said_yours: float = -INF
var _rng := RandomNumberGenerator.new()


func setup(play: AuctionPlay) -> void:
	_play = play
	hand = BidHand.new()
	hand.name = "BidHand"


func enter() -> void:
	_rng.randomize()
	_phase = Phase.OFF
	_player.camera().add_child(hand)


## The hammer is on the wood: the knock is heard just then, whatever the seconds say.
func knock() -> void:
	_sounds.play_at("hammer", _play.mouth_of(AuctionPlay.MAJVOR) + Vector3(0, -0.45, 0.2), 0.0)


func leave() -> void:
	_phase = Phase.OFF
	if hand.get_parent() != null:
		hand.get_parent().remove_child(hand)


func is_on() -> bool:
	return _phase != Phase.OFF


func _words() -> Dictionary:
	return Auction.words()["selling"]


## `from_start` when the player has just said that they are ready. Otherwise the game was left in the middle of it, and she goes on with the lot she had.
func begin(from_start: bool) -> void:
	if _game._guide_step == "":
		_game._guide_step = "auction_sell"  # a game that begins here has had no step before it
	_watch_her()
	if from_start:
		_phase = Phase.ENDS
		_left = _say(str(_words()["begin"]))
		_lot = ""
		shown = {}
	else:
		_call_up()


func _call_up() -> void:
	_lot = str(_play.its()["lot"])
	shown = (_play.its()["bid"] as Dictionary).duplicate()
	_replies.clear()
	_result = {}
	_out = false
	_count = 0
	_phase = Phase.CALLS
	_play.mix.set_quiet(false)
	_look_at("")
	_show()
	if str(shown["by"]) == "":
		_left = _say(AuctionTalk.calls(_lot)) - 0.6
	else:
		_left = _say(AuctionTalk.calls_bid(str(shown["by"]), int(shown["kr"]), 0))


# ---------------------------------------------------------------------------
# The seconds

func process(delta: float) -> void:
	hand.process(delta, _player.camera())
	if not is_on() or _game._open_sheet != null or _game._day_busy:
		return
	_left -= delta
	if _left > 0.0:
		return
	match _phase:
		Phase.CALLS:
			_wait_for_somebody()
		Phase.OPEN:
			_count_on()
		Phase.ANSWERS:
			_next_answer()
		Phase.FALLS:
			_falls()
		Phase.SOLD:
			_go_on()
		Phase.ENDS:
			if str(_play.its()["lot"]) != "":
				_call_up()
			else:
				_end()


func _wait_for_somebody() -> void:
	_phase = Phase.OPEN
	_count = 0
	_left = HURRY if _out else QUIET
	_play.mix.set_quiet(false)


## Nobody has raised a hand. While nobody has bid at all she only waits, and then it is one of the others who begins.
func _count_on() -> void:
	if str(shown["by"]) == "" and _result.is_empty():
		_ask_the_others()
		return
	if _count == 0 and str(shown["by"]) != "":
		_count = 1
		_say(str(_words()["first"]), 1.6)
		_left = HURRY if _out else BETWEEN
	elif _count == 1:
		_count = 2
		_say(str(_words()["second"]), 1.6)
		_play.people[AuctionPlay.MAJVOR].call("lift_hammer")
		_play.mix.set_quiet(true)
		_left = HURRY if _out else BETWEEN
	else:
		if _result.is_empty():
			_ask_the_others()
			if _result.is_empty():
				return
		_phase = Phase.FALLS
		_left = float(_play.people[AuctionPlay.MAJVOR].call("strike"))


## The seconds are over. The host says whether one of the others raises a hand, and if not, who has it.
func _ask_the_others() -> void:
	var reply: Dictionary = _host.submit(PassLotCommand.new(_lot, not _out))
	if not bool(reply["ok"]):
		_call_up()   # it is something else that is being sold: begin again from what is so
		return
	_replies.append_array(reply["replies"] as Array)
	if not (reply["sold"] as Dictionary).is_empty():
		_result = reply
	if not _replies.is_empty():
		_phase = Phase.ANSWERS
		_left = 0.0


func _next_answer() -> void:
	if not _replies.is_empty():
		_show_answer(_replies.pop_front() as Dictionary)
	if not _replies.is_empty():
		_left = _rng.randf_range(ANSWER.x, ANSWER.y)
	elif _out and _result.is_empty():
		_ask_the_others()
		_left = _rng.randf_range(ANSWER.x, ANSWER.y)
	else:
		_wait_for_somebody()


## One of the others has a hand in the air, and she has seen it.
func _show_answer(bid: Dictionary) -> void:
	var who: String = str(bid["by"])
	shown = {"by": who, "kr": int(bid["kr"]), "next": int(bid["kr"]) + Auction.step_over(int(bid["kr"]))}
	if _play.people.has(who) and _play.people[who].has_method("raise_hand"):
		_play.people[who].call("raise_hand")
	_look_at(who)
	_ways += 1
	_say(AuctionTalk.calls_bid(who, int(bid["kr"]), _ways), 2.4)
	_show()
	_play.slip.nudge()


func _falls() -> void:
	var gone: Dictionary = _result["sold"]
	_play.mix.set_quiet(false)
	_say(AuctionTalk.calls_sold(str(gone["to"]), int(gone["kr"])))
	_look_at(str(gone["to"]))
	_play.people[AuctionPlay.CLERK].call("write", 2.6)
	_phase = Phase.SOLD
	_left = AFTER_SOLD
	_show()


func _go_on() -> void:
	if str(_result["next"]) != "":
		_call_up()
		return
	_phase = Phase.ENDS
	_lot = ""
	_left = _say(str(_words()["end"]))
	_play.slip.show_bid({}, {})
	_game._steps._refresh_guide()


func _end() -> void:
	_phase = Phase.OFF
	for who: Node3D in _play.people.values():
		if who.has_method("look_at_nobody"):
			who.call("look_at_nobody")
	_play.after_selling()


# ---------------------------------------------------------------------------
# The two things the player can do

func key(code: Key) -> bool:
	if not is_on():
		return false
	if code == KEY_SPACE:
		raise()
		return true
	if code == KEY_Q:
		let_go()
		return true
	return false


func click() -> bool:
	if not is_on():
		return false
	raise()
	return true


func can_raise() -> bool:
	return _phase in [Phase.CALLS, Phase.OPEN, Phase.ANSWERS] and not _out and _result.is_empty() and str(shown.get("by", "")) != Auction.YOU


func can_let_go() -> bool:
	return can_raise()


func raise() -> void:
	if str(shown.get("by", "")) == Auction.YOU and _phase in [Phase.OPEN, Phase.ANSWERS] and _replies.is_empty():
		hand.go_up()
		if _now() > _said_yours + SAME_AGAIN:
			_said_yours = _now()
			_say(str(_words()["yours"]), 1.8)
		return
	if not can_raise() and not (str(shown.get("by", "")) == Auction.YOU and not _replies.is_empty()):
		return
	if not _replies.is_empty():
		# Somebody was quicker. It is seen now, and the price is another one than the player had in mind.
		hand.go_up()
		_left = 0.0
		return
	var kr: int = int(shown["next"])
	var reply: Dictionary = _host.submit(BidCommand.new(_lot, kr))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), Hud.reading_time(str(reply["text"])))
		return
	hand.go_up()
	shown = {"by": Auction.YOU, "kr": kr, "next": kr + Auction.step_over(kr)}
	_look_at(Auction.YOU)
	_ways += 1
	_say(AuctionTalk.calls_bid(Auction.YOU, kr, _ways), 2.4)
	_show()
	if bool(reply["past_note"]):
		_breathe()
	_replies.append_array(reply["replies"] as Array)
	_play.mix.set_quiet(false)
	if _replies.is_empty():
		_wait_for_somebody()
	else:
		_phase = Phase.ANSWERS
		_left = _rng.randf_range(ANSWER.x, ANSWER.y)


## Nobody comments on it. He only breathes out through his nose.
func _breathe() -> void:
	await _game.get_tree().create_timer(0.9).timeout
	if is_on() and _play.jocke() != null:
		_sounds.play_at("jocke_breath", _play.mouth_of(AuctionPlay.JOCKE), -2.0)


func let_go() -> void:
	if not can_let_go():
		return
	_out = true
	_sounds.play("paper", -14.0)
	_show()
	if _phase == Phase.OPEN and _replies.is_empty():
		_ask_the_others()
		if _replies.is_empty():
			_count = 0
			_left = 0.4


# ---------------------------------------------------------------------------
# What is seen and heard of it

## Returns how long it takes to read.
func _say(text: String, seconds: float = 0.0) -> float:
	var long: float = seconds if seconds > 0.0 else 1.4 + float(text.length()) * 0.055
	_play.call_out(AuctionPlay.MAJVOR, text, long + 0.4)
	return long


## The slip in the hand, and the card, show what the room has seen.
func _show() -> void:
	var lot: Dictionary = _play.lot(_lot)
	var by: String = str(shown["by"])
	var limit: int = int(lot["limit"])
	var play: String = "now." + (by if by != "" else "nobody")
	var is_open: bool = _phase in [Phase.CALLS, Phase.OPEN, Phase.ANSWERS]
	_play.slip.show_bid(lot, {
		"text": AuctionPlay.say(play, {"kr": PaperTheme.kr(int(shown["kr"] if by != "" else shown["next"]))}),
		"limit": AuctionPlay.say("most_none") if limit == Auction.RUBBED_OUT else AuctionPlay.say("most_line") if limit == 0 else AuctionPlay.say("most", {"kr": PaperTheme.kr(limit)}),
		"past": bool(lot["past"]),
		"hand": AuctionPlay.say("hand_for", {"hand": _words()["hand"], "kr": PaperTheme.kr(int(shown["next"]))}),
		"let_go": str(_words()["let_go"]),
		"can_hand": is_open and not _out and by != Auction.YOU,
		"can_let_go": is_open and not _out and by != Auction.YOU,
		"out": _out,
		"sold": _sold_to(),
	})
	_game._steps._refresh_guide()


## Who has it now that the hammer has fallen, "nobody" too, and "" before that.
func _sold_to() -> String:
	return str((_result["sold"] as Dictionary)["to"]) if _phase == Phase.SOLD else ""


## The card says the same as the slip, from what has been seen. While everybody walks up to the pallet, or away from it, it says that too.
func card() -> Dictionary:
	if not is_on() and not _play.is_moving():
		return {}
	if not is_on() or _lot == "" or shown.is_empty():
		var now: String = "card.wait" if str(_play.its()["lot"]) != "" else "card.last"
		var where_now: String = AuctionPlay.say(now + "_where", {"lot": Auction.lot_ids()[0]})
		return {"task": AuctionPlay.say(now), "where": where_now, "say": where_now}
	var words: Dictionary = {"lot": _lot, "name": Auction.lot_name(_lot), "kr": PaperTheme.kr(int(shown["kr"])), "next": PaperTheme.kr(int(shown["next"]))}
	if _sold_to() != "":
		var gone: Dictionary = {"lot": _lot, "kr": PaperTheme.kr(int((_result["sold"] as Dictionary)["kr"]))}
		var went: String = AuctionPlay.say("card.sold_to." + _sold_to(), gone)
		return {"task": AuctionPlay.say("card.sold_ours" if _sold_to() == Auction.YOU else "card.sold", gone), "where": went, "say": went}
	var key_word: String = "mine" if str(shown["by"]) == Auction.YOU else "out" if _out else "bid"
	var where: String = AuctionPlay.say("card." + key_word, words)
	return {"task": AuctionPlay.say("card.lot", words), "where": where, "say": where}


func _watch_her() -> void:
	var her: Vector3 = _play.mouth_of(AuctionPlay.MAJVOR)
	for who: String in ["jacket", "harbour"]:
		if _play.people[who].has_method("look_at_point"):
			_play.people[who].call("look_at_point", her)
	for one: Node3D in _play._crowd:
		if one.has_method("look_at_point"):
			one.call("look_at_point", her)


## She looks at whoever has bid, and so do some of the others for a moment. With "" she looks round at all of them.
func _look_at(who: String) -> void:
	var her: Node3D = _play.people[AuctionPlay.MAJVOR]
	if not her.has_method("look_at_point"):
		return
	if who in ["", Auction.NOBODY]:
		her.call("look_at_nobody")
		return
	var there: Vector3 = _player.camera().global_position if who == Auction.YOU else _play.mouth_of(who)
	her.call("look_at_point", there)
	var turned: Array[Node3D] = []
	for one: Node3D in _play._crowd:
		if _rng.randf() < 0.35 and one.visible:
			turned.append(one)
	if who == Auction.YOU:
		for rival: String in ["jacket", "harbour"]:
			if _rng.randf() < 0.6:
				turned.append(_play.people[rival])
	for one: Node3D in turned:
		one.call("look_at_point", there)
	await _game.get_tree().create_timer(_rng.randf_range(1.1, 1.8)).timeout
	if is_on() and _play.is_here():
		for one: Node3D in turned:
			if is_instance_valid(one):
				one.call("look_at_point", _play.mouth_of(AuctionPlay.MAJVOR))
