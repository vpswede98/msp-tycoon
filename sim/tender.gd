class_name Tender
extends RefCounted
## A contract that companies bid for with sealed bids: what is required comes first, then the lowest price wins. Nothing of it is left to chance.
##
## A bid is {"bidder", "price": whole kronor a month, "has": [what the company has, such as "iso_27001"], "came_in": its turn, from 1}.
## What the customer asks for is {"needs": [what a bidder must have], "prefers": what they pay more for, or "", "percent": how much more}.

## The winner when no bid is allowed. No bidder can be called this.
const NOBODY := ""


## Take in a bid, and give it its turn. Returns {"ok", "code"}: NO_BIDDER, BAD_PRICE or SECOND_BID when it is refused, and then `bids` is as it was.
static func add(bids: Array, bid: Dictionary) -> Dictionary:
	var code: String = _refusal(bids, bid)
	if code != "":
		return {"ok": false, "code": code}
	var last: int = 0
	for other: Dictionary in bids:
		last = maxi(last, int(other["came_in"]))
	var kept: Dictionary = bid.duplicate(true)
	kept["came_in"] = last + 1
	bids.append(kept)
	return {"ok": true, "code": "OK"}


static func _refusal(bids: Array, bid: Dictionary) -> String:
	var bidder: Variant = bid.get("bidder", null)
	if not bidder is String or (bidder as String).strip_edges() == "":
		return "NO_BIDDER"
	var price: Variant = bid.get("price", null)
	if not price is int or int(price) < 1:
		return "BAD_PRICE"
	if bids.any(func(other: Dictionary) -> bool: return str(other["bidder"]) == str(bidder)):
		return "SECOND_BID"
	return ""


## What everybody may know once it is over: {"winner"}, which is NOBODY when no bid is allowed. `bids` are those that add() took in.
static func result(bids: Array, asked: Dictionary) -> Dictionary:
	var needs: Array = asked.get("needs", []) as Array
	var allowed: Array = bids.filter(func(bid: Dictionary) -> bool:
		return needs.all(func(need: String) -> bool: return _has(bid, need)))
	if allowed.is_empty():
		return {"winner": NOBODY}
	var best: Dictionary = _cheapest(allowed)
	var prefers: String = str(asked.get("prefers", ""))
	var preferred: Array = allowed.filter(func(bid: Dictionary) -> bool: return prefers != "" and _has(bid, prefers))
	if not preferred.is_empty():
		var closest: Dictionary = _cheapest(preferred)
		if int(closest["price"]) - int(best["price"]) <= _share(int(best["price"]), int(asked.get("percent", 0))):
			best = closest
	return {"winner": str(best["bidder"])}


## So many per cent of a price, in whole kronor rounded down. The hundreds are counted by themselves, so that no price is too large for it.
static func _share(price: int, percent: int) -> int:
	@warning_ignore("integer_division")
	return price / 100 * percent + price % 100 * percent / 100


static func _has(bid: Dictionary, what: String) -> bool:
	return (bid.get("has", []) as Array).has(what)


## The lowest price, and of two that are the same the one that came in first. There has to be at least one.
static func _cheapest(bids: Array) -> Dictionary:
	var best: Dictionary = bids[0]
	for bid: Dictionary in bids:
		var more: int = int(bid["price"]) - int(best["price"])
		if more < 0 or (more == 0 and int(bid["came_in"]) < int(best["came_in"])):
			best = bid
	return best
