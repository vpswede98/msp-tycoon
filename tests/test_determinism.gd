extends "res://tests/case.gd"
## The same seed and the same commands give the same results, so any bug can be replayed.


func _session(seed_value: int) -> Array:
	var h: GameHost = host(seed_value)
	routed(h)
	var out: Array = []
	for target: String in ["10.0.0.20", "192.168.1.1", "10.0.0.20", "10.0.0.99"]:
		out.append(ping(h, "pc1", target))
	out.append(h.get_state())
	return out


func test_same_seed_same_results() -> void:
	equal(_session(42), _session(42), "two runs with seed 42")


func test_times_come_from_the_seed() -> void:
	var different: bool = false
	var base: Array = (_session(1)[0] as Dictionary)["times_ms"] as Array
	for seed_value: int in range(2, 12):
		if ((_session(seed_value)[0] as Dictionary)["times_ms"] as Array) != base:
			different = true
	check(different, "reply times never changed across ten seeds, so the seed is not used")


func test_replaying_the_log_gives_the_same_state() -> void:
	var first: GameHost = host(7)
	routed(first)
	var result: Dictionary = ping(first, "pc1", "10.0.0.20")
	first.submit(DisconnectCableCommand.new(3))
	var second: GameHost = host(7)
	var last_ping: Dictionary = {}
	for entry: Dictionary in first.get_log():
		var reply: Dictionary = second.submit(NetCommand.from_dict(entry))
		if reply.has("ping"):
			last_ping = reply["ping"]
	equal(second.get_state(), first.get_state(), "state after replay")
	equal(last_ping, result, "ping result after replay")


func test_every_result_code_has_its_texts() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/result_codes.json")) as Dictionary
	var codes: Dictionary = data["codes"] as Dictionary
	for code: String in ["OK", "NO_IP", "NO_LINK", "NO_GATEWAY", "GATEWAY_UNREACHABLE", "HOST_UNREACHABLE", "DUPLICATE_IP", "NO_ROUTE", "NO_RETURN_ROUTE"]:
		check(codes.has(code), code + " is missing from data/result_codes.json")
		if codes.has(code):
			check(not str((codes[code] as Dictionary)["title"]).is_empty(), code + " has no title")
			check(not str((codes[code] as Dictionary)["text"]).is_empty(), code + " has no text")
			check(not str((codes[code] as Dictionary)["text"]).contains("!"), code + " text has an exclamation mark")
