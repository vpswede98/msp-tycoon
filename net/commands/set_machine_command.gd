class_name SetMachineCommand
extends NetCommand
## Change a machine on the server. The address can change at any time, the memory and disk
## only while it is off, and the disk only upward. With `customer` "" it stays with whoever has it.

var machine_id: String = ""
var memory: int = 0
var disk: int = 0
var ip: String = ""
var mask: String = ""
var gateway: String = ""
var customer: String = ""
## The tag on what it sends, 0 for none, or -1 to leave it as it is.
var vlan: int = -1
## The PC the Server window is open on: PC-1, or the one in the firm's own premises.
var from_device: String = NetworkSim.SENDER
## The network port of its server it hangs on, or "" to leave it where it is. It stays on its server.
var nic: String = ""


func _init(machine_id_value: String = "", memory_value: int = 0, disk_value: int = 0, ip_value: String = "",
		mask_value: String = "", gateway_value: String = "", customer_value: String = "", vlan_value: int = -1,
		from_device_value: String = NetworkSim.SENDER, nic_value: String = "") -> void:
	machine_id = machine_id_value.strip_edges()
	memory = memory_value
	disk = disk_value
	ip = ip_value.strip_edges()
	mask = mask_value.strip_edges()
	gateway = gateway_value.strip_edges()
	customer = customer_value.strip_edges()
	vlan = vlan_value
	from_device = from_device_value.strip_edges()
	nic = nic_value.strip_edges()


func type_name() -> String:
	return "set_machine"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "machine_id": machine_id, "memory": memory, "disk": disk, "ip": ip, "mask": mask, "gateway": gateway,
			"customer": customer, "vlan": vlan}
	if from_device != NetworkSim.SENDER:
		out["from_device"] = from_device
	if nic != "":
		out["nic"] = nic
	return out


func read(data: Dictionary) -> void:
	machine_id = str(data.get("machine_id", "")).strip_edges()
	memory = int(data.get("memory", 0))
	disk = int(data.get("disk", 0))
	ip = str(data.get("ip", "")).strip_edges()
	mask = str(data.get("mask", "")).strip_edges()
	gateway = str(data.get("gateway", "")).strip_edges()
	customer = str(data.get("customer", "")).strip_edges()
	vlan = int(data.get("vlan", -1))
	from_device = str(data.get("from_device", NetworkSim.SENDER)).strip_edges()
	nic = str(data.get("nic", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var host: String = sim.host_of(machine_id)
	if host == "":
		host = NetworkSim.SERVER
	var page: Dictionary = sim.check_server_page(from_device, host)
	if not bool(page["ok"]):
		return page
	var machine: NetworkSim.SimDevice = sim.hosting.machine(machine_id)
	if machine == null:
		return refuse("UNKNOWN_MACHINE", sim.error_text("UNKNOWN_MACHINE"))
	if machine.on and (memory != machine.memory or disk != machine.disk):
		return refuse("MACHINE_RUNNING", sim.error_text("MACHINE_RUNNING_CHANGE", {"name": machine.name}), "memory" if memory != machine.memory else "disk")
	if disk < machine.disk:
		return refuse("DISK_SHRINKS", sim.error_text("MACHINE_DISK_SHRINKS", {"name": machine.name, "value": machine.disk}), "disk")
	var verdict: Dictionary = sim.judged(sim.hosting.check_size(memory, disk, machine.system, machine, host))
	if not bool(verdict["ok"]):
		return verdict
	var address: Dictionary = sim.check_host(ip, mask, gateway)
	if not bool(address["ok"]):
		return address
	verdict = sim.check_customer(customer)
	if not bool(verdict["ok"]):
		return verdict
	if vlan != -1:
		verdict = sim.check_tag(vlan)
		if not bool(verdict["ok"]):
			return verdict
	if nic != "":
		verdict = Checks.check_nic(sim, host, nic)
		if not bool(verdict["ok"]):
			return verdict
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_machine(machine_id, memory, disk, Ip.parse(ip), Ip.parse(mask), Ip.parse(gateway), customer, vlan, nic)
	return {}
