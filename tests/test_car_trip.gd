extends "res://tests/case.gd"
## Which sound a trip is given, and that the same one never comes twice in a row.


func test_never_the_same_twice_in_a_row() -> void:
	var bank := SoundBank.new()
	for sound: String in ["car_start_asphalt", "car_start_asphalt_cold", "car_start_gravel", "car_start_gravel_cold", "car_start_wet_cold", "car_start_snow_cold", "car_arrive_wet", "car_arrive_snow", "car_arrive_asphalt", "car_arrive_gravel"]:
		var last: String = ""
		var used: Dictionary = {}
		for i: int in 60:
			var now: String = bank.take(sound).resource_path
			check(now != last, "%s: another one than last time" % sound)
			last = now
			used[now] = true
		check(used.size() == 4, "%s: all four are used" % sound)
	bank.free()


func test_the_weather_and_the_ground() -> void:
	check(CarTrip.is_cold(0), "it is cold on 28 January")
	check(not CarTrip.is_cold(140), "it is warm in June")
	check(CarTrip.is_cold(300), "it is cold again in November")
	check(CarTrip.ground("mill", 140) == "gravel" and CarTrip.ground("garage", 140) == "asphalt", "gravel at the sawmill, asphalt at home")
	check(CarTrip.ground("mill", 0) == "snow" and CarTrip.ground("garage", 0) == "snow", "snow everywhere in January")
	check(CarTrip.ground("garage", 50) == "wet", "a wet street in the thaw")
	SeasonLight.first_snow = -1
	check(CarTrip.ground("garage", 277) == "asphalt" and CarTrip.ground("mill", 277) == "gravel", "bare ground on 31 October")
	check(CarTrip.ground("garage", 310) == "snow" and CarTrip.ground("mill", 310) == "snow", "and snow everywhere in December")


## Snow is only heard while there is snow in the picture, and there is a file for every day and every place.
func test_every_day_of_two_years_has_its_sounds() -> void:
	SeasonLight.first_snow = -1
	for day: int in 730:
		var snow: bool = SeasonLight.road_for(day) == "snow"
		for place: String in ["garage", "clinic", "office", "mill"]:
			var on: String = CarTrip.ground(place, day)
			check((on == "snow") == snow, "day %d at %s: %s" % [day, place, on])
			var start: String = "car_start_%s%s_1.wav" % [on, "_cold" if CarTrip.is_cold(day) else ""]
			check(ResourceLoader.exists(SoundBank.FOLDER + start), "day %d at %s: there is no %s" % [day, place, start])
			check(ResourceLoader.exists(SoundBank.FOLDER + "car_arrive_%s_1.wav" % on), "day %d at %s: arrives" % [day, place])


## The road goes on while the game stands still, so it lies ready from the beginning: silent, then louder, and
## without a step where it goes round.
func test_the_road_comes_in_by_itself() -> void:
	var road: AudioStreamWAV = CarTrip._road_after(3.0)
	var at: int = road.loop_begin
	check(road.data.decode_s16(int(2.9 * road.mix_rate) * 2) == 0, "nothing is heard of it during the start")
	check(is_equal_approx(float(at) / road.mix_rate, 3.0 + CarTrip.OVERLAP) or absf(float(at) / road.mix_rate - 3.0 - CarTrip.OVERLAP) < 0.001, "it goes round from where it is loud")
	var largest: int = 0
	for i: int in range(at, at + 4000):
		largest = maxi(largest, absi(road.data.decode_s16(i * 2 + 2) - road.data.decode_s16(i * 2)))
	check(largest > 100, "it is heard")
	check(absi(road.data.decode_s16(road.loop_end * 2) - road.data.decode_s16(at * 2)) <= largest, "no click where it goes round")
