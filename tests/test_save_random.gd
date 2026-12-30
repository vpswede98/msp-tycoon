extends "res://tests/save_player.gd"
## A short game of tests/save_player.gd from each evening that matters, on every run. Longer ones: tests/save_long.sh.


func _count(key: String, usual: int) -> int:
	return OS.get_environment(key).to_int() if OS.has_environment(key) else usual


func _plays(label: String, start: Callable, commands: int = 14, seeds: int = 1) -> void:
	if OS.has_environment("SAVE_ONLY") and not Array(OS.get_environment("SAVE_ONLY").split(",")).has(label):
		return
	stages = {}
	accepted = {}
	loads = 0
	var from: String = JSON.stringify((start.call() as GameHost).to_save())
	var began: int = Time.get_ticks_msec()
	for number: int in _count("SAVE_SEEDS", seeds):
		var h: GameHost = host()
		check(h.load_save(JSON.parse_string(from) as Dictionary), label + ": the start loads")
		play_on(h, _count("SAVE_FIRST", 1) + number, _count("SAVE_COMMANDS", commands), label)
	print("        %s: %d saves read back in %d s, %d kinds of command" % [label, loads, (Time.get_ticks_msec() - began) / 1000, accepted.size()])
	print("        %s" % ", ".join(PackedStringArray(stages.keys())))
	if OS.has_environment("SAVE_SEEDS"):
		print("        %s\n        %s" % [accepted, _told])


func test_at_the_sawmill() -> void:
	_plays("sawmill", func() -> GameHost: return shown_round())


## Lightning has been in the box by the shed, and somebody of ours stands in front of it.
func test_after_the_storm() -> void:
	_plays("storm", func() -> GameHost:
		var storm: RefCounted = load("res://tests/test_mill_storm.gd").new()
		var h: GameHost = storm.struck(storm.half)
		storm.out_there(h)
		check((storm.failures as PackedStringArray).is_empty(), "the storm: " + str(storm.failures))
		return h)


func test_with_the_papers() -> void:
	_plays("papers", func() -> GameHost: return begun())


func test_at_the_school() -> void:
	_plays("school", func() -> GameHost: return daytime(), 8)


## The player's own day at the school, when everything there may be changed.
func test_on_the_school_day() -> void:
	_plays("school day", func() -> GameHost:
		var h: GameHost = daytime()
		does(h, SayCommand.new("agneta", "come"))
		home_until(h, func() -> bool: return int(firm(h)["day"]) == int(s(h)["go_day"]))
		go(h, "school")
		return h, 8)


## Zeb, the papers and the school beside each other.
func test_with_all_of_it() -> void:
	_plays("all", func() -> GameHost:
		var h: GameHost = papers_done()
		Zeb.forced = 1
		return h)


func test_with_somebody_hired() -> void:
	_plays("hired", func() -> GameHost: return with("dragan"), 8)


func test_with_zeb() -> void:
	for id: String in (Zeb.order() if OS.has_environment("SAVE_SEEDS") else ["driving", "two"]):
		_plays("zeb at " + id, func() -> GameHost: return on_phone(id), 8)
