class_name InvoiceSheet
extends "res://ui/sheets/sheet.gd"
## The firm's invoice, on the form from the pad on the bench: green print, filled in with a blue pen. The copies on
## the nail are on the yellow sheets, and so are they here. Before
## it is sent there is a button to post it. After that this is the firm's own copy, with a
## line in pen about when it went, and a stamp with the date once the money has come. With
## more than one there are arrows to leaf between the copies.
##
## The sheet only asks. The words and the customers' addresses come from data/invoice.json.

## `customer_id` is whose invoice is on show. `note` is what the player wrote on it, or "".
signal send_requested(customer_id: String, note: String)
## An invoice to the clinic: "visit" or "job".
signal clinic_send_requested(kind: String)
## The invoice to the sawmill.
signal mill_send_requested
## An invoice to the clinic for one of the evenings of its autumn: "visit", "copy" or "alone".
signal care_send_requested(kind: String)
signal note_requested(note_id: String)
## The player puts the stamp on the first copy that was ever paid.
signal stamp_requested

const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const Loose := preload("res://ui/sheets/loose_sheet.gd")

const NOTE_ID := "invoice"
const FIRST_CUSTOMER := "micke"
## The one that pays by the hour and by the job, and not for a machine.
const CLINIC := "clinic"
const MILL := "mill"
## The clinic again, for what the autumn led to. Those are kept by themselves.
const CARE := "care"
## What an invoice of each kind is for, by the evening it was done on: see CareWork.look().
const CARE_DONE: Dictionary = {"visit": Care.XRAY, "copy": Care.COPY, "alone": Care.ALONE, "night": Care.NIGHT}
const BY_THE_HOUR: PackedStringArray = ["night"]   ## of those, the ones with hours on them
## The most that fits on the line for a note.
const NOTE_MOST := 40
## Words the sheet has of its own. Those in data/invoice.json win over them.
const OWN_WORDS: Dictionary = {"note_line": "Note on the invoice", "note_about": "If they asked for one. At most 40 characters.",
	"note_printed": "Note:"}
## A customer who has come this far can be sent an invoice.
const READY: PackedStringArray = ["reached", "invoiced", "paid"]
const ADDRESS_WIDTH := 300.0
const COUNT_WIDTH := 90.0
const PRICE_WIDTH := 120.0
const PEN_SIZE := 24

var _words: Dictionary = {}
var _page: InvoicePage
var _sender: Label
var _sender_lines: Label
var _printed: Label
var _copy: Label
var _facts: VBoxContainer
var _address: Label
var _table: VBoxContainer
var _note_row: HBoxContainer      # the line to write on, and what it is for
var _note: LineEdit
var _note_printed: Label          # the same line once it is printed
var _notes: Dictionary = {}       # what has been written and not sent: "customer:day" -> text
var _pay: Label
var _pay_sum: Label
var _foot: HBoxContainer
var _pen: Label
var _status: Label
var _post: Button
var _stamp_it: Button
var _shown_state: String = ""
var _firm: Dictionary = {}
var _pages: Array[Dictionary] = []   # the sent invoices, and {"customer"} for the one to write
var _at: int = 0
var _leaf: HBoxContainer
var _older: Button
var _newer: Button
var _which: Label


func _init() -> void:
	super()
	sheet_size = Vector2(920, 400)
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(NOTE_ID))

	_leaf = HBoxContainer.new()
	_leaf.add_theme_constant_override("separation", 10)
	_header_buttons.add_child(_leaf)
	_header_buttons.move_child(_leaf, 0)
	# The older ones lie under the newer, so the arrow down the pile is the right-hand one
	# and stays where it is when there is nothing newer to go back to.
	_newer = make_button("", "arrow")
	var back: Control = _newer.get_node("Mark") as Control
	back.pivot_offset = back.size / 2.0
	back.scale.x = -1.0
	_newer.pressed.connect(_turn.bind(1))
	_leaf.add_child(_newer)
	_which = Label.new()
	_which.theme_type_variation = "Small"
	_which.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_leaf.add_child(_which)
	_older = make_button("", "arrow")
	_older.pressed.connect(_turn.bind(-1))
	_leaf.add_child(_older)

	_page = InvoicePage.new()
	content.add_child(_page)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 10)
	_page.add_child(lines)

	var top := HBoxContainer.new()
	lines.add_child(top)
	var from := VBoxContainer.new()
	from.add_theme_constant_override("separation", 0)
	from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(from)
	_sender = make_text("", "Title")
	from.add_child(_sender)
	_sender_lines = make_text("", "Small")
	from.add_child(_sender_lines)
	var kind := VBoxContainer.new()
	kind.add_theme_constant_override("separation", 0)
	kind.custom_minimum_size.x = ADDRESS_WIDTH
	top.add_child(kind)
	_printed = make_text("", "Heading")
	_printed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kind.add_child(_printed)
	_copy = make_text("", "Small")
	_copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kind.add_child(_copy)

	# The customer stands to the right, where a Swedish window envelope has its window.
	var middle := HBoxContainer.new()
	middle.custom_minimum_size.y = 150.0
	lines.add_child(middle)
	_facts = VBoxContainer.new()
	_facts.add_theme_constant_override("separation", 2)
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(_facts)
	_address = make_text("")
	_address.size_flags_horizontal = Control.SIZE_FILL
	_address.custom_minimum_size.x = ADDRESS_WIDTH
	middle.add_child(_address)

	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 4)
	lines.add_child(_table)
	_note_row = HBoxContainer.new()
	_note_row.add_theme_constant_override("separation", 12)
	lines.add_child(_note_row)
	var caption := Label.new()
	caption.name = "Caption"
	caption.theme_type_variation = "Small"
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_note_row.add_child(caption)
	_note = LineEdit.new()
	_note.max_length = NOTE_MOST
	_note.context_menu_enabled = false
	_note.caret_blink = true
	_note.custom_minimum_size = Vector2(330, 36)
	_note.add_theme_font_override("font", Paper.ui_font())
	_note.text_changed.connect(func(text: String) -> void: _notes[_note_key()] = text)
	# Enter ends the writing. It does not post anything, and neither does a second one at once.
	_note.text_submitted.connect(func(_text: String) -> void:
		is_double_click()
		_post.grab_focus())
	_note_row.add_child(_note)
	var about: Label = make_text("", "Small")
	about.name = "About"
	about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_note_row.add_child(about)
	_note_printed = make_text("")
	lines.add_child(_note_printed)
	var gap := Control.new()
	gap.custom_minimum_size.y = 40.0
	lines.add_child(gap)

	var total := HBoxContainer.new()
	total.alignment = BoxContainer.ALIGNMENT_END
	lines.add_child(total)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Paper.flat(Color.TRANSPARENT, PaperLooks.FORM_GREEN, Vector4i(2, 2, 2, 2), 14.0, 6.0))
	total.add_child(box)
	var sum := HBoxContainer.new()
	sum.add_theme_constant_override("separation", 34)
	box.add_child(sum)
	_pay = Label.new()
	sum.add_child(_pay)
	_pay_sum = Label.new()
	sum.add_child(_pay_sum)

	lines.add_child(_rule(1))
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 26)
	lines.add_child(_foot)

	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 14)
	content.add_child(last)
	var said := VBoxContainer.new()
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	last.add_child(said)
	_pen = make_text("", "Hand")
	_pen.add_theme_font_size_override("font_size", 26)
	said.add_child(_pen)
	_status = make_text("", "Small")
	said.add_child(_status)
	_post = make_button("", "letter")
	_post.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_post.pressed.connect(func() -> void:
		if is_double_click():
			return
		_say("", false)
		if str(_pages[_at].get("customer", "")) == CLINIC:
			clinic_send_requested.emit(str(_pages[_at]["kind"]))
			return
		if str(_pages[_at].get("customer", "")) == CARE:
			care_send_requested.emit(str(_pages[_at]["kind"]))
			return
		if str(_pages[_at].get("customer", "")) == MILL:
			mill_send_requested.emit()
			return
		send_requested.emit(str(_pages[_at].get("customer", FIRST_CUSTOMER)), _note.text.strip_edges()))
	last.add_child(_post)
	_stamp_it = make_button("")
	_stamp_it.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stamp_it.pressed.connect(_put_stamp)
	last.add_child(_stamp_it)


## The stamp comes down on the paper, and what it left is there when the hand is gone.
func _put_stamp() -> void:
	if is_double_click() or not _is_unstamped():
		return
	stamp_requested.emit()
	_page.press()


func _is_unstamped() -> bool:
	return not _pages.is_empty() and _pages[_at].has("id") and int(_pages[_at].get("paid_day", -1)) >= 0 and not str(_pages[_at].get("customer", "")) in [CLINIC, MILL, CARE] and Guide.waits_for_stamp({"firm": _firm})


## Show the invoice for the firm as it is now and open the sheet. `words` is the parsed
## data/invoice.json, `firm` the host's "firm". It opens at the invoice there is to write
## for firm.current, or else at the newest copy. Call it again when the firm has changed.
func show_invoice(words: Dictionary, firm: Dictionary) -> void:
	var open_at: String = _key_of(_pages[_at]) if is_open and not _pages.is_empty() else ""
	var had: int = _pages.size()
	_words = words
	_firm = firm.duplicate(true)
	_find_pages()
	_at = _first_to_write()
	# A page the player is looking at stays up, unless there is a new one to write.
	if _pages.size() == had:
		for index: int in _pages.size():
			if _key_of(_pages[index]) == open_at:
				_at = index
	_show_page()


func _key_of(page: Dictionary) -> String:
	return str(page.get("customer", FIRST_CUSTOMER)) + str(page.get("kind", ""))


## A note belongs to one customer's invoice and to the evening it is written.
func _note_key() -> String:
	return "%s:%d" % [_pages[_at].get("customer", FIRST_CUSTOMER), int(_firm.get("day", 0))]


## The one that is written next, or the last of the sent ones when there is nothing to write. They are numbered in the order they lie.
func _first_to_write() -> int:
	for index: int in _pages.size():
		if not _pages[index].has("id"):
			return index
	return _pages.size() - 1


## The sent ones in the order they went, and last the one that is still to be written.
func _find_pages() -> void:
	_pages.clear()
	var invoices: Array = _firm.get("invoices", []) as Array
	var current: String = str(_firm.get("current", FIRST_CUSTOMER))
	for entry: Variant in invoices:
		_pages.append(entry as Dictionary)
		if str((entry as Dictionary).get("customer", FIRST_CUSTOMER)) == current:
			current = ""
	var state: String = str(((_firm.get("customers", {}) as Dictionary).get(current, {}) as Dictionary).get("state", ""))
	if current != "" and READY.has(state):
		_pages.append({"customer": current})
	var clinic: Dictionary = _firm.get("clinic", {}) as Dictionary
	for sent: Variant in clinic.get("invoices", []) as Array:
		_pages.append((sent as Dictionary).merged({"customer": CLINIC, "sent_day": (sent as Dictionary)["day"]}))
	var mill: Dictionary = _firm.get(MILL, {}) as Dictionary
	for sent: Variant in mill.get("invoices", []) as Array:
		_pages.append((sent as Dictionary).merged({"customer": MILL, "sent_day": (sent as Dictionary)["day"]}))
	var care: Dictionary = _firm.get(CARE, {}) as Dictionary
	for sent: Variant in care.get("invoices", []) as Array:
		_pages.append((sent as Dictionary).merged({"customer": CARE}))
	_pages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("id", 1 << 30)) < int(b.get("id", 1 << 30)))
	for due: Variant in clinic.get("due", []) as Array:
		_pages.append((due as Dictionary).merged({"customer": CLINIC}))
	for due: Variant in mill.get("due", []) as Array:
		_pages.append((due as Dictionary).merged({"customer": MILL}))
	for due: Variant in care.get("due", []) as Array:
		_pages.append((due as Dictionary).merged({"customer": CARE}))
	if _pages.is_empty():
		_pages.append({"customer": current if current != "" else FIRST_CUSTOMER})


func _turn(by: int) -> void:
	_at = clampi(_at + by, 0, _pages.size() - 1)
	_show_page()
	# At the last page the arrow that got here is gone, so the other one takes the focus.
	var next: Button = _newer if by > 0 else _older
	if next.disabled or not next.visible:
		next = _older if by > 0 else _newer
	next.grab_focus()


func _show_page() -> void:
	var words: Dictionary = _words
	var firm: Dictionary = _firm
	var invoices: Array = firm.get("invoices", []) as Array
	var customer_id: String = str(_pages[_at].get("customer", FIRST_CUSTOMER))
	var is_sent: bool = _pages[_at].has("id")
	var for_clinic: bool = customer_id in [CLINIC, MILL, CARE]  # a visit, and not a month of a machine
	var sent: Dictionary = _pages[_at] if is_sent else {}
	_leaf.visible = _pages.size() > 1
	_older.text = _word("older")
	_newer.text = _word("newer")
	_newer.visible = _at < _pages.size() - 1
	# At the bottom of the pile this one is not drawn, but keeps its room.
	_older.disabled = _at == 0
	_older.modulate.a = 0.0 if _older.disabled else 1.0
	_older.focus_mode = Control.FOCUS_NONE if _older.disabled else Control.FOCUS_ALL
	_which.text = _word("which", {"n": _at + 1, "count": _pages.size()})
	var paid_day: int = int(sent.get("paid_day", -1))
	var customer: Dictionary = (firm.get("customers", {}) as Dictionary).get(customer_id, {}) as Dictionary
	var number: String = str(int(sent.get("id", _at + 1)))  # those to write lie after the sent ones, and get the numbers that follow
	var amount: int = int(_pages[_at].get("amount", customer.get("price", 0)))
	var day: int = int(sent.get("sent_day", firm.get("day", 0)))
	var labels: Dictionary = words.get("labels", {}) as Dictionary
	var printed: Dictionary = words.get(CLINIC if customer_id == CARE else customer_id, {}) as Dictionary if for_clinic else (words.get("customers", {}) as Dictionary).get(customer_id, {}) as Dictionary
	var firm_name: String = str(firm.get("name", ""))

	set_title(_word("title_copy" if is_sent and _pages.size() == 1 else "title", {"number": number}))
	_sender.text = firm_name if firm_name != "" else _word("no_name")
	_sender_lines.text = _joined(words.get("from", []) as Array)
	_printed.text = _word("printed")
	_copy.text = _word("copy") if is_sent else ""
	_address.text = _joined(printed.get("address", []) as Array)

	_clear(_facts)
	_fact(str(labels.get("number", "")), number)
	_fact(str(labels.get("date", "")), _iso(day, firm))

	_clear(_table)
	_line(str(labels.get("what", "")), str(printed.get("hours" if _is_by_the_hour(customer_id, str(_pages[_at]["kind"])) else "pieces", "")) if for_clinic else str(labels.get("count", "")), str(labels.get("each", "")), str(labels.get("sum", "")), "Small")
	_table.add_child(_rule(2))
	if customer_id == MILL:
		_mill_lines(_pages[_at], printed)
	elif customer_id == CARE:
		_care_lines(_pages[_at], words.get(CARE, {}) as Dictionary)
	elif for_clinic:
		_clinic_lines(_pages[_at], printed)
	else:
		var machine: Dictionary = sent if sent.has("memory") else {} if is_sent else firm.get("machine", {}) as Dictionary
		var size: Dictionary = {"memory": int(machine.get("memory", customer.get("memory", 0))), "disk": int(machine.get("disk", customer.get("disk", 0)))}
		_line(Paper.fill(str(printed.get("line", "")), size), "1", Paper.kr(amount), Paper.kr(amount), "")
		_table.add_child(make_text(str(printed.get("line_under", ""))))
	(_note_row.get_node("Caption") as Label).text = _word("note_line")
	(_note_row.get_node("About") as Label).text = _word("note_about")
	_note_row.visible = not is_sent and not for_clinic
	# Setting the text moves the cursor, so it is only done when the words are other ones.
	var written: String = str(_notes.get(_note_key(), ""))
	if not is_sent and _note.text != written:
		_note.text = written
	var note: String = str(sent.get("note", "")).strip_edges()
	_set_line(_note_printed, "%s %s" % [_word("note_printed"), note] if note != "" else "")
	_pay.text = str(labels.get("pay", ""))
	_pay_sum.text = Paper.kr(amount)

	_clear(_foot)
	for pair: Array in [["giro", _word("giro")], ["mark", _word("mark", {"number": number})], ["phone", _word("phone")]]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_foot.add_child(column)
		column.add_child(make_text(str(labels.get(pair[0], "")), "Small"))
		column.add_child(make_text(str(pair[1])))

	_page.colour = PaperLooks.COPY_YELLOW if is_sent else PaperLooks.PAPER
	_page.queue_redraw()
	_fill_in(_page)
	_printed.add_theme_color_override("font_color", PaperLooks.FORM_GREEN)
	_printed.add_theme_font_override("font", Paper.ui_font())
	_printed.add_theme_font_size_override("font_size", 34)
	_copy.add_theme_color_override("font_color", PaperLooks.PRINT_RED)
	_sender.add_theme_font_size_override("font_size", 38)
	var unstamped: bool = _is_unstamped()
	_page.stamp = _word("stamp") if paid_day >= 0 and not unstamped else ""
	_page.stamp_date = _iso(paid_day, firm) if paid_day >= 0 else ""
	_page.over.queue_redraw()
	_set_line(_pen, Paper.fill(str(printed.get("posted", _word("posted"))), {"date": str(Dates.date_of(day, firm)["text"]),
			"due": str(Dates.date_of(int(sent.get("due_day", day)), firm)["text"])}) if is_sent and paid_day < 0 else "")
	if unstamped:
		_set_line(_pen, _word("money_in", {"date": str(Dates.date_of(paid_day, firm)["text"])}))
	_stamp_it.text = _word("stamp_it")
	_stamp_it.visible = unstamped
	_post.text = _word("post")
	_post.visible = not is_sent
	_first_focus = (_stamp_it if unstamped else null) if is_sent else (_note if _note.has_focus() and not for_clinic else _post)
	var state: String = "%s %s %d %s" % [_key_of(_pages[_at]), is_sent, paid_day, firm_name]
	if state != _shown_state or not is_open:
		_say("", false)
	_shown_state = state
	refit()
	open_sheet()
	_settle()


## The host's answer to posting it: {"ok", "code", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	_say(str(reply.get("text", "")), not bool(reply.get("ok", false)))
	refit()
	_settle()


## The work, and under it what is taken off when something was switched off without a word. "amount" is what is
## left to pay.
func _clinic_lines(page: Dictionary, printed: Dictionary) -> void:
	var clinic: Dictionary = _firm.get("clinic", {}) as Dictionary
	var kind: String = str(page["kind"])
	var off: int = int(page.get("cut", 0))
	var whole: int = int(page.get("amount", 0)) + off
	var day: int = int(page.get("visit_day", clinic.get("day", 0)))
	if kind == "visit":
		var hour: int = int((OutWork.value(OutWork.CLINIC, "visit") as Dictionary)["each"])
		@warning_ignore("integer_division")
		_line(Paper.fill(str(printed.get("visit_line", "")), {"date": Dates.date_of(day, _firm)["text"]}), str(whole / hour), Paper.kr(hour), Paper.kr(whole), "")
	else:
		_line(str(printed.get("job_line", "")), "1", Paper.kr(whole), Paper.kr(whole), "")
	if off <= 0:
		return
	var cut_day: int = day
	for cut: Variant in clinic.get("cut", []) as Array:
		if str((cut as Dictionary).get("for", "")) == kind and str((cut as Dictionary).get("thing", "")) != "guest_out":
			cut_day = int((cut as Dictionary)["day"])
			break
	_line(Paper.fill(str(printed.get("cut_line", "")), {"date": Dates.date_of(cut_day, _firm)["text"]}), "", "", Paper.kr(-off), "")


static func _is_by_the_hour(customer_id: String, kind: String) -> bool:
	return BY_THE_HOUR.has(kind) if customer_id == CARE else kind in ["visit", MILL, "mill_storm"]


## One piece of work at a fixed price, and what was bought for it. The night is by the hour.
func _care_lines(page: Dictionary, printed: Dictionary) -> void:
	var kind: String = str(page["kind"])
	var work: int = int(page["amount"])
	var item: String = ""
	if kind == "copy":
		work = int(Care.value("copy")["setup"])
		for one: Dictionary in _firm[CARE]["copies"]:
			if str(one["kind"]) == str(_firm[CARE]["agreed"]):
				item = str(Care.value("copies")[str(one["kind"])].get("item", ""))
	var stage: String = str(CARE_DONE.get(kind, kind))
	var day: int = int((_firm[CARE]["done"] as Dictionary).get(stage, _firm.get("day", 0)))
	var count: int = 1
	if kind == "night":
		# From the evening it began, and not the one it was finished on.
		day = int((_firm[CARE].get("night", {}) as Dictionary).get("day", day))
		count = maxi(1, int(Care.c2("night")["bill"]["hours"]))
	@warning_ignore("integer_division")
	_line(Paper.fill(str(printed.get(kind + "_line", "")), {"date": Dates.date_of(day, _firm)["text"]}), str(count), Paper.kr(work / count), Paper.kr(work), "")
	var rest: int = int(page["amount"]) - work
	if rest > 0:
		_line(str((printed["items"] as Dictionary).get(item, printed["items"]["disk_usb"])), "1", Paper.kr(rest), Paper.kr(rest), "")


## The hours at the sawmill, and the parts that stay there at what we paid for them.
func _mill_lines(page: Dictionary, printed: Dictionary) -> void:
	var hour: int = int((MillWork.value("visit") as Dictionary)["each"])
	var work: int = int(page["work"])
	var day: int = int(page.get("visit_day", (_firm.get(MILL, {}) as Dictionary).get("day", 0)))
	@warning_ignore("integer_division")
	# Without hours the line only says what the parts were for.
	_line(Paper.fill(str(printed["storm_line" if str(page["kind"]) == "mill_storm" else "visit_line"]), {"date": Dates.date_of(day, _firm)["text"]}), Paper.fill(str(printed["work"]), {"hours": work / hour}) if work > 0 else "", Paper.kr(hour) if work > 0 else "", Paper.kr(work) if work > 0 else "", "")
	for part: Dictionary in page["items"]:
		_line(str((printed["parts"] as Dictionary)[str(part["item"])]), "1", Paper.kr(int(part["price"])), Paper.kr(int(part["price"])), "")


## What is small on the form is printed on it, and everything else is written in with the pen.
func _fill_in(part: Node) -> void:
	for child: Node in part.get_children():
		var label := child as Label
		if label == null:
			if not child is LineEdit:
				_fill_in(child)
			continue
		var is_print: bool = label.theme_type_variation == &"Small" or label == _pay
		label.add_theme_color_override("font_color", PaperLooks.FORM_GREEN if is_print else PaperLooks.PEN_BLUE)
		if not is_print:
			label.add_theme_font_override("font", Paper.hand_font())
			label.add_theme_font_size_override("font_size", PEN_SIZE)


func _rule(thick: int) -> HSeparator:
	var line := HSeparator.new()
	var ink := StyleBoxLine.new()
	ink.color = PaperLooks.FORM_GREEN
	ink.thickness = thick
	line.add_theme_stylebox_override("separator", ink)
	line.add_theme_constant_override("separation", 4)
	return line


func _fact(caption: String, value: String) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = "Small"
	label.custom_minimum_size.x = 120.0
	row.add_child(label)
	var fact := Label.new()
	fact.text = value
	row.add_child(fact)
	_facts.add_child(row)


func _line(what: String, count: String, each: String, sum: String, variation: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_table.add_child(row)
	row.add_child(make_text(what, variation))
	for cell: Array in [[count, COUNT_WIDTH], [each, PRICE_WIDTH], [sum, PRICE_WIDTH]]:
		var label := Label.new()
		label.text = str(cell[0])
		label.theme_type_variation = variation
		label.custom_minimum_size.x = float(cell[1])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(label)


## Dates on a Swedish invoice are written year first: 2008-02-20.
func _iso(day: int, firm: Dictionary) -> String:
	var date: Dictionary = Dates.date_of(day, firm)
	return "%04d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]


func _joined(lines: Array) -> String:
	var out := PackedStringArray()
	for line: Variant in lines:
		out.append(str(line))
	return "\n".join(out)


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _settle() -> void:
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
		if not is_open:
			return
		_layout()


func _say(text: String, problem: bool) -> void:
	_set_line(_status, text)
	_status.theme_type_variation = "Problem" if problem else "Small"


func _word(key: String, values: Dictionary = {}) -> String:
	return Paper.fill(str(_words.get(key, OWN_WORDS.get(key, ""))), values)


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""


## A sheet of the form, white or yellow, and the rubber stamp.
class InvoicePage:
	extends MarginContainer

	const SheetPaper := preload("res://ui/paper_theme.gd")
	var colour: Color = PaperLooks.PAPER
	var stamp: String = ""
	var stamp_date: String = ""
	var over: Control
	## 1 while the stamp is being pressed on, 0 when it has been taken away.
	var _pressed: float = 0.0

	## The paper gives under the stamp, and the ink is wet for a moment.
	func press() -> void:
		var hit: Tween = create_tween()
		hit.tween_method(_set_pressed, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	func _set_pressed(value: float) -> void:
		_pressed = value
		over.queue_redraw()

	func _init() -> void:
		add_theme_constant_override("margin_left", 40)
		add_theme_constant_override("margin_right", 28)
		add_theme_constant_override("margin_top", 24)
		add_theme_constant_override("margin_bottom", 16)
		over = Control.new()
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.z_index = 1
		over.draw.connect(_draw_stamp)
		add_child(over)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), colour, true)
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), SheetPaper.PENCIL, false, 1.0)

	func _draw_stamp() -> void:
		if stamp == "":
			return
		var ink := Color("a8392b")  # the same ink as on the copy on the wall
		var font: Font = SheetPaper.ui_font()
		over.draw_set_transform(Vector2(236.0, over.size.y - 164.0), deg_to_rad(-6.5), Vector2.ONE)
		over.draw_rect(Rect2(0, 0, 214, 84), ink, false, 4.0)
		if _pressed > 0.0:
			# The wood of the stamp, seen from above.
			var wood := Rect2(-9, -9, 232, 102)
			over.draw_rect(Rect2(wood.position + Vector2(5, 7), wood.size), Color(0, 0, 0, 0.22 * _pressed), true)
			if _pressed > 0.35:
				over.draw_rect(wood, Color("8a5a34"), true)
				over.draw_rect(Rect2(wood.position + Vector2(78, 30), Vector2(76, 42)), Color("5e3a20"), true)
				over.draw_rect(wood, SheetPaper.MARKER_BLACK, false, 1.5)
				over.draw_set_transform(Vector2.ZERO)
				return
		over.draw_string(font, Vector2(0, 42), stamp, HORIZONTAL_ALIGNMENT_CENTER, 214, 34, ink)
		over.draw_line(Vector2(10, 50), Vector2(204, 50), ink, 2.0)
		over.draw_string(font, Vector2(0, 74), stamp_date, HORIZONTAL_ALIGNMENT_CENTER, 214, 20, ink)
		# Where the rubber was dry it left nothing.
		var dry := RandomNumberGenerator.new()
		dry.seed = 41
		for i: int in 46:
			var at := Vector2(dry.randf_range(-2.0, 212.0), dry.randf_range(-2.0, 82.0))
			var fleck := Vector2(dry.randf_range(1.5, 7.0), dry.randf_range(1.0, 2.5))
			if at.x > 130.0 or i % 3 == 0:
				over.draw_rect(Rect2(at, fleck), colour, true)
		over.draw_set_transform(Vector2.ZERO)
