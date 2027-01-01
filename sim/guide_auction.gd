class_name GuideAuction
extends RefCounted
## What Jocke wants next about the auction in Gävle: the catalogue on the evening he comes with it, the way there, and what there is to do in the hall
## and the yard. Like the other guides it reads the state, names one step and changes nothing. step() is "" when nothing of it is going on where the
## player is. The words are with those of GuideSites, in data/site_steps.json.

const STEPS: PackedStringArray = ["auction_told", "auction_go", "auction_look", "auction_limits", "auction_ready", "auction_sell", "auction_pay", "auction_yard", "auction_carry", "auction_home", "auction_after"]
const IDLE: PackedStringArray = ["auction_after"]
## What can as well be done after the catalogue has been read.
const CAN_WAIT: PackedStringArray = ["waits_elsewhere", "errands_read", "errands_pick", "errands_left", "errand_clinic", "errand_mill", "errand_tomas", "errand_ingegerd", "errand_done_here", "errand_done_last",
		"papers", "paper_school", "paper_mill", "paper_tomas", "papers_left", "paper_missed", "zeb_asks"]


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func of(state: Dictionary) -> Dictionary:
	return (state.get("firm", {}) as Dictionary).get("auction", {}) as Dictionary


static func _is_today(state: Dictionary) -> bool:
	return int(of(state).get("day", -1)) == int(state["firm"]["day"])


## On the morning of the auction, and there, nothing else is spoken of. Whatever has happened at home is there in the evening too.
static func is_first(state: Dictionary) -> bool:
	return not step(state) in ["", "auction_told", "auction_after"]


static func step(state: Dictionary) -> String:
	var its: Dictionary = of(state)
	if its.is_empty():
		return ""
	var at: String = str(state["place"]["at"])
	match str(its["state"]):
		Auction.TOLD:
			return "auction_told" if at == NetworkSim.GARAGE else ""
		Auction.GOING:
			return "auction_go" if _is_today(state) and at in [NetworkSim.GARAGE, OutWork.OFFICE] else ""
		Auction.LOOKING:
			return "auction_look" if not _not_looked_at(its).is_empty() else "auction_limits" if not _unwritten(its).is_empty() else "auction_ready"
		Auction.SELLING:
			return "auction_sell"
		Auction.PAYING:
			return "auction_pay"
		Auction.YARD:
			return "auction_yard" if not (its["offer"] as Dictionary).is_empty() else "auction_home" if (its["to_carry"] as Array).is_empty() else "auction_carry"
		Auction.OVER:
			return "auction_after" if _is_today(state) and at in [NetworkSim.GARAGE, OutWork.OFFICE] else ""
	return ""


## Before what can wait, and not before somebody who is in trouble, on the phone or in the door. When they are home again it is only what is said
## while nothing else is waiting.
static func goes_before(state: Dictionary, other: String) -> bool:
	match step(state):
		"auction_told":
			return Guide.is_idle(other) or CAN_WAIT.has(other)
		"auction_after":
			return other in ["quiet_garage", "quiet_office"]
	return false


## The lots nobody has looked at. A price or a line for one says that the player is done with it.
static func _not_looked_at(its: Dictionary) -> Array:
	return _ids(its, func(one: Dictionary) -> bool: return (one["found"] as Array).is_empty() and int(one["limit"]) == Auction.RUBBED_OUT)


static func _unwritten(its: Dictionary) -> Array:
	return _ids(its, func(one: Dictionary) -> bool: return int(one["limit"]) == Auction.RUBBED_OUT)


static func _ids(its: Dictionary, which: Callable) -> Array:
	return (its["lots"] as Array).filter(which).map(func(one: Dictionary) -> String: return str(one["id"]))


## "a, b and c".
static func _together(parts: Array) -> String:
	return "" if parts.is_empty() else str(parts[0]) if parts.size() == 1 else ", ".join(PackedStringArray(parts.slice(0, -1))) + " and " + str(parts[-1])


static func _lots(ids: Array) -> String:
	return ("lot " if ids.size() == 1 else "lots ") + _together(ids)


## The numbers and names in the texts, all from what is so now.
static func values(state: Dictionary) -> Dictionary:
	var its: Dictionary = of(state)
	var up: String = str(its["lot"])
	var offer: Dictionary = its["offer"]
	var carry: Array = (its["to_carry"] as Array).map(func(id: String) -> String: return Auction.lot_name(id))
	var brought: Array = its["owns"]
	var home: Dictionary = Auction.words()["home"]
	return {"auction_date": str(its["date"]), "auction_drive": int(Auction.value("drive")), "auction_left": _lots(_not_looked_at(its)), "auction_unwritten": _lots(_unwritten(its)),
			"auction_lot": up, "auction_lot_name": Auction.lot_name(up) if up != "" else "", "auction_next": SchoolWork.kr(int((its["bid"] as Dictionary).get("next", 0))),
			"auction_sum": SchoolWork.kr(int(its["bill"]["sum"])), "auction_offer": str(offer.get("lot", "")), "auction_offer_name": Auction.lot_name(str(offer["lot"])) if not offer.is_empty() else "",
			"auction_offer_kr": SchoolWork.kr(int(offer.get("kr", 0))), "auction_carry": _together(carry),
			"auction_brought": str(home["nothing" if brought.is_empty() else "coffee" if brought.has(Auction.COFFEE) else "things"])
					+ (str(home["at_office"]) if str(state["place"]["at"]) == OutWork.OFFICE else "")}


static func targets(state: Dictionary, step_id: String) -> Dictionary:
	var its: Dictionary = of(state)
	match step_id:
		"auction_told", "auction_limits":
			return {"kind": "thing", "thing": "catalogue"}
		"auction_go":
			return {"kind": "map", "place": Auction.SITE}
		"auction_look":
			return {"kind": "thing", "thing": "lot_" + str(_not_looked_at(its)[0])}
		"auction_ready", "auction_sell":
			return {"kind": "person", "who": "auctioneer"}
		"auction_pay":
			return {"kind": "thing", "thing": "auction_table"}
		"auction_yard":
			return {"kind": "person", "who": Auction.JACKET}
		"auction_carry":
			return {"kind": "thing", "thing": "lot_" + str(its["to_carry"][0])}
		"auction_home":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"auction_after":
			return {"kind": "thing", "thing": "calendar"}
	return {"kind": "none"}
