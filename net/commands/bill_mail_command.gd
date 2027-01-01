class_name BillMailCommand
extends NetCommand
## Write back to somebody whose machine is off, and say what it is about. See BillAfter.



func type_name() -> String:
	return "bill_mail"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return BillAfter.check_reply(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return BillAfter.reply(sim)
