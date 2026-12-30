extends "res://tests/test_net_guide.gd"
## The new addresses given out before the network for them is there.


func test_his_advice_leads_to_the_end_from_anywhere() -> void:
	pass  # in its own file


## Whoever gives out the new addresses first is not told to put the old ones back. The network
## comes to the addresses they chose.
func test_the_addresses_first_is_a_good_order_too() -> void:
	for chosen: Array in [["192.168.10.%d", "192.168.10.1"], ["10.0.77.%d", "10.0.77.1"], ["172.16.4.%d", "172.16.4.254"]]:
		for who: Array in [["micke"], ["micke", "gittan", "zeb"], ["micke", "gittan", "zeb", "server"], ["server"]]:
			for ready: int in 4:
				var h: GameHost = boxes()
				var label: String = "%s %s, %d done before" % [chosen, who, ready]
				if ready > 0:
					vlan(h, 10, "Server")
				var given: Dictionary = {}
				for index: int in who.size():
					var ip: String = str(chosen[0]) % (20 + index)
					if str(who[index]) == "server":
						does(h, SetServerAddressCommand.new(ip, M, chosen[1]))
						given["server"] = ip
					else:
						check(_try_moved(h, who[index], ip, chosen[1], 0, M), label + ": the address is taken")
						given[who[index]] = ip
				if ready > 1:
					net(h, Guide.net_values(h.get_state())["new_ip"], "lan2", 0, "Servers")
				if ready > 2:
					cable(h, "router5/lan2", "switch/20")
				var path: Array[String] = []
				for turn: int in 30:
					_jocke(h)
					if str(firm(h)["net"]["state"]) == "done":
						break
					var state: Dictionary = h.get_state()
					var step: String = Guide._apart_step(state)
					path.append(step)
					_nothing_is_empty(h, step, label)
					_points_somewhere(state, step, label)
					_follow(h, step, Guide.net_values(state), ApartPlan.of(state)["link"])
				equal(firm(h)["net"]["state"], "done", "%s ended by way of %s" % [label, path])
				for owner: String in given:
					var now: String = str(device(h, "server")["ports"]["eth0"]["ip"])
					for made: Dictionary in device(h, "server")["machines"]:
						if str(made["customer"]) == owner:
							now = str(made["ip"])
					equal(now, given[owner], "%s: %s keeps the address it was given, %s" % [label, owner, path])
				if not failures.is_empty():
					return
