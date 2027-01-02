extends "res://tests/case_zeb.gd"
## A day at work holds three or four things of different kinds, and then a good many days go by. And the calendar has one way home, whatever state the
## firm is in. The rule for whoever dates something new stands at the top of internal/PACING_PLAN.md, and sim/full_days.gd keeps it.

const Player := preload("res://tests/full_days_player.gd")
const SEPTEMBER := "res://tests/saves/v8_september.json"
const COPY := "res://tests/saves/v9_care_copy.json"
const NOVEMBER := "res://tests/saves/v10_november.json"
const LAST := "2009-01-02"
## Saves of our own beside the working folder. They are not in the repository, so they are looked at where they are.
const MORE_SAVES := "../../saves"

## Days that may be thin, by the one thing done on them, and why.
const MAY_BE_THIN: Dictionary = {
	"drawn/league": "the wireless at the bowling hall is a drawing to think about, and with the clinic far ahead nothing else is due for three weeks",
	"auction/over": "a set-piece has its day",
	"care/night": "a set-piece has its day",
}
## The day a save begins on is whatever its owner had left, so it is not judged, and neither is what comes before `from`. `fewest` is how much is finished
## on a day that is no set-piece, on the average.
const JUDGED: Dictionary = {
	SEPTEMBER: {"from": "2008-09-26", "fewest": 2.5},
	COPY: {"from": "2008-10-01", "fewest": 2.3},  # until then it is Zeb's first summer, as it was
	NOVEMBER: {"from": "2008-11-25", "fewest": 2.0},  # four days are left of the autumn
}
const FEWEST_BETWEEN := 5.0

static var _autumns: Dictionary = {}


func _load(path: String) -> GameHost:
	var h := GameHost.new(7)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return h if read is Dictionary and h.load_save(SaveFile.migrate(read as Dictionary)) else null


func _play(path: String) -> Variant:
	if not _autumns.has(path):
		var player: Variant = Player.new()
		player.play_to(_load(path), Zeb.day_named(LAST) + 1)
		_autumns[path] = player
	return _autumns[path]


# ---------------------------------------------------------------------------
# One way home

func _all_saves() -> PackedStringArray:
	var out: PackedStringArray = []
	for folder: String in ["res://tests/saves", ProjectSettings.globalize_path("res://").path_join(MORE_SAVES)]:
		if DirAccess.dir_exists_absolute(folder):
			for file: String in DirAccess.get_files_at(folder):
				if file.ends_with(".json"):
					out.append(folder.path_join(file))
	return out


func _is_shown(one: Control, top: Control) -> bool:
	var at: Node = one
	while at != top:
		if at is CanvasItem and not (at as CanvasItem).visible:
			return false
		at = at.get_parent()
	return true


func _look_at_page(h: GameHost, label: String) -> void:
	var its: Dictionary = h.get_state()["firm"]
	var sheet := CalendarSheet.new()
	sheet.show_days(its)
	var ways: Array = sheet.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return _is_shown(one, sheet) and one.text != "Close")
	equal(ways.size(), 1, label + ": one way home")
	if ways.size() == 1:
		var words: String = (ways[0] as Button).text
		check(words.begins_with("Go home"), "%s: the button says so: %s" % [label, words])
		var asked: Array = []
		sheet.end_day_requested.connect(func(to_day: int) -> void: asked.append(to_day))
		(ways[0] as Button).pressed.emit()
		equal(asked, [-1], label + ": and asks for the first evening with something to do")
	sheet.free()


func test_one_way_home_in_every_save() -> void:
	var seen: int = 0
	for path: String in _all_saves():
		var h: GameHost = _load(path)
		if h == null or not (h.get_state()["firm"] as Dictionary).has("rest"):
			continue
		_look_at_page(h, path.get_file())
		seen += 1
	check(seen >= 20, "enough of them: %d" % seen)


# ---------------------------------------------------------------------------
# The autumn

func test_from_september() -> void:
	_judge(SEPTEMBER)


func test_from_the_copy() -> void:
	_judge(COPY)


func test_from_november() -> void:
	_judge(NOVEMBER)


func _judge(path: String) -> void:
	var player: Variant = _play(path)
	var label: String = path.get_file()
	var table: String = "\n  " + "\n  ".join(player.table())
	equal(Array(player.problems), [], label + ": it can be played to the end" + table)
	var thin: PackedStringArray = []
	var count: int = 0
	var done: int = 0
	var slept: int = 0
	var skips: int = 0
	var is_over: bool = bool(firm(player.h)["rest"]["over"])
	for one: Dictionary in player.days.slice(1):
		var day: int = int(one["day"])
		if day > Zeb.day_named(LAST):
			break
		if day < Zeb.day_named(str(JUDGED[path]["from"])):
			continue
		var jobs: Array = one["jobs"]
		if one == player.days[-1] and is_over and (jobs + (one["small"] as Array)).is_empty():
			break  # the story goes no further for now, and Jocke says so on that evening
		slept += int(one["slept"])
		skips += 1
		if (jobs + (one["small"] as Array)).size() == 1 and MAY_BE_THIN.has((jobs + (one["small"] as Array))[0]):
			continue
		count += 1
		done += jobs.size() + (one["small"] as Array).size()
		if jobs.size() + (one["small"] as Array).size() < 2:
			thin.append("%s: %s %s" % [GameDate.of(day)["text"], jobs + (one["small"] as Array), one["comes"]])
	equal(Array(thin), [], label + ": no day with one short thing in it" + table)
	check(count > 0 and float(done) / count >= float(JUDGED[path]["fewest"]), "%s: %.1f finished a day%s" % [label, float(done) / maxi(count, 1), table])
	check(skips > 0 and float(slept) / skips >= FEWEST_BETWEEN, "%s: %.1f days between%s" % [label, float(slept) / maxi(skips, 1), table])
	_nothing_twice(player, label)
	_no_sameness(player, label, str(JUDGED[path]["from"]))


## Never two days in a row with nothing but mending: see tests/test_no_sameness.gd for the evenings one by one.
func _no_sameness(player: Variant, label: String, from: String) -> void:
	var before: bool = false
	for one: Dictionary in player.days:
		var kinds: Array = (one["jobs"] as Array).map(func(job: String) -> String: return str(Player.KINDS.get(job, Player.MEND)))
		var is_mending: bool = not kinds.is_empty() and kinds.all(func(kind: String) -> bool: return kind == Player.MEND)
		check(int(one["day"]) < Zeb.day_named(from) or not (before and is_mending), "%s: %s is the second day of mending in a row" % [label, GameDate.of(int(one["day"]))["text"]])
		if not kinds.is_empty():
			before = is_mending


## Every job is done once, whatever order an old save had them in.
func _nothing_twice(player: Variant, label: String) -> void:
	var seen: Dictionary = {}
	for one: Dictionary in player.days:
		for job: String in (one["jobs"] as Array) + (one["small"] as Array):
			check(not seen.has(job), "%s: %s is done once" % [label, job])
			seen[job] = true


# ---------------------------------------------------------------------------
# Saved and loaded in the middle of a day

class Reloads extends "res://tests/full_days_player.gd":
	func _act(step: String) -> void:
		var again := GameHost.new(7)
		if not again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary):
			_problem("the save does not load at " + step)
			return
		h = again
		super(step)


func test_saved_and_loaded_at_every_step() -> void:
	var player := Reloads.new()
	player.play_to(_load(SEPTEMBER), Zeb.day_named(LAST) + 1)
	equal(Array(player.problems), [], "it can be played to the end")
	equal(player.days.map(func(one: Dictionary) -> Array: return [one["day"], one["jobs"], one["small"]]), _play(SEPTEMBER).days.map(func(one: Dictionary) -> Array: return [one["day"], one["jobs"], one["small"]]), "and it is the same autumn")


## What is kept here must be gone before the game is.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_autumns.clear()
