extends RefCounted
## One thing in the network, with everything it is set to: a PC, a switch, a router, the server or
## a machine on it, the fibre box, the ISP or a host on the internet. It goes by the name
## NetworkSim.SimDevice.

var id: String = ""
var name: String = ""
var kind: String = ""
## The place it stands in: "garage", or another from data/sites.json.
var site: String = "garage"
var model: String = ""
var gateway: int = -1
var dns: int = -1
var ports: Dictionary = {}  # port name -> SimPort
var port_order: PackedStringArray = PackedStringArray()
var present: bool = true
var stored: bool = false
## Lightning has been in it. It stands there with its cables in, and nothing on it works again.
var dead: bool = false
## True for the ISP and the hosts on the internet: not in the room, not in the state.
var outside: bool = false
var role: String = ""
# switch only: whether it can be told about VLANs, and those it has, [{"id", "name"}] by number.
var managed: bool = false
var vlans: Array[Dictionary] = []
## What its prompt says when somebody types to it, or "" for the name of its model.
var called: String = ""
## The numbers of the VLANs that spanning tree is turned off in, the lowest first. It is on in all the others.
var stp_off: Array[int] = []
## On a sheet in network mode only: the VLANs in which it has another number than the ordinary one when the switches choose where their tree begins, as in
## LabTree, and the ports that are in a group with others, as in LabBundle.
var tree_first: Dictionary = {}
var bundles: Dictionary = {}
# One that is only set by typing to it, see Console: whether its plug is in, whether nobody of ours has got in to it yet, and which computer
# the blue cable goes to, or "".
var plugged: bool = true
var locked: bool = false
var console_to: String = ""
## Its password as it stands in its settings, scrambled as in SecretWord, or "" for none. It is saved and forgotten like the rest of them.
var secret: String = ""
## Whoever types at it has given that password, and has not left since. False when there is none.
var let_in: bool = false
# nat_router only. The addresses inside are in `nets`, the one on the internet is on "wan".
# The LAN ports show the address of the network that has them whole.
var nets: Array[RouterNet] = []
var net_limit: int = 1
var lan_label: String = ""
var wan_mode: String = "none"
var wan_gateway: int = -1
var wan_leased: bool = false
var wan_from: String = ""  # the router that handed out the address on the internet side, "" for the ISP
## Outside the garage only, for a box that forgets: what was saved on it last, as in Sites.settings(), or {}.
var kept: Dictionary = {}
## Outside the garage only: when it was last without power, or -1.
var started_day: int = -1
var started_at: int = -1
## A customer's or our own computer: how many updates have been installed on it, and whether the last one still waits for a restart.
var patch: int = 0
var restart: bool = false
## Its own firewall, and what it lets in: "open" is [{"proto": "tcp" or "udp", "port": 0 for all of them, "from": "any", "near" for its own
## network, or an address}]. It says nothing about what the computer asks for itself.
var guard: Dictionary = {"on": false, "open": []}
## Something has got in to it that turns its files into rubbish. Only on a night at the clinic: see NightGuest.
var ill: bool = false
## nat_router only: "" for the password it came with, "own" for one nobody else knows. The word itself is never kept.
var password: String = ""
var extra_ip: int = -1  # a second address on the internet side, typed in by hand
var nat: bool = true
# nat_router only: what it lets in from outside.
var rules: Array[Dictionary] = []  # in order, each as in FirewallRule
var next_rule_id: int = 1
# nat_router only: the networks somebody has told it the way to, [{"id", "to", "mask", "via", "distance"}]. See Routes.
var routes: Array[Dictionary] = []
## True for a host that asks the network for its address. Only one that "chooses" can be given one by hand.
var auto: bool = false
# vm only: a machine on the server.
var on: bool = true
var memory: int = 0
var disk: int = 0
var system: String = ""
var web: bool = false
var customer: String = ""  # whose it is, or "" for nobody's yet
var vlan: int = 0  # the tag on what it sends and takes, 0 for none
## What it answers on, for a host on the internet or a thing outside the garage: [{"proto", "port"}].
var listens: Array = []
var info: Dictionary = {}


## Whether it has this VLAN. A port can be left in one that is gone, on a switch that lets it stay there.
func knows(id: int) -> bool:
	for known: Dictionary in vlans:
		if int(known["id"]) == id:
			return true
	return false
