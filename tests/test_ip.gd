extends "res://tests/case.gd"


func test_parse_and_back() -> void:
	equal(Ip.parse("192.168.1.10"), 3232235786, "parse")
	equal(Ip.to_text(3232235786), "192.168.1.10", "to_text")
	equal(Ip.parse(" 10.0.0.1 "), 167772161, "spaces are trimmed")
	equal(Ip.to_text(-1), "", "not set is empty text")


func test_parse_rejects_bad_text() -> void:
	for text: String in ["", "192.168.1", "192.168.1.256", "192.168.1.1.1", "a.b.c.d", "1..2.3", "1.2.3.-4", "+1.2.3.4", "1.2.3.4000"]:
		equal(Ip.parse(text), -1, "'%s' must be invalid" % text)


func test_masks() -> void:
	check(Ip.is_valid_mask(Ip.parse("255.255.255.0")), "/24 is a mask")
	check(Ip.is_valid_mask(Ip.parse("255.255.255.252")), "/30 is a mask")
	check(Ip.is_valid_mask(Ip.parse("128.0.0.0")), "/1 is a mask")
	check(not Ip.is_valid_mask(Ip.parse("255.255.0.255")), "ones must come first")
	check(not Ip.is_valid_mask(Ip.parse("0.0.0.0")), "all zeros is not a mask")
	check(not Ip.is_valid_mask(Ip.parse("255.0.255.0")), "holes are not allowed")
	equal(Ip.prefix_length(Ip.parse("255.255.255.0")), 24, "prefix of /24")
	equal(Ip.prefix_length(Ip.parse("255.255.240.0")), 20, "prefix of /20")


func test_networks() -> void:
	var mask: int = Ip.parse("255.255.255.0")
	equal(Ip.to_text(Ip.network_of(Ip.parse("192.168.1.77"), mask)), "192.168.1.0", "network")
	equal(Ip.to_text(Ip.broadcast_of(Ip.parse("192.168.1.77"), mask)), "192.168.1.255", "broadcast")
	check(Ip.same_network(Ip.parse("192.168.1.10"), Ip.parse("192.168.1.200"), mask), "same /24")
	check(not Ip.same_network(Ip.parse("192.168.1.10"), Ip.parse("192.168.2.10"), mask), "different /24")
	check(Ip.same_network(Ip.parse("192.168.1.10"), Ip.parse("192.168.2.10"), Ip.parse("255.255.0.0")), "same /16")
	check(not Ip.same_network(-1, Ip.parse("192.168.2.10"), mask), "an unset address is on no network")
