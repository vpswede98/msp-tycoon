extends "res://tests/case_site.gd"
## Base for the tests of long cables: a yard that is only in the tests. The office and the saw house are
## 140 metres apart and the shed is between them.

const FAR := 140


func mill(far: int = FAR, shed: int = 70) -> GameHost:
	var h: GameHost = host()
	_build(h, far, shed)
	h._sim.put_in_place("clinic")
	h._sim.put_in_place("far_yard")
	h._sim.place = "far_yard"
	return h


func _build(h: GameHost, far: int, shed: int) -> void:
	var eth: Dictionary = {"eth0": "network port"}
	h._sim._sites["far_yard"] = {
		"name": "the far yard", "guest": "", "needs": [], "own": [],
		"distances": {"office": {"saw": far, "shed": shed}, "shed": {"saw": far - shed}, "cupboard": {"saw": far - 20, "office": 20}},
		"devices": [
			{"id": "m_pc", "name": "Office PC", "kind": "pc", "ports": ["eth0"], "labels": eth, "ip": "10.0.0.2", "mask": "255.255.255.0", "spot": "office"},
			{"id": "m_saw", "name": "Saw PC", "kind": "pc", "ports": ["eth0"], "labels": eth, "ip": "10.0.0.3", "mask": "255.255.255.0", "spot": "saw"},
			{"id": "m_twin", "name": "Second saw PC", "kind": "pc", "ports": ["eth0"], "labels": eth, "ip": "10.0.0.2", "mask": "255.255.255.0", "spot": "saw"},
			{"id": "m_office", "name": "Office switch", "kind": "switch", "model": "s8", "vlan_name": "Mill", "port_count": 8, "label_prefix": "port ", "spot": "office", "fibre_ports": ["8"]},
			{"id": "m_shed", "name": "Shed switch", "kind": "switch", "model": "s8", "vlan_name": "Mill", "port_count": 8, "label_prefix": "port ", "spot": "shed"},
			{"id": "m_sawsw", "name": "Saw switch", "kind": "switch", "model": "s8", "vlan_name": "Mill", "port_count": 8, "label_prefix": "port ", "spot": "saw", "fibre_ports": ["8"]},
			{"id": "m_wall", "name": "Wall sockets", "kind": "panel", "ports": ["c1", "r1"], "labels": {"c1": "socket 1 in the cupboard", "r1": "wall socket 1"},
				"pairs": {"c1": "r1"}, "spots": {"c1": "cupboard", "r1": "cupboard"}},
		],
	}


## So many turns into a period of the link.
func at_turn(h: GameHost, turn: int) -> void:
	h._sim.firm.mill.turn = turn


func try_it(h: GameHost, from: String = "m_pc", to: String = "10.0.0.3") -> Dictionary:
	return h._sim.ping(from, Ip.parse(to))
