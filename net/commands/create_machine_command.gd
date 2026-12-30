class_name CreateMachineCommand
extends NetCommand
## Make a new machine on the server, through the server's page on PC-1. It gets the memory
## and disk promised to it at once, and is off until it is started.

var name: String = ""
var memory: int = 0
var disk: int = 0
var system: String = ""
var ip: String = ""
var mask: String = ""
var gateway: String = ""
## Who it is for, or "" for nobody yet.
var customer: String = ""
## The tag on what it sends, or 0 for none.
var vlan: int = 0
## The PC the Server window is open on: PC-1, or the one in the firm's own premises.
var from_device: String = NetworkSim.SENDER
## Which of the two servers it is made on, and the network port of it that it hangs on.
var host: String = NetworkSim.SERVER
var nic: String = Hosting.PORT


func _init(name_value: String = "", memory_value: int = 0, disk_value: int = 0, system_value: String = "",
		ip_value: String = "", mask_value: String = "", gateway_value: String = "",
		customer_value: String = "", vlan_value: int = 0, from_device_value: String = NetworkSim.SENDER,
		host_value: String = NetworkSim.SERVER, nic_value: String = Hosting.PORT) -> void:
	name = name_value.strip_edges()
	memory = memory_value
	disk = disk_value
	system = system_value.strip_edges()
	ip = ip_value.strip_edges()
	mask = mask_value.strip_edges()
	gateway = gateway_value.strip_edges()
	customer = customer_value.strip_edges()
	vlan = vlan_value
	from_device = from_device_value.strip_edges()
	host = host_value.strip_edges()
	nic = nic_value.strip_edges()


func type_name() -> String:
	return "create_machine"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "name": name, "memory": memory, "disk": disk, "system": system, "ip": ip, "mask": mask, "gateway": gateway,
			"customer": customer, "vlan": vlan}
	if from_device != NetworkSim.SENDER:
		out["from_device"] = from_device
	if host != NetworkSim.SERVER:
		out["host"] = host
	if nic != Hosting.PORT:
		out["nic"] = nic
	return out


func read(data: Dictionary) -> void:
	name = str(data.get("name", "")).strip_edges()
	memory = int(data.get("memory", 0))
	disk = int(data.get("disk", 0))
	system = str(data.get("system", "")).strip_edges()
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()
	gateway = str(data.get("gateway", "")).strip_edges()
	customer = str(data.get("customer", "")).strip_edges()
	vlan = int(data.get("vlan", 0))
	from_device = str(data.get("from_device", NetworkSim.SENDER)).strip_edges()
	host = str(data.get("host", NetworkSim.SERVER)).strip_edges()
	nic = str(data.get("nic", Hosting.PORT)).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var page: Dictionary = sim.check_server_page(from_device, host)
	if not bool(page["ok"]):
		return page
	var verdict: Dictionary = sim.judged(sim.hosting.check_name(name))
	if not bool(verdict["ok"]):
		return verdict
	verdict = sim.judged(sim.hosting.check_size(memory, disk, system, null, host))
	if not bool(verdict["ok"]):
		return verdict
	var address: Dictionary = sim.check_host(ip, mask, gateway)
	if not bool(address["ok"]):
		return address
	verdict = sim.check_customer(customer)
	if not bool(verdict["ok"]):
		return verdict
	verdict = sim.check_tag(vlan)
	if not bool(verdict["ok"]):
		return verdict
	verdict = Checks.check_nic(sim, host, nic)
	if not bool(verdict["ok"]):
		return verdict
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return {"machine_id": sim.create_machine(name, memory, disk, system, Ip.parse(ip), Ip.parse(mask), Ip.parse(gateway), customer, vlan, host, nic)}
