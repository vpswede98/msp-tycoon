extends SceneTree
## Prints the calls from Zeb as somebody reads them, for a reader who has never played.
##
##   godot --headless --path . --script res://tests/story_zeb_print.gd -- [well|all|guess|box] [free|pay|both]
##
## "well" asks what matters. "all" asks about everything before suggesting anything. "guess" does what the customer thinks, then tries things. "box" buys boxes.
## The two calls of the autumn are printed too, whether they are open in the game or not. At the flower shop he gets a paper: "well" writes a good one,
## "all" forgets the restart, "guess" forgets the way back as well, and "box" puts the new box in beside the old one.

var h: GameHost
var case: RefCounted

const BOXES: Dictionary = {
	"florist": [["cable", "f_till", "f_box/lan3"], ["cable", "f_fibre", "f_box/wan"]],
	"driving": [["address", "d_desk", "d_two"], ["address", "d_desk", "itself"], ["address", "d_two", "itself"], ["address", "d_print", "d_desk"]],
	"bowling": [["box", "r5", "b_kiosk"], ["cable", "b_card", "b_r5"], ["take_back", "b_r5", ""], ["box", "s8", "b_kiosk"], ["cable", "b_card", "b_s8"]],
	"sewing": [["stand", "sew_box", "vault"], ["cable", "sew_till", "sew_box/lan3"], ["box", "s8", "shop"], ["cable", "sew_fibre", "sew_box/wan"], ["cable", "sew_back", "sew_box/lan1"], ["cable", "sew_box/lan2", "sew_wall/v1"], ["cable", "sew_wall/s2", "sew_s8/1"],
			["cable", "sew_till", "sew_s8"], ["cable", "sew_card", "sew_s8"], ["cable", "sew_rose", "sew_s8"]],
	"two": [["go", "bakery", ""], ["pack", "s8", ""], ["box", "s8", "bun_old"], ["address", "bun_shop", "bun_print"], ["address", "bun_oven", "bun_print"], ["go", "petrol", ""]],
	"league": [["box", "r8", "l_box"], ["cable", "l_lanes", "l_s8"], ["cable", "l_air/wan", "l_r8/lan2"], ["own_net", "l_r8/lan2", ""]],
}
const GOOD: Array = ["old_out", "new_in", "card_on", "pcs_on", "try_card", "back"]


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	case = (load("res://tests/case_zeb.gd") as GDScript).new()
	h = case.call("written") as GameHost
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	var zeb: Dictionary = h.get_state()["firm"]["zeb"]
	print("%s\n%s: %s\n%s\n" % [h.get_state()["firm"]["date"]["text"], zeb["mail"]["from"], zeb["mail"]["subject"], "\n".join(PackedStringArray(zeb["mail"]["lines"]))])
	for offer: Dictionary in zeb["offers"]:
		print("  [%s]\n      %s" % [offer["text"], offer["month"]])
	var deal: String = "free" if words.has("free") else ("pay" if words.has("pay") else "both")
	print("\nYou: " + str(zeb["offers"].filter(func(offer: Dictionary) -> bool: return offer["id"] == deal)[0]["text"]))
	_say(h.submit(SettleZebCommand.new(deal))["said"])
	for id: String in Zeb.order():
		case.call("until", h, func() -> bool: return bool(h.get_state()["firm"]["zeb"]["rings"]))
		print("\n\n======== %s, the phone rings ========\n" % h.get_state()["firm"]["date"]["text"])
		if id in ["league", "letter"]:
			_print_wants(id)
		h.submit(AnswerZebCommand.new())
		if id == "letter":
			_letter("guess" if words.has("guess") else ("well" if words.has("well") else ("box" if words.has("box") else "all")))
		elif words.has("box"):
			case.call("look_around", h)
			_tell(BOXES[id])
			case.call("send", h)
		else:
			case.call("play", h, "guess" if words.has("guess") else ("well" if words.has("well") else "all"))
		_print_call()
	for turn: int in 40:
		h.submit(EndDayCommand.new(h._sim.firm.day + 1))
	print("\n\n======== the book ========\n")
	for line: Dictionary in h.get_state()["firm"]["book"]:
		if str(line["text"]).to_lower().contains("zeb") or str(line["text"]).contains("Bowling") or str(line["text"]).contains("Trafik") or str(line["text"]).contains("Blommor"):
			print("  %s  %s  %d" % [line["date"], line["text"], line["amount"]])
	print("\n%d things to look at" % (case.get("failures") as PackedStringArray).size())
	quit(0)


func _say(lines: Array) -> void:
	for line: Variant in lines:
		print("Zeb: " + str(line))


## What the customer wanted, and how Zeb was sent there. That was before he called.
func _print_wants(id: String) -> void:
	var wants: Dictionary = Zeb.info(id).get("wants", {})
	if wants.is_empty():
		return  # he calls about something of his own
	for line: String in wants.get("lines", []):
		print("%s: %s" % [wants["called"], line])
	print("\nYou: %s\nZeb: %s\n" % [wants.get("you", ""), wants.get("zeb", "")])


## The flower shop in October, with one or two papers.
func _letter(how: String) -> void:
	_jocke()
	if how == "all":
		case.call("ask_all", h)
	else:
		h.submit(AskZebCommand.new("customer", "need", ""))
	_jocke()
	match how:
		"well":
			_paper(GOOD)
		"all":
			_paper(["old_out", "new_in", "try_card", "back"])
			_jocke()
			_paper(GOOD)
		"guess":
			_paper(["old_out", "new_in", "try_card"])
			for thing: String in ["h_card", "h_till", "h_back"]:
				_jocke()
				_tell([["restart", thing, ""]])
		"box":
			_paper(["new_in"])
			_jocke()
			_tell([["take_back", "h_r5", ""]])
			_paper(GOOD)


## What Jocke would say now, among what the others say.
func _jocke() -> void:
	h._sim.firm.zeb.call["said"].append({"who": "\nJocke, if he is asked", "text": SiteLines.hint(h.get_state(), {}, GuideZeb.step(h.get_state()), 0), "at": 0})


func _paper(ids: Array) -> void:
	var lines: PackedStringArray = []
	for id: String in ids:
		for one: Dictionary in Zeb.info("letter")["slips"]:
			if str(one["id"]) == id:
				lines.append("   %d. %s" % [lines.size() + 1, one["text"]])
	h._sim.firm.zeb.call["said"].append({"who": "\nOn the paper", "text": "\n" + "\n".join(lines), "at": 0})
	for command: NetCommand in [WriteSlipsCommand.new(ids), HangUpZebCommand.new("take")]:
		var reply: Dictionary = h.submit(command)
		if not bool(reply["ok"]):
			h._sim.firm.zeb.call["said"].append({"who": "!!", "text": str(reply["text"]), "at": 0})
			return
	case.call("until", h, func() -> bool: return bool(h.get_state()["firm"]["zeb"]["rings"]))
	h._sim.firm.zeb.call["said"].append({"who": "\nThe phone rings", "text": str(h.get_state()["firm"]["date"]["text"]), "at": 0})
	h.submit(AnswerZebCommand.new())


func _tell(way: Array) -> void:
	for one: Array in way:
		var reply: Dictionary = h.submit(SuggestZebCommand.new(one[0], one[1], one[2]))
		if not bool(reply["ok"]):
			h._sim.firm.zeb.call["said"].append({"who": "!!", "text": str(one) + " " + str(reply["text"]), "at": 0})
			continue
		if bool(reply["asks"]):
			h.submit(SuggestZebCommand.new(one[0], one[1], one[2], true))


func _print_call() -> void:
	var call: Dictionary = h.get_state()["firm"]["zeb"]["call"]
	for line: Dictionary in call["said"]:
		print("%s: %s" % [{"you": "\nYou", "zeb": "Zeb"}.get(line["who"], line["who"]), line["text"]])
	print("\n(%d minutes on the phone, %d things tried, works: %s)" % [call["minutes"], call["tries"], call["works"]])
	var reply: Dictionary = h.submit(HangUpZebCommand.new("done"))
	print("\nYou: Good. You can go home.\n" + "\n".join(PackedStringArray(Array(str(reply.get("text", "")).split("\n")).map(func(part: String) -> String: return "Zeb: " + part))))
	var done: Dictionary = h._sim.firm.zeb.done[-1] if bool(reply["ok"]) else {"halves": 0, "amount": 0}
	print("(on the bill: %s h, %s kr, boxes %s kr. he was there %s h, which costs us %d kr. left: %d kr)" % [reply.get("hours"), reply.get("amount"), reply.get("parts"), Zeb.hours_text(int(done["halves"])),
			Zeb.cost_of(int(done["halves"])), int(done["amount"]) - Zeb.cost_of(int(done["halves"]))])
