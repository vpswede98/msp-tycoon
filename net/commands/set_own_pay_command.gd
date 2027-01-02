class_name SetOwnPayCommand
extends NetCommand
## The line in the cash book: whether the player is paid every month from now on, or not yet. See OwnPay.

var wants: bool = false


func _init(wants_value: bool = false) -> void:
	wants = wants_value


func type_name() -> String:
	return "set_own_pay"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "wants": wants}


func read(data: Dictionary) -> void:
	wants = data.get("wants", false) == true


func validate(sim: NetworkSim) -> Dictionary:
	return OwnPay.check(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return OwnPay.choose(sim, wants)
