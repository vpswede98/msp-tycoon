extends "res://tests/case.gd"
## Rolf's hands go with what he says: he points at places, and holds the hand out for money, measures and questions.

const PLACES: Array = ["saw house", "shed", "yard", "office"]


func _rolf(bag: bool) -> RolfView:
	var rolf := RolfView.new()
	rolf.has_bag = bag
	rolf.stands_among = {"saw house": Vector3(4, 0, 0), "shed": Vector3(-4, 0, 0)}
	rolf._ready()   # without a tree there is nobody else to do it
	return rolf


## Which of the hands is seen at the end of an arm.
func _seen(rolf: RolfView, side: String) -> PackedStringArray:
	var out := PackedStringArray()
	var own := rolf.find_child("Hand" + side, true, false) as MeshInstance3D
	if own.layers != 0:
		out.append("rests")
	for held: String in ["Open", "Point"]:
		if (rolf.find_child("Hand" + side + held, true, false) as Node3D).visible:
			out.append(held)
	return out


func test_the_words_choose_the_hand() -> void:
	equal(RolfView.hand_for("The computer in the saw house loses the orders.", PLACES), "saw house", "a place")
	equal(RolfView.hand_for("It stood in the shed, and not in the saw house.", PLACES), "shed", "the first place that is named")
	equal(RolfView.hand_for("Then it costs me 900 kronor.", PLACES), "out", "money")
	equal(RolfView.hand_for("What's the catch?", PLACES), "out", "a question")
	equal(RolfView.hand_for("Good.", PLACES), "", "nothing to show")


func test_everything_he_says_has_more_than_one_hand_in_it() -> void:
	var used: Dictionary[String, int] = {}
	var talk: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/mill_talk.json")) as Dictionary)["rolf"]
	for part: Variant in talk["say"] as Array:
		for line: Variant in (part as Dictionary).get("answer", []) as Array:
			for sentence: String in RolfView._sentences(str(line)):
				var hand: String = RolfView.hand_for(sentence, PLACES)
				var kind: String = "points" if hand in PLACES else ("out" if hand == "out" else "rests")
				used[kind] = int(used.get(kind, 0)) + 1
	for kind: String in ["points", "out", "rests"]:
		check(int(used.get(kind, 0)) >= 5, "%s: %d sentences" % [kind, int(used.get(kind, 0))])


func test_one_hand_at_the_end_of_each_arm() -> void:
	var rolf: RolfView = _rolf(false)
	equal(_seen(rolf, "L"), PackedStringArray(["rests"]), "left, before he speaks")
	rolf.goes_with(["It loses them in the saw house. Now it's in the shed. It cost 890 kronor. Good."])
	rolf.say_started()
	var left: Array[PackedStringArray] = []
	var right: Array[PackedStringArray] = []
	for i: int in 4:
		rolf._beat()
		left.append(_seen(rolf, "L"))
		right.append(_seen(rolf, "R"))
	equal(left, [PackedStringArray(["Point"]), PackedStringArray(["rests"]), PackedStringArray(["Open"]), PackedStringArray(["rests"])] as Array[PackedStringArray], "the left hand, sentence by sentence")
	equal(right, [PackedStringArray(["rests"]), PackedStringArray(["Point"]), PackedStringArray(["rests"]), PackedStringArray(["rests"])] as Array[PackedStringArray], "the right hand")
	rolf.goes_with(["In the shed."])
	rolf.say_started()
	rolf._beat()
	rolf.say_ended()
	equal(_seen(rolf, "R"), PackedStringArray(["rests"]), "it comes back when he has finished")
	rolf.free()


func test_the_hand_with_the_bag_keeps_it() -> void:
	var rolf: RolfView = _rolf(true)
	rolf.goes_with(["It stood in the shed."])
	rolf.say_started()
	rolf._beat()
	equal(_seen(rolf, "R"), PackedStringArray(["rests"]), "the hand with the bag")
	equal(_seen(rolf, "L"), PackedStringArray(["Point"]), "the other one points")
	rolf.free()
