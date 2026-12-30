class_name CalendarSheet
extends "res://ui/sheets/sheet.gd"
## The month page of the wall calendar by the door. Days that are over are crossed out,
## today has a ring round it, and what the player has ordered, planned or been promised is
## written on its day in a few words. The day the month is added up is marked on every page.
## Under the page: go home until there is something to do, or only until the next evening with something in it, when there is
## one before that. While a job can be done this evening the page says which, and tomorrow is the first choice. The sheet only asks.
##
## The date sums for every sheet live here too: date_of() turns a day of the game into a
## weekday and a date.

## The player goes home. -1 is until there is something to do again. Any
## other number is the day to come back on at the latest.
signal end_day_requested(to_day: int)

const MONTHS: PackedStringArray = ["January", "February", "March", "April", "May", "June", "July", "August",
		"September", "October", "November", "December"]
const WEEKDAYS: PackedStringArray = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
## Used only when the firm's own date is missing: the Monday the game starts on.
const FIRST_DAY: Dictionary = {"year": 2008, "month": 1, "day": 28}
const ISP_PATH := "res://data/isp.json"
## What a delivery is called on the calendar.
const THINGS: Dictionary = {
	"r5": "router", "r5g": "router", "s8": "switch", "t140": "server", "mem2": "memory", "disk146": "disks",
	"shelf": "shelf", "s24v": "switch", "r8": "router", "r5_attic": "router",
}
## A stop, by what is done in it: the words on the day, and those in the line under the page.
const STOP_NOTES: Dictionary = {"network": "new switch + router", "mem2": "memory in", "disk146": "disks in", "move": "server on shelf"}
const STOP_LINES: Dictionary = {"network": "the new switch and router go in", "mem2": "the memory goes in",
		"disk146": "the new disks go in", "move": "the server goes up on the shelf"}

static var _isp: Dictionary = {}

var _firm: Dictionary = {}
var _head: Head
var _page: MonthPage
var _beyond_row: HBoxContainer
var _beyond: Label
var _today_line: Label
var _tonight_row: HBoxContainer
var _tonight: Label
var _go_home: Button
var _tomorrow: Button   ## the short way home
var _soon: int = -1   ## the day it leads to
var _to_do_row: HBoxContainer
var _to_do: Label


func _init() -> void:
	super()
	sheet_size = Vector2(934, 420)
	tilt_degrees = 0.9
	# Whose calendar it is, as on the wall. The month is the heading of the page.
	_head = Head.new()
	content.add_child(_head)

	_page = MonthPage.new()
	content.add_child(_page)

	# What waits on another page, or has no room in its square, is written under this one.
	_beyond_row = HBoxContainer.new()
	_beyond_row.add_theme_constant_override("separation", 8)
	_beyond_row.visible = false
	content.add_child(_beyond_row)
	var arrow: Control = Icon.new("arrow", Paper.MARKER_BLACK, 24.0)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_beyond_row.add_child(arrow)
	_beyond = make_text("", "HandSmall")
	_beyond.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	_beyond_row.add_child(_beyond)

	# Something is to be stopped tonight: that is written on today, and in full down here.
	_tonight_row = HBoxContainer.new()
	_tonight_row.add_theme_constant_override("separation", 8)
	_tonight_row.visible = false
	content.add_child(_tonight_row)
	var lead: Control = Icon.new("arrow", Paper.MARKER_BLACK, 24.0)
	lead.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tonight_row.add_child(lead)
	_tonight = make_text("", "HandSmall")
	_tonight.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	_tonight_row.add_child(_tonight)

	# A job that can be done this evening.
	_to_do_row = HBoxContainer.new()
	_to_do_row.add_theme_constant_override("separation", 8)
	_to_do_row.visible = false
	content.add_child(_to_do_row)
	var first: Control = Icon.new("arrow", Paper.MARKER_BLACK, 24.0)
	first.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_to_do_row.add_child(first)
	_to_do = make_text("", "HandSmall")
	_to_do.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	_to_do_row.add_child(_to_do)

	_today_line = make_text("")
	content.add_child(_today_line)
	var ways := HBoxContainer.new()
	ways.add_theme_constant_override("separation", 14)
	content.add_child(ways)
	_go_home = make_button("", "tick")
	_go_home.pressed.connect(_leave.bind(false))
	ways.add_child(_go_home)
	_tomorrow = make_button("", "tick")
	_tomorrow.pressed.connect(_leave.bind(true))
	ways.add_child(_tomorrow)
	_first_focus = _go_home


func _leave(is_short: bool) -> void:
	if is_double_click():
		return
	end_day_requested.emit(_soon if is_short else -1)


## The one that is meant comes first, and the other beside it is smaller.
func _put_first(button: Button, others: Array[Button]) -> void:
	button.get_parent().move_child(button, 0)
	button.remove_theme_font_size_override("font_size")
	button.size_flags_vertical = Control.SIZE_FILL
	for other: Button in others:
		other.add_theme_font_size_override("font_size", Paper.SIZE_SMALL)
		other.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_first_focus = button
	# Only the first one has the tick.
	for each: Button in [button] + others:
		each.theme_type_variation = &"IconButton" if each == button else &""
		(each.get_node("Mark") as Control).visible = each == button


## Show the month the firm is in and open the sheet. Call it again after a day has
## passed and the page follows. `firm.rest` is where going home leads: {"day", "text":
## "Thu 17 April"}, or -1 and "" when that cannot be known.
func show_days(firm: Dictionary) -> void:
	_firm = firm.duplicate(true)
	# Woken in the night it is already the next date, though the firm's day is not over.
	var at_night: bool = str((firm.get("night", {}) as Dictionary).get("state", "")) == "on"
	var day: int = int(firm.get("day", 0)) + int(at_night)
	var today: Dictionary = date_of(day, firm)
	set_title("%s %d" % [today["month_name"], today["year"]])
	_head.boat = bool(firm.get("boat", false))
	_head.queue_redraw()
	var year: int = int(today["year"])
	var month: int = int(today["month"])
	var first_weekday: int = int(from_day_number(day_number(year, month, 1))["weekday"])
	var last_day: int = days_in_month(year, month)
	var week_numbers := PackedInt32Array()
	for row: int in ceili(float(first_weekday + last_day) / 7.0):
		week_numbers.append(week_number(year, month, clampi(row * 7 - first_weekday + 1, 1, last_day)))
	var rest: Dictionary = firm.get("rest", {}) as Dictionary
	var rest_day: int = int(rest.get("day", -1))
	var first_day: int = day - int(today["day"]) + 1
	var all: Dictionary = notes_of(firm)
	var here: Dictionary = {}
	for at: int in all:
		if at >= first_day and at < first_day + last_day:
			here[at - first_day + 1] = all[at]
	# Before the firm began there was no month to add up.
	var bill: int = bill_day() if first_day + bill_day() - 1 >= 0 else 0
	_page.red = WallCalendar.holidays(year, month).keys()
	_page.show_month(first_weekday, last_day, week_numbers, int(today["day"]), here, bill, year * 100 + month)
	var beyond: PackedStringArray = PackedStringArray()
	var days: Array = all.keys()
	days.sort()
	for at: int in days:
		if at <= day:
			continue
		var left_out: PackedStringArray = _page.left_out(at - first_day + 1) if at < first_day + last_day else all[at] as PackedStringArray
		if not left_out.is_empty():
			beyond.append("%s: %s" % [date_of(at, firm)["text"], ", ".join(left_out)])
	# Going home leads to the end of another month: that day's mark is not on this page.
	if rest_day >= first_day + last_day and bool(rest.get("known", true)) and int(date_of(rest_day, firm)["day"]) == bill_day():
		beyond.append("%s: add up the month" % date_of(rest_day, firm)["text"])
	_beyond_row.visible = not beyond.is_empty()
	_beyond.text = ". ".join(beyond)

	var stop: Dictionary = firm.get("stop", {}) as Dictionary
	_tonight_row.visible = not stop.is_empty()
	if _tonight_row.visible:
		var hands: String = str(stop.get("hands", ""))
		var parts: Array = stop.get("what", []) as Array
		if hands == "started":
			_tonight.text = "Jocke stays until the server has copied everything." if parts.has("disk146") else "The work on the server is done."
		else:
			_tonight.text = ("Jocke, tonight after 23:00: " if hands == "" else "Before I go home: ") + _stop_text(parts)

	_today_line.text = "Today is %s." % today["text"]
	if not at_night:
		_today_line.text += _going_home(rest, day)
	_go_home.text = way_home(firm)
	# There is no second way when it would lead to an evening with nothing in it. A mail that nobody has read is something.
	_soon = int(rest.get("soon", -1))
	if bool(firm.get("unread", false)) and rest_day > day + 1:
		_soon = day + 1
	_tomorrow.visible = _soon > day
	# What can be done tonight is not slept away: the short way home is the one in front.
	var waits: bool = bool(rest.get("waits", false)) and str(firm.get("to_do", "")) != "" and not at_night
	_to_do_row.visible = waits
	# "Choose what to do today" does not say the time of day twice.
	_to_do.text = str(firm.get("to_do", "")) if bool(firm.get("to_do_said", false)) \
			else "There is still something to do %s: %s." % ["today" if SiteLines.is_daytime(firm) else "tonight", str(firm.get("to_do", "")).trim_suffix(" today").trim_suffix(" tonight")]
	_tomorrow.text = short_way(rest, _soon == day + 1, waits)
	if waits and _tomorrow.visible:
		_put_first(_tomorrow, [_go_home])
	else:
		_put_first(_go_home, [_tomorrow])
	if at_night:
		_today_line.text = "It is the small hours of %s." % today["text"]
		_go_home.text = "Go home and sleep"
		_tomorrow.visible = false
	refit()
	open_sheet()


## What stands on the button that leads home until the player is needed. Jocke uses the same words.
static func way_home(firm: Dictionary) -> String:
	var words: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["way_home"]
	var rest: Dictionary = firm.get("rest", {}) as Dictionary
	if not bool(rest.get("known", true)):
		return str(words["unknown"])
	return str(words["day"]).format({"date": rest["text"]}) if int(rest.get("day", -1)) > int(firm.get("day", 0)) and str(rest.get("text", "")) != "" else str(words["none"])


## The words on the button for the short way. With a job left tonight it leads to the first evening it can be done, which is not always tomorrow.
static func short_way(rest: Dictionary, is_tomorrow: bool, waits: bool) -> String:
	var words: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["way_home"]
	var date: String = str(rest.get("soon_text", ""))
	if is_tomorrow:
		return str(words["job" if waits else "soon_tomorrow"])
	return str(words["soon_unknown" if date == "" else "day" if waits else "soon"]).format({"date": date})


## Why going home leads where it leads, for a day further off than tomorrow, and what becomes of the marks before it.
## A call or a mail is not named: nobody could know of it.
static func _going_home(rest: Dictionary, day: int) -> String:
	var words: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["going_home"]
	if bool(rest.get("over", false)):
		return " " + str(words["over"])
	var out: String = ""
	if bool(rest.get("known", true)) and int(rest.get("day", -1)) > day + 1 and (str(rest.get("why", "")) != "" or not bool(rest.get("waits", false))):
		out = " " + str(words["why" if str(rest.get("why", "")) != "" else "nobody"]).format({"date": rest["text"], "why": rest.get("why", "")})
	var hooks: Array = rest.get("hooks", [])
	if not hooks.is_empty():
		out += " " + str(words["hooks"]).format({"who": hooks[0] if hooks.size() == 1 else "%s and %s" % [", ".join(hooks.slice(0, -1)), hooks[-1]]})
	return out + (" " + str(words["passes"]) if bool(rest.get("passes", false)) else "")


## Everything the player has ordered, planned or been told the date of, in the few words one
## writes in a calendar: {day of the game: PackedStringArray}. A stop tonight belongs to
## today. What somebody might do is not here, because nobody writes that on a date.
static func notes_of(firm: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var stopped: Dictionary = {}
	for raw: Variant in firm.get("stops", []) as Array:
		_note(stopped, int((raw as Dictionary).get("day", -1)), _stop_note((raw as Dictionary).get("what", []) as Array))
	var stop: Dictionary = firm.get("stop", {}) as Dictionary
	if not stop.is_empty():
		_note(stopped, int(firm.get("day", 0)), _stop_note(stop.get("what", []) as Array))

	var fibre: Dictionary = firm.get("fibre", {}) as Dictionary
	if str(fibre.get("state", "none")) != "none":
		_note(out, int(fibre.get("install_day", -1)), "fibre installed")
	if str(fibre.get("next_plan", "")) != "":
		_note(out, int(fibre.get("plan_day", -1)), _plan_name(str(fibre["next_plan"])) + " starts")
	var extra: Dictionary = fibre.get("extra", {}) as Dictionary
	if str(extra.get("state", "none")) == "ordered":
		_note(out, int(extra.get("day", -1)), "second address")
	_note_places(out, firm)
	_note_errands(out, firm)
	var visit: Dictionary = firm.get("visit", {}) as Dictionary
	if str(visit.get("state", "none")) != "none":
		# Once he has gone the day is the one after.
		_note(out, int(visit.get("day", -1)) - int(str(visit["state"]) == "gone"), "Micke comes")

	# What comes the same day comes in one sentence, and so does who pays.
	var coming: Dictionary = {}
	for raw: Variant in firm.get("orders", []) as Array:
		var order: Dictionary = raw as Dictionary
		if int(order.get("price", 0)) == 0:
			continue  # somebody had it with them, so it never came
		_note(coming, int(order.get("arrive_day", -1)), str(THINGS.get(str(order.get("item", "")), order.get("name", ""))))
	for at: int in coming:
		var things: PackedStringArray = coming[at]
		if things.size() > 2:
			_note(out, at, "%d parcels come" % things.size())
			continue
		_note(out, at, " + ".join(things) + (" come" if things.size() > 1 or things[0].ends_with("s") else " comes"))
	# What was done with the things that came, after them.
	for at: int in stopped:
		for words: String in stopped[at] as PackedStringArray:
			_note(out, at, words)
	var paying: Dictionary = {}
	for raw: Variant in firm.get("invoices", []) as Array:
		var sent: Dictionary = raw as Dictionary
		var paid: int = int(sent.get("paid_day", -1))
		if paid < 0 and str(sent.get("customer", "")) == "micke" and (firm.get("invoices", []) as Array).size() == 1:
			continue  # nobody has said when he pays the first one
		_note(paying, paid if paid >= 0 else int(sent.get("due_day", -1)), str(sent.get("customer", "")).capitalize())
	for at: int in paying:
		var names: PackedStringArray = paying[at]
		_note(out, at, " + ".join(names) + (" pay" if names.size() > 1 else " pays"))
	var school: Dictionary = firm.get("school", {}) as Dictionary
	if str(school.get("stage", "")) == SchoolJob.PLANNED:
		var words: Dictionary = OutWork.read_file(Errands.PATH)["calendar"]
		var goes: String = str((firm.get("staff", {}) as Dictionary).get("hired", ""))
		_note(out, int(school.get("go_day", -1)), str(words["lesson"]) if bool(school.get("self_goes", false)) else str(words["go"]).format({"who": Staff.info(goes)["called"]}) if goes != "" else "")
	return out


## The same for the places away from the garage: the line to our own office, the letters on its window, and what has
## been agreed with the clinic and the sawmill.
static func _note_places(out: Dictionary, firm: Dictionary) -> void:
	var line: Dictionary = (firm.get("lines", {}) as Dictionary).get("office", {}) as Dictionary
	if str(line.get("state", "none")) != "none":
		_note(out, int(line["day"]), "internet, our office")
		var extra: Dictionary = line.get("extra", {}) as Dictionary
		if str(extra.get("state", "none")) != "none" and int(extra["day"]) != int(line["day"]):
			_note(out, int(extra["day"]), "2nd address, our office")
	var office: Dictionary = firm.get("office", {}) as Dictionary
	if str(office.get("sign", "")) != "":
		_note(out, int(office.get("sign_day", -1)), "window painted")
	var clinic: Dictionary = firm.get("clinic", {}) as Dictionary
	if int(clinic.get("visit_day", -1)) >= 0:
		_note(out, int(clinic["visit_day"]), "to the clinic")
	_note(out, int((firm.get("care", {}) as Dictionary).get("visit_day", -1)), "to the clinic")
	if int(clinic.get("meter_day", -1)) >= 0 and str(clinic.get("meter", "")) != "":
		_note(out, int(clinic["meter_day"]), "clinic: new meter")
	for pair: Array in [[clinic, "clinic pays"], [firm.get("mill", {}), "Rolf pays"]]:
		for raw: Variant in (pair[0] as Dictionary).get("invoices", []) as Array:
			var sent: Dictionary = raw as Dictionary
			_note(out, int(sent["paid_day"]) if int(sent["paid_day"]) >= 0 else int(sent["due_day"]), pair[1])


## Whoever of ours goes somewhere with a paper, before the day and after it, and the night the computers update by themselves.
static func _note_errands(out: Dictionary, firm: Dictionary) -> void:
	var words: Dictionary = CareWork.words("calendar")
	for paper: Dictionary in (firm.get("errands", {}) as Dictionary).get("papers", []) as Array:
		for key: String in ["tells", "sent"]:
			var trip: Variant = paper.get(key, null)
			if trip is Dictionary and (trip as Dictionary).has("who") and (CareWork.words("places") as Dictionary).has(paper["id"]):
				_note(out, int((trip as Dictionary).get("day", -1)), str(words["note_sent"]).format({"who": CareErrand.called(str(trip["who"])), "place": CareWork.words("places")[paper["id"]]}))
	var planned: Dictionary = (firm.get("care", {}) as Dictionary).get("plan", {}) as Dictionary
	if not planned.is_empty():
		_note(out, int(planned["day"]), str(words["note_updates"]).format({"at": planned["at"]}))


static func _note(into: Dictionary, day: int, words: String) -> void:
	if day < 0 or words == "":
		return
	var there: PackedStringArray = into.get(day, PackedStringArray())
	if not there.has(words):
		there.append(words)
	into[day] = there


## The day of the month when it is added up and the bills are paid.
static func bill_day() -> int:
	return int(_isp_data().get("bill_day", 25))


static func _plan_name(plan_id: String) -> String:
	for raw: Variant in _isp_data().get("plans", []) as Array:
		if str((raw as Dictionary).get("id", "")) == plan_id:
			return str((raw as Dictionary).get("name", plan_id))
	return plan_id


static func _isp_data() -> Dictionary:
	if _isp.is_empty():
		_isp = JSON.parse_string(FileAccess.get_file_as_string(ISP_PATH)) as Dictionary
	return _isp


## What is done in a stop, in the words for the day.
static func _stop_note(what: Array) -> String:
	if what.has("mem2") and what.has("disk146"):
		var others: Array = what.filter(func(item: Variant) -> bool: return not str(item) in ["mem2", "disk146"])
		return "memory + disks in" + (", " + _stop_note(others) if not others.is_empty() else "")
	var parts := PackedStringArray()
	for item: String in STOP_NOTES:
		if what.has(item):
			parts.append(STOP_NOTES[item])
	return ", ".join(parts)


## The same as a sentence.
static func _stop_text(what: Array) -> String:
	if what.size() == 2 and what.has("mem2") and what.has("disk146"):
		return "the memory and the new disks go in."
	var parts := PackedStringArray()
	for item: String in STOP_LINES:
		if what.has(item):
			parts.append(STOP_LINES[item])
	if parts.size() > 1:
		var last: String = parts[-1]
		parts.remove_at(parts.size() - 1)
		return ", ".join(parts) + " and " + last + "."
	return "".join(parts) + "."


## The date of a day of the game: {"year", "month" (1 to 12), "day", "weekday" (0 is
## Monday), "weekday_name", "month_name", "text" ("Monday 28 January"), "short" ("28 Jan")}.
## The first day is worked out from the firm's own "day" and "date" when they are given.
static func date_of(game_day: int, firm: Dictionary = {}) -> Dictionary:
	var date: Dictionary = from_day_number(first_day_number(firm) + game_day)
	date["weekday_name"] = WEEKDAYS[int(date["weekday"])]
	date["month_name"] = MONTHS[int(date["month"]) - 1]
	date["text"] = "%s %d %s" % [date["weekday_name"], date["day"], date["month_name"]]
	date["short"] = "%d %s" % [date["day"], str(date["month_name"]).left(3)]
	return date


## The day number of day 0 of the game.
static func first_day_number(firm: Dictionary = {}) -> int:
	var today: Dictionary = firm.get("date", {}) as Dictionary
	var month: int = _month_number(today.get("month", 0))
	var year: int = int(today.get("year", 0))
	var day: int = int(today.get("day", 0))
	if year > 0 and month > 0 and day > 0:
		return day_number(year, month, day) - int(firm.get("day", 0))
	return day_number(int(FIRST_DAY["year"]), int(FIRST_DAY["month"]), int(FIRST_DAY["day"]))


## Days since 1 January 1970, by the ordinary calendar with its leap years.
static func day_number(year: int, month: int, day: int) -> int:
	var y: int = year - (1 if month <= 2 else 0)
	@warning_ignore("integer_division")
	var era: int = y / 400
	var year_of_era: int = y - era * 400
	@warning_ignore("integer_division")
	var day_of_year: int = (153 * (month + (-3 if month > 2 else 9)) + 2) / 5 + day - 1
	@warning_ignore("integer_division")
	var day_of_era: int = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year
	return era * 146097 + day_of_era - 719468


## The other way: {"year", "month", "day", "weekday"} with Monday as 0.
static func from_day_number(number: int) -> Dictionary:
	var z: int = number + 719468
	@warning_ignore("integer_division")
	var era: int = z / 146097
	var day_of_era: int = z - era * 146097
	@warning_ignore("integer_division")
	var year_of_era: int = (day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096) / 365
	@warning_ignore("integer_division")
	var day_of_year: int = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100)
	@warning_ignore("integer_division")
	var shifted_month: int = (5 * day_of_year + 2) / 153
	@warning_ignore("integer_division")
	var day: int = day_of_year - (153 * shifted_month + 2) / 5 + 1
	var month: int = shifted_month + 3 if shifted_month < 10 else shifted_month - 9
	var year: int = year_of_era + era * 400 + (1 if month <= 2 else 0)
	# 1 January 1970 was a Thursday.
	return {"year": year, "month": month, "day": day, "weekday": posmod(number + 3, 7)}


static func days_in_month(year: int, month: int) -> int:
	var next_year: int = year + 1 if month == 12 else year
	var next_month: int = 1 if month == 12 else month + 1
	return day_number(next_year, next_month, 1) - day_number(year, month, 1)


## The week's number the way calendars here print it: week 1 is the one with the year's
## first Thursday.
static func week_number(year: int, month: int, day: int) -> int:
	var number: int = day_number(year, month, day)
	var thursday: int = number - posmod(number + 3, 7) + 3
	var thursday_year: int = int(from_day_number(thursday)["year"])
	@warning_ignore("integer_division")
	return (thursday - day_number(thursday_year, 1, 1)) / 7 + 1


static func _month_number(month: Variant) -> int:
	if month is String:
		var found: int = MONTHS.find(str(month).capitalize())
		return found + 1 if found >= 0 else int(str(month).to_int())
	return int(month)


## The printed page: a grid of weeks that start on Monday, with what a pen has added.
## What is printed over the month: the tyre workshop's blue panel, or the picture of the boat with the name of the
## firm that gives it away. Each is what hangs on the wall.
class Head:
	extends Control

	const HeadPaper := preload("res://ui/paper_theme.gd")
	const HIGH := 88.0

	var boat: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = HIGH

	func _draw() -> void:
		var print_font: Font = HeadPaper.ui_font()
		if boat:
			var picture := Rect2(0, 0, HIGH * 0.276 / 0.158, HIGH)
			PaperLooks.lake(self, picture)
			var left: float = picture.end.x + 20.0
			_bold(Vector2(left, 46), "ÅRSUNDA BÅT & MOTOR", 30, PaperLooks.LAKE["LakeSpruce"])
			draw_string(print_font, Vector2(left, 76), "Motorer   Vinterförvaring   Begagnat     070-174 06 19", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HeadPaper.MARKER_BLACK)
			return
		draw_rect(Rect2(Vector2.ZERO, size), PaperLooks.TYRE_BLUE, true)
		PaperLooks.tyre(self, Vector2(62, HIGH * 0.5), 34.0, HeadPaper.PAPER)
		_bold(Vector2(124, 36), "LÖVBACKENS", 28, HeadPaper.PAPER)
		_bold(Vector2(124, 66), "DÄCK & FÄLG", 19, HeadPaper.PAPER)
		draw_line(Vector2(400, 16), Vector2(400, HIGH - 16.0), HeadPaper.PAPER, 1.0)
		draw_string(print_font, Vector2(424, 38), "Skifte   Balansering   Däckhotell", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HeadPaper.PAPER)
		draw_string(print_font, Vector2(424, 64), "Sandviken   070-174 06 87", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HeadPaper.PAPER)

	func _bold(at: Vector2, words: String, letters: int, ink: Color) -> void:
		draw_string(HeadPaper.ui_font(), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)
		draw_string_outline(HeadPaper.ui_font(), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, 1, ink)


class MonthPage:
	extends Control

	const PagePaper := preload("res://ui/paper_theme.gd")

	const WEEK_COLUMN := 46.0
	const CELL := Vector2(118.0, 92.0)
	## Writing keeps this far from the lines of its square.
	const INSET := 7.0
	## Where the writing starts, under the number and the ring round it.
	const WRITING_TOP := 37.0
	const HAND_SIZES: Array[int] = [21, 19, 17]
	## The mark on the day the month is added up. It stands beside the number.
	const BILL_WORDS: PackedStringArray = ["month's", "end"]
	const BILL_LEFT := 55.0
	const HEAD := 30.0
	const PRINT_RED := Color("a92a1c")
	const DAY_LETTERS: PackedStringArray = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

	var today: int = 0
	## The words on the days of this month: {day: PackedStringArray}.
	var notes: Dictionary = {}
	var bill: int = 25
	## The column of the month's first day, 0 for Monday.
	var first_weekday: int = 0
	var last_day: int = 31
	## The holidays of this month. They are printed in red, as Sundays are, like on the wall.
	var red: Array = []
	## One per week row, top to bottom.
	var week_numbers: PackedInt32Array = PackedInt32Array()
	## Different for every month, so no two pages are crossed the same way.
	var pen_seed: int = 0
	var weeks: int:
		get:
			return week_numbers.size()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_month(first_column: int, days: int, numbers: PackedInt32Array, today_day: int,
			words: Dictionary, bill_on: int, page_seed: int) -> void:
		first_weekday = first_column
		last_day = days
		week_numbers = numbers
		today = today_day
		notes = words
		bill = bill_on
		pen_seed = page_seed
		custom_minimum_size = Vector2(WEEK_COLUMN + CELL.x * 7.0 + 1.0, HEAD + CELL.y * float(weeks) + 1.0)
		queue_redraw()

	func is_red(day: int) -> bool:
		return (first_weekday + day - 1) % 7 == 6 or red.has(day)

	## Where on the page a day's square is.
	func cell_of(day: int) -> Rect2:
		var slot: int = first_weekday + day - 1
		@warning_ignore("integer_division")
		var row: int = slot / 7
		return Rect2(Vector2(WEEK_COLUMN + CELL.x * float(slot % 7), HEAD + CELL.y * float(row)), CELL)

	func _draw() -> void:
		var print_font: Font = PagePaper.ui_font()
		var hand: Font = PagePaper.hand_font()
		var ink: Color = PagePaper.MARKER_BLACK
		var grid := Rect2(Vector2(WEEK_COLUMN, HEAD), Vector2(CELL.x * 7.0, CELL.y * float(weeks)))
		# Saturday and Sunday are printed on a darker ground.
		draw_rect(Rect2(grid.position + Vector2(CELL.x * 5.0, 0), Vector2(CELL.x * 2.0, grid.size.y)), PagePaper.PAPER_SHADE, true)
		for column: int in 7:
			var letters: String = DAY_LETTERS[column]
			draw_string(print_font, Vector2(WEEK_COLUMN + CELL.x * float(column) + 8.0, HEAD - 9.0), letters,
					HORIZONTAL_ALIGNMENT_LEFT, -1, PagePaper.SIZE_SMALL, PagePaper.PENCIL)
		# Week numbers down the side, the way calendars here have them.
		draw_string(print_font, Vector2(4.0, HEAD - 9.0), "Wk", HORIZONTAL_ALIGNMENT_LEFT, -1, PagePaper.SIZE_SMALL, PagePaper.PENCIL)
		for row: int in weeks:
			draw_string(print_font, Vector2(4.0, HEAD + CELL.y * float(row) + 26.0), str(week_numbers[row]),
					HORIZONTAL_ALIGNMENT_LEFT, -1, PagePaper.SIZE_SMALL, PagePaper.PENCIL)
		for column: int in 8:
			var x: float = grid.position.x + CELL.x * float(column)
			draw_line(Vector2(x, grid.position.y), Vector2(x, grid.end.y), PagePaper.PENCIL, 1.0)
		for row: int in weeks + 1:
			var y: float = grid.position.y + CELL.y * float(row)
			draw_line(Vector2(grid.position.x, y), Vector2(grid.end.x, y), PagePaper.PENCIL, 1.0)

		for day: int in range(1, last_day + 1):
			var cell: Rect2 = cell_of(day)
			draw_string(print_font, cell.position + Vector2(9.0, 27.0), str(day), HORIZONTAL_ALIGNMENT_LEFT, -1,
					PagePaper.SIZE_HEADING, PRINT_RED if is_red(day) else ink)
			# The pen never does the same thing twice, but a day always looks the same.
			var pen := RandomNumberGenerator.new()
			pen.seed = hash(pen_seed * 100 + day)
			var written: Array[Dictionary] = lines_of(day)
			if day < today:
				# A day with something on it is crossed over its number, so the words can still be read.
				_cross(cell if written.is_empty() else Rect2(cell.position, Vector2(BILL_LEFT - 3.0, WRITING_TOP + 2.0)), pen)
			elif day == today:
				_ring(cell, pen)
			elif notes.has(day):
				_underline(cell, day)
			if not written.is_empty():
				_write(written, hand, pen)

	func _cross(cell: Rect2, pen: RandomNumberGenerator) -> void:
		var inset: Rect2 = cell.grow(-minf(11.0, cell.size.y * 0.16))
		var a := inset.position + Vector2(pen.randf_range(-4, 6), pen.randf_range(-3, 5))
		var b := inset.end + Vector2(pen.randf_range(-7, 4), pen.randf_range(-5, 3))
		var bend := Vector2(pen.randf_range(-5, 5), pen.randf_range(-4, 4))
		draw_polyline(PackedVector2Array([a, (a + b) / 2.0 + bend, b]), PagePaper.PENCIL, 2.0, true)

	func _ring(cell: Rect2, pen: RandomNumberGenerator) -> void:
		var number: Vector2 = PagePaper.ui_font().get_string_size(str(today), HORIZONTAL_ALIGNMENT_LEFT, -1, PagePaper.SIZE_HEADING)
		var middle: Vector2 = cell.position + Vector2(9.0 + number.x * 0.5, 18.5)
		var reach := Vector2(number.x * 0.5 + 10.0, 17.0)
		var start: float = pen.randf_range(-2.6, -2.0)
		var ring := PackedVector2Array()
		# Once round and a little more, ending inside where it began.
		for i: int in 27:
			var turn: float = float(i) / 24.0
			var angle: float = start + TAU * turn
			var pull: float = 1.0 - 0.09 * turn + pen.randf_range(-0.025, 0.025)
			ring.append(middle + Vector2(cos(angle) * reach.x, sin(angle) * reach.y) * pull)
		draw_polyline(ring, PagePaper.MARKER_BLACK, 2.5, true)

	func _underline(cell: Rect2, day: int) -> void:
		var number: float = PagePaper.ui_font().get_string_size(str(day), HORIZONTAL_ALIGNMENT_LEFT, -1, PagePaper.SIZE_HEADING).x
		draw_polyline(PackedVector2Array([cell.position + Vector2(6.0, 31.0), cell.position + Vector2(10.0 + number * 0.5, 32.5),
				cell.position + Vector2(14.0 + number, 30.0)]), PagePaper.MARKER_BLACK, 2.0, true)

	## Every line written on a day: [{"text", "at" (where it starts, on its baseline), "size",
	## "rect"}], measured from the corner of the page. All of it is inside the day's own square.
	func lines_of(day: int) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		var cell: Rect2 = cell_of(day)
		if day == bill:
			_place(out, BILL_WORDS, cell.position + Vector2(BILL_LEFT, 3.0), 17)
		var fit: Dictionary = _fit(day)
		_place(out, fit["rows"] as PackedStringArray, cell.position + Vector2(INSET, WRITING_TOP), int(fit["size"]))
		return out

	## The words that found no room on their day.
	func left_out(day: int) -> PackedStringArray:
		return (notes.get(day, PackedStringArray()) as PackedStringArray).slice(int(_fit(day)["taken"]))

	## The largest writing that gets everything in. When even the smallest does not, as many
	## whole notes as there is room for.
	func _fit(day: int) -> Dictionary:
		var words: PackedStringArray = notes.get(day, PackedStringArray())
		for taken: int in range(words.size(), 0, -1):
			for hand_size: int in HAND_SIZES:
				var rows := PackedStringArray()
				var narrow: bool = true
				for note: String in words.slice(0, taken):
					for row: String in _rows_of(note, hand_size):
						narrow = narrow and _wide(row, hand_size) <= CELL.x - INSET * 2.0
						rows.append(row)
				if narrow and WRITING_TOP + _step(hand_size) * float(rows.size()) <= CELL.y - 3.0:
					return {"rows": rows, "size": hand_size, "taken": taken}
		return {"rows": PackedStringArray(), "size": HAND_SIZES[-1], "taken": 0}

	func _rows_of(note: String, hand_size: int) -> PackedStringArray:
		var rows := PackedStringArray()
		var row: String = ""
		for word: String in note.split(" ", false):
			var longer: String = word if row == "" else row + " " + word
			if row != "" and _wide(longer, hand_size) > CELL.x - INSET * 2.0:
				rows.append(row)
				longer = word
			row = longer
		if row != "":
			rows.append(row)
		return rows

	func _wide(text: String, hand_size: int) -> float:
		return PagePaper.hand_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, hand_size).x

	## From one line to the next. Handwriting in a small square stands close.
	func _step(hand_size: int) -> float:
		return float(hand_size)

	func _place(into: Array[Dictionary], rows: PackedStringArray, corner: Vector2, hand_size: int) -> void:
		var step: float = _step(hand_size)
		for index: int in rows.size():
			var top: Vector2 = corner + Vector2(0, step * float(index))
			into.append({"text": rows[index], "at": top + Vector2(0, step * 0.78), "size": hand_size,
					"rect": Rect2(top, Vector2(_wide(rows[index], hand_size), step))})

	func _write(written: Array[Dictionary], hand: Font, pen: RandomNumberGenerator) -> void:
		# No two days slant the same, but never so much that a word leaves its square.
		var slant: float = deg_to_rad(pen.randf_range(-1.4, 0.4))
		for line: Dictionary in written:
			draw_set_transform(line["at"] as Vector2, slant, Vector2.ONE)
			# Slanted writing goes thin on screen. A hair of outline gives the pen its weight back.
			draw_string_outline(hand, Vector2.ZERO, str(line["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(line["size"]), 1, PagePaper.MARKER_BLACK)
			draw_string(hand, Vector2.ZERO, str(line["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(line["size"]), PagePaper.MARKER_BLACK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
