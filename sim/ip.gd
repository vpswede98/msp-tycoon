class_name Ip
extends RefCounted
## IPv4 addresses and masks as plain integers (0 to 4294967295). -1 means "not set".

const FULL: int = 0xFFFFFFFF


## "192.168.1.10" to an integer. Returns -1 if the text is not a dotted IPv4 address.
static func parse(text: String) -> int:
	if text.is_empty():
		return -1  # most ports have none, and a load reads them all
	var parts: PackedStringArray = text.strip_edges().split(".")
	if parts.size() != 4:
		return -1
	var value: int = 0
	for part: String in parts:
		if part.is_empty() or part.length() > 3:
			return -1
		for i: int in part.length():
			var code: int = part.unicode_at(i)
			if code < 48 or code > 57:
				return -1
		var number: int = part.to_int()
		if number > 255:
			return -1
		value = (value << 8) | number
	return value


static func to_text(value: int) -> String:
	if value < 0:
		return ""
	return "%d.%d.%d.%d" % [(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF]


## True if the ones come first and the zeros after, and it is not all zeros.
static func is_valid_mask(mask: int) -> bool:
	if mask <= 0 or mask > FULL:
		return false
	var zeros: int = (~mask) & FULL
	return (zeros & (zeros + 1)) == 0


static func prefix_length(mask: int) -> int:
	var count: int = 0
	for bit: int in 32:
		if (mask >> bit) & 1 == 1:
			count += 1
	return count


static func mask_from_prefix(prefix: int) -> int:
	if prefix <= 0:
		return 0
	return (FULL << (32 - prefix)) & FULL


static func network_of(address: int, mask: int) -> int:
	return address & mask & FULL


## A network as a player reads it: "192.168.1.0 to 192.168.1.255". The short way of writing it,
## with a slash, is only in the notes that explain it.
static func range_text(address: int, mask: int) -> String:
	return "%s to %s" % [to_text(network_of(address, mask)), to_text(broadcast_of(address, mask))]


static func broadcast_of(address: int, mask: int) -> int:
	return (address | (~mask & FULL)) & FULL


static func same_network(a: int, b: int, mask: int) -> bool:
	if a < 0 or b < 0 or mask < 0:
		return false
	return network_of(a, mask) == network_of(b, mask)


## True for addresses a device may have: not 0.x.x.x, not loopback, not multicast or above.
static func is_unicast(address: int) -> bool:
	if address < 0:
		return false
	var first: int = (address >> 24) & 0xFF
	return first >= 1 and first <= 223 and first != 127


## True for the address ranges set aside for private networks: 10.0.0.0/8, 172.16.0.0/12
## and 192.168.0.0/16. Nothing on the internet carries traffic for them.
static func is_private(address: int) -> bool:
	if address < 0:
		return false
	var first: int = (address >> 24) & 0xFF
	var second: int = (address >> 16) & 0xFF
	return first == 10 or (first == 172 and second >= 16 and second <= 31) or (first == 192 and second == 168)


## True when two networks share addresses: they match under the shorter of the two masks.
static func overlaps(a: int, a_mask: int, b: int, b_mask: int) -> bool:
	if a < 0 or b < 0 or a_mask < 0 or b_mask < 0:
		return false
	return same_network(a, b, a_mask & b_mask)


## True for a host name such as "stadsnat.example": letters, digits, "-" and ".", at
## least one dot and at least one letter, no empty part, and no part that starts or ends
## with "-". Four numbers with dots are an address, never a name.
static func is_name(text: String) -> bool:
	if text.is_empty() or text.length() > 253 or not text.contains("."):
		return false
	var letters: int = 0
	for part: String in text.split("."):
		if part.is_empty() or part.length() > 63 or part.begins_with("-") or part.ends_with("-"):
			return false
		for i: int in part.length():
			var code: int = part.unicode_at(i)
			var letter: bool = (code >= 97 and code <= 122) or (code >= 65 and code <= 90)
			var digit: bool = code >= 48 and code <= 57
			if letter:
				letters += 1
			elif not digit and code != 45:
				return false
	return letters > 0
