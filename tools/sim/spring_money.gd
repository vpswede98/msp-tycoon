extends SceneTree
## Plays the spring's money from a save: who got us first, whether anybody works here, and what is answered when the other one writes. Prints the account on every 25th from
## January until Barbro has gone home with her cable. Nothing of the days themselves is played: January is set to have been done, and then the days go by. Tomas Hedlund's bill is
## left unpaid from January, so the account is a little lower than for whoever talks to him.
## Exits with 1 when somebody never gets to the end.
##
##   godot --headless --path . --script res://tools/sim/spring_money.gd -- <save.json>

const CASE := "res://tests/case_spring.gd"
const RICH := -1
const POOR := 1500
## [who gets us first, who works here, what the other one is told, what is in the account, and the price for the homes]
const WAYS: Array = [
	["homes", "malin", "no", RICH, [14000, 8000]], ["homes", "malin", "yes", RICH, [14000, 8000]],
	["shop", "malin", "no", RICH, []], ["shop", "malin", "yes", RICH, []],
	["homes", "malin", "no", POOR, [14000, 8000]], ["shop", "malin", "no", POOR, []],
	["homes", "nobody", "no", POOR, [14000, 8000]], ["shop", "nobody", "first", POOR, []],
	["", "malin", "yes", RICH, []], ["", "nobody", "no", RICH, []],
	["homes", "malin", "first", RICH, [3000, 4000]],
]
const LAST_DAYS := 260

var _case: RefCounted
var _path: String = ""
var _ok: bool = true


func _init() -> void:
	if OS.get_cmdline_user_args().is_empty():
		printerr("Give it a save: -- <save.json>")
		quit(1)
		return
	_path = OS.get_cmdline_user_args()[0]
	_case = (load(CASE) as GDScript).new()
	_case.call("spring_opened")
	var data: Dictionary = SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(_path)) as Dictionary)
	var share: PackedStringArray = OS.get_environment("SHARE").split("of") if OS.get_environment("SHARE") != "" else PackedStringArray(["1", "1"])
	for i: int in WAYS.size():
		if i % int(share[1]) == int(share[0]) - 1:
			_play(data, WAYS[i])
	_case = null
	quit(0 if _ok else 1)


func _play(data: Dictionary, way: Array) -> void:
	var h: GameHost = _case.call("host")
	if not h.load_save(data.duplicate(true)):
		print("the save does not load")
		_ok = false
		return
	var firm: Firm = h._sim.firm
	while firm.day < GameDate.day_of(2009, 1, 7):
		h._sim.end_day(firm.day + 1)
	SpringDays._begin(firm)
	if int(way[3]) != RICH:
		firm.money = int(way[3])
	_january(firm, way)
	_case.call("go", h, "garage")
	print("\nfirst %s, %s works here, the other one: %s, %d kr on 21 January" % [way[0] if way[0] != "" else "nobody", way[1], way[2], firm.money])
	print("  %-14s %6s %6s %7s %7s %7s %8s  %s" % ["", "in", "out", "once", "spent", "lent", "account", "counts"])
	var months: int = firm._months.size()
	for _day: int in LAST_DAYS:
		h._sim.end_day(firm.day + 1)
		_first_home(h)
		_answers(h._sim, str(way[2]))
		if firm._months.size() > months:
			months = firm._months.size()
			_print_month(firm)
		if ThirdMonth.is_over(firm):
			break
	if not ThirdMonth.is_over(firm):
		print("  >>>>>> it never ends")
		_ok = false
		print("  office page '%s', clinic off %s, walk in %s, zeb's call %s" % [firm.office.page, ClinicOutage.off(h._sim), firm.walk_in.to_save(), firm.zeb.call])
	var last: Dictionary = firm._months[-1]
	print("  ends on %s. Owed to Jocke: %d" % [GameDate.of(int(last["day"]))["text"], firm.loan])


## Wednesday 21 January: it is said who gets us first, and somebody has been chosen.
func _january(firm: Firm, way: Array) -> void:
	var its: SpringJob = firm.spring
	its.letters = {"homes": {"read": true, "said": [], "answer": "wait"}, "shop": {"read": true, "said": [], "answer": "first" if way[0] == "shop" else "april"}}
	its.note = SpringJob.NO_NOTE
	its.hired = str(way[1])
	if way[1] != "nobody":
		firm.staff.hired = str(way[1])
		firm.staff.since = firm.day + 7
		firm.staff.hours = 10
	its.first = str(way[0])
	its.envelope["result"] = "won" if way[0] == "homes" else "lost_dear"
	if way[0] == "homes":
		its.envelope["once"] = way[4][0]
		its.envelope["monthly"] = way[4][1]
	firm.day = its.open_day
	its.come_to(SpringJob.OVER, firm.day)
	if OwnPay.can_choose(firm):
		OwnPay._begin(firm)
		OwnPay.of(firm)["answer"] = OwnPay.YES
	if way[0] != "" and way[1] != "nobody" and firm.school.contract == "each":
		firm.school.contract = "month"


## The first home as when the player only looks in: it is left as it is, and Jocke does the rest after two days of that. So it is a home the other days can read.
func _first_home(h: GameHost) -> void:
	if HomeDay.is_the_morning(h._sim.firm):
		for command: NetCommand in [VisitHomeCommand.new(), LeaveHomeCommand.new()]:
			var answer: Dictionary = h.submit(command)
			if not bool(answer["ok"]):
				print("  >>>>>> the first home: %s" % answer)
				_ok = false


func _answers(sim: NetworkSim, line: String) -> void:
	var firm: Firm = sim.firm
	if OtherOne.is_open(firm):
		var its: Dictionary = OtherOne.of(firm)
		its["read"] = true
		its["once"] = 24000 if str(its["who"]) == "homes" else 9500
		its["monthly"] = 8700 if str(its["who"]) == "homes" else 6200
		var said: Dictionary = OtherOne.hear(sim, str(its["who"]), "price" if line == "yes" else line)
		if str(said["topic"]).contains("dear"):
			print("  >>>>>> too dear")
		if OwnPay.can_choose(firm):
			OwnPay._begin(firm)
			OwnPay.of(firm)["answer"] = OwnPay.YES
	if not ThirdMonth.open_call(firm).is_empty():
		var who: String = str(ThirdMonth.open_call(firm)["who"])
		ThirdMonth.hear(firm, who, "")
		ThirdMonth.hear(firm, who, "work_yes")
	if ThirdMonth.is_today(firm):
		ThirdMonth.note_talk(sim, "last_yes")
		ThirdMonth.note_talk(sim, "last_nothing")


func _print_month(firm: Firm) -> void:
	var month: Dictionary = firm._months[-1]
	var sums: Dictionary = {"once": 0, "spent": 0, "lent": 0}
	for line: Dictionary in month["lines"]:
		var kr: int = int(line["amount"])
		if str(line["kind"]) == Firm.ONCE:
			sums["once" if kr > 0 else "spent"] += absi(kr)
		elif str(line["kind"]) == Firm.JOCKE:
			sums["lent"] += kr
	print("  %-14s %6d %6d %7d %7d %7d %8d  %s" % ["25 " + str(month["month"]), month["in"], month["out"], sums["once"], sums["spent"], sums["lent"], firm.money, OwnPay.said_of(OwnPay.of(firm), int(month["day"]))])
