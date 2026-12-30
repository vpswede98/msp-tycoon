extends "res://tests/case.gd"
## The clipboard jobs are ticked by real ping results and stay ticked.


func test_job_one_pc2_answers_pc1() -> void:
	var h: GameHost = host()
	lan(h)
	equal(h.get_state()["jobs"], [false, false, false], "nothing done before the ping")
	ping(h, "pc2", "192.168.1.10")
	equal(h.get_state()["jobs"], [false, false, false], "a ping from PC-2 does not count")
	ping(h, "pc1", "192.168.1.99")
	equal(h.get_state()["jobs"], [false, false, false], "a failed ping does not count")
	ping(h, "pc1", "192.168.1.20")
	equal(h.get_state()["jobs"], [true, false, false], "job 1 done")


func test_job_two_router_answers_pc1() -> void:
	var h: GameHost = host()
	lan(h)
	ping(h, "pc1", "192.168.1.1")
	equal(h.get_state()["jobs"], [false, true, false], "job 2 done")


func test_job_three_needs_the_router_in_between() -> void:
	var h: GameHost = host()
	routed(h)
	ping(h, "pc1", "10.0.0.20")
	equal(h.get_state()["jobs"], [true, false, true], "job 3 done, and with it job 1")


func test_own_address_does_not_tick_anything() -> void:
	var h: GameHost = host()
	pc(h, "pc1", "192.168.1.10")
	ping(h, "pc1", "192.168.1.10")
	equal(h.get_state()["jobs"], [false, false, false], "pinging yourself proves nothing")


func test_jobs_stay_done_when_the_network_changes() -> void:
	var h: GameHost = host()
	lan(h)
	ping(h, "pc1", "192.168.1.20")
	h.submit(DisconnectCableCommand.new(2))
	pc(h, "pc2", "", "", "")
	equal(h.get_state()["jobs"], [true, false, false], "still ticked")
	h.submit(ResetCommand.new())
	equal(h.get_state()["jobs"], [false, false, false], "only a reset unticks")


func test_job_texts_exist() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/jobs.json")) as Dictionary
	var jobs: Array = data["jobs"] as Array
	equal(jobs.size(), 3, "three jobs on the clipboard")
	for job: Variant in jobs:
		check(not str((job as Dictionary)["title"]).is_empty() and not str((job as Dictionary)["detail"]).is_empty(), "each job has a title and a detail")


func _friend() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary


## What the game does for Jocke: his PC follows its cable.
func _jocke(h: GameHost) -> void:
	var wanted: Dictionary = _friend()[Guide.pc2_plan(h.get_state())] as Dictionary
	if not Guide.pc2_matches(h.get_state(), wanted):
		pc(h, "pc2", wanted["ip"], wanted["mask"], wanted["gateway"])


## The finished bench network, built in the order the game asks for it.
func _working(h: GameHost) -> void:
	_jocke(h)
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	pc(h, "pc1", "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	cable(h, "router/eth0", "switch/3")
	router(h, "eth0", "192.168.1.1")
	ping(h, "pc1", "192.168.1.1")
	h.submit(DisconnectCableCommand.new(_cable_of(h, "pc2")))
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	router(h, "eth1", "192.168.2.1")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	equal(ping(h, "pc1", "192.168.2.20")["code"], "OK", "the working setup works")
	equal(h.get_state()["jobs"], [true, true, true], "all three jobs")


func _cable_of(h: GameHost, device_id: String, port_name: String = "eth0") -> int:
	return int(h.get_state()["devices"][device_id]["ports"][port_name]["cable_id"])


func test_own_address_never_ticks_the_router_job() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "router/eth0", "switch/3")
	pc(h, "pc1", "192.168.1.1")
	router(h, "eth0", "192.168.1.1")
	equal(ping(h, "pc1", "192.168.1.1")["code"], "OK", "the PC answers itself")
	equal(h.get_state()["jobs"], [false, false, false], "which says nothing about the router")
