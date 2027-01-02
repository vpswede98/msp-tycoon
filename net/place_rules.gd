class_name PlaceRules
extends RefCounted
## Everything is done where it stands. The host asks check() before every command, so none of the
## others has to know where the player is. That is the host's own knowledge: a player's computer
## cannot say that it is somewhere else.

## What is done at a device, and the field in the command that names it.
const AT_DEVICE: Dictionary = {
	"ping": "from_device", "lookup": "from_device", "connect": "from_device", "set_pc_address": "device_id", "set_pc_auto": "device_id", "renew_address": "device_id",
	"set_router_lan": "device_id", "set_internet": "device_id", "set_nat": "device_id", "save_settings": "device_id",
	"set_dhcp": "device_id", "free_lease": "device_id", "set_extra_address": "device_id", "add_rule": "device_id", "remove_rule": "device_id",
	"change_rule": "device_id", "move_rule": "device_id", "set_vlan": "device_id", "remove_vlan": "device_id",
	"set_port_vlan": "device_id", "set_router_net": "device_id", "remove_router_net": "device_id", "set_reach": "device_id",
	"store_device": "device_id", "set_password": "device_id", "set_reach_ports": "device_id", "install_update": "device_id", "restart_pc": "device_id",
	"set_guard": "device_id", "undo_update": "device_id", "pc_power": "device_id", "wipe_pc": "device_id", "put_back": "device_id",
	"set_ports_vlan": "device_id", "set_name": "device_id", "set_spanning_tree": "device_id", "open_console": "device_id", "restart_device": "device_id", "empty_device": "device_id",
	"power_plug": "device_id", "plug_console": "device_id", "close_console": "device_id", "set_secret": "device_id", "set_ports_shut": "device_id",
	"set_route": "device_id", "remove_route": "device_id",
}
## What is done with a cable: both ends of it have to be here.
const WITH_CABLE: PackedStringArray = ["connect_cable", "disconnect_cable"]
## What is unpacked, in the place it was bought for.
const WITH_ORDER: PackedStringArray = ["place_device", "swap_device", "unplace_device"]
## The post, the papers and the phone: a desk of our own.
const AT_DESK: PackedStringArray = ["ask_micke", "ask_customer", "answer_customer", "point_name", "send_invoice", "set_firm_name", "plan_stop", "cancel_stop",
		"order_fibre", "change_plan", "order_item", "return_item", "buy_server", "order_extra_address",
		"send_offer", "reply_mail", "invoice_clinic", "read_page", "invoice_mill", "ring_errand", "write_paper", "buy_for_staff", "set_hours", "give_notice",
		"settle_zeb", "hear_customer", "send_zeb", "answer_zeb", "ask_zeb", "suggest_zeb", "hang_up_zeb", "pick_notes", "answer_mum",
		"boy_answer", "boy_ask", "boy_city", "boy_tell", "boy_send", "boy_form",
		"invoice_care", "send_errand", "write_slips", "plan_updates", "answer_auction", "answer_roofs", "ask_roofs",
		"make_standard", "change_standard", "use_standard", "hang_standard",
		"bill_way", "bill_call", "bill_bag", "bill_invoice", "bill_mail", "bill_door",
		"sign_form", "send_paper", "judge_line", "roll_out", "write_why"]
## What is done in the Server window, at PC-1 when nothing else is said, and the field that says which PC it is.
const AT_SCREEN: Dictionary = {"create_machine": "from_device", "set_machine": "from_device", "set_machine_power": "from_device", "delete_machine": "from_device", "set_watch": "from_device"}
## The server, what is on it, the old router, the generator and the phone on the bench.
const IN_GARAGE: PackedStringArray = ["do_stop", "reach_from_machine", "level_server", "answer_phone",
		"set_power", "set_server_address", "set_router_port",
		"night_look", "night_door", "roll_generator", "generator_lead", "start_generator", "stop_generator", "plug", "wall_plug", "night_call_micke",
		"night_ring", "night_answer", "night_ring_out", "night_spared"]
## What is done anywhere, or finds out for itself what is here.
const ANYWHERE: PackedStringArray = ["go", "end_day", "note_seen", "close_chapter", "reset", "set_card_machine", "look", "talk", "ask_pause", "ask_guest", "show_work",
		"rent", "set_desk", "build_desk", "take_paper", "set_sign", "set_light", "plug_hood", "dictate_rule", "cut_cable", "yard_plug", "wall_box", "box_lead", "fibre_end", "lay_fibre", "line_turn", "say", "hang_note", "meet", "hire", "answer_staff", "pin_sheet",
		"ask_stellan", "care_say", "mark_log", "set_copy", "stop_copy", "copy_now", "try_copy_back", "set_picture_address", "put_label", "night_drive", "put_candle", "hang_lamp", "call_clinic",
		"go_to_auction", "look_at_lot", "set_limit", "start_selling", "bid", "pass_lot", "pay_auction", "carry_lot", "buy_from_jacket", "leave_auction",
		"phone_night", "phone_say", "phone_rota",
		"set_own_pay", "read_letter", "spring_call", "skip_note", "build_table", "visit_home", "leave_home", "look_at_home", "measure_home", "write_pad", "write_offer", "shut_envelope", "home_work", "home_ask", "home_moment", "shop_work", "shop_drive", "shop_look", "shop_name",
		"go_up", "go_down", "mount_dish", "aim_dish", "clamp_dish", "drop_cable",
		"take_lamp", "go_to_race", "race_talk", "lay_cable", "plug_road", "mend_road", "roll_up", "start_race", "next_heat", "race_switch", "race_pay", "leave_race"]
## What only the player does: the evening and the story are theirs, and so are the night and the firm itself.
const PLAYER_ONLY: PackedStringArray = ["end_day", "reset", "note_seen", "close_chapter", "read_page", "set_firm_name", "rent", "set_desk", "build_desk", "take_paper", "set_sign", "plug_hood",
		"talk", "answer_phone", "send_offer", "reply_mail", "show_work", "ask_pause", "ask_guest", "look", "line_turn", "dictate_rule", "pin_sheet",
		"plan_stop", "cancel_stop", "do_stop", "ask_micke", "ask_customer", "answer_customer",
		"night_look", "night_door", "roll_generator", "generator_lead", "start_generator", "stop_generator", "plug", "night_call_micke",
		"ring_errand", "say", "hang_note", "meet", "hire", "write_paper", "answer_staff", "buy_for_staff", "set_hours", "give_notice",
		"settle_zeb", "hear_customer", "send_zeb", "answer_zeb", "ask_zeb", "suggest_zeb", "hang_up_zeb", "pick_notes", "answer_mum",
		"boy_answer", "boy_ask", "boy_city", "boy_tell", "boy_send", "boy_form",
		"ask_stellan", "care_say", "mark_log", "set_copy", "stop_copy", "put_label", "invoice_care", "send_errand",
		"write_slips", "plan_updates", "pc_power", "night_drive", "wipe_pc", "put_back", "put_candle", "call_clinic",
		"answer_auction", "go_to_auction", "look_at_lot", "set_limit", "start_selling", "bid", "pass_lot", "pay_auction", "carry_lot", "buy_from_jacket", "leave_auction",
		"phone_night", "phone_say", "phone_rota",
		"set_own_pay", "read_letter", "spring_call", "skip_note", "build_table", "visit_home", "leave_home", "look_at_home", "measure_home", "write_pad", "write_offer", "shut_envelope", "home_work", "home_ask", "home_moment", "shop_work", "shop_drive", "shop_look", "shop_name",
		"answer_roofs", "ask_roofs", "go_up", "go_down", "mount_dish", "aim_dish", "clamp_dish", "drop_cable",
		"make_standard", "change_standard", "use_standard", "hang_standard",
		"take_lamp", "go_to_race", "race_talk", "lay_cable", "plug_road", "mend_road", "roll_up", "start_race", "next_heat", "race_switch", "race_pay", "leave_race",
		"bill_way", "bill_call", "bill_bag", "bill_invoice", "bill_mail", "bill_door",
		"sign_form", "send_paper", "judge_line", "roll_out", "write_why"]


static func check(sim: NetworkSim, command: NetCommand) -> Dictionary:
	var type: String = command.type_name()
	if sim.who != NetworkSim.PLAYER and (PLAYER_ONLY.has(type) or sim.firm.night_call.is_on()):
		return NetCommand.refuse("ONLY_PLAYER", sim.error_text("ONLY_PLAYER"))
	var agreed: Dictionary = SchoolWork.check(sim, type)
	if not bool(agreed["ok"]):
		return agreed
	var data: Dictionary = command.to_dict()
	if AT_DEVICE.has(type):
		return _check_device(sim, str(data[AT_DEVICE[type]]))
	if AT_SCREEN.has(type):
		return _check_device(sim, str(data.get(AT_SCREEN[type], NetworkSim.SENDER)))
	if type == "connect_cable":
		var first: Dictionary = _check_device(sim, sim.device_of(str(data["port_a"])))
		if bool(first["ok"]):
			first = _check_device(sim, sim.device_of(str(data["port_b"])))
		return first if not bool(first["ok"]) else HomeWork.check_cable(sim, str(data["port_a"]), str(data["port_b"]))
	if type == "disconnect_cable":
		return _check_device(sim, sim.device_of(sim.cable_end(int(data["cable_id"]))))
	if WITH_ORDER.has(type):
		var order: Dictionary = sim.firm.order_info(int(data["order_id"]))
		var site: String = str(order.get("site", NetworkSim.GARAGE))
		if order.is_empty() or site == sim.place:
			return NetCommand.accept()
		return NetCommand.refuse("NOT_THERE", sim.error_text("ORDER_ELSEWHERE", {"name": sim.firm.said(str(order["item"])), "place": Sites.called(sim, site)}))
	if AT_DESK.has(type) and not Sites.is_ours(sim, sim.place):
		return NetCommand.refuse("NOT_THERE", sim.error_text("AT_OUR_DESK"))
	if IN_GARAGE.has(type) and sim.place != NetworkSim.GARAGE:
		return NetCommand.refuse("NOT_THERE", sim.error_text("IN_THE_GARAGE"))
	return NetCommand.accept()


## Something nobody knows of is left for the command itself to refuse.
static func _check_device(sim: NetworkSim, device_id: String) -> Dictionary:
	if not sim.has_device(device_id):
		return NetCommand.accept()
	var values: Dictionary = {"device": sim.device_name(device_id), "place": Sites.called(sim, sim.site_of(device_id))}
	if sim.site_of(device_id) != sim.place and not (sim.who == NetworkSim.PLAYER and sim.site_of(device_id) == sim.firm.standard.at):
		return NetCommand.refuse("NOT_THERE", sim.error_text("NOT_THERE", values))
	if SiteTalk.is_shut_in(sim, device_id):
		return NetCommand.refuse("DOOR_SHUT", sim.error_text("DOOR_SHUT", values))
	if bool(sim.dev(device_id).info.get("theirs", false)):
		return NetCommand.refuse("NOT_OURS", sim.error_text("NOT_OURS", values))
	return NetCommand.accept()
