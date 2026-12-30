extends "res://tests/case_care.gd"
## What the sheets of the autumn work out by themselves.

const ServerWindow := preload("res://ui/pc_screen/server_window.gd")


## A list of ports is understood however it is written, and what cannot be a port is said with its own word.
func test_ports_are_read_as_people_write_them() -> void:
	var tcp: Callable = func(port: int) -> Dictionary: return {"proto": "tcp", "port": port}
	for text: String in ["104", " 104 ", "TCP 104", "tcp104", "104,", "104, 104"]:
		equal(Router5Sheet.read_ports(text), {"ports": [tcp.call(104)]}, text)
	equal(Router5Sheet.read_ports("80 443,udp 53"), {"ports": [tcp.call(80), tcp.call(443), {"proto": "udp", "port": 53}]}, "a space for a comma")
	for wrong: Array in [["", "ports_none"], [" , ", "ports_none"], ["TCP", "ports_word"], ["0", "ports_range"], ["65536", "ports_range"], ["99999999999999999999", "ports_range"]]:
		equal(Router5Sheet.read_ports(wrong[0]).get("problem", ""), wrong[1], "\"%s\"" % wrong[0])
	var words: Dictionary = OutWork.read_file("res://data/place_pages.json")["router"]
	for key: String in ["ports_none", "ports_word", "ports_range"]:
		check(words.has(key), key + " has its line")


## The clinic is somebody to make a machine for from the evening of the copies, and not a day before. What the window offers, the host takes.
func test_the_clinic_gets_a_machine_from_the_third_evening() -> void:
	for evening: int in [1, 2, 3, 4]:
		var h: GameHost = at(evening)
		var offered: bool = ServerWindow.owners([], firm(h)).any(func(one: Dictionary) -> bool: return one["id"] == "clinic")
		equal(offered, evening >= 3, "evening %d" % evening)
		var reply: Dictionary = h.submit(CreateMachineCommand.new("records", 128, 20, "barkbat", "192.168.10.20", "255.255.255.0", "192.168.10.1", "clinic"))
		equal(bool(reply["ok"]), offered, "evening %d: the host says the same" % evening)
	equal(ServerWindow.owners([{"id": "micke", "name": "Micke"}], {}), [{"id": "micke", "name": "Micke"}], "before the autumn it is as it was")


## Everything the shop sells for the clinic has a sentence about what it is.
func test_every_thing_for_the_clinic_is_described() -> void:
	var words: Dictionary = OutWork.read_file("res://data/shop.json")["words"]["items"]
	for id: String in ["r5w", "disk_usb", "disk_usb_2"]:
		check(str(words.get(id, "")) != "", id)


## What is to stand on the label is on a yellow note beside the label maker. It has room for the longest name and lies on nothing else.
func test_our_name_and_number_are_beside_the_label_maker() -> void:
	var h: GameHost = at(3)
	var sheet := LabelSheet.new()
	sheet._state = h.get_state()
	equal(Array(sheet.note_lines()), [str(firm(h)["name"]), OURS], "our name and our number")
	sheet.free()
	for line: String in [OURS, "WWWWWWWWWWWWWWWWWWWWWWWW"]:
		check(Pen.width_of(line, LabelSheet.note_letters(line), "pen") <= LabelSheet.NOTE.size.x - LabelSheet.NOTE_EDGE * 2.0, line + " has room")
	var lies: Rect2 = Transform2D(deg_to_rad(LabelSheet.NOTE_LEAN), LabelSheet.NOTE.position) * Rect2(Vector2.ZERO, LabelSheet.NOTE.size)
	var list: Rect2 = Transform2D(deg_to_rad(-0.9), LabelSheet.LIST.position) * Rect2(Vector2.ZERO, LabelSheet.LIST.size)
	check(LabelSheet.DOOR.encloses(lies), "it is on the door: %s" % lies)
	for other: Rect2 in [list, LabelSheet.MAKER, Rect2(LabelSheet.TAPE_AT, Vector2(LabelSheet.TAPE_WIDE, 100))]:
		check(not lies.intersects(other), "%s does not lie on %s" % [lies, other])


## What each system is for stands in the form, all three at once, each on one line.
func test_the_systems_can_be_compared() -> void:
	var tahoma := SystemFont.new()
	tahoma.font_names = PackedStringArray(["Tahoma", "Verdana"])
	var lines: Array = (OutWork.read_file("res://data/server.json")["systems"] as Array).map(func(one: Dictionary) -> String: return str(one["line"]))
	equal(lines.size(), 3, "three systems")
	for line: String in lines:
		check(line != "" and lines.count(line) == 1, "it says something of its own: " + line)
		var wide: float = tahoma.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, ServerWindow.SYSTEM_LETTERS).x
		check(wide <= 504.0 - ServerWindow.SYSTEM_AT, "%s takes %d" % [line, wide])
