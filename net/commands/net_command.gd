class_name NetCommand
extends RefCounted
## Base class for everything a player can ask the host to do.
##
## A command is only data until the host runs it: validate() says whether it is allowed
## and why not, apply() changes the simulation. to_dict() and from_dict() turn it into
## something that can be sent over the network or written to a replay log.

const TYPES: Dictionary = {
	"phone_night": "res://net/commands/phone_night_command.gd",
	"phone_say": "res://net/commands/phone_say_command.gd",
	"phone_rota": "res://net/commands/phone_rota_command.gd",
	"shop_work": "res://net/commands/shop_work_command.gd",
	"shop_drive": "res://net/commands/shop_drive_command.gd",
	"shop_look": "res://net/commands/shop_look_command.gd",
	"shop_name": "res://net/commands/shop_name_command.gd",
	"set_own_pay": "res://net/commands/set_own_pay_command.gd",
	"read_letter": "res://net/commands/read_letter_command.gd",
	"spring_call": "res://net/commands/spring_call_command.gd",
	"skip_note": "res://net/commands/skip_note_command.gd",
	"build_table": "res://net/commands/build_table_command.gd",
	"visit_home": "res://net/commands/visit_home_command.gd",
	"leave_home": "res://net/commands/leave_home_command.gd",
	"look_at_home": "res://net/commands/look_at_home_command.gd",
	"measure_home": "res://net/commands/measure_home_command.gd",
	"write_pad": "res://net/commands/write_pad_command.gd",
	"write_offer": "res://net/commands/write_offer_command.gd",
	"shut_envelope": "res://net/commands/shut_envelope_command.gd",
	"home_work": "res://net/commands/home_work_command.gd",
	"home_ask": "res://net/commands/home_ask_command.gd",
	"home_moment": "res://net/commands/home_moment_command.gd",
	"make_standard": "res://net/commands/make_standard_command.gd",
	"change_standard": "res://net/commands/change_standard_command.gd",
	"use_standard": "res://net/commands/use_standard_command.gd",
	"sign_form": "res://net/commands/sign_form_command.gd",
	"send_paper": "res://net/commands/send_paper_command.gd",
	"judge_line": "res://net/commands/judge_line_command.gd",
	"roll_out": "res://net/commands/roll_out_command.gd",
	"write_why": "res://net/commands/write_why_command.gd",
	"connect_cable": "res://net/commands/connect_cable_command.gd",
	"disconnect_cable": "res://net/commands/disconnect_cable_command.gd",
	"set_pc_address": "res://net/commands/set_pc_address_command.gd",
	"set_router_port": "res://net/commands/set_router_port_command.gd",
	"ping": "res://net/commands/ping_command.gd",
	"renew_address": "res://net/commands/renew_address_command.gd",
	"reach_from_machine": "res://net/commands/reach_from_machine_command.gd",
	"reset": "res://net/commands/reset_command.gd",
	"order_fibre": "res://net/commands/order_fibre_command.gd",
	"change_plan": "res://net/commands/change_plan_command.gd",
	"order_item": "res://net/commands/order_item_command.gd",
	"return_item": "res://net/commands/return_item_command.gd",
	"place_device": "res://net/commands/place_device_command.gd",
	"store_device": "res://net/commands/store_device_command.gd",
	"end_day": "res://net/commands/end_day_command.gd",
	"set_router_lan": "res://net/commands/set_router_lan_command.gd",
	"set_internet": "res://net/commands/set_internet_command.gd",
	"answer_staff": "res://net/commands/answer_staff_command.gd",
	"buy_for_staff": "res://net/commands/buy_for_staff_command.gd",
	"give_notice": "res://net/commands/give_notice_command.gd",
	"hang_note": "res://net/commands/hang_note_command.gd",
	"hang_standard": "res://net/commands/hang_standard_command.gd",
	"bill_way": "res://net/commands/bill_way_command.gd",
	"bill_call": "res://net/commands/bill_call_command.gd",
	"bill_bag": "res://net/commands/bill_bag_command.gd",
	"bill_invoice": "res://net/commands/bill_invoice_command.gd",
	"bill_mail": "res://net/commands/bill_mail_command.gd",
	"bill_door": "res://net/commands/bill_door_command.gd",
	"hire": "res://net/commands/hire_command.gd",
	"meet": "res://net/commands/meet_command.gd",
	"ring_errand": "res://net/commands/ring_errand_command.gd",
	"say": "res://net/commands/say_command.gd",
	"set_hours": "res://net/commands/set_hours_command.gd",
	"write_paper": "res://net/commands/write_paper_command.gd",
	"free_lease": "res://net/commands/free_lease_command.gd",
	"set_nat": "res://net/commands/set_nat_command.gd",
	"lookup": "res://net/commands/lookup_command.gd",
	"note_seen": "res://net/commands/note_seen_command.gd",
	"buy_server": "res://net/commands/buy_server_command.gd",
	"level_server": "res://net/commands/level_server_command.gd",
	"do_stop": "res://net/commands/do_stop_command.gd",
	"set_power": "res://net/commands/set_power_command.gd",
	"set_server_address": "res://net/commands/set_server_address_command.gd",
	"set_firm_name": "res://net/commands/set_firm_name_command.gd",
	"set_dhcp": "res://net/commands/set_dhcp_command.gd",
	"create_machine": "res://net/commands/create_machine_command.gd",
	"set_machine": "res://net/commands/set_machine_command.gd",
	"set_machine_power": "res://net/commands/set_machine_power_command.gd",
	"delete_machine": "res://net/commands/delete_machine_command.gd",
	"add_rule": "res://net/commands/add_rule_command.gd",
	"remove_rule": "res://net/commands/remove_rule_command.gd",
	"change_rule": "res://net/commands/change_rule_command.gd",
	"move_rule": "res://net/commands/move_rule_command.gd",
	"connect": "res://net/commands/connect_command.gd",
	"ask_micke": "res://net/commands/ask_micke_command.gd",
	"point_name": "res://net/commands/point_name_command.gd",
	"send_invoice": "res://net/commands/send_invoice_command.gd",
	"order_extra_address": "res://net/commands/order_extra_address_command.gd",
	"set_extra_address": "res://net/commands/set_extra_address_command.gd",
	"answer_customer": "res://net/commands/answer_customer_command.gd",
	"ask_customer": "res://net/commands/ask_customer_command.gd",
	"plan_stop": "res://net/commands/plan_stop_command.gd",
	"cancel_stop": "res://net/commands/cancel_stop_command.gd",
	"close_chapter": "res://net/commands/close_chapter_command.gd",
	"set_vlan": "res://net/commands/set_vlan_command.gd",
	"remove_vlan": "res://net/commands/remove_vlan_command.gd",
	"set_port_vlan": "res://net/commands/set_port_vlan_command.gd",
	"set_router_net": "res://net/commands/set_router_net_command.gd",
	"remove_router_net": "res://net/commands/remove_router_net_command.gd",
	"set_reach": "res://net/commands/set_reach_command.gd",
	"set_route": "res://net/commands/set_route_command.gd",
	"remove_route": "res://net/commands/remove_route_command.gd",
	"night_look": "res://net/commands/night_look_command.gd",
	"night_door": "res://net/commands/night_door_command.gd",
	"roll_generator": "res://net/commands/roll_generator_command.gd",
	"generator_lead": "res://net/commands/generator_lead_command.gd",
	"wall_plug": "res://net/commands/wall_plug_command.gd",
	"start_generator": "res://net/commands/start_generator_command.gd",
	"stop_generator": "res://net/commands/stop_generator_command.gd",
	"plug": "res://net/commands/plug_command.gd",
	"night_call_micke": "res://net/commands/night_call_micke_command.gd",
	"night_ring": "res://net/commands/night_ring_command.gd",
	"night_answer": "res://net/commands/night_answer_command.gd",
	"night_ring_out": "res://net/commands/night_ring_out_command.gd",
	"night_spared": "res://net/commands/night_spared_command.gd",
	"go": "res://net/commands/go_command.gd",
	"swap_device": "res://net/commands/swap_device_command.gd",
	"save_settings": "res://net/commands/save_settings_command.gd",
	"set_pc_auto": "res://net/commands/set_pc_auto_command.gd",
	"set_card_machine": "res://net/commands/set_card_machine_command.gd",
	"answer_phone": "res://net/commands/answer_phone_command.gd",
	"look": "res://net/commands/look_command.gd",
	"talk": "res://net/commands/talk_command.gd",
	"ask_pause": "res://net/commands/ask_pause_command.gd",
	"ask_guest": "res://net/commands/ask_guest_command.gd",
	"show_work": "res://net/commands/show_work_command.gd",
	"send_offer": "res://net/commands/send_offer_command.gd",
	"reply_mail": "res://net/commands/reply_mail_command.gd",
	"invoice_clinic": "res://net/commands/invoice_clinic_command.gd",
	"rent": "res://net/commands/rent_command.gd",
	"set_desk": "res://net/commands/set_desk_command.gd",
	"build_desk": "res://net/commands/build_desk_command.gd",
	"take_paper": "res://net/commands/take_paper_command.gd",
	"set_sign": "res://net/commands/set_sign_command.gd",
	"unplace_device": "res://net/commands/unplace_device_command.gd",
	"plug_hood": "res://net/commands/plug_hood_command.gd",
	"set_light": "res://net/commands/set_light_command.gd",
	"dictate_rule": "res://net/commands/dictate_rule_command.gd",
	"read_page": "res://net/commands/read_page_command.gd",
	"cut_cable": "res://net/commands/cut_cable_command.gd",
	"line_turn": "res://net/commands/line_turn_command.gd",
	"yard_plug": "res://net/commands/yard_plug_command.gd",
	"wall_box": "res://net/commands/wall_box_command.gd",
	"box_lead": "res://net/commands/box_lead_command.gd",
	"fibre_end": "res://net/commands/fibre_end_command.gd",
	"lay_fibre": "res://net/commands/lay_fibre_command.gd",
	"pin_sheet": "res://net/commands/pin_sheet_command.gd",
	"invoice_mill": "res://net/commands/invoice_mill_command.gd",
	"settle_zeb": "res://net/commands/settle_zeb_command.gd",
	"hear_customer": "res://net/commands/hear_customer_command.gd",
	"send_zeb": "res://net/commands/send_zeb_command.gd",
	"answer_zeb": "res://net/commands/answer_zeb_command.gd",
	"ask_zeb": "res://net/commands/ask_zeb_command.gd",
	"suggest_zeb": "res://net/commands/suggest_zeb_command.gd",
	"hang_up_zeb": "res://net/commands/hang_up_zeb_command.gd",
	"ask_stellan": "res://net/commands/ask_stellan_command.gd",
	"care_say": "res://net/commands/care_say_command.gd",
	"mark_log": "res://net/commands/mark_log_command.gd",
	"set_password": "res://net/commands/set_password_command.gd",
	"set_copy": "res://net/commands/set_copy_command.gd",
	"stop_copy": "res://net/commands/stop_copy_command.gd",
	"copy_now": "res://net/commands/copy_now_command.gd",
	"try_copy_back": "res://net/commands/try_copy_back_command.gd",
	"set_reach_ports": "res://net/commands/set_reach_ports_command.gd",
	"set_picture_address": "res://net/commands/set_picture_address_command.gd",
	"install_update": "res://net/commands/install_update_command.gd",
	"restart_pc": "res://net/commands/restart_pc_command.gd",
	"put_label": "res://net/commands/put_label_command.gd",
	"invoice_care": "res://net/commands/invoice_care_command.gd",
	"send_errand": "res://net/commands/send_errand_command.gd",
	"write_slips": "res://net/commands/write_slips_command.gd",
	"set_guard": "res://net/commands/set_guard_command.gd",
	"undo_update": "res://net/commands/undo_update_command.gd",
	"plan_updates": "res://net/commands/plan_updates_command.gd",
	"pc_power": "res://net/commands/pc_power_command.gd",
	"night_drive": "res://net/commands/night_drive_command.gd",
	"wipe_pc": "res://net/commands/wipe_pc_command.gd",
	"put_back": "res://net/commands/put_back_command.gd",
	"put_candle": "res://net/commands/put_candle_command.gd",
	"pick_notes": "res://net/commands/pick_notes_command.gd",
	"answer_mum": "res://net/commands/answer_mum_command.gd",
	"boy_answer": "res://net/commands/boy_answer_command.gd",
	"boy_ask": "res://net/commands/boy_ask_command.gd",
	"boy_city": "res://net/commands/boy_city_command.gd",
	"boy_tell": "res://net/commands/boy_tell_command.gd",
	"boy_send": "res://net/commands/boy_send_command.gd",
	"boy_form": "res://net/commands/boy_form_command.gd",
	"set_watch": "res://net/commands/set_watch_command.gd",
	"hang_lamp": "res://net/commands/hang_lamp_command.gd",
	"call_clinic": "res://net/commands/call_clinic_command.gd",
	"answer_auction": "res://net/commands/answer_auction_command.gd",
	"go_to_auction": "res://net/commands/go_to_auction_command.gd",
	"look_at_lot": "res://net/commands/look_at_lot_command.gd",
	"set_limit": "res://net/commands/set_limit_command.gd",
	"start_selling": "res://net/commands/start_selling_command.gd",
	"bid": "res://net/commands/bid_command.gd",
	"pass_lot": "res://net/commands/pass_lot_command.gd",
	"pay_auction": "res://net/commands/pay_auction_command.gd",
	"carry_lot": "res://net/commands/carry_lot_command.gd",
	"buy_from_jacket": "res://net/commands/buy_from_jacket_command.gd",
	"leave_auction": "res://net/commands/leave_auction_command.gd",
	"take_lamp": "res://net/commands/take_lamp_command.gd",
	"go_to_race": "res://net/commands/go_to_race_command.gd",
	"race_talk": "res://net/commands/race_talk_command.gd",
	"lay_cable": "res://net/commands/lay_cable_command.gd",
	"plug_road": "res://net/commands/plug_road_command.gd",
	"mend_road": "res://net/commands/mend_road_command.gd",
	"roll_up": "res://net/commands/roll_up_command.gd",
	"start_race": "res://net/commands/start_race_command.gd",
	"next_heat": "res://net/commands/next_heat_command.gd",
	"race_switch": "res://net/commands/race_switch_command.gd",
	"race_pay": "res://net/commands/race_pay_command.gd",
	"leave_race": "res://net/commands/leave_race_command.gd",
	"answer_roofs": "res://net/commands/answer_roofs_command.gd",
	"ask_roofs": "res://net/commands/ask_roofs_command.gd",
	"go_up": "res://net/commands/go_up_command.gd",
	"go_down": "res://net/commands/go_down_command.gd",
	"mount_dish": "res://net/commands/mount_dish_command.gd",
	"aim_dish": "res://net/commands/aim_dish_command.gd",
	"clamp_dish": "res://net/commands/clamp_dish_command.gd",
	"drop_cable": "res://net/commands/drop_cable_command.gd",
	"set_ports_vlan": "res://net/commands/set_ports_vlan_command.gd",
	"set_name": "res://net/commands/set_name_command.gd",
	"set_spanning_tree": "res://net/commands/set_spanning_tree_command.gd",
	"open_console": "res://net/commands/open_console_command.gd",
	"close_console": "res://net/commands/close_console_command.gd",
	"set_secret": "res://net/commands/set_secret_command.gd",
	"set_ports_shut": "res://net/commands/set_ports_shut_command.gd",
	"restart_device": "res://net/commands/restart_device_command.gd",
	"empty_device": "res://net/commands/empty_device_command.gd",
	"power_plug": "res://net/commands/power_plug_command.gd",
	"plug_console": "res://net/commands/plug_console_command.gd",
}


func type_name() -> String:
	return ""


## Whether the evening gets later by it. How much is in data/balance.json.
func takes_time() -> bool:
	return true


## How many times the minutes of its kind it takes.
func share_of_time() -> int:
	return 1


func to_dict() -> Dictionary:
	return {"type": type_name()}


## Fill this command from a dictionary made by to_dict().
func read(_data: Dictionary) -> void:
	return


## Returns {"ok": true} or {"ok": false, "code", "text", "field"}.
func validate(_sim: NetworkSim) -> Dictionary:
	return accept()


## Changes the simulation. Returns extra fields for the reply, or {}.
func apply(_sim: NetworkSim) -> Dictionary:
	return {}


## The command somebody sent, or null when it is not one. Every field has to be there and be
## of the right kind: a missing or broken one is never filled in with something that does
## something.
static func from_dict(data: Dictionary) -> NetCommand:
	return read_as(str(TYPES.get(str(data.get("type", "")), "")), data)


## The same for the command in this file, or null for "".
static func read_as(path: String, data: Dictionary) -> NetCommand:
	if path.is_empty():
		return null
	var script: GDScript = load(path) as GDScript
	var command: NetCommand = script.new() as NetCommand
	var shape: Dictionary = command.to_dict()
	for field: String in shape:
		if not data.has(field) or not _is_like(data[field], shape[field]):
			return null
	command.read(data)
	return command


## Whole numbers come back from JSON as floats, so 3.0 is a whole number and 3.5 is not.
static func _is_like(value: Variant, pattern: Variant) -> bool:
	if pattern is int:
		return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and absf(float(value)) < 1e9
	return typeof(value) == typeof(pattern)


static func accept() -> Dictionary:
	return {"ok": true, "code": "OK", "text": "", "field": ""}


static func refuse(code: String, text: String, field: String = "") -> Dictionary:
	return {"ok": false, "code": code, "text": text, "field": field}
