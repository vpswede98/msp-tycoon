extends SceneTree
## Prints one afternoon at the black window as it looks on the screen, for somebody to read:
##   godot --headless --path . --script res://tests/cli_transcript.gd

const Desk := preload("res://tests/cli_desk.gd")

## What is typed. "?" at the end is the key, without Enter. A line that begins with "=" says what happens beside the window.
const TYPED: Array = [
	"= The switch from the auction. It is locked, and it has its old name.",
	"?", "show vlan brief", "enable", "siv", "enable", "Siv1998",
	"= Looking.",
	"?", "show ?", "show vlan brief", "show running-config interface fa0/24", "sh int status",
	"= A name of its own.",
	"configure terminal", "?", "hostname ?", "hostname Storgatan 4", "hostname 4711", "hostname Storgatan", "end",
	"= Restarted without being saved.",
	"reload", "", "enable", "Siv1998", "conf t", "host Storgatan", "do copy run start", "end", "reload", "no", "reload", "",
	"= Saved this time. Now a trunk, and two ports for ourselves.",
	"en", "Siv1998", "conf t", "vlan 60", "?", "name OUR OWN", "name OURS", "interface range fa0/17 - 18", "?", "switchport ?", "switchport mode access", "switchport access vlan 60",
	"int fa0/24", "sw trunk native vlan 60", "switchport mode trunk", "sw tr all vlan 60", "sw tr all vlan 1,60", "sw tr all vlan add 10,20", "do sh int trunk",
	"sw mo acc", "sw acc vlan 70", "no vlan 70", "do sh vlan br", "do sh int status", "end",
	"= A port that is shut, and a password of our own.",
	"conf t", "int ra fa0/19-20", "shutdown", "enable secret ?", "enable secret Garage 5", "do sh int status", "end", "wr", "show startup-config", "disable", "enable", "Siv1998", "enable", "Garage 5",
	"conf t", "no enable secret", "end", "show version",
	"= Ten lines that are wrong.",
	"shwo vlan brief", "show vlan breif", "co", "show", "hostname K24", "show vlan", "show mac address-table", "ping 192.168.1.1", "conf t", "interface fa0/25", "interface vlan 1", "no vlan 1", "vlan 1", "name Office", "enable password x", "enable secret 5 x",
	"int fa0/3", "description Wall", "switchport trunk allowed vlan 1,60", "end", "exit",
]


func _init() -> void:
	var desk: RefCounted = Desk.new()
	desk.from_the_auction()
	for line: String in TYPED:
		if line.begins_with("="):
			desk.screen.append_array(["", "        " + line, ""] as Array[String])
		elif line.ends_with("?"):
			desk.ask(line.left(-1))
		else:
			desk.type(line)
	desk.screen.append(desk.session.prompt())
	print("\n".join(desk.screen))
	quit()
