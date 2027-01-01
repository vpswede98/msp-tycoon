class_name CliOrders
extends RefCounted
## What a typed line asks the host for. This is the only place in sim/cli/ that knows the commands by name.


static func set_vlan(device_id: String, vlan: int, name: String) -> NetCommand:
	return SetVlanCommand.new(device_id, vlan, name)


static func remove_vlan(device_id: String, vlan: int) -> NetCommand:
	return RemoveVlanCommand.new(device_id, vlan)


static func save(device_id: String) -> NetCommand:
	return SaveSettingsCommand.new(device_id)


## The same for several ports at once. `vlan` is the one without a tag, and `allowed` those a trunk carries with one.
static func set_ports(device_id: String, ports: Array[String], trunk: bool, vlan: int, allowed: Array[int]) -> NetCommand:
	return SetPortsVlanCommand.new(device_id, ports, trunk, vlan, allowed)


static func give_name(device_id: String, name: String) -> NetCommand:
	return SetNameCommand.new(device_id, name)


## The word that opens a box that is locked.
static func open_console(device_id: String, word: String) -> NetCommand:
	return OpenConsoleCommand.new(device_id, word)


## Out again, to where one can only look.
static func close_console(device_id: String) -> NetCommand:
	return CloseConsoleCommand.new(device_id)


## The password it is to ask for from now on, or "" for none.
static func set_secret(device_id: String, word: String, is_scrambled: bool = false) -> NetCommand:
	return SetSecretCommand.new(device_id, word, is_scrambled)


## Several ports of it are shut down, or turned on again.
static func shut_ports(device_id: String, ports: Array[String], shut: bool) -> NetCommand:
	return SetPortsShutCommand.new(device_id, ports, shut)


static func restart(device_id: String) -> NetCommand:
	return RestartDeviceCommand.new(device_id)


## Spanning tree on or off in one VLAN.
static func set_spanning_tree(device_id: String, vlan: int, on: bool) -> NetCommand:
	return SetSpanningTreeCommand.new(device_id, vlan, on)
