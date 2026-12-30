extends SceneTree
## The saw that is heard once in an evening: what it does when the player goes out, comes near or talks, and that the lamps
## sink when the motor and the wood are heard.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/last_log_smoke.gd

const FOLDER := "res://assets/sounds/"


class Hut extends Node3D:
	var load: float = 0.0
	var most: float = 0.0

	func set_saw(value: float) -> void:
		load = value
		most = maxf(most, value)


var _hut: Hut
var _bank: SoundBank


func _saw() -> LastLog:
	_hut = Hut.new()
	_bank = SoundBank.new()
	root.add_child(_hut)
	root.add_child(_bank)
	var out: LastLog = LastLog.begin(_hut, _bank)
	out.set_process(false)  # time passes when the test says so
	return out


func _away() -> void:
	_hut.free()
	_bank.free()


## Everything it goes through until it stands still, as [what, seconds].
func _runs(saw: LastLog, most: float = 120.0) -> Array:
	var out: Array = [[saw.sound, 0.0]]
	var at: float = 0.0
	while at < most and saw.sound != "":
		saw.advance(0.05)
		at += 0.05
		if saw.sound != str(out[-1][0]):
			out.append([saw.sound, at])
	return out


func _names(runs: Array) -> Array:
	return runs.map(func(one: Array) -> String: return one[0])


var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])


func _equal(is_now: Variant, wanted: Variant, what: String) -> void:
	_check(is_now == wanted, what + ("" if is_now == wanted else ": %s, not %s" % [is_now, wanted]))


func _run() -> void:
	_whoever_goes_out_hears_it_run_out()
	_whoever_stays_in_hears_a_log()
	_nobody_comes_near_it_while_it_turns()
	_it_gives_way_to_a_voice()
	_the_lamps_follow_the_sound()
	await create_timer(0.3).timeout
	print("LAST_LOG %d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _whoever_goes_out_hears_it_run_out() -> void:
	var saw: LastLog = _saw()
	saw.follow(1.0, true, 44.0)
	_equal(_names(_runs(saw)), ["saw_start", "saw_stop", ""], "it was started, and it is let go")
	_equal([_hut.load, _hut.most], [0.0, 1.0], "the motor took hold, and the lamps are back")
	_away()


func _whoever_stays_in_hears_a_log() -> void:
	var saw: LastLog = _saw()
	saw.follow(0.0, false, 44.0)
	_equal(_names(_runs(saw)), ["saw_start", "saw_work", "saw_stop", ""], "one log, and not all night")
	_away()


func _nobody_comes_near_it_while_it_turns() -> void:
	for after: float in [0.5, 4.0, 11.0]:
		var saw: LastLog = _saw()
		saw.follow(0.0, false, 44.0)
		var at: float = 0.0
		while at < after:
			saw.advance(0.05)
			at += 0.05
		saw.follow(1.0, true, LastLog.NEAREST - 0.1)
		saw.advance(0.05)
		_equal(saw.sound, "saw_stop", "%.1f s: it is switched off" % after)
		# As fast as one runs over the yard, one is not there before the blade stands still, but for the last ticks of it.
		_check(saw.get("_long") < LastLog.NEAREST / (Player.WALK_SPEED * MillPlay.YARD_PACE) + 2.0, "it stands still before one is there")
		_away()


func _it_gives_way_to_a_voice() -> void:
	var saw: LastLog = _saw()
	saw.advance(1.0)
	saw.hush()
	_equal([saw.sound, _hut.load, saw.is_queued_for_deletion()], ["", 0.0, true], "it is gone, and the lamps are back")
	_away()


## The lamps sink when the ear says so: the moments in LastLog are those in the files.
func _the_lamps_follow_the_sound() -> void:
	for take: String in LastLog.CHANGES:
		var hit: float = LastLog.CHANGES[take]
		_check(_hiss(take, hit) > _hiss(take, hit - 0.35) + 6.0, "%s: the contactor is heard at %.2f" % [take, hit])
	for take: String in LastLog.BITES:
		var bite: Vector2 = LastLog.BITES[take]
		_check(_hiss(take, bite.x + 0.25) > _hiss(take, bite.x - 0.25) + 6.0, "%s: the wood is there from %.2f" % [take, bite.x])
		_check(_hiss(take, bite.y - 0.25) > _hiss(take, bite.y + 0.25) + 6.0, "%s: and until %.2f" % [take, bite.y])
	for sound: String in ["saw_start", "saw_work"]:
		for i: int in range(1, 12):
			var take: String = "%s_%d" % [sound, i]
			_equal(FileAccess.file_exists(FOLDER + take + ".wav"), LastLog.CHANGES.has(take) or LastLog.BITES.has(take), take + " is known")


## How strong the light part of it is round a moment, in dB: the steps from sample to sample, twice over.
func _hiss(take: String, at: float) -> float:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(FOLDER + take + ".wav")
	var rate: int = bytes.decode_u32(24)
	var from: int = int((at - 0.06) * rate)
	var sum: float = 1e-12
	for i: int in range(from, from + int(0.12 * rate)):
		var bent: float = float(bytes.decode_s16(44 + i * 2) - 2 * bytes.decode_s16(42 + i * 2) + bytes.decode_s16(40 + i * 2)) / 32768.0
		sum += bent * bent
	return 10.0 * log(sum) / log(10.0)
