class_name PointNameCommand
extends NetCommand
## Let a customer's name on the internet lead to one of the router's addresses there. With
## no address given it is the router's first one.

var customer_id: String = Customers.MICKE
var ip: String = ""


func _init(customer: String = Customers.MICKE, ip_value: String = "") -> void:
	customer_id = customer.strip_edges()
	ip = ip_value.strip_edges()


func type_name() -> String:
	return "point_name"


func to_dict() -> Dictionary:
	return {"type": type_name(), "customer_id": customer_id, "ip": ip}


func read(data: Dictionary) -> void:
	customer_id = str(data.get("customer_id", Customers.MICKE)).strip_edges()
	ip = str(data.get("ip", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if customer_id != Customers.MICKE or not sim.firm.customers.has(customer_id):
		var known: Dictionary = AskCustomerCommand.check_answered(sim, customer_id)
		if not bool(known["ok"]):
			return known
	if sim.internet_address() < 0:
		return refuse("NO_INTERNET_ADDRESS", sim.error_text("NO_INTERNET_ADDRESS"))
	if ip.is_empty():
		return accept()
	if Ip.parse(ip) < 0:
		return refuse("BAD_ADDRESS", sim.error_text("POINT_FORMAT", {"value": ip}), "ip")
	if not sim.own_addresses().has(Ip.parse(ip)):
		var own: PackedStringArray = PackedStringArray()
		for address: int in sim.own_addresses():
			own.append(Ip.to_text(address))
		return refuse("NOT_OWN_ADDRESS", sim.error_text("POINT_NOT_OWN", {"value": ip, "own": " and ".join(own)}), "ip")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.point_name(customer_id, Ip.parse(ip))
	return {"name_ip": Ip.to_text(int(sim.firm.customers.of(customer_id)["name_ip"]))}
