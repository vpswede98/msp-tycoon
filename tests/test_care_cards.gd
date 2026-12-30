extends "res://tests/case_care.gd"
## The card in the corner says what to click and what to look for, in five short lines at most. The rest is Jocke's.

const MOST := 5
const LONGEST: Dictionary = {"xray_ip": "192.168.100.120", "router": "the clinic's Tallnet R5", "inner": "the clinic's Tallnet R5", "asked": 15900, "opened": 15900, "source": "203.0.113.250", "astray": "192.168.100.120",
		"gateway": "192.168.100.254", "drive_date": "Wednesday 24 September", "amount": "3 200", "date": "Wednesday 24 September", "left": "", "no": 12, "port": 28500, "thing": "a machine on our server, fourteen nights",
		"made": "a machine on our server, fourteen nights", "thing_start": "Two disks that take turns", "disk": 51, "free": 12, "clinic_ip": "203.0.113.171", "wan": "203.0.113.158", "machine": "192.168.10.120", "free_port": 2222, "at": "16:45",
		"copy_place": "the computer in the treatment room", "from": "the computer in the treatment room", "from_start": "The computer in the treatment room", "ports": "ping, TCP 445 and TCP 5900", "old_ip": "192.168.100.120", "new_ip": "192.168.100.121",
		"things": "the card machine and the waiting room", "who": "Zeb", "off": 16, "off_where": "15 of the sixteen computers need working addresses.", "old_port": 22, "tomas_ip": "192.168.10.109", "tomas_home": "192.0.2.94", "places": "the school, the sawmill and Tomas", "how": "", "place": "the school",
		"go_date": "Monday 6 October", "box": "the box", "through": "the clinic's Tallnet S24", "asks": "1, 2, 3 or 4", "shut_ip": "192.0.2.44 and 192.0.2.46", "stellan": "192.0.2.150"}


func _rows(text: String) -> int:
	# As Hud._ready() makes it.
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Verdana", "Tahoma"])
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	const SIZE := 19
	var high: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, Hud.COLUMN - 30.0, SIZE, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y
	return roundi(high / font.get_height(SIZE))


func test_no_card_is_a_wall() -> void:
	var steps: Dictionary = OutWork.read_file("res://data/care_steps.json")["c1"]["steps"]
	var seen: int = 0
	for step_id: String in steps:
		for key: String in steps[step_id]:
			if key != "where" and not key.ends_with("_where"):
				continue
			var finds: Array = (steps[step_id] as Dictionary).keys().filter(func(one: String) -> bool: return one.ends_with("_find")).map(func(one: String) -> String: return str(steps[step_id][one]))
			for find: String in finds if not finds.is_empty() else [""]:
				var text: String = GuideCare.fill(str(steps[step_id][key]), LONGEST.merged({"left": find}, true))
				seen += 1
				check(not text.contains("{"), "%s %s is filled: %s" % [step_id, key, text])
				check(_rows(text) <= MOST, "%s %s takes %d lines: %s" % [step_id, key, _rows(text), text])
	check(seen > 60, "every card was looked at: %d" % seen)
