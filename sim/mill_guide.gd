class_name MillGuide
extends RefCounted
## What Jocke wants next about the sawmill. GuideSites hands over here. As everywhere a step is told by what is so
## now: there are several ways to get the order list over the yard, and each of them leads on from where the
## player has got to. The words are in data/site_steps.json.

const STEPS: PackedStringArray = ["rolf_door", "rolf_first", "rolf_ask", "go_mill", "go_mill_out", "mill_first", "look_saw", "look_cable", "mill_choose", "mill_answer", "go_mill_answer", "mill_cut", "mill_box", "mill_join",
		"mill_join_lost", "mill_loose", "mill_fault", "mill_fibre_box", "mill_fibre_walls", "mill_fibre_power", "mill_fibre_run", "mill_fibre_join", "mill_fibre_up", "mill_drum", "mill_same_again", "mill_order", "home_mill_order", "wait_mill_parts", "home_mill_parts", "go_mill_parts", "go_mill_again",
		"mill_no_internet", "see_list", "count_mill", "show_mill", "home_mill", "mill_invoice", "wait_mill_paid", "mill_broken", "mill_shut", "mill_tell", "go_mill_broken", "quiet_mill",
		"phone_rolf", "go_mill_storm", "storm_first", "storm_look", "storm_mend", "storm_mend_glass", "storm_pull", "storm_swap", "storm_left", "storm_show", "home_storm", "storm_invoice", "mill_pull_old"]
const IDLE: PackedStringArray = ["wait_mill_parts", "wait_mill_paid", "quiet_mill"]
## What the player told Rolf they would do, and what has to be bought for it.
const BUYS: Dictionary = {"fibre": "fibre_set", "copper": "drum"}
## What the saw house asks Rolf's computer for the list on. It is in data/sites.json too, and test_mill_shut.gd holds the two together.
const ORDERS_PORT := 5150
## In what the firm has seen: the player let the saw house in again after a day without orders. Rolf has something to say about that, asked or not.
const LET_IN := "mill_let_in"


static func owns(step_id: String) -> bool:
	return STEPS.has(step_id)


static func _mill(state: Dictionary) -> Dictionary:
	return state["firm"]["mill"]


## The orders for the sawmill that were bought, in this state: "ordered", "arrived" or "placed". What was up when it struck is
## not among them any more. What lay there in its box is.
static func bought(state: Dictionary, order_state: String) -> Array:
	return GuideSites._orders(state, MillWork.MILL, order_state).filter(func(order: Dictionary) -> bool:
		return str(order["item"]) != str(MillWork.value("brings")) and not (_mill(state)["stood"] as Array).has(int(order["id"])))


## Those of them that were bought since the storm.
static func bought_since(state: Dictionary, order_state: String) -> Array:
	return bought(state, order_state).filter(func(order: Dictionary) -> bool: return int(order["id"]) >= int(_mill(state)["storm_from"]))


## What Rolf was told last that has to be bought and has not been, as an item id, or "".
static func to_buy(state: Dictionary) -> String:
	if is_storm(state):
		return _to_buy_after_the_storm(state)
	var item: String = str(BUYS.get(plan(state), ""))
	var has: bool = item == "" or ["ordered", "arrived"].any(func(order_state: String) -> bool: return bought(state, order_state).any(func(order: Dictionary) -> bool: return str(order["item"]) == item))
	return "" if has or not knows_fault(state) or _is_on_glass(state) else item


## The way over the yard that is being worked on: what Rolf was told last, or what the player has bought or put up since then on their
## own. "" for somebody who has not told him anything.
static func plan(state: Dictionary) -> String:
	var way: String = MillTalk.agreed(state)
	var mill: Dictionary = _mill(state)
	if way == "":
		return ""
	if int(mill["plan_from"]) < 0:
		# A game from before that was written down. What hangs there is what they were doing.
		return "half" if _present(state, MillWork.POST) != "" else way
	var newest: int = int(mill["plan_from"]) - 1
	for order: Dictionary in bought(state, "ordered") + bought(state, "arrived"):
		if int(order["id"]) > newest:
			newest = int(order["id"])
			way = _way_of(str(order["item"]))
	if newest < int(mill["plan_from"]) and not bool(mill["plan_box"]) and _present(state, MillWork.POST) != "":
		return "half"
	return way


## The fibre is being put up, and Rolf has not been told another way since it was begun.
static func _is_on_glass(state: Dictionary) -> bool:
	return MillGlass.is_open(state) and (MillTalk.agreed(state) in ["", "fibre"] or not bool(_mill(state)["plan_box"]))


## There is a box in the post, or the fibre has been begun.
static func is_up(state: Dictionary) -> bool:
	return _present(state, MillWork.POST) != "" or MillGlass.is_open(state)


## There is something to buy for the sawmill, so the price list opens with it ticked.
static func is_shopping(state: Dictionary) -> bool:
	if is_storm(state):
		return to_buy(state) != ""
	return str(_mill(state)["state"]) == MillJob.SEEN and not bool(_mill(state)["mended"]) and knows_fault(state)


static func _way_of(item: String) -> String:
	var way: Variant = BUYS.find_key(item)
	return "half" if way == null else str(way)


## The parts for that way, in this state.
static func _for_plan(state: Dictionary, order_state: String) -> Array:
	return bought(state, order_state).filter(func(order: Dictionary) -> bool: return _way_of(str(order["item"])) == plan(state))


## What comes next on the way that was agreed, once it has been looked into.
static func _planned(state: Dictionary) -> String:
	if plan(state) == "half":
		if _present(state, MillWork.POST) != "":
			if str(_mill(state)["yard"]["copper"]) != MillJob.CUT:
				return "mill_cut"
			return _fault_step(state, "mill_join_lost") if _is_joined(state, _present(state, MillWork.POST)) else "mill_join"
		return "home_mill_parts" if _for_plan(state, "arrived").is_empty() and not _for_plan(state, "ordered").is_empty() else "mill_box"
	if not _for_plan(state, "arrived").is_empty():
		return "mill_fibre_box" if plan(state) == "fibre" else "mill_drum"
	return "home_mill_parts" if not _for_plan(state, "ordered").is_empty() else "home_mill_order"


static func _to_buy_after_the_storm(state: Dictionary) -> String:
	var said: String = said_after(state)
	if said == "" or (said == "new" and not (_mill(state)["swaps"] as Dictionary).is_empty()):
		return ""
	var item: String = "fibre_set" if said == "fibre" else new_for(state)
	if not bought(state, "arrived").filter(func(order: Dictionary) -> bool: return str(order["item"]) == item).is_empty():
		return ""
	var has: bool = (state["firm"]["orders"] as Array).any(func(order: Dictionary) -> bool:
		return str(order["item"]) == item and str(order.get("site", "")) == MillWork.MILL and int(order["id"]) >= int(_mill(state)["storm_from"]))
	return "" if has else item


# ---------------------------------------------------------------------------
# After the storm

## What Rolf was told last about how it is put right: "new", "fibre" or "".
static func said_after(state: Dictionary) -> String:
	var said: Array = (_mill(state)["asked"] as Array).filter(func(line: String) -> bool: return line == "storm_fibre" or line.begins_with("storm_new"))
	return "" if said.is_empty() else "fibre" if said[-1] == "storm_fibre" else "new"


## Rolf waits for somebody to put right what it broke.
static func is_storm(state: Dictionary) -> bool:
	return bool(_mill(state)["hit"]) and str(_mill(state)["storm"]) in [MillJob.RANG, MillJob.CALLED, MillJob.SEEN]


## The list gets through, and there is something on it for tomorrow: somebody may start the saw once more. Only once, ever.
static func saw_may_run(state: Dictionary) -> bool:
	var mill: Dictionary = _mill(state)
	return str(mill["state"]) in [MillJob.MENDED, MillJob.PAID] and bool(mill["mended"]) and not is_storm(state) and not (mill["looked"] as Array).has(MillWork.LAST_LOG)


## The first thing that stands there broken, or "". What the player has found comes first.
static func dead_now(state: Dictionary) -> String:
	var still: Array = (_mill(state)["dead"] as Array).filter(func(id: String) -> bool: return bool((state["devices"].get(id, {}) as Dictionary).get("dead", false)))
	for id: String in still:
		if (_mill(state)["looked"] as Array).has(id):
			return id
	return "" if still.is_empty() else str(still[0])


## The player has found something that broke, by looking at it or with a ping that stopped at it, or has done something with it.
static func has_found(state: Dictionary) -> bool:
	return dead_now(state) == "" or (_mill(state)["looked"] as Array).has(dead_now(state))


# ---------------------------------------------------------------------------
# What is in the way

## The step for what is in the way now. A loose plug is named at once, and what has been found out is never asked for again.
## `ask` is the step that asks the player to find out.
static func _fault_step(state: Dictionary, ask: String) -> String:
	var fault: Dictionary = _mill(state)["fault"]
	if fault.is_empty():
		return ask
	if str(fault["loose"]).begins_with("shed"):
		if _present(state, MillWork.POST) != "":
			return "mill_join"
		if GuideSites._orders(state, MillWork.MILL, "arrived").any(func(order: Dictionary) -> bool: return str(order["item"]) != "drum" and str(order["item"]) != "fibre_set"):
			return "mill_box"
	if str(fault["loose"]) != "":
		return "mill_loose"
	return "mill_fault" if bool(fault["known"]) else ask


## The black cable is cut, and nothing joins the halves or goes round them.
static func _lacks_a_box(state: Dictionary) -> bool:
	return str(_mill(state)["yard"]["copper"]) == MillJob.CUT and _present(state, MillWork.POST) == "" and not is_joined_by_fibre(state)


## The fibre is up. What is left is to plug it in, or it is something else.
static func _fibre_step(state: Dictionary, ask: String) -> String:
	if MillGlass.step(state) != "":
		return MillGlass.step(state)
	var fault: Dictionary = _mill(state)["fault"]
	var is_plugged_in: bool = ["m_fo/fibre", "m_fo/lan", "m_fs/lan"].all(func(port: String) -> bool:
		return str(state["devices"][port.get_slice("/", 0)]["ports"][port.get_slice("/", 1)]["peer"]) != "")
	return "mill_fibre_join" if fault.is_empty() or (str(fault["need"]) == MillWork.ORDERS and (str(fault["loose"]) != "" or not is_plugged_in)) else _fault_step(state, ask)


## What is bought in place of what broke, also when that has been thrown away already.
static func new_for(state: Dictionary) -> String:
	var broke: Array = [dead_now(state)] if dead_now(state) != "" else _mill(state)["dead"]
	return "r5" if not broke.is_empty() and (MillStorm.TAKES_PLACE_OF["r5"] as PackedStringArray).has(str(broke[0])) else "s8"


static func has_fibre(state: Dictionary) -> bool:
	return ["ordered", "arrived", "placed"].any(func(order_state: String) -> bool:
		return GuideSites._orders(state, MillWork.MILL, order_state).any(func(order: Dictionary) -> bool: return str(order["item"]) == "fibre_set"))


static func has_fibre_since(state: Dictionary) -> bool:
	return bought_since(state, "placed").any(func(order: Dictionary) -> bool: return str(order["item"]) == "fibre_set")


static func is_joined_by_fibre(state: Dictionary) -> bool:
	return str((state["devices"]["m_fo"]["ports"]["fibre"] as Dictionary)["peer"]) != ""


## The list went over the yard through glass when it struck.
static func is_glass(state: Dictionary) -> bool:
	return is_joined_by_fibre(state) and not (_mill(state)["dead"] as Array).any(func(id: String) -> bool: return MillWork.POST.has(id))


static func _storm_at_mill(state: Dictionary) -> String:
	if str(_mill(state)["storm"]) != MillJob.SEEN:
		return "storm_first"
	if bool(_mill(state)["mended"]):
		if is_joined_by_fibre(state) and bool(_mill(state)["exposed"]) and dead_now(state) == "":
			return "mill_pull_old"
		return "see_list" if not (_mill(state)["looked"] as Array).has(MillWork.SEEN_STAY) else "mill_fibre_up" if MillGlass.is_low(state) else "storm_show"
	var here: Array = bought(state, "arrived").map(func(order: Dictionary) -> String: return str(order["item"]))
	if bought_since(state, "arrived").is_empty() and bought_since(state, "ordered").is_empty() and not has_fibre_since(state) and not has_found(state):
		return "storm_look"
	if said_after(state) == "new" and not is_glass(state) and not (_mill(state)["swaps"] as Dictionary).is_empty():
		return "storm_swap"
	if here.has("fibre_set"):
		return "mill_fibre_box"
	if has_fibre(state) and bought(state, "placed").any(func(order: Dictionary) -> bool: return str(order["item"]) == "fibre_set"):
		return _fibre_step(state, "storm_left" if OutWork.is_ok(_mill(state), MillWork.INTERNET) else "mill_no_internet")
	if not bought(state, "ordered").is_empty():
		return "home_mill_parts"
	if to_buy(state) != "":
		return "home_mill_order"
	if is_glass(state) and bool(_mill(state)["exposed"]):
		return "storm_pull" if dead_now(state) != "" else "mill_pull_old"
	if not (_mill(state)["swaps"] as Dictionary).is_empty():
		return "storm_swap"
	if dead_now(state) == "":
		return _fault_step(state, "storm_left" if OutWork.is_ok(_mill(state), MillWork.INTERNET) else "mill_no_internet")
	return "storm_mend_glass" if is_glass(state) else "storm_mend"


static func _storm_from_garage(state: Dictionary) -> String:
	if str(_mill(state)["storm"]) == MillJob.RANG:
		return "phone_rolf"
	if not bool(_mill(state)["mended"]):
		if not bought(state, "ordered").is_empty():
			return "wait_mill_parts"
		if not bought_since(state, "arrived").is_empty():
			return "go_mill_parts"
		if to_buy(state) != "":
			return "mill_order"
	return "go_mill_storm" if str(_mill(state)["storm"]) == MillJob.CALLED else "go_mill_again"


## Rolf has asked something back about what he was offered, and has not said yes to it. Whoever has bought or put up something since
## then has gone ahead without him, and is not sent back.
static func is_unanswered(state: Dictionary) -> bool:
	if MillTalk.question(state) == "":
		return false
	var mill: Dictionary = _mill(state)
	var has_bought: bool = ["ordered", "arrived", "placed"].any(func(at: String) -> bool:
		return bought(state, at).any(func(order: Dictionary) -> bool: return int(order["id"]) >= int(mill["plan_from"])))
	return not has_bought and (bool(mill["plan_box"]) or not is_up(state))


## True when the player has begun to build something at the post or with fibre.
static func is_begun(state: Dictionary) -> bool:
	return str(_mill(state)["yard"]["copper"]) == MillJob.CUT or _present(state, MillWork.POST) != "" or MillGlass.is_open(state)


static func _present(state: Dictionary, ids: PackedStringArray) -> String:
	for id: String in ids:
		if bool((state["devices"].get(id, {}) as Dictionary).get("present", false)):
			return id
	return ""


## True when something that worked when Rolf was shown it does not work any more.
static func is_broken(state: Dictionary) -> bool:
	return str(_mill(state)["state"]) in [MillJob.MENDED, MillJob.PAID] and not is_storm(state) and not bool(_mill(state)["mended"])


# ---------------------------------------------------------------------------

## What there is to do for him from the garage, or "".
static func in_garage(state: Dictionary) -> String:
	var mill: Dictionary = _mill(state)
	if is_storm(state) or str(mill["storm"]) == MillJob.RANG:
		return _storm_from_garage(state)
	match str(mill["state"]):
		MillJob.DOOR:
			return "rolf_door" if int(mill["day"]) == int(state["firm"]["day"]) else ""
		MillJob.ASKED:
			return "go_mill"
		MillJob.SEEN:
			if not bool(mill["mended"]) and is_unanswered(state):
				return "go_mill_answer"
			if plan(state) != "" and not bool(mill["mended"]) and not _is_on_glass(state):
				if not _for_plan(state, "arrived").is_empty():
					return "go_mill_parts"
				return "mill_order" if to_buy(state) != "" else "wait_mill_parts" if not _for_plan(state, "ordered").is_empty() else "go_mill_again"
			if not bought(state, "ordered").is_empty():
				return "wait_mill_parts"
			if not bought(state, "arrived").is_empty():
				return "go_mill_parts"
			return "mill_order" if to_buy(state) != "" and not bool(mill["mended"]) else "go_mill_again"
	if is_broken(state):
		return "wait_mill_parts" if not bought(state, "ordered").is_empty() else "go_mill_broken"
	if str(mill["state"]) == MillJob.MENDED:
		return "mill_invoice" if (mill["invoices"] as Array).is_empty() else "wait_mill_paid"
	if str(mill["storm"]) == MillJob.MENDED:
		return "wait_mill_paid" if (mill["due"] as Array).is_empty() else "storm_invoice"
	return ""


static func at_office(state: Dictionary) -> String:
	if not MillTalk.is_there(state):
		return ""
	return "rolf_ask" if SiteTalk.has_heard(state, "rolf/door/first") else "rolf_first"


static func at_mill(state: Dictionary) -> String:
	var mill: Dictionary = _mill(state)
	if str(mill["state"]) == MillJob.ASKED:
		return "mill_first"
	if is_storm(state):
		return _storm_at_mill(state)
	if is_broken(state):
		return _broken(state)
	if is_to_be_told(state):
		return "mill_tell"
	var is_left_in: bool = is_joined_by_fibre(state) and bool(mill["exposed"])
	if bool(mill["hit"]) and int(mill["sent_on"]) == int(state["firm"]["day"]):
		return "mill_pull_old" if is_left_in else "home_storm"
	if str(mill["state"]) != MillJob.SEEN:
		if is_left_in:
			return "mill_pull_old"
		return "home_mill" if int(mill["day"]) == int(state["firm"]["day"]) and str(mill["state"]) == MillJob.MENDED else "quiet_mill"
	if bool(mill["mended"]):
		# Before anybody tells Rolf that it is done.
		if is_left_in:
			return "mill_pull_old"
		if is_asked_to_test(state) and not MillTalk.has_count(state):
			return "count_mill"
		return "see_list" if not (mill["looked"] as Array).has(MillWork.SEEN_STAY) else "mill_fibre_up" if MillGlass.is_low(state) else "show_mill"
	if not OutWork.is_ok(mill, MillWork.INTERNET):
		return _fault_step(state, "mill_no_internet")
	if is_unanswered(state):
		return "mill_answer"
	return _building(state) if is_begun(state) or (bool(mill["yard"]["new"]) and marks_read(state).size() > 1) else _looking(state)


## It worked, and does not now. Often a plug. What was taken away has to be bought again, and then it is put up as the first time.
static func _broken(state: Dictionary) -> String:
	if not (_mill(state)["swaps"] as Dictionary).is_empty():
		return "storm_swap"
	if str(_mill(state)["yard"]["copper"]) == MillJob.CUT and _present(state, MillWork.POST) == "" and not MillGlass.is_open(state) and OutWork.is_ok(_mill(state), MillWork.INTERNET):
		if not bought(state, "arrived").is_empty():
			return _box(state)
		if not bought(state, "ordered").is_empty():
			return "home_mill_parts"
	return MillGlass.step(state) if MillGlass.step(state) != "" else _fault_step(state, _what_is_off(state))


## The firewall that came with the update keeps the saw house out of Rolf's computer. A ping gets there all the same, so it says nothing.
static func is_shut_out(state: Dictionary) -> bool:
	return _mill(state).has("needs") and not OutWork.is_ok(_mill(state), MillWork.ORDERS) \
			and GuideCareC2._shuts_out(state, MillWork.OFFICE_PC, MillWork.SAW_PC, ORDERS_PORT)


## The saw house was without orders because of the update, gets them again, and Rolf has not said anything about it yet.
static func is_to_be_told(state: Dictionary) -> bool:
	var seen: Dictionary = state["firm"]["seen"]
	return (seen.has(LET_IN) or seen.has("care_rolf_rest_stopped")) and not seen.has("care_rolf_rest_after") \
			and _mill(state).has("needs") and OutWork.is_ok(_mill(state), MillWork.ORDERS)


## Once the list gets through, what is left is the internet in the office, and a ping between the houses says nothing about that.
static func _what_is_off(state: Dictionary) -> String:
	if is_shut_out(state):
		return "mill_shut"
	return "mill_no_internet" if OutWork.is_ok(_mill(state), MillWork.ORDERS) and not OutWork.is_ok(_mill(state), MillWork.INTERNET) else "mill_broken"


static func _looking(state: Dictionary) -> String:
	var mill: Dictionary = _mill(state)
	if plan(state) != "" and has_seen_it_go(state) and ends_read(state).size() > 1:
		return _planned(state)
	# What a switch half way is good for is not said before the cable has been read. Fibre and a new cable speak for themselves.
	if not bought(state, "arrived").is_empty() and (_box(state) != "mill_box" or marks_read(state).size() > 1):
		return _box(state)
	if not has_seen_it_go(state):
		return "look_saw"
	if ends_read(state).size() < 2:
		return "look_cable"
	# Nobody is sent home to wait for a parcel before they have looked at what is there.
	if not bought(state, "ordered").is_empty():
		return "home_mill_parts"
	return "home_mill_order" if to_buy(state) != "" else "mill_choose"


static func _building(state: Dictionary) -> String:
	var is_cut: bool = str(_mill(state)["yard"]["copper"]) == MillJob.CUT
	if _is_on_glass(state):
		return _fibre_step(state, "mill_join_lost")
	if plan(state) != "":
		if is_cut or (has_seen_it_go(state) and ends_read(state).size() > 1):
			return _planned(state)
		return "look_saw" if not has_seen_it_go(state) else "look_cable"
	if bought(state, "arrived").any(func(order: Dictionary) -> bool: return str(order["item"]) == "fibre_set"):
		return "mill_fibre_box"
	var box: String = _present(state, MillWork.POST)
	if box != "":
		if not is_cut:
			# It may hang there before anybody has seen what is wrong. Cutting helps then too, but nobody says so yet.
			if not has_seen_it_go(state):
				return "look_saw"
			if ends_read(state).size() < 2:
				return "look_cable"
			if not bought(state, "ordered").filter(func(order: Dictionary) -> bool: return str(order["item"]) in BUYS.values()).is_empty():
				return "home_mill_parts"
			return "home_mill_order" if to_buy(state) != "" else "mill_cut"
		return _fault_step(state, "mill_join_lost") if _is_joined(state, box) else "mill_join"
	if is_cut:
		# What is bought to go all the way over does not need the halves.
		var to_go_over: Callable = func(order: Dictionary) -> bool: return str(order["item"]) in BUYS.values()
		if bought(state, "arrived").any(to_go_over):
			return "mill_drum"
		return "home_mill_parts" if bought(state, "ordered").any(to_go_over) else "mill_box"
	if not bought(state, "arrived").is_empty():
		return _box(state)
	if not bought(state, "ordered").is_empty():
		return "home_mill_parts"
	return "home_mill_order" if to_buy(state) != "" else "mill_same_again"


static func _box(state: Dictionary) -> String:
	var items: Array = bought(state, "arrived").map(func(order: Dictionary) -> String: return str(order["item"]))
	return "mill_fibre_box" if items.has("fibre_set") else "mill_drum" if items.has("drum") else "mill_box"


## Both halves are plugged in at the box in the post.
static func _is_joined(state: Dictionary, box: String) -> bool:
	var spots: Dictionary = {}
	for port: String in state["devices"][box]["ports"]:
		var peer: String = str(state["devices"][box]["ports"][port]["peer"])
		if peer != "":
			spots["saw" if peer.begins_with(MillWork.SAW_PC) or peer.begins_with("m_fs") else "office"] = true
	return spots.size() > 1


## Rolf has asked whether it can be tested in some way.
static func is_asked_to_test(state: Dictionary) -> bool:
	return SiteTalk.has_heard(state, "rolf/mill/can_you_test")


## The numbers on the cable that the player has read.
static func marks_read(state: Dictionary) -> Array:
	return (_mill(state)["looked"] as Array).filter(func(what: String) -> bool: return what.begins_with("mark_"))


static func ends_read(state: Dictionary) -> Array:
	return marks_read(state).filter(func(mark: String) -> bool: return MillWork.ENDS.has(mark))


## The player has seen the list go away, or a ping not get over, or has looked and gone on to read the whole cable.
static func has_seen_it_go(state: Dictionary) -> bool:
	var looked: Array = _mill(state)["looked"]
	return looked.has(MillWork.SEEN_GO) or looked.has(MillWork.PINGED) or (looked.has(MillWork.SAW_PC) and ends_read(state).size() > 1)


## The player has found out how long the cable is: two of the numbers are read, or the work has begun. Before that there is nothing to
## offer Rolf, because what can be offered gives away what is wrong.
static func knows_fault(state: Dictionary) -> bool:
	return marks_read(state).size() > 1 or is_begun(state)


# ---------------------------------------------------------------------------

## What his lines about it need.
static func values(state: Dictionary, step_id: String) -> Dictionary:
	var out: Dictionary = {}
	var boxes: Array = bought(state, "ordered" if step_id in ["wait_mill_parts", "home_mill_parts"] else "arrived").map(func(order: Dictionary) -> String: return str(order["item"]))
	if step_id == "mill_box":
		boxes = boxes.filter(func(item: String) -> bool: return not item in BUYS.values())
	if step_id == "mill_box" and boxes.is_empty():
		boxes = [str(MillWork.value("brings"))]
	if step_id in ["mill_order", "home_mill_order"]:
		# It may have been ordered while he was still saying so.
		boxes = [to_buy(state)] if to_buy(state) != "" else bought(state, "ordered").map(func(order: Dictionary) -> String: return str(order["item"]))
	out["thing"] = OutWork.things_text(boxes)
	var off: Array = GuideSites._off(_mill(state)) if _mill(state).has("needs") else []
	out["things"] = OutWork.things_text(off)
	if step_id == "storm_swap":
		boxes = (_mill(state)["swaps"] as Dictionary).keys()
		# His old one costs nothing, but he has been told about a new one.
		if said_after(state) == "new" and boxes.any(func(item: String) -> bool: return item != str(MillWork.value("brings"))):
			boxes.erase(str(MillWork.value("brings")))
		out["thing"] = OutWork.things_text([boxes[0]] if not boxes.is_empty() else [])
	out["dead"] = OutWork.things_text([dead_now(state)]) if dead_now(state) != "" else ""
	if step_id == "storm_swap" and not boxes.is_empty():
		out["dead"] = OutWork.things_text([str(_mill(state)["swaps"][boxes[0]])])
	for mark: String in _mill(state).get("marks", {}):
		out[mark] = "%03d" % int(_mill(state)["marks"][mark])
	var paid: Array = (_mill(state)["invoices"] as Array).filter(func(sent: Dictionary) -> bool: return int(sent["paid_day"]) >= 0)
	if not paid.is_empty():
		out["paid"] = int(paid[-1]["amount"])
		out["paid_when"] = " today" if int(paid[-1]["paid_day"]) == int(state["firm"]["day"]) else " on " + str(GameDate.of(int(paid[-1]["paid_day"]))["weekday_name"]) if int(state["firm"]["day"]) - int(paid[-1]["paid_day"]) < 7 else " on " + str(GameDate.of(int(paid[-1]["paid_day"]))["text"])
	out["when_struck"] = MillTalk.when(state) if str(_mill(state)["storm"]) != MillJob.NONE else ""
	var fault: Dictionary = _mill(state).get("fault", {})
	if not fault.is_empty():
		var words: Dictionary = (OutWork.read_file("res://data/site_steps.json")["loose"] as Dictionary).get(fault["loose"], {"what": "", "do": ""})
		out.merge({"loose": words["what"], "loose_do": words["do"], "stops": fault["title"], "stops_check": fault["check"]})
	out["black_in"] = _black_in(state)
	var due: Array = _mill(state).get("due", [])
	out["and_parts"] = str(OutWork.read_file("res://data/site_steps.json")["and_parts"]) if not due.is_empty() and int(due[0].get("parts", 0)) > 0 else ""
	for pc: String in [MillWork.OFFICE_PC, MillWork.SAW_PC]:
		out[pc + "_ip"] = str((state["devices"] as Dictionary).get(pc, {}).get("ports", {}).get("eth0", {}).get("ip", ""))
	if MillTalk.has_count(state):
		out["sent"] = int(_mill(state)["counted"][0])
	out.merge(MillGlass.values(state))
	out["through"] = OutWork.things_text([_present(state, MillWork.POST)]) if _present(state, MillWork.POST) != "" else ""
	out["when"] = str(GameDate.of(day_for(state, step_id))["weekday_name"])
	return out


## Where the old black cable is still plugged in, in words.
static func _black_in(state: Dictionary) -> String:
	var words: Dictionary = OutWork.read_file("res://data/site_steps.json")["black_in"]
	var spots: PackedStringArray = []
	for one: Dictionary in _mill(state).get("black_in", []):
		if not spots.has(str(words[one["spot"]])):
			spots.append(str(words[one["spot"]]))
	return " and ".join(spots)


## What cutting the black cable means for somebody who has chosen another way over the yard, as a remark, or "". Whoever puts
## something in the box by the shed is told by the steps.
static func after_cut(state: Dictionary) -> String:
	if str(_mill(state)["yard"]["copper"]) != MillJob.CUT or str(_mill(state)["state"]) != MillJob.SEEN or _present(state, MillWork.POST) != "":
		return ""
	if has_fibre(state):
		return "cut_fibre"
	return "cut_drum" if ["ordered", "arrived"].any(func(at: String) -> bool: return bought(state, at).any(func(order: Dictionary) -> bool: return str(order["item"]) == "drum")) else ""


## Rolf showed on the map where it is, and nobody came that evening.
static func has_waited(state: Dictionary) -> bool:
	return str(_mill(state)["state"]) == MillJob.ASKED and int(state["firm"]["day"]) > int(_mill(state)["day"])


## What was off when the player drove away from there with the work half done, as a remark, or "".
static func left_behind(state: Dictionary) -> String:
	var mill: Dictionary = _mill(state)
	if str(mill["state"]) != MillJob.SEEN or bool(mill["mended"]) or not bool(mill["touched"]) or str(state["place"]["at"]) == MillWork.MILL:
		return ""
	if not OutWork.is_ok(mill, MillWork.INTERNET):
		return "left_no_internet"
	return "left_no_list" if str(mill["list"]) == MillWork.GONE else ""


## The day a line of his is about.
static func day_for(state: Dictionary, step_id: String) -> int:
	if step_id in ["wait_mill_parts", "home_mill_parts"]:
		for order: Dictionary in bought(state, "ordered"):
			return int(order["arrive_day"])
	if step_id == "wait_mill_paid":
		for sent: Dictionary in _mill(state)["invoices"]:
			if int(sent["paid_day"]) < 0:
				return maxi(int(sent["due_day"]), int(state["firm"]["day"]) + 1)
	return int(state["firm"]["day"])


## As GuideSites.targets(), with {"kind": "mark", "mark"} for a number on the cable and {"kind": "post"} for the box by the shed.
static func targets(state: Dictionary, step_id: String) -> Dictionary:
	match step_id:
		"rolf_door":
			return {"kind": "map", "place": OutWork.OFFICE}
		"go_mill", "go_mill_out", "go_mill_parts", "go_mill_again", "go_mill_answer", "go_mill_broken", "go_mill_storm":
			return {"kind": "map", "place": MillWork.MILL}
		"home_mill", "home_mill_order", "home_mill_parts", "quiet_mill", "home_storm":
			return {"kind": "map", "place": NetworkSim.GARAGE}
		"rolf_first", "rolf_ask", "mill_first", "mill_answer", "mill_tell", "show_mill", "storm_first", "storm_show":
			return {"kind": "person", "who": MillWork.ROLF}
		"mill_loose":
			return {"office_pc": {"kind": "device", "device": "m_pc"}, "line": {"kind": "device", "device": "m_router"}, "office_router": {"kind": "device", "device": "m_office"},
					"saw_pc": {"kind": "device", "device": "m_saw"}, "saw_pc_fibre": {"kind": "device", "device": "m_saw"}, "shed": {"kind": "post"}}.get((_mill(state)["fault"] as Dictionary).get("loose", ""), {"kind": "none"})
		"mill_fibre_walls", "mill_fibre_power", "mill_fibre_run", "mill_fibre_join", "mill_fibre_up":
			return {"kind": "glass", "step": step_id}
		"count_mill", "mill_shut":
			return {"kind": "device", "device": MillWork.OFFICE_PC}
		"look_saw", "see_list":
			return {"kind": "device", "device": MillWork.SAW_PC}
		"look_cable":
			for mark: String in MillWork.ENDS:
				if not (_mill(state)["looked"] as Array).has(mark):
					return {"kind": "mark", "mark": mark}
		"storm_pull":
			return {"kind": "device", "device": dead_now(state)} if dead_now(state) != "" else {"kind": "none"}
		"mill_pull_old":
			return {"kind": "black", "in": _mill(state).get("black_in", [])}
		"mill_cut", "mill_box":
			return {"kind": "post"}
		"phone_rolf":
			return {"kind": "thing", "thing": "phone"}
		"mill_fibre_box", "mill_drum", "storm_swap":
			return {"kind": "thing", "thing": "box"}
		"mill_order":
			return {"kind": "thing", "thing": "pricelist"}
		"mill_invoice", "storm_invoice":
			return {"kind": "thing", "thing": "invoice"}
		"mill_join":
			var box: String = _present(state, MillWork.POST)
			var ends: Array = ["office", "saw"].map(func(side: String) -> String: return str(_mill(state)["yard"][side]))
			return {"kind": "cable", "from": ends.filter(func(port: String) -> bool: return port != "" and str(state["devices"][port.get_slice("/", 0)]["ports"][port.get_slice("/", 1)]["peer"]) == ""),
					"to": Guide.free_ports(state, box, NetworkSim.WAN), "to_group": true, "pull": false}
	if IDLE.has(step_id) and GuideSites.has_calendar(state):
		return {"kind": "thing", "thing": "calendar"}
	return {"kind": "none"}
