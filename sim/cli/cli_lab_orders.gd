class_name CliLabOrders
extends RefCounted
## What a line typed to a box on a sheet asks the host for. Beside CliOrders, this is the only place in sim/cli/ that knows the commands by name.

const NOWHERE: Dictionary = {"ip": "", "mask": "", "gateway": "", "first": "", "last": ""}


## An address of a switch, by the number LabVlanIp knows the place by. {} takes it away.
static func own_address(device_id: String, where: int, its: Dictionary) -> NetCommand:
	return LabVlanIpCommand.new(device_id, where, NOWHERE.merged(its, true) if not its.is_empty() else {})


## The port to the internet. "" for no address, and "" as `gateway` while nobody has said who the provider's router is.
static func internet(device_id: String, ip: String, mask: String, gateway: String) -> NetCommand:
	return LabInternetCommand.new(device_id, ip, mask, gateway)


static func ask_provider(device_id: String) -> NetCommand:
	return SetInternetCommand.new(device_id, "auto")


## A network of a router. With id 0 it is a new one.
static func network(device_id: String, net_id: int, its: Dictionary) -> NetCommand:
	return SetRouterNetCommand.new(device_id, net_id, its)


static func remove_network(device_id: String, net_id: int) -> NetCommand:
	return RemoveRouterNetCommand.new(device_id, net_id)


static func bare(device_id: String, net_id: int) -> NetCommand:
	return LabBareCommand.new(device_id, net_id)


static func relay(device_id: String, net_id: int, ip: String) -> NetCommand:
	return LabRelayCommand.new(device_id, net_id, ip)


static func route(device_id: String, id: int, to: String, mask: String, via: String, distance: int) -> NetCommand:
	return SetRouteCommand.new(device_id, id, to, mask, via, distance)


static func remove_route(device_id: String, id: int) -> NetCommand:
	return RemoveRouteCommand.new(device_id, id)


static func ospf(device_id: String, its: Dictionary) -> NetCommand:
	return LabOspfCommand.new(device_id, its)


## All access lists of a router, as LabAcl.put() takes them.
static func lists(device_id: String, its: Dictionary) -> NetCommand:
	return LabAclCommand.new(device_id, its)


static func translation(device_id: String, on: bool) -> NetCommand:
	return SetNatCommand.new(device_id, on)


static func let_in(device_id: String, rule: Dictionary) -> NetCommand:
	return AddRuleCommand.new(device_id, rule)


static func let_no_more(device_id: String, rule_id: int) -> NetCommand:
	return RemoveRuleCommand.new(device_id, rule_id)


## A range that is given to those who ask. {} takes the one with this id away.
static func pool(device_id: String, id: int, its: Dictionary) -> NetCommand:
	return LabPoolCommand.new(device_id, id, its)


static func spare(device_id: String, pairs: Array) -> NetCommand:
	return LabSpareCommand.new(device_id, pairs)


## Its number in one VLAN when the switches choose the root of spanning tree.
static func tree(device_id: String, vlan: int, number: int) -> NetCommand:
	return LabTreeCommand.new(device_id, vlan, number)


## All ports of a switch that are in a group, as LabBundle.put() takes them.
static func groups(device_id: String, ports: Dictionary) -> NetCommand:
	return LabBundleCommand.new(device_id, ports)


static func ask(device_id: String, kind: String, target: String) -> NetCommand:
	return LabAskCommand.new(device_id, kind, target)
