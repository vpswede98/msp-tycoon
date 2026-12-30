class_name ReplyMailCommand
extends NetCommand
## Answer one of Eva's mails with one of the replies there are to it. She writes back the same evening.
## Also the mail of a customer who waits for Zeb ("customer_" and who it is): they get a line that somebody comes, and write no more.

var mail_id: String = ""
var choice: String = ""


func _init(mail_id_value: String = "", choice_value: String = "") -> void:
	mail_id = mail_id_value.strip_edges()
	choice = choice_value.strip_edges()


func type_name() -> String:
	return "reply_mail"


func to_dict() -> Dictionary:
	return {"type": type_name(), "mail_id": mail_id, "choice": choice}


func read(data: Dictionary) -> void:
	mail_id = str(data.get("mail_id", "")).strip_edges()
	choice = str(data.get("choice", "")).strip_edges()


## Who wrote, when the mail is from a customer of Zeb's, or "".
func _customer() -> String:
	var id: String = mail_id.trim_prefix("customer_")
	return id if id != mail_id and Zeb.all_order().has(id) else ""


func validate(sim: NetworkSim) -> Dictionary:
	if _customer() != "":
		return _validate_customer(sim)
	var in_care: bool = not sim.firm.care.mail(mail_id).is_empty()
	var mail: Dictionary = sim.firm.care.mail(mail_id) if in_care else sim.firm.clinic.mail(mail_id)
	var replies: Array = Care.replies_to(mail_id) if in_care else OutWork.replies_to(mail_id)
	if mail.is_empty():
		return refuse("NO_MAIL", sim.error_text("NO_SUCH_MAIL"), "mail_id")
	if replies.is_empty():
		return refuse("NO_ANSWER", sim.error_text("MAIL_NEEDS_NONE"), "mail_id")
	if str(mail["reply"]) != "":
		return refuse("ALREADY_ANSWERED", sim.error_text("MAIL_ANSWERED"), "mail_id")
	if not replies.has(choice):
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "choice")
	return accept()


func _validate_customer(sim: NetworkSim) -> Dictionary:
	var zeb: Zeb = sim.firm.zeb
	var id: String = _customer()
	var written: Array = zeb.done.duplicate()
	written.append(zeb.call)
	var theirs: Array = written.filter(func(one: Dictionary) -> bool: return str(one.get("id", "")) == id and (one["told"] as Dictionary).has("asked"))
	if theirs.is_empty() or str(Zeb.info(id)["wants"]["how"]) != "mail":
		return refuse("NO_MAIL", sim.error_text("NO_SUCH_MAIL"), "mail_id")
	if (theirs[0]["told"] as Dictionary).has("replied"):
		return refuse("ALREADY_ANSWERED", sim.error_text("MAIL_ANSWERED"), "mail_id")
	if not zeb.can_reply(id):
		return refuse("NO_ANSWER", sim.error_text("MAIL_NEEDS_NONE"), "mail_id")
	if choice != str(Zeb.info(id)["wants"]["reply"]["id"]):
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "choice")
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	if _customer() != "":
		Zeb.reply(sim)
		return {}
	if not sim.firm.care.mail(mail_id).is_empty():
		return Care.reply(sim, mail_id, choice)
	return OutWork.reply(sim, mail_id, choice)
