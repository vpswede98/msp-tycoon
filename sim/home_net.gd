class_name HomeNet
extends RefCounted
## Sippbacken's own network as it is before anybody has been there: an old switch under the desk in the office, eight sockets in the walls of which three
## are used, and a fibre box with nothing in it. It is the same home as in data/standard_sites.json, with the same things in it, so that what is wired
## there by hand is what the standard is made from. What differs is in data/home_net.json. See Standard and SpringPrice.

const PATH := "res://data/home_net.json"


static func place() -> String:
	return str(OutWork.read_file(PATH)["place"])


## The place in the shape Sites wants it: what is there today, wired as it is, and what is brought there, which is not present yet.
static func info() -> Dictionary:
	var file: Dictionary = OutWork.read_file(PATH)
	var out: Dictionary = (OutWork.read_file(Standard.SITES_PATH)[place()] as Dictionary).duplicate(true)
	for device: Dictionary in out["devices"]:
		if (file["brought"] as Array).has(device["id"]):
			device["present"] = false
		device.merge((file["set"] as Dictionary).get(device["id"], {}) as Dictionary, true)  # nothing lends any numbers there today, so they have been typed in
	(out["devices"] as Array).append_array((file["devices"] as Array).duplicate(true))
	(out["needs"] as Array).append_array((file["needs"] as Array).duplicate(true))
	out["cables"] = (file["cables"] as Array).duplicate(true)
	return out


## The boxes that are brought there.
static func brought() -> Array:
	return (OutWork.read_file(PATH)["brought"] as Array).duplicate()
