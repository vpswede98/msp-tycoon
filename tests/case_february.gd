extends "res://tests/case_home_day.gd"
## Base for the tests of February. done(who, way) gives a host the evening after the first home was done in one of WAYS, and paper_day(who, way) one on the morning the paper
## is written.

const TWO := "krakvilan"
const THREE := "lindvreten"
const BEST: Dictionary = {"outside": "look", "inside": "look", "visitors": "look", "apart": "same", "alarm": "look", "lift": "leave"}
const PUT_UP: Array = [["air", "high"], ["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"]]
## Every way of having done the first home, each a function below: why the paper can't be written from it, and what of the numbers is different.
const WAYS: Dictionary = {
	"plain": ["", {}],
	"jocke": ["", {}],
	"lift": ["", {"lift": 77}],
	"lift_unasked": ["", {"lift": 77}],
	"router_in_office": ["", {"tag": 0, "hole": 0, "port": "lan3"}],
	"over_the_old": ["", {"tag": 0, "hole": 0, "port": "lan3"}],
	"port_two": ["", {"tag": 0, "hole": 0, "port": "lan2", "guests": "172.16.5"}],
	"other_tag": ["", {"tag": 7, "hole": 5, "guests": "192.168.7"}],
	"other_lends": ["", {"first": 120, "last": 150}],
	"guests_apart": ["", {"guests": "10.9.8"}],
	"everything_moved": ["", {}],
	"other_numbers": ["numbers", {}],
	"router_254": ["numbers", {}],
	"lends_none": ["lends", {}],
	"away": ["", {}],
}


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_PREDELETE:
		Standard.forced = -1


func done(who: String = "malin", way: String = "plain") -> GameHost:
	var key: String = "february_%s_%s" % [who, way]
	if not _kept.has(key):
		var h: GameHost
		if way == "jocke":
			h = morning(who)
			for _time: int in 2:
				does(h, VisitHomeCommand.new())
				does(h, LeaveHomeCommand.new())
				if not HomeDay.is_over(h._sim.firm):
					does(h, EndDayCommand.new())
		elif way == "away":
			h = morning(who)
			for _day: int in 2:
				does(h, EndDayCommand.new(h._sim.firm.day + 1))      # nobody of ours has ever been there
		else:
			h = there(who, EVERYTHING, ["lift"] if way == "lift" else [])
			call("_way_" + way, h)
			equal(wrong(h), [], way + ": the first home works")
			for id: String in ["box", "switch", "air"]:
				day(h)["at"][id] = str(day(h)["at"][id]) if str(day(h)["at"][id]) != "" else "shelf"
			moment(h, "show")
			does(h, LeaveHomeCommand.new())
		check(HomeDay.is_over(h._sim.firm), "%s with %s: the first home is done" % [way, who])
		_kept[key] = JSON.stringify(h.to_save())
	spring_opened()
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % key)
	return out


func paper_day(who: String = "malin", way: String = "plain") -> GameHost:
	var h: GameHost = done(who, way)
	until_paper(h)
	return h


func until_paper(h: GameHost, days: int = 30) -> void:
	go(h, "garage")
	for _day: int in days:
		if StandardDay.is_on(h._sim.firm):
			return
		does(h, EndDayCommand.new())
	check(false, "the paper never comes: %s" % firm(h)["date"]["text"])


func how(h: GameHost) -> Dictionary:
	return firm(h)["standard"]


func place(h: GameHost, site: String) -> Dictionary:
	return (how(h)["places"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == site)[0]


func faults(h: GameHost, site: String) -> Array:
	return Standard.checks(h._sim, site).filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return str(one["id"]))


func writes(h: GameHost, lines: Dictionary) -> void:
	does(h, MakeStandardCommand.new(lines) if h._sim.firm.standard.version() == 0 else ChangeStandardCommand.new(lines))


func sends(h: GameHost, site: String) -> Dictionary:
	return does(h, UseStandardCommand.new(site, StandardDay.goes(h._sim.firm)))


func best(with: Dictionary = {}) -> Dictionary:
	return BEST.merged(with, true)


# ---------------------------------------------------------------------------
# Ways of having done it

func _put_up(h: GameHost, pieces: Array = PUT_UP) -> void:
	moment(h, "call_alarm")
	for pair: Array in pieces:
		works(h, pair[0], pair[1])


func _way_plain(h: GameHost) -> void:
	_put_up(h)
	plain(h)


func _way_lift(h: GameHost) -> void:
	_put_up(h, PUT_UP + [["lift", "line"]])
	plain(h, true)


func _way_lift_unasked(h: GameHost) -> void:
	_way_lift(h)


func _way_router_in_office(h: GameHost) -> void:
	_put_up(h, [["box", "office"], ["through", "pipe"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["air", "radio_socket"]])
	for pair: Array in [["ha_fibre/lan", "ha_run1/lift"], ["ha_run1/office", "ha_box/wan"], ["ha_box/lan1", "ha_old/8"], ["ha_box/lan2", "ha_run2/office"], ["ha_run2/lift", "ha_switch/1"], ["ha_switch/3", "ha_alarm/eth0"],
			["ha_box/lan3", "ha_panel/c4"], ["ha_panel/r4", "ha_air/lan1"]]:
		plug(h, pair[0], pair[1])
	sets_router(h)
	visitors_net(h, "lan3", 0)


func _way_over_the_old(h: GameHost) -> void:
	_put_up(h, [["box", "shelf"], ["through", "pipe"], ["switch", "over"], ["alarm", "line"], ["air", "radio"]])
	for pair: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_run1/lift"], ["ha_run1/office", "ha_switch/8"], ["ha_box/lan2", "ha_alarm/eth0"], ["ha_box/lan3", "ha_air/lan1"]]:
		plug(h, pair[0], pair[1])
	sets_router(h)
	visitors_net(h, "lan3", 0)


func _way_port_two(h: GameHost) -> void:
	_way_plain(h)
	_no_visitors(h)
	pull(h, "ha_air/lan1")
	plug(h, "ha_air/lan1", "ha_box/lan2")
	_visitors(h, "172.16.5", "lan2", 0)


func _way_other_tag(h: GameHost) -> void:
	_way_plain(h)
	_no_visitors(h)
	does(h, RemoveVlanCommand.new("ha_switch", 30))
	pull(h, "ha_air/lan1")
	plug(h, "ha_air/lan1", "ha_switch/5")
	does(h, SetVlanCommand.new("ha_switch", 7, "Guests"))
	does(h, SetPortVlanCommand.new("ha_switch", "5", "access", 7))
	does(h, SetPortVlanCommand.new("ha_switch", "1", "trunk", 1, [7]))
	_visitors(h, "192.168.7", "lan1", 7)


func _way_guests_apart(h: GameHost) -> void:
	_way_plain(h)
	_no_visitors(h)
	_visitors(h, "10.9.8", "lan1", 30)


func _way_other_lends(h: GameHost) -> void:
	_way_plain(h)
	does(h, SetDhcpCommand.new("ha_box", true, "192.168.10.120", "192.168.10.150"))


func _way_everything_moved(h: GameHost) -> void:
	_put_up(h, [["box", "shelf"], ["through", "pipe"], ["switch", "beside"], ["alarm", "line"], ["air", "radio_socket"]])
	for pair: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_run1/lift"], ["ha_run1/office", "ha_switch/1"], ["ha_switch/2", "ha_old/8"], ["ha_box/lan2", "ha_alarm/eth0"], ["ha_air/lan1", "ha_panel/r4"], ["ha_panel/c4", "ha_switch/6"]]:
		plug(h, pair[0], pair[1])
	sets_router(h)
	does(h, SetVlanCommand.new("ha_switch", 30, "Visitors"))
	does(h, SetPortVlanCommand.new("ha_switch", "6", "access", 30))
	does(h, SetPortVlanCommand.new("ha_switch", "1", "trunk", 1, [30]))
	visitors_net(h, "lan1", 30)


func _way_other_numbers(h: GameHost) -> void:
	_way_plain(h)
	_renumber(h, "10.0.5", "1", "10.0.5.1")


func _way_router_254(h: GameHost) -> void:
	_way_plain(h)
	_renumber(h, "192.168.10", "254", "192.168.10.254")


func _way_lends_none(h: GameHost) -> void:
	_way_plain(h)
	does(h, SetDhcpCommand.new("ha_box", false))


func _renumber(h: GameHost, net: String, router: String, gateway: String) -> void:
	does(h, SetRouterLanCommand.new("ha_box", net + "." + router, MASK))
	does(h, SetDhcpCommand.new("ha_box", true, net + ".100", net + ".150"))
	var number: int = 10
	for id: String in ["ha_office", "ha_day", "ha_medicine", "ha_print", "ha_alarm"]:
		does(h, SetPcAddressCommand.new(id, "%s.%d" % [net, number], MASK, gateway))
		number += 1
	for rule: Dictionary in Standard.rules_for(h._sim, "sippbacken", "alarm"):
		does(h, RemoveRuleCommand.new("ha_box", int(rule["id"])))
	opens(h, "alarm", 5200, net + ".14")


func _no_visitors(h: GameHost) -> void:
	does(h, RemoveRouterNetCommand.new("ha_box", h._sim.dev("ha_box").nets[-1].id))


func _visitors(h: GameHost, net: String, port: String, tag: int) -> void:
	does(h, SetRouterNetCommand.new("ha_box", 0, {"name": "Guests", "ip": net + ".1", "mask": MASK, "port": port, "tag": tag, "dhcp": {"on": true, "first": net + ".100", "last": net + ".200"}}))
	var id: int = h._sim.dev("ha_box").nets[-1].id
	if h._sim.dev("ha_box").nets[-1].reach.has(RouterNet.FIRST):
		does(h, SetReachCommand.new("ha_box", id, RouterNet.FIRST, false))
	if h._sim.dev("ha_box").nets[0].reach.has(id):
		does(h, SetReachCommand.new("ha_box", RouterNet.FIRST, id, false))
