class_name RouterNet
extends RefCounted
## One network on the inside of a router: its address there, the port it is on, what it hands
## out, and which of the router's other networks it may start connections to.
##
## The first network, with id 1, has every LAN port that no other network has taken whole. Any
## other one has a port to itself when its tag is 0, or shares a port and is told apart by the tag.

const FIRST := 1

var id: int = FIRST
var name: String = ""
var port: String = ""  # "" for the first network
var tag: int = 0
var ip: int = -1
var mask: int = -1
var dhcp_on: bool = false
var dhcp_first: int = -1
var dhcp_last: int = -1
var leases: Dictionary = {}  # device id -> address
## How long an address is lent for, in minutes. With 0 a lease has no time: it lasts as long as the
## cable does, and is given back at once when that is pulled.
var lease_minutes: int = 0
var renewed: Dictionary = {}  # device id -> the minute it last had its lease renewed, when there is a time
var reach: Array[int] = []
## Where only some ports may start something: network id -> [{"proto", "port"}], never an empty list. It counts instead of `reach`. See ReachPorts.
var only: Dictionary = {}
var relay: int = -1  # where questions for an address are sent on to. Only a router on a sheet in network mode can: see LabDhcp


func holds(address: int) -> bool:
	return ip >= 0 and Ip.same_network(ip, address, mask)


func lowest() -> int:
	return Ip.network_of(ip, mask) + 1


func highest() -> int:
	return Ip.broadcast_of(ip, mask) - 1


## "192.168.10.0/24"
func range_text() -> String:
	return Ip.range_text(ip, mask)


## What it is called. The router's sheet names the ones without a name in the same way.
func called() -> String:
	if not name.is_empty():
		return name
	return "Inside" if id == FIRST else "Network %d" % id


## Take an address back.
func give_back(device_id: String) -> void:
	leases.erase(device_id)
	renewed.erase(device_id)


## Change how long addresses are lent for. It counts for those that are out as well, from when each was
## last renewed: a shorter time ends old ones at once. One that had no time begins now.
func lend_for(minutes: int, now: int) -> void:
	lease_minutes = minutes
	for device_id: String in leases:
		if not renewed.has(device_id):
			renewed[device_id] = now
	if minutes == 0:
		renewed.clear()


## The minutes left of a lease with a time.
func left(device_id: String, now: int) -> int:
	return maxi(0, int(renewed[device_id]) + lease_minutes - now)


## As plain values. The leases are left to the one who knows what the devices are called.
func to_dict() -> Dictionary:
	var dhcp: Dictionary = {"on": dhcp_on, "first": Ip.to_text(dhcp_first), "last": Ip.to_text(dhcp_last)}
	if lease_minutes > 0:
		dhcp["minutes"] = lease_minutes
	var out: Dictionary = {"id": id, "name": name, "port": port, "tag": tag, "ip": Ip.to_text(ip), "mask": Ip.to_text(mask), "dhcp": dhcp, "reach": reach.duplicate()}
	if not only.is_empty():
		out["only"] = only.duplicate(true)
	return out
