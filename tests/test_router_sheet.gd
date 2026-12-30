extends "res://tests/case.gd"
## Apply on the old router's sheet: both rows at once, against the real rules.

const Router := preload("res://ui/sheets/router_sheet.gd")
const M := "255.255.255.0"

var _sheet: Sheet


func _open(h: GameHost) -> void:
	_sheet = Router.new() as Sheet
	_sheet.call("open_router", device(h, "router"))
	_sheet.connect("apply_requested", func(port_name: String, ip: String, mask: String) -> void:
		var result: Dictionary = h.submit(SetRouterPortCommand.new(port_name, ip, mask))
		if bool(result["ok"]):
			_sheet.call("show_applied", device(h, "router"))
		else:
			_sheet.call("show_problem", port_name, str(result.get("field", "ip")), str(result["text"])))


func _edit(port_name: String, field: String) -> LineEdit:
	return ((_sheet.get("_rows") as Dictionary)[port_name] as Dictionary)[field] as LineEdit


func _type(first: String, second: String) -> void:
	_edit("eth0", "ip").text = first
	_edit("eth0", "mask").text = M
	_edit("eth1", "ip").text = second
	_edit("eth1", "mask").text = M
	_sheet.call("_on_apply")


func _are(h: GameHost, first: String, second: String, label: String) -> void:
	var ports: Dictionary = device(h, "router")["ports"]
	equal([ports["eth0"]["ip"], ports["eth1"]["ip"]], [first, second], label + ", on the router")
	equal([_edit("eth0", "ip").text, _edit("eth1", "ip").text], [first, second], label + ", on the sheet")


func test_both_ports_at_once() -> void:
	var h: GameHost = host()
	_open(h)
	_type("192.168.1.1", "192.168.2.1")
	_are(h, "192.168.1.1", "192.168.2.1", "both new")
	_type("192.168.2.1", "192.168.3.1")
	_are(h, "192.168.2.1", "192.168.3.1", "ETH 1 leaves first")
	_type("192.168.3.1", "192.168.2.1")
	_are(h, "192.168.3.1", "192.168.2.1", "they change places")
	_sheet.free()


func test_one_that_is_refused_does_not_take_the_other_with_it() -> void:
	var h: GameHost = host()
	_open(h)
	_type("192.168.1.300", "192.168.2.1")
	equal(device(h, "router")["ports"]["eth1"]["ip"], "192.168.2.1", "the good one is set")
	equal(_edit("eth0", "ip").text, "192.168.1.300", "the other stays as it was typed")
	var problems: Dictionary = _sheet.get("_problems")
	equal(problems.keys(), ["eth0"], "and the cross is on that port only")
	_type("192.168.2.7", "192.168.2.1")
	equal(device(h, "router")["ports"]["eth1"]["ip"], "192.168.2.1", "two ports on one network: the old one is kept")
	equal(_edit("eth0", "ip").text, "192.168.2.7", "and nothing typed is thrown away")
	_sheet.free()
