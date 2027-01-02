extends "res://tests/case.gd"
## Who wins a tender with sealed bids: what is required first, then the lowest price, and what the customer prefers. See sim/tender.gd.

const ISO := "iso_27001"
const WORKSHOPS := "workshops"
const PREFERS := {"prefers": "workshops", "percent": 10}


## The two examples in docs/CHAPTER_3_PLAN.md, part 4.2.
func test_the_small_firm_wins_the_machine_shop() -> void:
	var bids: Array = _taken([_bid("large", 8500, [ISO]), _bid("middle", 6750), _bid("small", 5100)])
	_wins(bids, {"needs": []}, "small", "the machine shop")


func test_the_large_firm_wins_the_haulier() -> void:
	var bids: Array = _taken([_bid("small", 130000, [ISO]), _bid("middle", 94000, [ISO]), _bid("large", 76000, [ISO])])
	_wins(bids, {"needs": [ISO]}, "large", "the haulier")


func test_what_is_required_comes_before_the_price() -> void:
	var bids: Array = _taken([_bid("cheap", 1), _bid("half", 2, [ISO]), _bid("dear", 90000, [ISO, "night_watch"])])
	_wins(bids, {"needs": [ISO]}, "half", "one thing required")
	_wins(bids, {"needs": [ISO, "night_watch"]}, "dear", "two things required")
	_wins(bids, {}, "cheap", "nothing required")


func test_experience_may_cost_ten_per_cent_more() -> void:
	_wins(_taken([_bid("low", 1000), _bid("knows", 1100, [WORKSHOPS])]), PREFERS, "knows", "exactly ten per cent more")
	_wins(_taken([_bid("low", 1000), _bid("knows", 1101, [WORKSHOPS])]), PREFERS, "low", "more than ten per cent more")
	_wins(_taken([_bid("low", 5105), _bid("knows", 5615, [WORKSHOPS])]), PREFERS, "knows", "just under ten per cent more")
	_wins(_taken([_bid("low", 5105), _bid("knows", 5616, [WORKSHOPS])]), PREFERS, "low", "just over ten per cent more")
	_wins(_taken([_bid("low", 1000), _bid("knows", 1100, [WORKSHOPS])]), {}, "low", "nothing preferred")


## Whole numbers go round to below zero when they get too large, and then the dearest bid would look like the cheapest.
func test_a_price_beyond_reason_does_not_win() -> void:
	for price: int in [92233720368547759, 9223372036854775807]:
		_wins(_taken([_bid("low", 1000), _bid("knows", price, [WORKSHOPS])]), PREFERS, "low", "a bid of %d" % price)
	var large: int = 9000000000000000000
	_wins(_taken([_bid("low", large), _bid("knows", large + 1, [WORKSHOPS])]), PREFERS, "knows", "two such bids, one krona apart")
	_wins(_taken([_bid("low", large), _bid("knows", large + 1, [WORKSHOPS])]), {"prefers": WORKSHOPS}, "low", "and nothing more accepted")


func test_the_cheapest_with_experience_is_compared() -> void:
	var bids: Array = _taken([_bid("knows_dear", 1090, [WORKSHOPS]), _bid("low", 1000), _bid("knows", 1050, [WORKSHOPS])])
	_wins(bids, PREFERS, "knows", "two with experience")


func test_experience_does_not_make_up_for_what_is_required() -> void:
	var asked: Dictionary = PREFERS.merged({"needs": [ISO]})
	_wins(_taken([_bid("knows", 1000, [WORKSHOPS]), _bid("low", 1000, [ISO])]), asked, "low", "experience without the certificate")
	# The cheapest bid is not allowed, so it is not what the others are compared with.
	_wins(_taken([_bid("cheap", 10), _bid("low", 1000, [ISO]), _bid("knows", 1100, [ISO, WORKSHOPS])]), asked, "knows", "a cheap bid that is not allowed")


func test_the_first_of_two_same_prices_wins() -> void:
	_wins(_taken([_bid("later_in_abc", 1000), _bid("abc", 1000), _bid("dear", 2000)]), {}, "later_in_abc", "the same price")
	var knowing: Array = _taken([_bid("low", 1000), _bid("second", 1050, [WORKSHOPS]), _bid("abc", 1050, [WORKSHOPS])])
	_wins(knowing, PREFERS, "second", "the same price with experience")


## The turn is given when a bid is taken in. Nobody brings their own.
func test_a_bid_cannot_choose_its_turn() -> void:
	var bids: Array = _taken([_bid("first", 1000), _bid("sly", 1000).merged({"came_in": -5})])
	_wins(bids, {}, "first", "a turn in the bid")


func test_nobody_wins_without_an_allowed_bid() -> void:
	_wins([], {}, Tender.NOBODY, "no bids")
	_wins(_taken([_bid("a", 1000), _bid("b", 900, [WORKSHOPS])]), PREFERS.merged({"needs": [ISO]}), Tender.NOBODY, "no bid that is allowed")


func test_a_wrong_bid_is_refused() -> void:
	var bids: Array = _taken([_bid("a", 1000)])
	var before: Array = bids.duplicate(true)
	for price: Variant in [0, -1, 999.5, "900", null]:
		_refused(bids, {"bidder": "b", "price": price}, "BAD_PRICE")
	_refused(bids, {"bidder": "b"}, "BAD_PRICE")
	for bidder: Variant in ["", "  ", null, 7]:
		_refused(bids, {"bidder": bidder, "price": 900}, "NO_BIDDER")
	_refused(bids, {"price": 900}, "NO_BIDDER")
	_refused(bids, _bid("a", 900), "SECOND_BID")
	equal(bids, before, "a refused bid changes nothing")
	equal(Tender.add(bids, _bid("b", 1)), {"ok": true, "code": "OK"}, "one krona is a price")


func _bid(bidder: String, price: int, has: Array = []) -> Dictionary:
	return {"bidder": bidder, "price": price, "has": has}


## The bids as they are kept, when they come in in this order.
func _taken(list: Array) -> Array:
	var bids: Array = []
	for bid: Dictionary in list:
		equal(Tender.add(bids, bid), {"ok": true, "code": "OK"}, "the bid from %s" % bid["bidder"])
	return bids


## The result is the winner and nothing else, whichever way round the list lies.
func _wins(bids: Array, asked: Dictionary, winner: String, label: String) -> void:
	equal(Tender.result(bids, asked), {"winner": winner}, label)
	var turned: Array = bids.duplicate()
	turned.reverse()
	equal(Tender.result(turned, asked), {"winner": winner}, label + ", the list turned round")


func _refused(bids: Array, bid: Dictionary, code: String) -> void:
	equal(Tender.add(bids, bid), {"ok": false, "code": code}, "the bid %s" % str(bid))
