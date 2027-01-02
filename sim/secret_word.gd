class_name SecretWord
extends RefCounted
## A password the way a switch keeps it: mixed up so that it can be compared and never read back. It is the kind that stands after "enable secret 5"
## in the settings, "$1$", four letters of salt, "$" and 22 letters. `openssl passwd -1 -salt mERr cisco` makes the same line.

const KIND := "$1$"
const SHAPE := "\\A\\$1\\$[./0-9A-Za-z]{1,8}\\$[./0-9A-Za-z]{22}\\z"
const LETTERS := "./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
const ROUNDS := 1000
## In which order the bytes of the sum are written out, three at a time, and the last one by itself.
const ORDER: Array[int] = [0, 6, 12, 1, 7, 13, 2, 8, 14, 3, 9, 15, 4, 10, 5]
const LAST := 11

## Longer ones are nobody's password, and are not worked on.
const LONGEST := 80

## What has been worked out, since it is a thousand sums each time.
static var _known: Dictionary = {}


static func is_one(text: String) -> bool:
	return RegEx.create_from_string(SHAPE).search(text) != null


## The same word is always mixed up the same way, so that a game can be played again and come out the same.
static func scramble(word: String) -> String:
	return _mix(word, _to_64(("salt of " + word).md5_buffer(), 0, 1, 2, 4))


static func fits(word: String, scrambled: String) -> bool:
	return is_one(scrambled) and word.length() <= LONGEST and _mix(word, scrambled.get_slice("$", 2)) == scrambled


static func _mix(word: String, salt: String) -> String:
	var key: String = salt + "$" + word
	if not _known.has(key):
		if _known.size() > 100:
			_known.clear()
		_known[key] = KIND + salt + "$" + _sum(word.to_utf8_buffer(), salt.to_ascii_buffer())
	return str(_known[key])


## Poul-Henning Kamp's way of doing it, from FreeBSD.
static func _sum(word: PackedByteArray, salt: PackedByteArray) -> String:
	var inner: PackedByteArray = _md5(word + salt + word)
	var all: PackedByteArray = word + KIND.to_ascii_buffer() + salt
	for at: int in word.size():
		all.append(inner[at % 16])
	var left: int = word.size()
	while left > 0:
		all.append(0 if left & 1 else word[0])
		left >>= 1
	var sum: PackedByteArray = _md5(all)
	for time: int in ROUNDS:
		var turn: PackedByteArray = word.duplicate() if time & 1 else sum.duplicate()
		if time % 3 != 0:
			turn.append_array(salt)
		if time % 7 != 0:
			turn.append_array(word)
		turn.append_array(sum if time & 1 else word)
		sum = _md5(turn)
	var out: String = ""
	for at: int in range(0, ORDER.size(), 3):
		out += _to_64(sum, ORDER[at], ORDER[at + 1], ORDER[at + 2], 4)
	return out + _letters(sum[LAST], 2)


static func _md5(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish()


static func _to_64(bytes: PackedByteArray, first: int, second: int, third: int, count: int) -> String:
	return _letters(bytes[first] << 16 | bytes[second] << 8 | bytes[third], count)


## Six bits for each letter, the lowest first.
static func _letters(value: int, count: int) -> String:
	var out: String = ""
	for _at: int in count:
		out += LETTERS[value & 63]
		value >>= 6
	return out
