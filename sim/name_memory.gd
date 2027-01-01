class_name NameMemory
extends RefCounted
## How long others remember where a name leads. Whoever asks for a name keeps the answer for as many minutes as it said with it, and asks again only after that. So when
## a name is pointed somewhere else, some people go to the old address until what they remember has run out.
##
## What there is of a name is a list of records, the oldest first: {"since": the minute it was set, "ip", "minutes": how long others keep it}. The last one counts now.
## All that is worked out from such a list is in the static functions, which know of nothing else. An object of this class holds the lists for all names.
##
## It is off until start(). While it is off a name leads to its new address for everybody at once.

const DAY := 1440
const MOST := 43200

var is_on: bool = false
var since: int = 0
var _names: Dictionary = {}  # host name -> [records]


# ---------------------------------------------------------------------------
# One list of records

## The record that counted at this minute. Before the first one it is the first.
static func record_at(records: Array, minute: int) -> Dictionary:
	var out: Dictionary = records[0]
	for one: Dictionary in records:
		if int(one["since"]) <= minute:
			out = one
	return out


## Where somebody goes at `now` who asked for the name at `asked`. Whoever has never asked gives -1.
static func known(records: Array, asked: int, now: int) -> int:
	if asked < 0 or asked > now:
		return int(record_at(records, now)["ip"])
	var remembered: Dictionary = record_at(records, asked)
	return int(remembered["ip"]) if asked + int(remembered["minutes"]) > now else int(record_at(records, now)["ip"])


## Where somebody goes at `now` who has used the name all the time since `asked`, and asks again in the minute that what they remember has run out.
static func known_by_a_regular(records: Array, asked: int, now: int) -> int:
	return int(record_at(records, last_asked(records, asked, now))["ip"])


## The last minute such a one asked for it.
static func last_asked(records: Array, asked: int, now: int) -> int:
	while asked < now:
		var remembered: Dictionary = record_at(records, asked)
		var keeps: int = maxi(1, int(remembered["minutes"]))
		var next_change: int = now + 1
		for one: Dictionary in records:
			if int(one["since"]) > asked:
				next_change = mini(next_change, int(one["since"]))
		@warning_ignore("integer_division")
		var rounds: int = maxi(1, (mini(next_change, now + 1) - asked + keeps - 1) / keeps)
		if asked + rounds * keeps > now:
			@warning_ignore("integer_division")
			asked += (now - asked) / keeps * keeps
			break
		asked += rounds * keeps
	return asked


## From this minute on nobody can remember any other address than the one that counts now.
static func all_know_by(records: Array) -> int:
	var now: Dictionary = records[-1]
	var out: int = int(now["since"])
	for place: int in records.size() - 1:
		if int(records[place]["ip"]) != int(now["ip"]):
			out = maxi(out, int(records[place + 1]["since"]) + int(records[place]["minutes"]))
	return out


## The list with one more record. What was set in the same minute never counted for anybody.
static func with_change(records: Array, now: int, ip: int, minutes: int) -> Array:
	var out: Array = records.duplicate(true)
	if not out.is_empty() and int(out[-1]["ip"]) == ip and int(out[-1]["minutes"]) == minutes:
		return out
	if not out.is_empty() and int(out[-1]["since"]) == now and out.size() > 1:
		out.pop_back()
	out.append({"since": now, "ip": ip, "minutes": minutes})
	# What nobody can remember any more is let go of.
	while out.size() > 1 and int(out[1]["since"]) + int(out[0]["minutes"]) < now:
		out.pop_front()
	return out


static func is_list(raw: Variant) -> bool:
	if not raw is Array or (raw as Array).is_empty():
		return false
	var last: int = -1
	for one: Variant in raw as Array:
		if not one is Dictionary or (one as Dictionary).size() != 3 or not (one as Dictionary).get("since", null) is int or not one.get("ip", null) is int or not one.get("minutes", null) is int:
			return false
		if int(one["since"]) < last or int(one["minutes"]) < 1 or int(one["minutes"]) > MOST or int(one["ip"]) < 0:
			return false
		last = int(one["since"])
	return true


# ---------------------------------------------------------------------------
# All the names

## From now on it counts. `names` is where each name leads today, and everybody keeps that for a day.
func start(names: Dictionary, now: int) -> void:
	is_on = true
	since = now
	_names = {}
	for host_name: String in names:
		if int(names[host_name]) >= 0:
			_names[host_name] = [{"since": 0, "ip": int(names[host_name]), "minutes": DAY}]


func stop() -> void:
	is_on = false
	since = 0
	_names = {}


func has(host_name: String) -> bool:
	return is_on and _names.has(host_name)


func records(host_name: String) -> Array:
	return _names[host_name] as Array


## Where the name leads for whoever asks now, or -1.
func address(host_name: String) -> int:
	return int(records(host_name)[-1]["ip"]) if has(host_name) else -1


func minutes(host_name: String) -> int:
	return int(records(host_name)[-1]["minutes"]) if has(host_name) else DAY


## Point it somewhere, or change how long others keep it. -1 leaves that as it is.
func change(host_name: String, now: int, ip: int = -1, keep: int = -1) -> void:
	if not is_on or ip < 0 and not _names.has(host_name):
		return
	var was: Array = _names.get(host_name, [])
	_names[host_name] = with_change(was, now, ip if ip >= 0 else address(host_name), keep if keep > 0 else minutes(host_name))


## A customer's own programs use the customer's name all the time.
func address_for_a_regular(host_name: String, now: int) -> int:
	return known_by_a_regular(records(host_name), mini(since, now), now)


func to_save() -> Dictionary:
	var names: Dictionary = _names.duplicate(true)
	for host_name: String in names:
		for one: Dictionary in names[host_name] as Array:
			one["ip"] = Ip.to_text(int(one["ip"]))
	return {"since": since, "names": names}


## Returns false, with nothing changed, when it cannot be used.
func load_save(raw: Variant) -> bool:
	var data: Variant = ClinicJob.whole(raw)
	if not data is Dictionary or not (data as Dictionary).get("since", null) is int or not data.get("names", null) is Dictionary:
		return false
	for host_name: Variant in data["names"] as Dictionary:
		for one: Variant in data["names"][host_name] if data["names"][host_name] is Array else []:
			if not one is Dictionary or not (one as Dictionary).get("ip", null) is String:
				return false
			one["ip"] = Ip.parse(str(one["ip"]))
		if not host_name is String or not is_list(data["names"][host_name]):
			return false
	is_on = true
	since = int(data["since"])
	_names = data["names"]
	return true


## Where a customer's own things look for our address now: what they remember of the customer's name.
static func where_from(sim: NetworkSim, customer: String) -> int:
	var host_name: String = str(sim.firm.customers.info("host_name", customer))
	return sim.name_memory.address_for_a_regular(host_name, ShopClock.now(sim.firm)) if sim.name_memory.has(host_name) else int(sim.firm.customers.of(customer)["name_ip"])


## When they went to an address that the name no longer leads to and did not get in, the result says so, and when they ask again.
static func note(sim: NetworkSim, customer: String, result: Dictionary) -> void:
	var host_name: String = str(sim.firm.customers.info("host_name", customer))
	if str(result["code"]) == "OK" or not sim.name_memory.has(host_name) or where_from(sim, customer) == sim.name_memory.address(host_name):
		return
	var its: Array = sim.name_memory.records(host_name)
	var now: int = ShopClock.now(sim.firm)
	var asked: int = last_asked(its, mini(sim.name_memory.since, now), now)
	result["plain"] = "%s %s" % [result["plain"], sim.error_text("NAME_REMEMBERED", {"name": host_name, "ip": Ip.to_text(where_from(sim, customer)),
			"time": GameDate.time_text((asked + int(record_at(its, asked)["minutes"])) % DAY)})]
