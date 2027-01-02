extends "res://tests/full_days_player.gd"
## January to the last 25th of April 2009 in one go, in one of four ways. Prints nothing: `lines` is what was on the screen and what was done, `problems` what was wrong, and `money`
## the cash at the end of every month. tests/spring_print.gd prints it and tests/test_spring_whole.gd judges it.

const WAYS: Dictionary = {
	"1": {"called": "homes first, Malin is hired", "plan": {}},
	"2": {"called": "the shop first, Dragan is hired", "plan": {"homes": "no", "shop": "wait", "shop_later": "first", "hire": "dragan", "rota": "jocke", "post": "keep"}},
	"3": {"called": "the shop first, nobody is hired, and 1 500 kr in the account on 7 January", "money": 1500, "plan": {"homes": "no", "shop": "wait", "shop_later": "first", "hire": "nobody", "rota": "player", "other": "first", "work": false}},
	"4": {"called": "no to everything that can be refused", "plan": {"shop": "no", "shop_later": "no", "roofs": false, "race": false, "other": "no", "work": false, "rota": "nobody", "bill": "off", "letter": false}},
}

var money: Array[Dictionary] = []
var lowest: Dictionary = {}
var _month: String = ""


func play_way(from: GameHost, way: String, until: int = -1) -> void:
	SpringPlayer.plan = SpringPlayer.FIRST_HOMES.merged(WAYS[way]["plan"], true)
	h = from
	if WAYS[way].has("money") and int(firm(h)["day"]) == Zeb.day_named("2009-01-07"):
		h._sim.firm.money = int(WAYS[way]["money"])
	_now = h.get_state()
	_show_mails()      # those that have been read long ago
	lines.clear()
	play_to(from, until if until > 0 else Zeb.day_named("2009-09-01"))
	_count()
	if until < 0 and not ThirdMonth.is_over(h._sim.firm):
		_problem("the story is not over on %s at %s" % [firm(h)["date"]["text"], _step()])


func _settle() -> String:
	_count()
	return super()


## The switch from the auction is set as well, if the save comes from somebody who left it on the counter.
func _act(step: String) -> void:
	if not GuideConsole.owns(step):
		super(step)
		return
	for done: String in (load("res://tests/console_player.gd") as GDScript).call("act", h, step) as PackedStringArray:
		_write("  " + done.replace("{", "(").replace("}", ")").replace("\"", ""))
		if done.begins_with("REFUSED"):
			_problem(done)


func _count() -> void:
	var now: Dictionary = {"day": int(firm(h)["day"]), "date": str(firm(h)["date"]["text"]), "money": int(firm(h)["money"]), "loan": int(firm(h)["loan"])}
	if save_to != "" and (money.is_empty() or int(now["day"]) != int(money[-1]["day"])):
		FileAccess.open(save_to + "_%03d.json" % now["day"], FileAccess.WRITE).store_string(JSON.stringify(h.to_save()))
	var month: String = str(now["date"]).get_slice(" ", 2)
	if month != _month:
		money.append(now)
		_month = month
	else:
		money[-1] = now
	if lowest.is_empty() or int(now["money"]) - int(now["loan"]) < int(lowest["money"]) - int(lowest["loan"]):
		lowest = now


func money_table() -> PackedStringArray:
	var out: PackedStringArray = []
	for one: Dictionary in money:
		out.append("  %-24s %7d kr, owed to Jocke %6d kr" % [one["date"], one["money"], one["loan"]])
	out.append("  lowest: %s, %d kr, owed to Jocke %d kr" % [lowest["date"], lowest["money"], lowest["loan"]])
	return out
