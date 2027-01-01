extends "res://tests/case.gd"
## Nothing internal reaches the screen. Player text never talks about checking, sources,
## development or how the game was made, and the data the game loads carries no internal
## fields. What was and was not confirmed lives in docs/NOTE_CHECKS.md.

const DATA_DIR := "res://data"
const CODE_DIRS: PackedStringArray = ["res://ui", "res://game"]
const INTERNAL_KEYS: PackedStringArray = [
	"verified", "verification_note", "verification", "sources", "source", "todo", "internal",
	"comment", "review", "status", "checked",
]
## Whole words or phrases, lower case.
const INTERNAL_WORDS: PackedStringArray = [
	"verified", "unverified", "verification", "verify", "half checked", "not checked",
	"checked against", "double-checked", "search result", "search results", "documentation",
	"sources", "none listed", "citation", "placeholder", "todo", "tbd", "fixme", "wip",
	"coming soon", "not implemented", "work in progress", "playtest", "playtester",
	"milestone", "chapter", "debug", "developer", "developers", "dev build", "prototype",
	"unit test", "test run", "ai", "ai-generated", "language model", "llm", "claude",
	"generated", "game files", "fault in the game", "intended look", "lorem",
]


func test_data_has_no_internal_fields() -> void:
	for path: String in _files(DATA_DIR, ".json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(parsed != null, "%s parses" % path)
		_walk_keys(parsed, path)


func test_data_text_has_no_internal_words() -> void:
	for path: String in _files(DATA_DIR, ".json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_walk_text(parsed, path)


func test_text_in_code_has_no_internal_words() -> void:
	var literal := RegEx.new()
	literal.compile("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for folder: String in CODE_DIRS:
		for path: String in _files(folder, ".gd"):
			var number: int = 0
			for line: String in FileAccess.get_file_as_string(path).split("\n"):
				number += 1
				var bare: String = line.strip_edges()
				# Comments and log lines never reach the player.
				if bare.begins_with("#") or bare.begins_with("push_error") or bare.begins_with("push_warning") or bare.begins_with("print"):
					continue
				for found: RegExMatch in literal.search_all(line):
					var text: String = found.get_string(1)
					# Sentences only: names of nodes, properties and files have no space.
					if not text.contains(" "):
						continue
					var word: String = _internal_word(text)
					check(word == "", "%s:%d shows '%s' in \"%s\"" % [path, number, word, text])


func test_every_note_has_what_a_note_needs() -> void:
	var notes: PackedStringArray = _files(DATA_DIR + "/notes", ".json")
	check(not notes.is_empty(), "there are notes")
	for path: String in notes:
		var note: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
		for key: String in ["title", "in_game", "cisco", "linux", "left_out"]:
			check(note.has(key), "%s has '%s'" % [path, key])
		for link: Variant in note.get("read_more", []) as Array:
			var entry: Dictionary = link as Dictionary
			check(str(entry.get("title", "")) != "", "%s: a link has a title" % path)
			check(str(entry.get("url", "")).begins_with("https://"), "%s: a link has an address" % path)


func test_the_word_list_catches_what_it_should() -> void:
	check(_internal_word("Half checked: the Cisco commands were confirmed only through search results") != "", "the old label is caught")
	check(_internal_word("None listed.") != "", "'None listed.' is caught")
	check(_internal_word("That arrives in the next milestone.") != "", "'milestone' is caught")
	check(_internal_word("Wait for the link light, then say so.") == "", "'wait' and 'said' are not 'ai'")
	check(_internal_word("A wrong crimp looks fine and fails at night.") == "", "ordinary text passes")


func _walk_keys(value: Variant, where: String) -> void:
	if value is Dictionary:
		for key: Variant in (value as Dictionary).keys():
			var name: String = str(key)
			check(not INTERNAL_KEYS.has(name.to_lower()) and not name.begins_with("_"), "%s has the internal field '%s'" % [where, name])
			_walk_keys((value as Dictionary)[key], where)
	elif value is Array:
		for item: Variant in value as Array:
			_walk_keys(item, where)


func _walk_text(value: Variant, where: String) -> void:
	if value is Dictionary:
		for key: Variant in (value as Dictionary).keys():
			_walk_text((value as Dictionary)[key], where)
	elif value is Array:
		for item: Variant in value as Array:
			_walk_text(item, where)
	elif value is String:
		var text: String = value as String
		if text.begins_with("https://"):
			return
		if text == "debug" and where.get_file() == "cli_lab.json":
			return  # a command of a real switch, that the player may type
		var word: String = _internal_word(text)
		check(word == "", "%s shows '%s' in \"%s\"" % [where, word, text.left(90)])


## A PC shows its name at the prompt and at the foot of the screen. That is a name somebody gave it, and never
## the one it has in our files, such as "m_saw".
func test_every_pc_has_a_name_of_its_own() -> void:
	var sites: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sites.json")) as Dictionary
	var asked: int = 0
	for site: String in sites:
		if not sites[site] is Dictionary:
			continue
		for device: Dictionary in (sites[site] as Dictionary).get("devices", []) as Array:
			if str(device["kind"]) != "pc":
				continue
			asked += 1
			var called: String = MonitorScreen.name_of(str(device["id"]))
			check(called != str(device["id"]) and not called.contains("_"), "%s shows '%s'" % [device["id"], called])
	check(asked >= 7, "the PCs of every place were looked at: %d" % asked)


## The first internal word or phrase in the text, or "" when it is clean.
func _internal_word(text: String) -> String:
	var plain: String = " "
	for i: int in text.length():
		var c: String = text[i].to_lower()
		plain += c if (c >= "a" and c <= "z") or c == "-" else " "
	plain += " "
	while plain.contains("  "):
		plain = plain.replace("  ", " ")
	for word: String in INTERNAL_WORDS:
		if plain.contains(" " + word + " "):
			return word
	return ""


func _files(folder: String, ending: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(ending):
			found.append(folder + "/" + file)
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder + "/" + sub, ending))
	return found
