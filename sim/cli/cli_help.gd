class_name CliHelp
extends RefCounted
## What the question mark and Tab answer. Only what works on this box is ever shown.

const WIDTH := 79


## The list for a question mark after `line`. `facts` fills the texts. Empty when nothing can stand there, and then the line itself is wrong.
static func lines(words: CliWords, line: String, mode: String, facts: Dictionary) -> Array[String]:
	var cut: int = _last_word(line)
	var typed: String = line.substr(cut)
	var out: Dictionary = words.sort_out(line.left(cut), mode)
	if not typed.is_empty():
		var hits: PackedStringArray = _hits(words, out, line.left(cut), typed, mode)
		if not hits.is_empty():
			return ["  ".join(hits)]
		# A number or a port has been begun.
		out = words.sort_out(line, mode)
		if str(out["wrong"]).is_empty() and str(out["open"]).is_empty() and int(out["depth"]) > 0:
			var hole: String = str(out["path"]).get_slice(" ", int(out["depth"]) - 1)
			if hole.begins_with("<"):
				return _table([_row(words, out, hole, facts, str(out["path"]))])
			return []
	if not str(out["wrong"]).is_empty():
		return []
	var answer: Array[String] = []
	if line.strip_edges().is_empty():
		answer.assign(str(words.mode(mode)["about"]).split("\n"))
	if not str(out["open"]).is_empty():
		return _table([_row(words, out, str(out["open"]), facts)])
	var rows: Array[PackedStringArray] = []
	for part: String in words.next_parts(out, false) + words.next_parts(out, true):
		rows.append(_row(words, out, part, facts))
	if str(out["path"]).ends_with("<ports>"):
		if not line.contains("-") or line.rfind(",") > line.rfind("-"):
			rows.append(PackedStringArray(["-", words.say("hyphen")]))
		rows.append(PackedStringArray([",", words.say("comma")]))
	if not words.command_in(out).is_empty():
		rows.append(PackedStringArray([words.say("enter_key"), words.say("enter")]))
	answer.append_array(_table(rows))
	return answer


## What Tab makes of a line. When no word or more than one word begins like that, it stays as it is.
static func complete(words: CliWords, line: String, mode: String) -> String:
	var cut: int = _last_word(line)
	var typed: String = line.substr(cut)
	if typed.is_empty():
		return line
	var out: Dictionary = words.sort_out(line.left(cut), mode)
	var hits: PackedStringArray = _hits(words, out, line.left(cut), typed, mode)
	if hits.size() == 1:
		return line.left(cut) + hits[0] + " "
	var word: String = str(words.data["port"]["word"])
	if hits.is_empty() and str(out["wrong"]).is_empty() and word.to_lower().begins_with(typed.to_lower()):
		for hole: String in words.next_parts(out, true):
			if hole in ["<port>", "<ports>"]:
				return line.left(cut) + word + str(words.data["port"]["slot"])
	return line


## The words that begin with what is typed, after what stands before it.
static func _hits(words: CliWords, out: Dictionary, before: String, typed: String, mode: String) -> PackedStringArray:
	if not str(out["wrong"]).is_empty() or not str(out["open"]).is_empty():
		return PackedStringArray()
	var hits: PackedStringArray = CliWords.beginning(words.next_parts(out, false), typed)
	var under: String = str(words.mode(mode).get("under", ""))
	if hits.is_empty() and not under.is_empty():
		# Nothing for one port or one VLAN begins like that, so it is about the whole switch, also after "no".
		var above: Dictionary = words.read(before, under)
		if str(above["wrong"]).is_empty() and str(above["open"]).is_empty():
			hits = CliWords.beginning(words.next_parts(above, false), typed)
	return hits


static func _last_word(line: String) -> int:
	return line.rfind(" ") + 1


static func _row(words: CliWords, out: Dictionary, part: String, facts: Dictionary, path: String = "") -> PackedStringArray:
	var whole: String = path if not path.is_empty() else (str(out["path"]) + " " + part).strip_edges()
	var texts: Dictionary = words.data["words"] as Dictionary
	var text: String = str(texts.get("%s|%s" % [out["mode"], whole], texts.get(whole, "")))
	return PackedStringArray([str((words.data["holes"] as Dictionary).get(part, part)), text.format(facts)])


## Two columns, as wide as the longest word needs. A long text goes on under itself.
static func _table(rows: Array[PackedStringArray]) -> Array[String]:
	var wide: int = 0
	for row: PackedStringArray in rows:
		wide = maxi(wide, row[0].length())
	var out: Array[String] = []
	for row: PackedStringArray in rows:
		var first: String = "  " + row[0].rpad(wide + 2)
		for piece: String in fold(row[1], WIDTH - first.length()):
			out.append((first + piece).rstrip(" "))
			first = " ".repeat(wide + 4)
	return out


## Cut a text at its blanks into lines of at most this many letters.
static func fold(text: String, most: int = WIDTH) -> Array[String]:
	var out: Array[String] = [""]
	for word: String in text.split(" "):
		if not out[-1].is_empty() and out[-1].length() + 1 + word.length() > most:
			out.append(word)
		else:
			out[-1] = word if out[-1].is_empty() else out[-1] + " " + word
	return out
