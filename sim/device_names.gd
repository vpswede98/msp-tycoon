class_name DeviceNames
extends RefCounted
## What a device is called inside a sentence. On its label it is "Fibre box", and in a sentence "the fibre box".
## The names that need no article, such as PC-1 or a make and model, are not in the list and stay as they are.

const PATH := "res://data/device_names.json"
const SENTENCE_ENDS: PackedStringArray = [". ", "? ", "! ", "\n"]


## The name as it stands in the middle of a sentence.
static func in_text(label: String) -> String:
	return str(OutWork.read_file(PATH).get(label, label))


## The same where the sentence begins with it.
static func first(label: String) -> String:
	var inside: String = in_text(label)
	return inside.left(1).to_upper() + inside.substr(1) if inside != label else label


## Fill in a text. Every value that is the label of a device gets the article it needs, and a capital letter
## where a sentence begins with it.
static func fill(text: String, values: Dictionary) -> String:
	if not text.contains("{"):
		return text
	var names: Dictionary = OutWork.read_file(PATH)
	# There can be twenty values, and a text has two or three holes. Only what goes into those is looked at, unless that has a hole of its own.
	var filled: Dictionary = {}
	for piece: String in text.split("{").slice(1):
		var key: String = piece.get_slice("}", 0)
		if values.has(key):
			filled[key] = values[key]
			if values[key] is String and (values[key] as String).contains("{"):
				filled = values.duplicate()
				break
	for key: Variant in filled:
		if not filled[key] is String:
			continue
		var label: String = filled[key]
		if not names.has(label):
			# "Rolf's old switch" says whose it is, and takes no article.
			if label.contains("'s "):
				text = text.replace("The {%s}" % key, "{%s}" % key).replace("the {%s}" % key, "{%s}" % key)
			continue
		var inside: String = names[label]
		var hole: String = "{%s}" % key
		# The sentence has its article already: "The {name} is broken".
		text = text.replace("he " + hole, "he " + inside.trim_prefix("the "))
		var at_first: String = first(label)
		for end: String in SENTENCE_ENDS:
			text = text.replace(end + hole, end + at_first)
		if text.begins_with(hole):
			text = at_first + text.substr(hole.length())
		filled[key] = inside
	return text.format(filled)
