class_name ShutEnvelopeCommand
extends NetCommand
## Put the paper in the envelope and shut it. Nothing can be changed after that. See SpringPrice.


func type_name() -> String:
	return "shut_envelope"


func takes_time() -> bool:
	return false


func validate(sim: NetworkSim) -> Dictionary:
	return SpringPrice.check_shut(sim)


func apply(sim: NetworkSim) -> Dictionary:
	return SpringPrice.shut(sim)
