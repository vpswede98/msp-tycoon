extends RefCounted
## One port of a device: its address, its cable, and on a switch its place among the VLANs.
## It goes by the name NetworkSim.SimPort.

var name: String = ""
var label: String = ""
var ip: int = -1
var mask: int = -1
var cable_id: int = -1
# On a switch with VLANs only. An access port is in `vlan`. A trunk carries `allowed` with
# a tag, and `vlan` without one.
var trunk: bool = false
var vlan: int = 1
var allowed: Array[int] = []
## Somebody has shut it down on the switch. Its cable is in, and nothing gets in or out.
var shut: bool = false


## The VLAN that something with this tag is in when it comes in here, or -1 when it is dropped.
## A trunk takes the number of its native VLAN as a tag too. What it sends there has none.
func vlan_of(tag: int) -> int:
	if tag == 0:
		return vlan
	return tag if trunk and (tag == vlan or allowed.has(tag)) else -1


## The tag that something in this VLAN goes out with here, or -1 when the port does not carry it.
func tag_of(from_vlan: int) -> int:
	if from_vlan == vlan:
		return 0
	return from_vlan if trunk and allowed.has(from_vlan) else -1
