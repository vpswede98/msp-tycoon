class_name LabPool
extends RouterNet
## Addresses that are handed out for a network by somebody who need not stand on it himself: a server, or a router for a network behind another
## one. `ip` is the number of the network, and whoever is given an address is told of `gateway` and `dns` as they are typed in here.

var gateway: int = -1
var dns: int = -1


func called() -> String:
	return range_text()


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "ip": Ip.to_text(ip), "mask": Ip.to_text(mask), "first": Ip.to_text(dhcp_first), "last": Ip.to_text(dhcp_last),
			"gateway": Ip.to_text(gateway), "dns": Ip.to_text(dns)}
