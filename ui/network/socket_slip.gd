class_name SocketSlip
extends Slip
## The sockets of one device: which are free, and where the cables in the others go.

signal picked(port_id: String)

const WIDE := 380.0
const TALLEST := 470.0

var _rows: VBoxContainer
var _scroll: ScrollContainer
var device_id: String = ""


func _init() -> void:
	super("Which socket?")
	name = "Sockets"
	visible = false
	custom_minimum_size.x = WIDE
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 3)
	_scroll.add_child(_rows)


## `sockets` is [{"id", "label", "is": what is set on it, or "", "to": who is at the other end, or ""}], in the order they sit on the box. `first` is
## the one that suits what is plugged in, or "" when there is none.
func ask(id: String, called: String, sockets: Array, first: String) -> void:
	device_id = id
	set_title(called)
	for old: Node in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	var free: Array = sockets.filter(func(socket: Dictionary) -> bool: return str(socket["to"]) == "")
	if free.is_empty():
		_rows.add_child(Slip.words("Every socket has a cable in it. Click one of those cables and press Delete to free its socket.", "Problem"))
	for socket: Dictionary in free:
		if str(socket["id"]) != first:
			continue
		var quick: Button = Slip.button("The first free one: %s" % socket["label"], "arrow")
		quick.name = "First"
		quick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		quick.pressed.connect(_pick.bind(first))
		_rows.add_child(quick)
	for socket: Dictionary in sockets:
		var is_free: bool = str(socket["to"]) == ""
		var its: String = str(socket["label"]) + (", " + str(socket["is"]) if str(socket["is"]) != "" else "")
		if is_free:
			var row := Button.new()
			row.name = str(socket["id"]).get_slice("/", 1)
			row.text = "%s, free" % its
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.pressed.connect(_pick.bind(str(socket["id"])))
			_rows.add_child(row)
		else:
			var taken: Label = Slip.words("%s goes to %s" % [its.left(1).to_upper() + its.substr(1) + ("," if str(socket["is"]) != "" else ""), socket["to"]], "Small")
			taken.custom_minimum_size.y = 30.0
			taken.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_rows.add_child(taken)
	_scroll.custom_minimum_size.y = minf(_rows.get_combined_minimum_size().y, TALLEST)
	visible = true
	for row: Node in _rows.get_children():
		if row is Button:
			(row as Button).grab_focus.call_deferred()
			break


func _pick(port_id: String) -> void:
	visible = false
	picked.emit(port_id)
