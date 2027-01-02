class_name Console
extends RefCounted
## The black window, as far as the switch at the other end of its cable is concerned. The Tallnet K24 has no page: it is set by typing to it, over
## the flat blue cable in its CONSOLE socket. It keeps what was saved on it and forgets the rest when its power goes, and the one we get was
## somebody else's, with their settings and their password still in it.
##
## What it is set to is in its SimDevice, and what can be typed is in sim/cli/. Nothing of this is in the game before is_open().
## docs/CONSOLE_BUILD.md is the contract.

## Under "saves" in data/devices.json: a model that only keeps what somebody tells it to keep, by typing it.
const COMMAND := "command"
const LONGEST := 20
## Characters in a password.
const LONGEST_SECRET := 25
## In Firm.seen, written by the engine itself. The switch has come back from having its plug out with a name we gave it.
const CAME_BACK := "k24_came_back"
## It has come back without the name we gave it, because nobody saved it.
const FORGOT := "k24_forgot"
## It has asked somebody for a password. Before that nobody knows that it wants one.
const ASKED := "k24_asked"
## It has been put back in its carton, which empties it like everything else.
const PACKED := "k24_packed"

## For the tests: 1 opens it, 0 shuts it, and -1 leaves it to data/site_work.json.
static var forced: int = -1


## Whether there is anything to type to a switch on in this game yet.
static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_console", false))


## True for a model that is only set by typing to it.
static func is_typed(sim: NetworkSim, device: NetworkSim.SimDevice) -> bool:
	return str((sim._models.get(device.model, {}) as Dictionary).get("saves", "")) == COMMAND


## 1 to 20 letters, digits and hyphens, and a letter first.
static func is_name(text: String) -> bool:
	return RegEx.create_from_string("\\A[A-Za-z][A-Za-z0-9-]{0,%d}\\z" % (LONGEST - 1)).search(text) != null


## A name somebody of ours has given it: not the old firm's, and not none.
static func is_ours(called: String) -> bool:
	return called != "" and called.to_upper() != str(old_firm()["called"]).to_upper()


## Name, password and settings of the firm that had it before.
static func old_firm() -> Dictionary:
	return OutWork.read_file(CliWords.PATH)["old_firm"]


## 1 to 25 letters, digits, signs and blanks, without a blank at either end: nobody would see that one.
static func is_password(text: String) -> bool:
	return RegEx.create_from_string("\\A[!-~](?:[ -~]{0,%d}[!-~])?\\z" % (LONGEST_SECRET - 2)).search(text) != null


## Whether this is the password the switch had when it came, as it stands in its settings.
static func is_old_secret(secret: String) -> bool:
	return SecretWord.fits(CliSession.old_password(), secret)


## What a port can be in, or carry. A switch that is typed to takes a VLAN it does not have, and holds nothing back until there is one.
static func takes_vlan(sim: NetworkSim, device: NetworkSim.SimDevice, vlan: int) -> bool:
	return vlan >= 1 and vlan <= NetworkSim.VLAN_MAX if is_typed(sim, device) else device.knows(vlan)


## How many VLANs there is room for, on the switch and in the list of a trunk.
static func room_for(sim: NetworkSim, device: NetworkSim.SimDevice) -> int:
	return int((sim._models[device.model] as Dictionary).get("vlans", 1))


# ---------------------------------------------------------------------------
# What it is set to

## Everything a switch is set to, as plain values, in the form CliShow.settings() has.
static func settings(device: NetworkSim.SimDevice) -> Dictionary:
	var ports: Dictionary = {}
	for port_name: String in device.port_order:
		var port: NetworkSim.SimPort = device.ports[port_name] as NetworkSim.SimPort
		ports[port_name] = {"trunk": port.trunk, "vlan": port.vlan, "allowed": Array(port.allowed.duplicate(), TYPE_NIL, "", null)}
		if port.shut:
			ports[port_name]["shut"] = true
	var out: Dictionary = {"called": device.called, "vlans": Array(device.vlans.duplicate(true), TYPE_NIL, "", null), "ports": ports}
	out.merge(_only_some(device))
	return out


## What stands in the settings, in the state and in the save only when there is any: the VLANs without spanning tree, and the password.
static func _only_some(device: NetworkSim.SimDevice) -> Dictionary:
	var out: Dictionary = {}
	if not device.stp_off.is_empty():
		out["stp_off"] = Array(device.stp_off.duplicate(), TYPE_NIL, "", null)
	if not device.tree_first.is_empty():
		out["tree_first"] = LabTree.first_to_plain(device)
	if not device.bundles.is_empty():
		out["bundles"] = LabBundle.to_plain(device)
	if device.secret != "":
		out["secret"] = device.secret
	if device.ports.has(LabVlanIp.OWN) and not LabVlanIp.own_to_plain(device).is_empty():
		out["own"] = LabVlanIp.own_to_plain(device)
	return out


## Numbers of VLANs from outside, each once and the lowest first. Returns null when they are anything else.
static func _numbers(raw: Variant) -> Variant:
	if not raw is Array:
		return null
	var out: Array[int] = []
	for one: Variant in raw as Array:
		var id: int = NetworkSim._whole(one)
		if id < 1 or id > NetworkSim.VLAN_MAX or (not out.is_empty() and id <= out[-1]):
			return null
		out.append(id)
	return out


## The same for one that nobody has ever told anything.
static func blank(device: NetworkSim.SimDevice) -> Dictionary:
	var ports: Dictionary = {}
	for port_name: String in device.port_order:
		ports[port_name] = {"trunk": false, "vlan": 1, "allowed": []}
	return {"called": "", "vlans": [{"id": 1, "name": str(device.info.get("vlan_name", ""))}], "ports": ports}


## Settings from outside as settings() would give them, or {} when no command could have set the switch so. VLAN 1 has the name it always has,
## also in a game from when it could be given another.
static func tidy(sim: NetworkSim, device: NetworkSim.SimDevice, raw: Dictionary) -> Dictionary:
	if not (raw.get("called", null) is String and raw.get("vlans", null) is Array and raw.get("ports", null) is Dictionary) \
			or (str(raw["called"]) != "" and not is_name(str(raw["called"]))):
		return {}
	var known: Array[int] = []
	var vlans: Array = []
	for one: Variant in raw["vlans"] as Array:
		if not one is Dictionary or not (one as Dictionary).get("name", null) is String:
			return {}
		var id: int = NetworkSim._whole((one as Dictionary).get("id", null))
		if id < 1 or id > NetworkSim.VLAN_MAX or (not known.is_empty() and id <= known[-1]) or str(one["name"]).length() > int(sim._net_values().get("name_max", 20)):
			return {}
		known.append(id)
		vlans.append({"id": id, "name": str(one["name"]) if id != 1 else str(device.info.get("vlan_name", ""))})
	if not known.has(1) or known.size() > room_for(sim, device) or (raw["ports"] as Dictionary).size() != device.port_order.size():
		return {}
	var ports: Dictionary = {}
	for port_name: String in device.port_order:
		var port: Dictionary = raw["ports"][port_name] if (raw["ports"] as Dictionary).get(port_name, null) is Dictionary else {}
		if not (port.get("trunk", null) is bool and port.get("allowed", null) is Array and port.get("shut", false) is bool) \
				or not takes_vlan(sim, device, NetworkSim._whole(port.get("vlan", null))) or (port["allowed"] as Array).size() >= room_for(sim, device):
			return {}
		var allowed: Array = []
		for one: Variant in port["allowed"] as Array:
			var id: int = NetworkSim._whole(one)
			if not bool(port["trunk"]) or not takes_vlan(sim, device, id) or id == int(port["vlan"]) or (not allowed.is_empty() and id <= int(allowed[-1])):
				return {}
			allowed.append(id)
		ports[port_name] = {"trunk": bool(port["trunk"]), "vlan": int(port["vlan"]), "allowed": allowed}
		if bool(port.get("shut", false)):
			ports[port_name]["shut"] = true
	var off: Variant = _numbers(raw.get("stp_off", []))
	if off == null or not _is_secret(raw.get("secret", "")):
		return {}
	var out: Dictionary = {"called": str(raw["called"]), "vlans": vlans, "ports": ports}
	if not (off as Array).is_empty():
		out["stp_off"] = Array(off as Array, TYPE_NIL, "", null)
	if str(raw.get("secret", "")) != "":
		out["secret"] = str(raw["secret"])
	if raw.has("own"):
		out["own"] = LabVlanIp.tidy_own(sim, device, raw["own"])
		if (out["own"] as Dictionary).is_empty():
			return {}
	if raw.has("tree_first"):
		out["tree_first"] = LabTree.tidy(sim, raw["tree_first"])
		if (out["tree_first"] as Dictionary).is_empty():
			return {}
	if raw.has("bundles"):
		out["bundles"] = LabBundle.tidy(sim, device, raw["bundles"])
		if (out["bundles"] as Dictionary).is_empty():
			return {}
	return out


## A password as it stands in the settings, or "" for none.
static func _is_secret(raw: Variant) -> bool:
	return raw is String and (str(raw) == "" or SecretWord.is_one(str(raw)))


## Set a switch to what settings() gave. Returns false when no command could have set it so, and then nothing has changed.
static func take_settings(sim: NetworkSim, device: NetworkSim.SimDevice, kept: Dictionary) -> bool:
	var wanted: Dictionary = tidy(sim, device, kept)
	if wanted.is_empty():
		return false
	device.called = str(wanted["called"])
	device.vlans.assign(wanted["vlans"] as Array)
	device.stp_off.assign(wanted.get("stp_off", []) as Array)
	device.secret = str(wanted.get("secret", ""))
	LabTree.take(device, wanted.get("tree_first", {}) as Dictionary)
	LabBundle.put(device, wanted.get("bundles", {}) as Dictionary)
	LabVlanIp.take_own(device, wanted.get("own", {}) as Dictionary)
	for port_name: String in device.port_order:
		var port: NetworkSim.SimPort = device.ports[port_name] as NetworkSim.SimPort
		port.trunk = bool(wanted["ports"][port_name]["trunk"])
		port.vlan = int(wanted["ports"][port_name]["vlan"])
		port.allowed.assign(wanted["ports"][port_name]["allowed"] as Array)
		port.shut = bool((wanted["ports"][port_name] as Dictionary).get("shut", false))
	return true


## The second-hand switch when it is put on the counter: with its plug out, and with all that the old firm had in it. One that has been
## in its carton since we got it is empty.
static func as_it_came(sim: NetworkSim, device: NetworkSim.SimDevice) -> void:
	device.plugged = false
	if sim.firm.has_seen(PACKED):
		return
	take_settings(sim, device, CliSession.old_firm(device.port_order.size()))
	device.kept = settings(device)
	device.locked = true


# ---------------------------------------------------------------------------
# Its power

## The plug goes in or out. What nobody saved is gone at once when it is pulled.
static func set_plug(sim: NetworkSim, device_id: String, on: bool) -> void:
	sim.dev(device_id).plugged = on
	Sites.restart_one(sim, device_id, sim.firm.day, sim.firm.clock)


## The button on its front: it forgets the old firm, their password and everything else, and starts.
static func empty(sim: NetworkSim, device_id: String) -> void:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	device.kept = {}
	device.locked = false
	device.secret = ""
	device.called = ""  # nobody wonders afterwards where a name went that was thrown away
	Sites.restart_one(sim, device_id, sim.firm.day, sim.firm.clock)


## Sites calls this when one of these has been without power. It has the settings it starts with, and was called `before` until now.
static func note_start(sim: NetworkSim, device: NetworkSim.SimDevice, before: String) -> void:
	device.let_in = false
	if is_ours(before) and not is_ours(device.called):
		sim.firm.note_seen(FORGOT)
	if device.plugged and is_ours(device.called):
		sim.firm.note_seen(CAME_BACK)


# ---------------------------------------------------------------------------
# Its cable, and who may type

## The computer the blue cable goes to, or "". One that has left the room has let go of it.
static func cable_to(sim: NetworkSim, device: NetworkSim.SimDevice) -> String:
	return device.console_to if can_reach(sim, device, device.console_to) else ""


## Whether the cable can go to this computer: one of ours, in the same room.
static func can_reach(sim: NetworkSim, device: NetworkSim.SimDevice, pc_id: String) -> bool:
	return sim.device_kind(pc_id) == "pc" and sim.is_present(pc_id) and sim.site_of(pc_id) == device.site and not bool(sim.dev(pc_id).info.get("visitor", false))


## Accept what is typed to this switch, or say what is missing. One with a page of its own takes it from there as well, so nothing is asked of it.
## `with_word` is for the password itself, which is typed while it asks for one.
static func check_typing(sim: NetworkSim, device_id: String, with_word: bool = false) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	if not is_typed(sim, device):
		return NetCommand.accept()
	var values: Dictionary = {"device": sim.device_name(device_id)}
	if not sim.has_power(device_id):
		return NetCommand.refuse("NO_POWER", sim.error_text("CONSOLE_NO_POWER", values))
	if sim.needs_blue_cable() and cable_to(sim, device) == "":
		return NetCommand.refuse("NO_CONSOLE_CABLE", sim.error_text("CONSOLE_NO_CABLE", values))
	if how_it_waits(device) != "" and not with_word:
		return NetCommand.refuse("LOCKED", sim.error_text("CONSOLE_LOCKED" if is_old_secret(device.secret) else "CONSOLE_ASKS", values))
	return NetCommand.accept()


## "locked" while nobody of ours has got in to it, "asks" when it wants its password again, and "" when it takes what is typed.
static func how_it_waits(device: NetworkSim.SimDevice) -> String:
	return "locked" if device.locked else "asks" if device.secret != "" and not device.let_in else ""


## A VLAN's name on a switch that is typed to is one word, and VLAN 1 keeps the one it has.
static func check_vlan_name(sim: NetworkSim, device_id: String, id: int, name: String) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(device_id)
	if not is_typed(sim, device):
		return NetCommand.accept()
	if id == 1 and name != str(device.info.get("vlan_name", "")):
		return NetCommand.refuse("VLAN_ONE", sim.error_text("VLAN_ONE_FIXED"), "name")
	if name.contains(" "):
		return NetCommand.refuse("BAD_NAME", sim.error_text("VLAN_NAME_WORD"), "name")
	return NetCommand.accept()


## The switch that this is done to with a hand: its plug, its button or its cable. `key` is what is said of one that has none.
static func check_by_hand(sim: NetworkSim, device_id: String, key: String) -> Dictionary:
	if not sim.is_present(device_id):
		return NetCommand.refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": device_id}))
	if not is_typed(sim, sim.dev(device_id)):
		return NetCommand.refuse("NOT_ON_IT", sim.error_text(key, {"device": sim.device_name(device_id)}))
	return NetCommand.accept()


# ---------------------------------------------------------------------------
# State and save

## What a switch has in the state beside its ports and VLANs. sim/cli/cli_session.gd reads it. While it is locked nothing it is set to is told
## but its name, which stands before every line in the window.
static func entry(sim: NetworkSim, device: NetworkSim.SimDevice) -> Dictionary:
	if not is_typed(sim, device):
		return _named(device)
	var out: Dictionary = {"called": device.called, "plugged": device.plugged, "console_to": cable_to(sim, device), "console": how_it_waits(device),
			"started": {"day": device.started_day, "minutes": device.started_at}}
	if not device.locked:
		out.merge({"startup": device.kept.duplicate(true), "unsaved": Sites.is_unsaved(sim, device)})
		out.merge(_only_some(device))
	return out


## For one that has a page of its own, and so none of the rest.
static func _named(device: NetworkSim.SimDevice) -> Dictionary:
	var out: Dictionary = _only_some(device)
	if device.called != "":
		out["called"] = device.called
	return out


static func to_save(sim: NetworkSim, device: NetworkSim.SimDevice) -> Dictionary:
	if not is_typed(sim, device):
		return _named(device)
	var out: Dictionary = {"called": device.called, "plugged": device.plugged, "locked": device.locked, "console_to": cable_to(sim, device)}
	out.merge(_only_some(device))
	if device.let_in:
		out["let_in"] = true
	return out


## After its ports and VLANs, and what was saved on it, have been read. A save from before there was anything to type has it as it came. One from
## when a password that had been given once was gone has none for whoever was in, and the old firm's for whoever was not.
static func load_save(sim: NetworkSim, device: NetworkSim.SimDevice, saved: Dictionary) -> bool:
	var called: Variant = saved.get("called", "")
	if not called is String or (str(called) != "" and not (device.managed and is_name(str(called)))):
		return false
	var off: Variant = _numbers(saved.get("stp_off", []))
	if off == null or (not device.managed and not (off as Array).is_empty()):
		return false
	device.called = str(called)
	device.stp_off.assign(off as Array)
	if not is_typed(sim, device):
		return true
	if not saved.has("plugged"):
		as_it_came(sim, device)
		return true
	if not (saved["plugged"] is bool and saved.get("locked", null) is bool and saved.get("console_to", null) is String):
		return false
	device.plugged = bool(saved["plugged"])
	device.locked = bool(saved["locked"])
	device.console_to = str(saved["console_to"])
	if not _is_secret(saved.get("secret", "")) or not saved.get("let_in", false) is bool:
		return false
	device.secret = str(saved.get("secret", ""))
	device.let_in = bool(saved.get("let_in", false))
	if device.locked and device.secret == "" and not device.kept.has("secret"):
		device.secret = str(CliSession.old_firm(device.port_order.size())["secret"])
		if not device.kept.is_empty():
			device.kept["secret"] = device.secret
	if (device.let_in and (device.secret == "" or device.locked or not device.plugged)) or (device.locked and not is_old_secret(device.secret)):
		return false
	# A locked one has the old firm's settings and nobody has changed them, and one without power has nothing that is not saved.
	return not (device.locked and device.kept.is_empty()) and not ((device.locked or not device.plugged) and Sites.is_unsaved(sim, device))


## What can only be judged once every computer has been read.
static func fits(sim: NetworkSim) -> bool:
	return sim._devices.values().all(func(device: NetworkSim.SimDevice) -> bool: return device.console_to == "" or can_reach(sim, device, device.console_to))
