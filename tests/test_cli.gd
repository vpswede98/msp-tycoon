extends "res://tests/case.gd"
## The black window: what can be typed at a switch's own prompt, and what it answers. Somebody who has never seen one gets on with the
## question mark alone. Somebody who has done this for ten years types what the hands know, and is told the truth.

const SwitchDesk := preload("res://tests/cli_desk.gd")
const MARK := "% Invalid input detected at '^' marker."
const SHORT := "% Incomplete command."
const ROUNDS := 25
const PASSWORDS: Array[String] = ["Siv1998", "x", "5 blank 5"]
## How to get to each mode from a switch that has just been opened.
const WAYS: Dictionary = {
	"user": [], "admin": ["enable"], "config": ["enable", "configure terminal"], "vlan": ["enable", "configure terminal", "vlan 10"],
	"port": ["enable", "configure terminal", "interface FastEthernet0/3"], "range": ["enable", "configure terminal", "interface range FastEthernet0/5 - 6"],
}
## Something to put in each hole.
const FILLED: Dictionary = {"<vlan>": "10", "<vlans>": "1,10", "<word>": "Nora", "<secret>": "Nora 5", "<port>": "FastEthernet0/2", "<ports>": "FastEthernet0/1 - 4"}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Rings.forced = -1


func _desk(lines: Array = [], words: CliWords = null) -> SwitchDesk:
	var desk: SwitchDesk = SwitchDesk.new(words)
	desk.types(lines)
	return desk


## A desk in this mode, with VLAN 10 and 20 made and port 3 a trunk or not.
func _at(mode: String, trunk: bool = false, words: CliWords = null) -> SwitchDesk:
	var desk: SwitchDesk = SwitchDesk.new(words)
	desk.take(_two_vlans(trunk))
	desk.fresh()
	desk.types(WAYS[mode] as Array)
	return desk


func _two_vlans(trunk: bool = false) -> Dictionary:
	var set_to: Dictionary = {"called": "", "vlans": [{"id": 1, "name": ""}, {"id": 10, "name": "Servers"}, {"id": 20, "name": ""}], "ports": {}}
	for port: int in range(1, 25):
		set_to["ports"][str(port)] = {"trunk": false, "vlan": 1, "allowed": []}
	if trunk:
		for port: String in ["3", "5", "6"]:
			set_to["ports"][port] = {"trunk": true, "vlan": 1, "allowed": [10, 20]}
	return set_to


# ---------------------------------------------------------------------------
# Getting on with the question mark alone

## Whatever the question mark offers can be typed, leads on, and ends in a line that the switch follows.
func test_all_that_the_question_mark_shows_works() -> void:
	var tried: int = 0
	for mode: String in WAYS:
		var trunk: bool = mode in ["port", "range"]
		var paths: Array[String] = [""]
		while not paths.is_empty():
			var line: String = paths.pop_back()
			var desk: SwitchDesk = _at(mode, trunk)
			for row: String in desk.ask(line):
				check(row.length() <= 80, "%s: '%s' fits in the window" % [mode, row])
				if not row.begins_with("  ") or row.begins_with("   "):
					continue
				var word: String = row.strip_edges().get_slice("  ", 0)
				check(row.strip_edges().length() > word.length(), "%s: '%s%s' says what it is" % [mode, line, word])
				if word == "Enter":
					tried += 1
					var said: Array[String] = desk.type(line)
					check(_is_fine(said) or line.contains("access vlan") or line.contains("vlan remove"), "%s: '%s' is followed: %s" % [mode, line, str(said)])
					continue
				if word in ["-", ","]:
					continue
				var hole: String = _hole_for(desk, word)
				if hole == "<line>" or word == "do":
					paths.append_array(["do show vlan brief ", "do reload "] as Array[String])
				else:
					paths.append(line + str(FILLED.get(hole, word)) + " ")
	check(tried > 45, "a good number of lines were found: %d" % tried)


func _hole_for(desk: SwitchDesk, shown: String) -> String:
	for hole: String in FILLED:
		if str((CliWords.new().data["holes"] as Dictionary)[hole]) == shown:
			return hole
	return ""


func _is_fine(lines: Array[String]) -> bool:
	return not lines.any(func(line: String) -> bool: return line.begins_with("%"))


func test_the_first_minute() -> void:
	var desk: SwitchDesk = SwitchDesk.new()
	desk.from_the_auction()
	equal(desk.session.prompt(), "DYGNET>", "it has its old name")
	var first: String = "\n".join(desk.ask(""))
	check(first.contains("  enable") and first.contains("  exit") and not first.contains("show"), "while it is locked only what works is shown: " + first)
	equal(desk.type("show vlan brief"), ["% Type enable first."] as Array[String], "and what does not says what is missing")
	desk.type("enable")
	equal(desk.session.prompt(), "Password: ", "it asks")
	equal(desk.type("siv1998"), ["% That is not the password. Type enable to try again."] as Array[String], "the host's own words")
	equal(desk.session.prompt(), "DYGNET>", "and it waits again")
	desk.type("enable")
	desk.type("Siv1998")
	equal(desk.session.prompt(), "DYGNET#", "in")
	desk.type("disable")
	equal(desk.session.prompt(), "DYGNET>", "out")
	desk.type("enable")
	equal(desk.session.prompt(), "Password: ", "it asks every time")
	desk.type("Siv1998")
	equal(desk.type("enable"), [] as Array[String], "but not of somebody who is in")
	equal(desk.session.prompt(), "DYGNET#", "who stays where they are")


func test_question_mark_after_letters_and_after_a_blank() -> void:
	var desk: SwitchDesk = _at("admin")
	equal(desk.ask("co"), ["configure  copy"] as Array[String], "directly after letters: the words that begin like that")
	equal(desk.ask("sh"), ["show"] as Array[String], "one")
	equal(desk.ask("show vlan"), ["vlan"] as Array[String], "a whole word")
	equal(desk.ask("show vlan "), ["  brief  one line for each VLAN, with its ports"] as Array[String], "after a blank: what can follow")
	equal(desk.ask("sho xy"), ["        ^", MARK] as Array[String], "nothing begins like that")
	equal(desk.ask("c "), ["% Ambiguous command: \"c\""] as Array[String], "which of them is meant is not known")
	desk = _at("config")
	check(desk.ask("switchport ")[1] == MARK, "what belongs to a port is not here")
	equal(desk.ask("interface fa0/"), ["  FastEthernet0/1  port 1. The last one is FastEthernet0/24"] as Array[String], "in the middle of a port")
	check("\n".join(desk.ask("vlan ")).contains("There are now: 1,10,20"), "which VLANs there are")
	equal(desk.ask("vlan 1"), ["  <1-4094>  its number. There are now: 1,10,20"] as Array[String], "in the middle of a number")
	desk = _at("port")
	equal(desk.ask("vl"), ["vlan"] as Array[String], "what works for the whole switch is found from a port too")
	equal([desk.ask("no v"), desk.ask("no vlan 1")[0].strip_edges().get_slice(" ", 0)], [["vlan"] as Array[String], "<1-4094>"], "also after no")
	check("\n".join(desk.ask("no ")).contains("  shutdown") and not "\n".join(desk.ask("no ")).contains("vlan"), "but what belongs to the port is shown")
	equal(desk.type("switchport ?")[0].strip_edges().get_slice(" ", 0), "mode", "a question mark that came with the line is the same key")


# ---------------------------------------------------------------------------
# Short words and Tab

## Every word of every command, cut down to the letters that no other word there begins with, is the same command. One letter less is not.
func test_every_word_can_be_shortened_as_far_as_it_is_the_only_one() -> void:
	var words := CliWords.new()
	words.port_count = 24
	var cut: int = 0
	for mode: String in ["locked", "user", "admin", "config", "vlan", "port", "range", "do"]:
		for raw: Variant in words.data["commands"] as Array:
			var entry: Dictionary = raw as Dictionary
			if not (entry["modes"] as Array).has(mode) or str(entry["line"]) == "do <line>":
				continue
			var parts: PackedStringArray = str(entry["line"]).split(" ")
			var least := PackedStringArray()
			for i: int in parts.size():
				if parts[i].begins_with("<"):
					least.append(str(FILLED[parts[i]]))
					continue
				var beside: PackedStringArray = words.next_parts(words.read(_line(parts, i), mode), false)
				var letters: int = 1
				while CliWords.beginning(beside, parts[i].left(letters)) != PackedStringArray([parts[i]]):
					letters += 1
				if letters > 1:
					cut += 1
					var blurred: Dictionary = words.read(_line(parts, i) + parts[i].left(letters - 1), mode)
					equal(blurred["wrong"], "ambiguous", "%s: one letter less of '%s' in '%s'" % [mode, parts[i], entry["line"]])
				least.append(parts[i].left(letters))
			var out: Dictionary = words.read(" ".join(least), mode)
			equal(words.command_in(out), entry["does"], "%s: '%s' is '%s'" % [mode, " ".join(least), entry["line"]])
			equal(words.command_in(words.read(" ".join(least).to_upper(), mode)), entry["does"], "in capitals too")
	check(cut > 10, "words that begin alike were tried: %d" % cut)


func _line(parts: PackedStringArray, count: int) -> String:
	var out: String = ""
	for part: String in parts.slice(0, count):
		out += str(FILLED.get(part, part)) + " "
	return out


func test_tab_writes_the_word_out() -> void:
	var desk: SwitchDesk = _at("admin")
	for pair: Array in [["sh", "show "], ["show ru", "show running-config "], ["sh ru", "sh running-config "], ["co", "co"], ["xy", "xy"], ["show ", "show "], ["", ""], ["conf", "configure "], ["show running-config interface fa", "show running-config interface FastEthernet0/"]]:
		equal(desk.tab(str(pair[0])), pair[1], "admin: '%s'" % pair[0])
	desk = _at("port")
	for pair: Array in [["sw", "switchport "], ["switchport tr", "switchport trunk "], ["vl", "vlan "], ["interface F", "interface FastEthernet0/"], ["no v", "no vlan "], ["no sh", "no shutdown "], ["no sp", "no spanning-tree "], ["int r", "int range "], ["interface range fas", "interface range FastEthernet0/"], ["do sh", "do show "], ["do", "do "]]:
		equal(desk.tab(str(pair[0])), pair[1], "port: '%s'" % pair[0])


# ---------------------------------------------------------------------------
# What the hands know

## [where, what is typed, what it answers]. "" is a line that is simply done, and a number is how far in the mark stands.
const HANDS: Array = [
	["user", "en", ""],
	["user", "sh vlan br", "VLAN Name"],
	["user", "sh run", 7],
	["admin", "conf t", "Enter configuration commands, one per line.  End with CNTL/Z."],
	["admin", "sh run", "Building configuration..."],
	["admin", "show run int fa0/3", "Building configuration..."],
	["admin", "sh start", "Nothing is saved. Without power it forgets everything."],
	["admin", "sh int tr", "No port is a trunk."],
	["admin", "sh int status", "Port      Status       Vlan"],
	["admin", "copy run start", "Saved. It remembers this without power now."],
	["admin", "wr mem", "Saved. It remembers this without power now."],
	["admin", "wr", "Saved. It remembers this without power now."],
	["admin", "write", "Saved. It remembers this without power now."],
	["admin", "wr t", "% This model does not know \"terminal\" here. Type show running-config."],
	["admin", "wr er", "% This model does not know \"erase\" here. The button on the front empties it."],
	["admin", "sh vlan", "% This model wants one more word. Type show vlan brief."],
	["admin", "sh int", "% This model wants one more word. Type show interfaces status."],
	["admin", "sh vlan id 10", "% This model does not know \"id\" here."],
	["user", "sh ver", "Tallnet K24, 24 ports"],
	["admin", "sh ver", "Tallnet K24, 24 ports"],
	["admin", "sh ip int br", "% This model does not know \"ip\" here. It has no address of its own."],
	["admin", "sh mac address-table", "% This model does not know \"mac\" here."],
	["admin", "sh cdp nei", "% This model does not know \"cdp\" here."],
	["admin", "sh int fa0/3", "% This model does not know \"FastEthernet\" here."],
	["admin", "ping 192.168.1.1", "% This model does not know \"ping\" here. It has no address of its own."],
	["admin", "term len 0", "% This model does not know \"terminal\" here. Everything is always shown at once."],
	["admin", "erase startup-config", "% This model does not know \"erase\" here. The button on the front empties it."],
	["admin", "sh run | inc vlan", "% This model does not know \"|\" here."],
	["admin", "shwo ver", 6],
	["admin", "vlan 30", 4],
	["config", "host SW1", ""],
	["config", "vlan 30", ""],
	["config", "no vlan 20", ""],
	["config", "int fa0/5", ""],
	["config", "interface fastethernet 0/5", ""],
	["config", "int range fa0/1 - 8", ""],
	["config", "int range fa0/1 - 3 , fa0/7 - 8", ""],
	["config", "int range fa0/1-8", ""],
	["config", "int ra fa0/9 - 12", ""],
	["config", "int ra fa 0/9 -12 , fa0/20", ""],
	["config", "int range fa0/1-3,fa0/7-8", ""],
	["config", "int range fa0/1--8", 28],
	["config", "int vlan 1", "% This model does not know \"vlan\" here. It has no address of its own."],
	["config", "int gi0/1", "% This model does not know \"GigabitEthernet\" here. Its ports are FastEthernet0/1 to FastEthernet0/24."],
	["config", "ip default-gateway 192.168.1.1", "% This model does not know \"ip\" here. It has no address of its own."],
	["config", "ena sec cisco", ""],
	["config", "no ena sec", ""],
	["config", "enable password cisco", "% This model does not know \"password\" here. Type enable secret."],
	["config", "no enable password", "% This model does not know \"password\" here. Type no enable secret."],
	["config", "enable secret level 5 cisco", "% This model does not know \"level 5\" here."],
	["config", "no hostname", "% This model does not know \"no hostname\" here."],
	["config", "line con 0", "% This model does not know \"line\" here."],
	["config", "do sh vlan br", "VLAN Name"],
	["config", "do conf t", 17],
	["config", "sh vlan br", 13],
	["config", "no span vl 1", ""],
	["config", "spanning-tree vlan 77", ""],
	["config", "no spanning-tree vlan 4095", "% A VLAN has a number from 1 to 4094."],
	["config", "no spanning-tree", SHORT],
	["config", "spanning-tree mode rapid-pvst", "% This model does not know \"mode\" here."],
	["config", "spanning-tree vlan 1 priority 4096", "% This model does not know \"priority\" here."],
	["config", "spann vlan 1 root primary", "% This model does not know \"root\" here."],
	["admin", "sh spanning-tree", "% This model wants one more word."],
	["admin", "sh spanning-tree vlan 4095", "There is no VLAN 4095."],
	["vlan", "name Kitchen", ""],
	["vlan", "name Two Words", 26],
	["vlan", "name", SHORT],
	["vlan", "int fa0/3", ""],
	["port", "switchport mode access", ""],
	["port", "sw acc vl 10", ""],
	["port", "switchport access vlan 30", "There was no VLAN 30, so it has been made."],
	["port", "sw mode trunk", ""],
	["port", "switchport trunk native vlan 10", "% Fa0/3 is not a trunk. Type switchport mode trunk first."],
	["port", "switchport trunk encapsulation dot1q", "% This model does not know \"encapsulation\" here. It knows only one kind of tag."],
	["port", "shut", ""],
	["port", "no shut", ""],
	["range", "sh", ""],
	["range", "no sh", ""],
	["config", "shut", 13],
	["port", "desc Wall 3", "% This model does not know \"description\" here."],
	["port", "spanning-tree portfast", "% This model does not know \"spanning-tree portfast\" here."],
	["port", "no spanning-tree vlan 1", ""],
	["port", "ip address 192.168.1.2 255.255.255.0", "% This model does not know \"ip\" here. Its ports have no addresses."],
	["port", "vlan 10", ""],
	["trunk", "sw tr nat vlan 20", ""],
	["trunk", "sw tr all vlan 1,10-20", ""],
	["trunk", "sw tr all vlan 1,10", ""],
	["trunk", "sw tr all vlan rem 20", ""],
	["trunk", "sw tr all vlan 10,20", "% VLAN 1 goes without a tag on Fa0/3, so it has to be in the list."],
	["trunk", "sw tr all vlan all", "% This model does not know \"all\" here. Give the numbers."],
	["trunk", "sw acc vlan 10", "% Fa0/3 is a trunk. Type switchport mode access first."],
	["range", "sw mode acc", ""],
	["range", "sw acc vlan 20", ""],
]


func test_what_the_hands_know() -> void:
	check(HANDS.size() >= 40, "forty lines and more")
	Rings.forced = 0
	equal(_at("admin").type("sh spanning-tree"), ["% This model does not know \"spanning-tree\" here."] as Array[String], "without rings there is nothing to show")
	Rings.forced = 1
	for one: Array in HANDS:
		var trunk: bool = one[0] == "trunk"
		var desk: SwitchDesk = _at("port" if trunk else str(one[0]), trunk)
		var said: Array[String] = desk.type(str(one[1]))
		var label: String = "%s: '%s'" % [one[0], one[1]]
		if one[2] is int:
			equal(said, [" ".repeat(int(one[2])) + "^", MARK] as Array[String], label + ": the mark stands under the right letter")
		elif str(one[2]).is_empty():
			equal(said, [] as Array[String], label)
		else:
			check(" ".join(said).begins_with(str(one[2])), "%s: expected '%s', got '%s'" % [label, one[2], " ".join(said)])


func test_the_mark_stands_under_the_first_wrong_letter() -> void:
	# What is typed, and the letter that is wrong counted from 0.
	for one: Array in [["shwo vlan brief", 2], ["show vlan breif", 12], ["show vlan brief please", 16], ["  show  vlam", 11], ["xshow", 0], ["showx", 4], ["show running-config interface fa0/25", 34],
			["show running-config interface fe0/1", 31], ["show running-config interface fa1/1", 32], ["show running-config interface fa0/1x", 35], ["copy running-config startup-confog", 32]]:
		var desk: SwitchDesk = _at("admin")
		equal(desk.type(str(one[0])), [" ".repeat("K24#".length() + int(one[1])) + "^", MARK] as Array[String], "'%s'" % one[0])
	for one: Array in [["vlan ten", 5], ["vlan 10,20", 7], ["interface range fa0/8 - 4", 24], ["interface range fa0/1 - fa0/4", 24], ["interface range fa0/1 fa0/4", 22], ["hostname my switch", 12], ["do show vlam", 11]]:
		var desk: SwitchDesk = _at("config")
		equal(desk.type(str(one[0])), [" ".repeat("K24(config)#".length() + int(one[1])) + "^", MARK] as Array[String], "'%s'" % one[0])


func test_too_short_and_not_finished() -> void:
	for one: Array in [["admin", "co"], ["admin", "show v ", "show v"], ["config", "e"], ["port", "s"]]:
		equal(_at(str(one[0])).type(str(one[1])), ["%% Ambiguous command: \"%s\"" % str(one[1]).strip_edges()] as Array[String], "'%s'" % one[1])
	for one: Array in [["admin", "show"], ["admin", "copy running-config"], ["admin", "configure"], ["config", "vlan"], ["config", "interface"], ["config", "interface fa"], ["config", "interface fa0/"], ["config", "interface range fa0/1 -"],
			["config", "interface range fa0/1 - 3 ,"], ["config", "hostname"], ["config", "do"], ["port", "switchport access vlan"], ["port", "no vlan"]]:
		equal(_at(str(one[0])).type(str(one[1])), [SHORT] as Array[String], "'%s'" % one[1])


# ---------------------------------------------------------------------------
# What it asks the host for

func test_nothing_is_sent_when_nothing_changes() -> void:
	var desk: SwitchDesk = _at("config")
	for line: String in ["", "   ", "! a remark", "hostname K24", "vlan 10", "name Servers", "interface fa0/3", "switchport mode access", "switchport access vlan 1", "interface range fa0/1 - 24", "switchport mode access", "no shutdown", "spanning-tree vlan 1", "no enable secret"]:
		equal(desk.type(line), [] as Array[String], "'%s'" % line)
		equal(desk.sent, [], "'%s' asks for nothing" % line)
	desk = _at("port", true)
	for line: String in ["switchport mode trunk", "switchport trunk native vlan 1", "switchport trunk allowed vlan 1,10,20", "switchport trunk allowed vlan add 10", "switchport trunk allowed vlan remove 30"]:
		equal(desk.type(line), [] as Array[String], "'%s'" % line)
		equal(desk.sent, [], "'%s' asks for nothing" % line)


func test_a_range_goes_together_and_all_or_nothing() -> void:
	var desk: SwitchDesk = _at("config")
	desk.types(["interface range fa0/1 - 8", "switchport access vlan 10"])
	equal(desk.sent.size(), 1, "one command for eight ports")
	equal(desk.sent[0], {"command": "SetPortsVlan", "device_id": "switch", "ports": ["1", "2", "3", "4", "5", "6", "7", "8"], "mode": "access", "vlan": 10, "allowed": []}, "with all of them")
	desk.types(["interface fa0/4", "switchport mode trunk", "interface range fa0/1 - 8"])
	var before: Dictionary = desk.settings()
	equal(desk.type("switchport access vlan 20"), ["% Fa0/4 is a trunk. Type switchport mode access first."] as Array[String], "one of them is a trunk")
	equal(desk.sent, [], "so nothing is sent")
	equal(desk.settings(), before, "and nothing has changed")
	# Trunks with different lists stay different.
	desk.types(["interface fa0/5", "switchport mode trunk", "switchport trunk allowed vlan 1,20", "vlan 30", "interface range fa0/4 - 5", "switchport trunk allowed vlan add 30"])
	equal(desk.settings()["ports"]["4"]["allowed"], [10, 20, 30], "the first")
	equal(desk.settings()["ports"]["5"]["allowed"], [20, 30], "the second")


func test_the_vlan_is_never_changed_behind_the_players_back() -> void:
	var desk: SwitchDesk = _at("port")
	desk.types(["switchport access vlan 10", "switchport mode trunk"])
	equal(desk.settings()["ports"]["3"], {"trunk": true, "vlan": 1, "allowed": [10, 20]}, "a new trunk carries all there are, and VLAN 1 has no tag")
	desk.types(["switchport trunk native vlan 20"])
	equal(desk.settings()["ports"]["3"], {"trunk": true, "vlan": 20, "allowed": [1, 10]}, "VLAN 1 stays on it, with a tag")
	desk.type("switchport trunk allowed vlan remove 10")
	equal(" ".join(desk.type("switchport trunk native vlan 10")), "% Fa0/3 does not carry VLAN 10. Type switchport trunk allowed vlan add 10 first.", "not in the list")
	equal(desk.type("switchport mode access"), ["In VLAN 1 now: Fa0/3."] as Array[String], "what it is after that is said")
	equal(desk.settings()["ports"]["3"], {"trunk": false, "vlan": 1, "allowed": []}, "and so it is")
	desk.types(["switchport access vlan 10", "interface fa0/4", "switchport mode trunk", "switchport trunk native vlan 10"])
	var before: Dictionary = desk.settings()["ports"]
	equal(" ".join(desk.type("no vlan 10")), "VLAN 10 is gone. These ports are still in it, and nothing gets through them: Fa0/3. VLAN 10 is gone. What comes without a tag is still put in it, and gets no further, on: Fa0/4.", "a VLAN that goes leaves its ports where they are, and that is said too")
	equal([before["3"], before["4"]], [{"trunk": false, "vlan": 10, "allowed": []}, {"trunk": true, "vlan": 10, "allowed": [1, 20]}], "these two")
	equal(desk.settings()["ports"], before, "and so they are")
	equal(desk.type("no vlan 20"), [] as Array[String], "nothing is said about a VLAN without ports of its own")


func test_the_host_has_the_last_word() -> void:
	var desk: SwitchDesk = _at("config")
	equal(desk.type("vlan 5000"), ["% A VLAN has a number from 1 to 4094."] as Array[String], "its own sentence")
	equal(desk.session.prompt(), "K24(config)#", "and one stays where one was")
	equal(desk.type("no vlan 1"), ["% VLAN 1 is built in. It can't be removed, and it keeps its name."] as Array[String], "VLAN 1")
	equal(desk.type("hostname 4711"), ["% A name has 1 to 20 letters a-z, digits and hyphens, and begins with a letter."] as Array[String], "a name")
	for id: int in range(100, 121):
		desk.type("vlan %d" % id)
	check(not _is_fine(desk.type("vlan 121")), "24 is as many as it holds")
	desk.types(["exit", "interface fa0/1"])
	check(not _is_fine(desk.type("switchport access vlan 300")), "there is no room for another")
	equal(desk.settings()["ports"]["1"]["vlan"], 1, "so the port stays where it was")
	desk = _at("vlan")
	desk.type("no vlan 10")
	equal(desk.session.prompt(), "K24(config)#", "one cannot stay in a VLAN that is gone")
	var other: SwitchDesk = SwitchDesk.new(null, "s24v")
	other.type("enable")
	check(" ".join(other.type("copy running-config startup-config")).contains("keeps every change as soon as it is made"), "a switch that saves by itself says so")
	equal(other.type("show startup-config")[1], "hostname S24V", "and starts with what it has")
	other.type("reload")
	equal(other.screen[-1], "Press Enter to restart it. Type no to leave it running.", "nothing can be lost")


# ---------------------------------------------------------------------------
# Modes, names, saving

func test_in_and_out_of_the_modes() -> void:
	var desk: SwitchDesk = SwitchDesk.new()
	for step: Array in [["enable", "K24#"], ["enable", "K24#"], ["configure terminal", "K24(config)#"], ["vlan 10", "K24(config-vlan)#"], ["interface fa0/1", "K24(config-if)#"], ["interface range fa0/1 - 2", "K24(config-if-range)#"],
			["exit", "K24(config)#"], ["exit", "K24#"], ["conf t", "K24(config)#"], ["vlan 10", "K24(config-vlan)#"], ["vlan 20", "K24(config-vlan)#"], ["end", "K24#"], ["disable", "K24>"]]:
		desk.type(str(step[0]))
		equal(desk.session.prompt(), step[1], "after '%s'" % step[0])
		check(not desk.closed, "still there after '%s'" % step[0])
	desk.type("exit")
	check(desk.closed, "exit from the first one leaves the switch")


func test_it_forgets_what_was_not_saved() -> void:
	var desk: SwitchDesk = SwitchDesk.new()
	desk.from_the_auction()
	desk.types(["enable", "Siv1998", "conf t", "hostname Nora"])
	equal(desk.session.prompt(), "Nora(config)#", "the new name at once")
	desk.type("end")
	equal(desk.type("reload")[0], "Not everything is saved. What is not saved will be lost.", "it says so first")
	equal(desk.session.prompt(), "Proceed with reload? [confirm]", "and asks")
	equal(desk.type("no"), ["It was not restarted."] as Array[String], "no")
	equal(desk.session.prompt(), "Nora#", "still running")
	desk.types(["reload", ""])
	equal(desk.session.prompt(), "DYGNET>", "the old name is back")
	desk.types(["enable", "Siv1998", "conf t", "hostname Nora", "end", "copy running-config startup-config"])
	equal(desk.type("reload").size(), 1, "nothing can be lost now")
	desk.type("yes")
	equal(desk.session.prompt(), "Nora>", "the new name stays")


func test_no_power_no_answer() -> void:
	var desk: SwitchDesk = _at("config")
	desk.box_state()["powered"] = false
	desk.session.see(desk.state())
	check(not desk.session.is_alive(), "it is dead")
	equal(desk.session.prompt(), "", "nothing waits")
	equal(desk.type("show vlan brief"), [] as Array[String], "nothing answers")
	equal(desk.ask(""), [] as Array[String], "nor to a question mark")
	desk.fresh()
	desk.session.see(desk.state())
	equal(desk.session.prompt(), "K24>", "and it begins from the beginning")
	desk.session.see({"devices": {}})
	equal(desk.session.prompt(), "", "somebody has carried it away")


# ---------------------------------------------------------------------------
# What it prints

func test_the_old_firm() -> void:
	var desk: SwitchDesk = SwitchDesk.new()
	desk.from_the_auction()
	check(not JSON.stringify(desk.state()).contains("VARDHEM"), "while it is locked nobody is told")
	desk.types(["enable", "Siv1998"])
	equal(desk.type("show vlan brief"), [
		"VLAN Name                             Status    Ports",
		"---- -------------------------------- --------- -------------------------------",
		"1    default                          active    Fa0/17, Fa0/18, Fa0/19, Fa0/20",
		"                                                Fa0/21, Fa0/22, Fa0/23",
		"10   KONTOR                           active    Fa0/1, Fa0/2, Fa0/3, Fa0/4",
		"                                                Fa0/5, Fa0/6",
		"20   VARDHEM                          active    Fa0/7, Fa0/8, Fa0/9, Fa0/10",
		"                                                Fa0/11, Fa0/12",
		"30   KLOCKOR                          active    Fa0/13, Fa0/14",
		"40   HAMNEN                           active    Fa0/15",
		"50   GNALLSPIKEN                      active    Fa0/16",
		"99   JOUR                             active    Fa0/24",
	] as Array[String], "who they were")


## Somebody at the old firm turned something off. It stands among the settings, where anybody can read it, and nothing is said about it.
func test_spanning_tree_in_one_vlan() -> void:
	var desk: SwitchDesk = SwitchDesk.new()
	desk.from_the_auction()
	check(not JSON.stringify(desk.state()).contains("stp_off"), "while it is locked nobody is told")
	desk.types(["enable", "Siv1998"])
	var lines: Array[String] = desk.type("show running-config")
	var from: int = lines.find("!")
	equal(lines.slice(from, from + 8), ["!", "hostname DYGNET", "!", "enable secret 5 " + SecretWord.scramble("Siv1998"), "!", "no spanning-tree vlan 1", "!", "vlan 10"], "after the name, and before the VLANs")
	equal(desk.type("show startup-config").slice(0, 8), lines.slice(from, from + 8), "and in what it starts with")
	desk.types(["configure terminal", "interface fa0/3", "spanning-tree vlan 1"])
	equal(desk.session.prompt(), "DYGNET(config)#", "it is about the whole switch, so one has left the port")
	equal(desk.settings()["stp_off"], [], "on again")
	check(not " ".join(desk.type("do show running-config")).contains("spanning"), "what is on is not printed")
	desk.types(["no spanning-tree vlan 30", "no spanning-tree vlan 4", "no spanning-tree vlan 30"])
	equal(desk.settings()["stp_off"], [4, 30], "each once, the lowest first, also for a VLAN that is not there")
	desk.types(["end", "reload", "yes"])
	equal(desk.settings()["stp_off"], [1], "nobody saved it, so it is off in VLAN 1 again")


func test_the_settings_as_they_are_printed() -> void:
	var desk: SwitchDesk = _at("config")
	desk.types(["interface fa0/2", "switchport access vlan 10", "interface fa0/3", "switchport mode trunk", "switchport trunk native vlan 20", "end"])
	var lines: Array[String] = desk.type("show running-config")
	equal(lines[0], "Building configuration...", "the first line")
	var from: int = lines.find("!")
	equal(lines[from - 1], "Current configuration : %d bytes" % "\n".join(lines.slice(from)).length(), "the size is the real one")
	equal(lines.slice(from, from + 18), ["!", "hostname K24", "!", "vlan 10", " name Servers", "!", "vlan 20", "!", "interface FastEthernet0/1", "!", "interface FastEthernet0/2", " switchport mode access", " switchport access vlan 10",
			"!", "interface FastEthernet0/3", " switchport mode trunk", " switchport trunk native vlan 20", " switchport trunk allowed vlan 1,10,20"], "the settings")
	equal(lines[-1], "end", "the last line")
	equal(desk.type("show running-config interface fa0/2").slice(2), ["Current configuration : 82 bytes", "!", "interface FastEthernet0/2", " switchport mode access", " switchport access vlan 10", "end"], "one port alone")


func test_trunks_and_ports_in_columns() -> void:
	var desk: SwitchDesk = _at("admin", true)
	equal(desk.type("show interfaces trunk"), ["Set as a trunk, but nothing answers at the other end: Fa0/3, Fa0/5, Fa0/6."] as Array[String], "nobody at the other end")
	desk.box_state()["ports"]["3"]["lit"] = true
	desk.box_state()["ports"]["4"]["lit"] = true
	equal(desk.type("show interfaces trunk"), [
		"Port        Mode             Encapsulation  Status        Native vlan",
		"Fa0/3       on               802.1q         trunking      1",
		"",
		"Port        Vlans allowed on trunk",
		"Fa0/3       1,10,20",
		"",
		"Port        Vlans allowed and active in management domain",
		"Fa0/3       1,10,20",
		"",
		"Set as a trunk, but nothing answers at the other end: Fa0/5, Fa0/6.",
	] as Array[String], "one that has")
	equal(desk.type("show interfaces status").slice(0, 6), [
		"Port      Status       Vlan",
		"Fa0/1     notconnect   1",
		"Fa0/2     notconnect   1",
		"Fa0/3     connected    trunk",
		"Fa0/4     connected    1",
		"Fa0/5     notconnect   trunk",
	], "every port")


## What show running-config prints, typed line by line into a switch as it came from the factory, makes the same switch.
func test_the_settings_typed_in_again_give_the_same_switch() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1998
	var trunks: int = 0
	for turn: int in ROUNDS:
		var first: SwitchDesk = SwitchDesk.new()
		first.take(_any_settings(rng))
		first.fresh()
		first.type("enable")
		for word: String in PASSWORDS:
			if SecretWord.fits(word, str(first.settings().get("secret", ""))):
				first.type(word)
		var printed: Array[String] = first.type("show running-config")
		var second: SwitchDesk = _desk(["enable", "configure terminal"])
		for line: String in printed.slice(printed.find("!")):
			var said: Array[String] = second.type(line)
			check(said.is_empty(), "turn %d: '%s' is taken: %s" % [turn, line, str(said)])
		equal(second.settings(), first.settings(), "turn %d: the same switch" % turn)
		second.fresh()
		equal(second.session.prompt(), str(first.settings()["called"]) + "#", "and out of the settings again")
		equal(second.type("show running-config"), printed, "turn %d: and it prints the same" % turn)
		for port: String in first.settings()["ports"]:
			trunks += int(bool(first.settings()["ports"][port]["trunk"]))
	check(trunks > ROUNDS, "trunks were among them: %d" % trunks)


func _any_settings(rng: RandomNumberGenerator) -> Dictionary:
	var names: PackedStringArray = ["", "Servers", "Guest-network", "KONTOR", "10", "end", "Lager&bod", "Who?", "!"]
	var ids: Array[int] = [1]
	for i: int in rng.randi_range(0, 23):
		var id: int = rng.randi_range(2, 30) if rng.randf() < 0.6 else rng.randi_range(2, 4094)
		if not ids.has(id):
			ids.append(id)
	ids.sort()
	var out: Dictionary = {"called": ["DYGNET", "a", "Nora-2", "S24V"][rng.randi_range(0, 3)], "vlans": [] as Array[Dictionary], "ports": {}}
	for id: int in ids:
		(out["vlans"] as Array).append({"id": id, "name": names[rng.randi_range(0, names.size() - 1)] if id != 1 else ""})
	for port: int in range(1, 25):
		var trunk: bool = rng.randf() < 0.3
		var there: Array[int] = ids.duplicate()
		if trunk and rng.randf() < 0.3:
			there.append(4090)  # one that has been taken away, or was never made
		var vlan: int = there[rng.randi_range(0, there.size() - 1)]
		var allowed: Array[int] = []
		allowed.assign(there.filter(func(id: int) -> bool: return trunk and id != vlan and rng.randf() < 0.5))
		out["ports"][str(port)] = {"trunk": trunk, "vlan": vlan, "allowed": allowed}
		if rng.randf() < 0.2:
			out["ports"][str(port)]["shut"] = true
	if rng.randf() < 0.5:
		out["stp_off"] = [1, 7, 4094].slice(0, rng.randi_range(1, 3))
	if rng.randf() < 0.5:
		out["secret"] = SecretWord.scramble(PASSWORDS[rng.randi_range(0, 2)])
	return out


# ---------------------------------------------------------------------------
# The list itself

## Each command can be taken out of data/cli.json alone. Then it is not shown and not followed, and everything else goes on.
func test_every_command_can_be_taken_out() -> void:
	var whole: Dictionary = CliWords.new().data
	for at: int in (whole["commands"] as Array).size():
		var less: Dictionary = whole.duplicate(true)
		var gone: Dictionary = (less["commands"] as Array).pop_at(at) as Dictionary
		for mode: String in WAYS:
			var desk: SwitchDesk = _at(mode, true, CliWords.new(less))
			var parts: PackedStringArray = str(gone["line"]).split(" ")
			desk.ask("")
			desk.ask(parts[0] + " ")
			desk.tab(parts[0].left(2))
			if (gone["modes"] as Array).has(mode) and str(gone["line"]) != "do <line>" and not str(gone["line"]) in WAYS[mode]:
				var typed: String = _line(parts, parts.size()).strip_edges()
				desk.type(typed)
				var words := CliWords.new(less)
				words.port_count = 24
				check(words.command_in(words.read(typed, mode)) != str(gone["does"]) or str(gone["does"]) == "save", "%s: '%s' is gone" % [mode, typed])


func test_every_word_has_a_text_and_every_does_is_known() -> void:
	var words := CliWords.new()
	var texts: Dictionary = words.data["words"] as Dictionary
	var code: String = FileAccess.get_file_as_string("res://sim/cli/cli_session.gd")
	for raw: Variant in words.data["commands"] as Array:
		var entry: Dictionary = raw as Dictionary
		var path: String = ""
		for part: String in str(entry["line"]).split(" "):
			path = (path + " " + part).strip_edges()
			check(texts.has(path) or path == "do <line>", "'%s' has a text" % path)
			check(not part.begins_with("<") or (words.data["holes"] as Dictionary).has(part), "%s has a form to be shown in" % part)
		for mode: String in entry["modes"]:
			check((words.data["modes"] as Dictionary).has(mode), "%s is a mode" % mode)
		check(code.contains("\"%s\"" % entry["does"]) or entry["does"] == "do", "'%s' is something the switch can do" % entry["does"])
	for raw: Variant in words.data["lacks"] as Array:
		for line: Variant in (raw as Dictionary)["lines"] as Array:
			for mode: String in (raw as Dictionary)["modes"]:
				check(words.command_in(words.read(str(line), mode)).is_empty(), "%s: '%s' is not something it has after all" % [mode, line])
