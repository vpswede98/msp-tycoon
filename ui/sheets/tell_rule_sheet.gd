class_name TellRuleSheet
extends Router5Sheet
## What the player tells Jocke on the phone: the rules of the garage's router as they are, and a line to fill in.
## He types it in there. Rules can be added and changed this way. What else there is to do, such as moving one or
## taking it away, is done at the router itself.
##
## Opened with show_rules(), and asks with rule_add_requested and rule_change_requested.

var _tell: Dictionary = {}
var _intro: Label


func _init() -> void:
	super()
	_tell = Loose.page_words("dictate")
	set_meta("card", str(_tell["card"]))
	set_features({"outside": true})
	_tabs.visible = false
	_intro = make_text(str(_tell["intro"]))
	content.add_child(_intro)
	content.move_child(_intro, 0)


## `device` is the garage's router. With `rule_id` that rule is the one to change.
func show_rules(device: Dictionary, firm: Dictionary, rule_id: int = -1) -> void:
	_tabs.current_tab = PAGES.size()
	set_wanted("rules", rule_id)
	show_router(device, firm)
	set_title(str(_tell["title"]))


func _write_form() -> void:
	super()
	_rule_go.text = str(_tell.get("tell_change" if _editing >= 0 else "tell", ""))


## On the phone a rule can only be said again.
func _row_button(row: HBoxContainer, id: int, button_name: String, on_press: Callable) -> Button:
	var button: Button = super(row, id, button_name, on_press)
	button.visible = button_name == "Edit"
	return button


func _fill_start() -> void:
	super()
	_start.visible = false
