class_name PlaceTalk
extends RefCounted
## What people outside the garage say, and what the player can say to them, as texts. SiteTalk decides what
## they talk about. Nothing here changes anything: each choice has the command it leads to.

const PHONE := "phone"


## The sentences of a topic, one for each time the player clicks on. `topic` is what a command's reply or
## SiteTalk.topic() gives.
static func lines(state: Dictionary, who: String, topic: String, extra: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	if topic == "":
		return out
	if str((state.get("place", {}) as Dictionary).get("at", "")) == Auction.SITE:
		return _at_the_auction(state, who, topic)
	if SpringTalk.owns(state, who):
		return SpringTalk.lines(state, who, topic)
	var found: Variant = SiteTalk.at(_path(who, topic))
	if topic.begins_with("pause/yes/"):
		found = (SiteTalk.at("birgitta/pause/yes") as Array)[int(topic.get_slice("/", 2))]
	if found is Dictionary:
		found = (found as Dictionary)["answer"]
	var values: Dictionary = _values(state)
	if who == MillWork.ROLF:
		values.merge(_rolf_values(state))
	values.merge(extra, true)
	for line: Variant in found as Array if found is Array else [found]:
		out.append(SiteLines.fill(str(line), values))
	for path: String in MillTalk.more(state, topic) if who in [MillWork.ROLF, PHONE] else [] as Array[String]:
		for line: String in SiteTalk.at(path):
			out.append(SiteLines.fill(line, values))
	return out


## What is said in Gävle has files and numbers of its own.
static func _at_the_auction(state: Dictionary, who: String, topic: String) -> Array[String]:
	var found: Variant = SiteTalk.at("%s/%s/%s" % [Auction.SITE, who, topic])
	if found is Dictionary:
		found = (found as Dictionary)["answer"]
	var out: Array[String] = []
	for line: Variant in found as Array if found is Array else [found]:
		out.append(AuctionTalk.fill(str(line), state))
	return out


## The prices he is told, and what a new one of what is broken costs.
static func _rolf_values(state: Dictionary) -> Dictionary:
	var new: String = MillGuide.new_for(state)
	var marks: Dictionary = state["firm"]["mill"].get("marks", {})
	return {"yard": int(marks.get("mark_saw", 0)) - int(marks.get("mark_office", 0)), "box_kind": MillTalk.box_kind(state),
			"fibre_price": PaperTheme.kr(SiteLines.price("fibre_set")), "drum_price": PaperTheme.kr(SiteLines.price("drum")),
			"new_price": PaperTheme.kr(SiteLines.price(new)), "new_kind": SiteTalk.words("rolf/kinds/" + new)}.merged(_tally(state, "counted", "")).merged(_tally(state, "lost", "lost_"))


## How many pings went over the yard and how many came back.
static func _tally(state: Dictionary, which: String, before: String) -> Dictionary:
	var pair: Array = (state["firm"]["mill"] as Dictionary).get(which, [])
	return {} if pair.is_empty() else {before + "sent": int(pair[0]), before + "back": int(pair[1])}


## Who is ringing: {"id", "who", "ringing", "not_answered"}. The phone rings for Rolf when it does not for Eva.
static func caller(state: Dictionary) -> Dictionary:
	if CareLines.is_night_call(state):
		return CareLines.night_caller()
	if is_about_care(state):
		return CareLines.caller(state)
	var id: String = MillWork.ROLF if str(state["firm"]["clinic"]["state"]) != ClinicJob.RANG and str((state["firm"]["mill"] as Dictionary)["storm"]) == MillJob.RANG else "eva"
	var words: Dictionary = SiteTalk.at("phone_" + id)
	return {"id": id, "who": words["who"], "ringing": words["ringing"], "not_answered": words["not_answered"]}


## Eva rings about her X-ray pictures. The two other calls go first.
static func is_about_care(state: Dictionary) -> bool:
	return CareLines.eva_rings(state) and str(state["firm"]["clinic"]["state"]) != ClinicJob.RANG and str((state["firm"]["mill"] as Dictionary)["storm"]) != MillJob.RANG


## What Eva or Rolf says when the phone is answered.
static func opening(state: Dictionary) -> Array:
	if CareLines.is_night_call(state):
		return CareLines.night_opening()
	if is_about_care(state):
		return CareLines.phone_opening(state)
	if str(caller(state)["id"]) == MillWork.ROLF:
		var storm: int = int(state["firm"]["mill"]["storm_day"])
		return MillTalk.opening(state).map(func(part: String) -> String: return SiteLines.fill(SiteTalk.words("phone_rolf/opening/" + part), {"when": MillTalk.when(state), "month": GameDate.of(storm)["month_name"]}))
	return SiteTalk.at("phone_eva/opening_own" if int(state["firm"]["clinic"].get("lost_day", -1)) >= 0 else "phone_eva/opening") as Array


## Where a topic stands in the files. What is said to somebody is kept with the evening it belongs to.
static func _path(who: String, topic: String) -> String:
	if not topic.begins_with("say/"):
		return who + "/" + topic
	match who:
		"eva":
			return "eva/evening_1/" + topic
		"zeb":
			return "zeb/evening_1/" + topic.replace("say/", "say_xray/")
		"birgitta":
			return "birgitta/evening_3/" + topic
		PHONE:
			return ("phone_eva/" if SiteTalk.at("phone_eva/" + topic) != null else "phone_rolf/") + topic
	return who + "/" + topic


static func _values(state: Dictionary) -> Dictionary:
	var firm: Dictionary = state["firm"]
	var clinic: Dictionary = firm["clinic"]
	var morning: int = int(clinic.get("called_day", -1))
	return {"night_before": str(GameDate.of(maxi(0, morning - 1))["weekday_name"]), "night_day": str(GameDate.of(maxi(0, morning))["weekday_name"]), "that_day": that_day(morning),
			"time": GameDate.time_text(int(firm["clock"])), "date": str(GameDate.of(maxi(0, int(clinic["visit_day"])))["weekday_name" if int(clinic["visit_day"]) - int(firm["day"]) < 7 else "text"]), "firm": str(firm.get("name", "")), "sign": str(firm["office"]["sign"]),
			"what": SiteTalk.not_yet(GuideSites._broken(clinic), SiteTalk.present(state).has("zeb"))}


## What sort of day it was at the clinic that morning, when it was not an ordinary one.
static func that_day(morning: int) -> String:
	if is_closed_all_day(morning):
		return SiteTalk.words("birgitta/evening_1/that_day/closed") + " "
	return SiteTalk.words("birgitta/evening_1/that_day/saturday") + " " if GameDate.weekday_of(morning) == 5 else ""


static func is_closed_all_day(day: int) -> bool:
	return GameDate.weekday_of(day) == 6 or GameDate.is_holiday(day)


## What Birgitta says when something has gone off without a word, from "cut" in a reply, or is back.
static func cut_line(state: Dictionary, reply: Dictionary) -> String:
	var gone: Array = reply.get("cut", [])
	if not gone.is_empty():
		return SiteTalk.words("birgitta/cut/" + ("several" if gone.size() > 1 else SiteTalk.for_waiting_room(str(gone[0]), SiteTalk.present(state).has("zeb"))))
	return SiteTalk.words("birgitta/cut/back") if reply.has("back") else ""


## What the player can say: [{"id", "text", "command": {..}}]. `who` is "phone" for Eva's first call.
static func choices(state: Dictionary, who: String) -> Array[Dictionary]:
	var firm: Dictionary = state["firm"]
	var clinic: Dictionary = firm["clinic"]
	var out: Array[Dictionary] = []
	if who in [CareLines.STELLAN, CareLines.MICKE, CareLines.TOMAS, "eva_night"] and not SiteTalk.present(state).has(who):
		return CareLines.choices(state, who)
	if who == PHONE and CareLines.is_night_call(state):
		return CareLines.night_choices(state)
	if who == PHONE and is_about_care(state):
		return CareLines.phone_choices(state)
	if who == PHONE and str(caller(state)["id"]) == MillWork.ROLF:
		for id: String in MillTalk.phone_says(state):
			out.append(_choice(id, SiteTalk.words("phone_rolf/say/" + id + "/you"), AnswerPhoneCommand.new(id)))
		return out
	if who == PHONE:
		for line: Dictionary in SiteTalk.at("phone_eva/say"):
			if not (clinic["said"] as Array).has(str(line["id"])):
				out.append(_choice(str(line["id"]), str(line["you"]), AnswerPhoneCommand.new(str(line["id"]))))
		return out
	if not SiteTalk.present(state).has(who):
		return out
	if str(state["place"]["at"]) == Auction.SITE:
		for id: String in SiteTalk.says(state, who):
			out.append(_choice(id, AuctionTalk.fill(str((SiteTalk.at("%s/%s/say/%s" % [Auction.SITE, who, id]) as Dictionary)["you"]), state), TalkCommand.new(who, id)))
		return out
	if SpringTalk.owns(state, who):
		for id: String in SiteTalk.says(state, who):
			out.append(_choice(id, SpringTalk.you(state, who, id), TalkCommand.new(who, id)))
		return out
	out.append_array(CareLines.choices(state, who))
	for id: String in SiteTalk.says(state, who):
		out.append(_choice(id, str((SiteTalk.at(_path(who, "say/" + id)) as Dictionary)["you"]), TalkCommand.new(who, id)))
	match who:
		MillWork.ROLF:
			for choice: Dictionary in out:
				choice["text"] = str(choice["text"]).format(_rolf_values(state))
			var mill: Dictionary = firm["mill"]
			if str(state["place"]["at"]) == MillWork.MILL and MillJob.SEEN in [str(mill["state"]), str(mill["storm"])] and (bool(mill["touched"]) or bool(mill["mended"])):
				# What there is to say about the test comes before it, and everything else after.
				out.insert(1 if not out.is_empty() and str(out[0]["id"]) in ["count_all", "count_both", "will_test"] else 0, _choice("finished", SiteTalk.words("rolf/mill/you_show"), ShowWorkCommand.new(MillWork.MILL)))
		"birgitta":
			var off: bool = str(clinic["meter"]) == "off"
			if (str(clinic["state"]) == "seen" or off) and (bool(clinic["touched"]) or bool(clinic["mended"])):
				out.append(_choice("mended", SiteTalk.words("birgitta/evening_1/you_mended"), ShowWorkCommand.new("mended")))
			elif str(clinic["state"]) == "agreed" and (bool(clinic["touched"]) or bool(clinic["apart"])):
				out.append(_choice("finished", SiteTalk.words("birgitta/evening_3/you_finished"), ShowWorkCommand.new("apart")))
			if bool(clinic["pause"]):
				var over: String = "you_end" if bool(clinic.get("paused_off", false)) else "you_did_not" if SiteTalk.to_restart(state) == "" else "restart/you_wait"
				out.append(_choice("back", SiteTalk.words("birgitta/pause/" + over), AskPauseCommand.new(false)))
			elif str(clinic["state"]) != "called" and not CareLines.is_after_the_night(state):
				out.append(_choice("pause", SiteTalk.words("birgitta/pause/" + ("you_ask" if SiteTalk.to_restart(state) == "" else "restart/you/" + SiteTalk.to_restart(state))), AskPauseCommand.new(true)))
		"zeb":
			if ClinicJob.STATES.find(str(clinic["state"])) >= ClinicJob.STATES.find("agreed"):
				out.append(_choice("try", SiteTalk.words("zeb/evening_3/you_ask"), AskGuestCommand.new()))
		"micke":
			if SiteTalk.is_micke_seated(state):
				var on: bool = bool(firm["office"]["hood"]["on"])
				out.push_front(_choice("hood", SiteTalk.words("micke/" + ("you_unplug" if on else "you_plug")), PlugHoodCommand.new(not on)))
		"gittan":
			if str(firm["office"]["state"]) == "offered" and SiteTalk.has_heard(state, "gittan/first") and (firm["seen"] as Dictionary).has("paper_gittan"):
				out.push_front(_choice("yes", str((SiteTalk.at("gittan/say/yes") as Dictionary)["you"]), RentCommand.new()))
	return out


static func _choice(id: String, text: String, command: NetCommand) -> Dictionary:
	return {"id": id, "text": text, "command": command.to_dict()}
