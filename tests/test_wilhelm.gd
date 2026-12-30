extends "res://tests/case.gd"
## The one recording in the game, which the man on the ladder falls with: the tape is as it came, and what is cut out
## of it begins when he does and is over before he is in the hedge. Measured in the files, because no test can listen.

const TAPE := "res://tools/audio/source/Wilhelm_CS_USC.wav"
const TAPE_IS := "76d3ccb36da6655ee551abcf0407424266d23bea"
const SCREAM := "res://assets/sounds/surge_scream_1.wav"
const LANDS_AT := 2.70


func test_the_tape_is_untouched() -> void:
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_SHA1)
	sum.update(FileAccess.get_file_as_bytes(TAPE))
	equal(sum.finish().hex_encode(), TAPE_IS, "the tape is the file that CREDITS.md describes")


func test_he_screams_as_he_falls() -> void:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(SCREAM)
	var rate: float = bytes.decode_u32(24)
	var first: int = -1
	var last: int = 0
	for i: int in range(44, bytes.size() - 1, 2):
		if absi(bytes.decode_s16(i)) > 3277:
			first = i if first < 0 else first
			last = i
	var begins: float = float(first - 44) / 2.0 / rate
	var ends: float = float(last - 44) / 2.0 / rate
	check(first > 0 and begins < 0.08, "it begins at once: %.3f s" % begins)
	check(ends - begins > 0.7, "it is all of a scream: %.2f s" % (ends - begins))
	check(Lineman.SCREAMS_AT + float(bytes.size() - 44) / 2.0 / rate < LANDS_AT, "it is over when he lands")
