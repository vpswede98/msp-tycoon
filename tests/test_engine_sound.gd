extends "res://tests/case.gd"
## Is it an engine that is heard when the car is started, or something that rustles? An engine says the same
## thing again for every cylinder that burns. Tyres on snow never repeat themselves. Measured in the files, because
## no test can listen.

const FOLDER := "res://assets/sounds/"
const ENGINE := 0.70          ## how alike one blow and the next are. A car that passes on snow has 0.3
const WINDOW := 0.12
const DIESEL := 0.55          ## a loader that rattles and lifts, behind a wall. The one that was only noise had 0.44 to 0.54
const BLADE_JOIN := 0.5       ## JOIN and TAIL in tools/audio/make_sawmill_sounds.py
const BLADE_TAIL := 0.55


func _takes(sound: String) -> Array[String]:
	var out: Array[String] = []
	for i: int in range(1, 12):
		if FileAccess.file_exists("%s%s_%d.wav" % [FOLDER, sound, i]):
			out.append("%s%s_%d.wav" % [FOLDER, sound, i])
	return out


## What a trip begins with: its own files, or the one file it was before.
func _starts() -> Array[String]:
	var out: Array[String] = []
	for sound: String in ["car_start_asphalt", "car_start_asphalt_cold", "car_start_gravel", "car_start_gravel_cold", "car_start_wet_cold", "car_start_snow_cold", "drive"]:
		out.append_array(_takes(sound))
	return out


## [samples without the deepest part, samples a second]
func _read(path: String) -> Array:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var rate: int = bytes.decode_u32(24)
	var every: int = maxi(1, rate / 11025)
	var out := PackedFloat32Array()
	var low: float = 0.0
	var keep: float = exp(-TAU * 90.0 / float(rate))
	var i: int = 44
	var k: int = 0
	while i + 1 < bytes.size():
		var now: float = float(bytes.decode_s16(i)) / 32768.0
		low = now + (low - now) * keep
		if k % every == 0:
			out.append(now - low)
		i += 2
		k += 1
	return [out, rate / every]


## How much the sound is like itself one blow later, at the best pace between 20 and 95 blows a second.
func _repeats(sig: PackedFloat32Array, rate: int, at: float, window: float = WINDOW, slowest: int = 20) -> float:
	var from: int = int(at * rate)
	var size: int = int(window * rate)
	var best: float = 0.0
	for lag: int in range(rate / 95, rate / slowest):
		var both: float = 0.0
		var first: float = 1e-12
		var second: float = 1e-12
		for i: int in range(from, from + size - lag):
			both += sig[i] * sig[i + lag]
			first += sig[i] * sig[i]
			second += sig[i + lag] * sig[i + lag]
		best = maxf(best, both / sqrt(first * second))
	return best


func test_the_car_that_is_started_has_an_engine() -> void:
	var starts: Array[String] = _starts()
	check(starts.size() >= 4, "there are at least four ways it starts")
	for path: String in starts:
		var read: Array = _read(path)
		var found: Array[float] = []
		for k: int in 9:
			found.append(_repeats(read[0], int(read[1]), 2.3 + 0.2 * k))
		found.sort()
		check(found[4] > ENGINE, "%s runs like an engine: %.2f" % [path.get_file(), found[4]])


## No start or arrival may click at its ends, or be cut off at the top.
func test_the_files_begin_and_end_in_silence() -> void:
	for path: String in _starts() + _takes("car_arrive_asphalt") + _takes("car_arrive_gravel") + _takes("car_arrive_wet") + _takes("car_arrive_snow"):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var count: int = (bytes.size() - 44) / 2
		var top: int = 0
		for i: int in count:
			top = maxi(top, absi(bytes.decode_s16(44 + i * 2)))
		check(top < 32000, path.get_file() + " is not cut off at the top")
		check(absi(bytes.decode_s16(44)) < 330 and absi(bytes.decode_s16(44 + (count - 1) * 2)) < 330, path.get_file() + " begins and ends in silence")


func test_the_loader_in_the_yard_has_an_engine() -> void:
	var takes: Array[String] = _takes("yard_loader")
	check(takes.size() >= 4, "the loader has at least four takes")
	for path: String in takes:
		var read: Array = _read(path)
		var found: Array[float] = []
		for k: int in 13:
			found.append(_repeats(read[0], int(read[1]), 2.4 + 0.2 * k, 0.2, 16))
		found.sort()
		check(found[6] > DIESEL, "%s runs like a diesel: %.2f" % [path.get_file(), found[6]])


## The blade goes on between two logs. Where one take gives over to the next both are heard, so just inside that place
## each has to be as strong as in its middle.
func test_the_saw_does_not_stop_between_two_logs() -> void:
	for near: String in ["", "_near"]:
		for path: String in _takes("saw_free" + near):
			var read: Array = _read(path)
			var sig: PackedFloat32Array = read[0]
			var rate: float = float(read[1])
			var long: float = float(sig.size()) / rate
			var middle: float = _strength(sig, rate, long * 0.4, long * 0.6)
			var first: float = _strength(sig, rate, BLADE_JOIN, BLADE_JOIN + 0.3) - middle
			var last: float = _strength(sig, rate, long - BLADE_TAIL - BLADE_JOIN - 0.3, long - BLADE_TAIL - BLADE_JOIN) - middle
			check(absf(first) < 2.0 and absf(last) < 2.0, "%s is as strong at its ends as in the middle: %.1f and %.1f dB" % [path.get_file(), first, last])


func _strength(sig: PackedFloat32Array, rate: float, from: float, to: float) -> float:
	var sum: float = 1e-12
	for i: int in range(int(from * rate), int(to * rate)):
		sum += sig[i] * sig[i]
	return 10.0 * log(sum / ((to - from) * rate)) / log(10.0)
