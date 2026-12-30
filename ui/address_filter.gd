class_name AddressFilter
extends RefCounted
## Address fields take digits and dots, nothing else. Typed or pasted, anything else is
## dropped as it arrives. Whether the digits make a valid address is the host's business.

const MAX_LENGTH := 15  # 255.255.255.255


## `text` with everything but digits and dots removed, cut to the longest an address can be.
static func clean(text: String) -> String:
	var kept: String = ""
	for i: int in text.length():
		var c: String = text[i]
		if (c >= "0" and c <= "9") or c == ".":
			kept += c
			if kept.length() >= MAX_LENGTH:
				break
	return kept


## Make a field refuse everything but digits and dots.
static func attach(edit: LineEdit) -> void:
	# A pasted text can be longer than the field: let it in, then cut it down here.
	edit.max_length = 0
	edit.text_changed.connect(_on_changed.bind(edit))


static func _on_changed(text: String, edit: LineEdit) -> void:
	var kept: String = clean(text)
	if kept == text:
		return
	# The caret stays after the last accepted character the player typed before it.
	var caret: int = clean(text.substr(0, edit.caret_column)).length()
	edit.text = kept
	edit.caret_column = mini(caret, kept.length())
