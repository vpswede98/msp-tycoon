class_name LabPoolCommand
extends LabCommand
## A range of addresses that a server, a machine on one, or a router hands out for a network: see LabPool.to_dict() for the fields. With id 0 it is
## a new one, and with nothing in `pool` the one with that id is taken away.

var device: String = ""
var id: int = 0
var pool: Dictionary = {}


func _init(device_value: String = "", id_value: int = 0, pool_value: Dictionary = {}) -> void:
	device = device_value
	id = id_value
	pool = pool_value.duplicate()


func type_name() -> String:
	return "lab_pool"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device": device, "id": id, "pool": pool.duplicate()}


func read(data: Dictionary) -> void:
	device = str(data["device"])
	id = int(data["id"])
	pool = (data["pool"] as Dictionary).duplicate()


func check(sheet: LabSim) -> Dictionary:
	return LabDhcp.check(sheet, device, id, pool)


## {"id"}
func carry_out(sheet: LabSim) -> Dictionary:
	var made: LabPool = LabDhcp.check(sheet, device, id, pool).get("pool")
	var its: int = LabDhcp.put(sheet, device, id, made)
	sheet._settle()
	return {"id": its}
