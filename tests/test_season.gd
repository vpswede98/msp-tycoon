extends "res://tests/case_care_c2.gd"
## What the year looks like outside: the light by itself, and what lies on the ground by itself. The winter, spring and summer are as they always
## were. The first snow lies the morning after the night at the clinic, and everywhere at the same time.

const LAST_OF_AUGUST := 216
const OCTOBER := Vector2i(247, 277)
const NIGHTS: Array[int] = [277, 284]    # Friday 31 October and Friday 7 November
const BARE := Vector3(1, 1, 1)


## The firm as the state has it, with the night done on that day. -1: not yet.
func _firm_after(night_day: int) -> Dictionary:
	return {"care": {"done": {} if night_day < 0 else {"rest": night_day - 3, "night": night_day}}}


func _after(night_day: int) -> void:
	SeasonLight.follow(_firm_after(night_day))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		SeasonLight.first_snow = -1


func test_the_days_are_the_right_ones() -> void:
	equal(GameDate.day_of(2008, 8, 31), LAST_OF_AUGUST, "31 August")
	equal([GameDate.day_of(2008, 10, 1), GameDate.day_of(2008, 10, 31)], [OCTOBER.x, OCTOBER.y], "October")
	equal([GameDate.day_of(2008, 11, 7), GameDate.day_of(2008, 11, 22)], [NIGHTS[1], 299], "7 and 22 November")
	equal([GameDate.weekday_of(NIGHTS[0]), GameDate.weekday_of(NIGHTS[1])], [4, 4], "both nights are Fridays")


## The numbers the game had when only the light was known, written down here once more.
func test_january_to_august_is_as_it_was() -> void:
	for night_day: int in [-1, NIGHTS[0]]:
		_after(night_day)
		for day: int in LAST_OF_AUGUST + 1:
			var t: float = clampf(float(day) / 110.0, 0.0, 1.0)
			var amount: float = t * t * (3.0 - 2.0 * t)
			equal(SeasonLight.amount_for(day), amount, "the light on day %d" % day)
			equal(SeasonLight.ground_for(day), Vector3(smoothstep(0.3, 0.5, amount), smoothstep(0.20, 0.62, amount), smoothstep(0.45, 0.7, amount)), "the ground on day %d" % day)
			equal(SeasonLight.road_for(day), "snow" if amount < 0.30 else ("wet" if amount < 0.52 else "dry"), "the road on day %d" % day)
			equal(SeasonLight.is_thawing(day), amount > 0.30 and amount < 0.52, "the eaves on day %d" % day)
			equal(SeasonLight.frost_for(day), 1.0 - smoothstep(0.12, 0.38, amount), "the pane on day %d" % day)
			var lawn: Color = SeasonLight.SNOW.lerp(SeasonLight.THAW, smoothstep(0.3, 0.5, amount)).lerp(SeasonLight.GRASS, smoothstep(0.45, 0.7, amount))
			check(SeasonLight.lawn_for(day, SeasonLight.ground_for(day)).is_equal_approx(lawn), "the lawn on day %d" % day)
			check(SeasonLight.has_heaps(day) and not SeasonLight.snow_lies(day), "the heaps go by the light on day %d" % day)


func test_the_light_goes_little_by_little() -> void:
	_after(-1)
	for day: int in range(LAST_OF_AUGUST, 339):
		var step: float = SeasonLight.amount_for(day) - SeasonLight.amount_for(day + 1)
		check(step >= 0.0 and step < 0.02, "day %d: %f less" % [day, step])
	check(SeasonLight.amount_for(OCTOBER.x) > 0.6 and SeasonLight.amount_for(OCTOBER.y) < 0.3, "October takes most of it")
	check(SeasonLight.amount_for(GameDate.day_of(2008, 12, 1)) == 0.0, "and in December it is as dark as in January")


func test_october_is_straw_and_never_snow_or_thaw() -> void:
	_after(-1)
	var green: float = 2.0
	for day: int in range(LAST_OF_AUGUST + 1, OCTOBER.y + 1):
		var ground: Vector3 = SeasonLight.ground_for(day)
		check(not SeasonLight.snow_lies(day) and ground.y == 1.0, "no snow on day %d" % day)
		equal([SeasonLight.road_for(day), SeasonLight.is_thawing(day)], ["dry", false], "a dry road and dry eaves on day %d" % day)
		check(ground.z <= green, "the grass gets no greener on day %d" % day)
		green = ground.z
	check(green < 0.3, "at the end of October it is straw: %f" % green)
	check(SeasonLight.ground_for(OCTOBER.x).z > 0.8, "at the beginning it is still green")
	var lawn: Color = SeasonLight.lawn_for(OCTOBER.y, SeasonLight.ground_for(OCTOBER.y))
	check(lawn.r > lawn.g * 0.95 and lawn.g > lawn.b * 1.2, "dry grass, not green and not grey as old snow: %s" % lawn)


func test_the_first_snow_is_the_morning_after() -> void:
	for night_day: int in NIGHTS:
		_after(-1)
		check(not SeasonLight.snow_lies(night_day) and not SeasonLight.snow_lies(night_day + 3), "nothing before the night is over, %d" % night_day)
		_after(night_day)
		equal([SeasonLight.snow_lies(night_day), SeasonLight.road_for(night_day)], [false, "dry"], "bare on the evening itself, %d" % night_day)
		for day: int in range(night_day + 1, 339):  # Saturday, Monday, and to the end of the year
			var ground: Vector3 = SeasonLight.ground_for(day)
			check(SeasonLight.snow_lies(day) and ground.x == 0.0 and ground.y <= SeasonLight.FIRST_SNOW_MELT and ground.z == 0.0, "clean snow on day %d, after %d" % [day, night_day])
			equal([SeasonLight.road_for(day), SeasonLight.is_thawing(day)], ["snow", false], "on the road too, day %d after %d" % [day, night_day])
		check(not SeasonLight.has_heaps(night_day + 1) and SeasonLight.frost_for(night_day + 1) <= SeasonLight.FIRST_FROST, "one night's snow: no heaps, little frost")


func test_without_the_night_it_comes_on_22_november() -> void:
	_after(-1)
	equal([SeasonLight.snow_lies(298), SeasonLight.snow_lies(299)], [false, true], "21 and 22 November")
	# A night that comes later still takes nothing away.
	_after(305)
	for day: int in range(299, 339):
		check(SeasonLight.snow_lies(day), "it stays on day %d" % day)


func test_december_is_winter_and_the_years_go_round() -> void:
	for night_day: int in [-1, NIGHTS[0]]:
		_after(night_day)
		for day: int in range(GameDate.day_of(2008, 12, 18), GameDate.day_of(2009, 1, 28)):
			equal([SeasonLight.ground_for(day), SeasonLight.amount_for(day), SeasonLight.road_for(day)], [Vector3.ZERO, 0.0, "snow"], "full winter on day %d" % day)
			check(SeasonLight.has_heaps(day) and is_equal_approx(SeasonLight.frost_for(day), 1.0), "with heaps and frost, day %d" % day)
		check(absf(SeasonLight.amount_for(GameDate.day_of(2009, 5, 18)) - 1.0) < 0.001, "summer comes again")
		equal(SeasonLight.ground_for(GameDate.day_of(2009, 7, 1)), BARE, "and it is green")
		# The snow of one autumn is not the snow of the next.
		equal([SeasonLight.snow_lies(GameDate.day_of(2009, 11, 21)), SeasonLight.snow_lies(GameDate.day_of(2009, 11, 22))], [false, true], "the year after")
	SeasonLight.first_snow = GameDate.day_of(2009, 1, 10)
	check(not SeasonLight.snow_lies(GameDate.day_of(2009, 10, 1)), "a night in January brings no snow in October")


func test_another_game_does_not_get_this_ones_snow() -> void:
	_after(NIGHTS[0])
	equal(SeasonLight.first_snow, NIGHTS[0] + 1, "the day after")
	for firm_there: Dictionary in [_firm_after(-1), {}, {"care": {}}]:
		_after(NIGHTS[0])
		SeasonLight.follow(firm_there)
		equal(SeasonLight.first_snow, -1, "forgotten with %s" % firm_there)


## Through the real night: nothing while it goes on, and snow from the next day on, also from a saved game.
## One Saturday begins at ten in the garage. It is light then, and the next evening is as dark as before. The snow and the summer do not notice.
func test_a_morning_in_the_garage() -> void:
	_after(-1)
	var day: int = GameDate.day_of(2008, 11, 29)
	var light := SeasonLight.new()
	light.set_day(day)
	var evening: float = light._amount
	light.set_morning(true)
	check(light._amount > 0.5 and evening < 0.1, "it is light: %.2f, and %.2f in the evening" % [light._amount, evening])
	equal([SeasonLight.amount_for(day), SeasonLight.ground_for(day)], [evening, SeasonLight.ground_for(day)], "nobody else's window has it")
	light.set_day(day)
	check(light._amount > 0.5, "also when the day is set once more")
	light.set_morning(false)
	equal(light._amount, evening, "and in the evening it is dark again")
	var june: int = GameDate.day_of(2009, 6, 20)
	light.set_day(june)
	var summer: float = light._amount
	light.set_morning(true)
	equal(light._amount, summer, "a morning in June is no darker than the evening")
	light.free()


## Half past six on 10 March is dark, a quarter past ten on 30 January is day, and the evenings that begin at ten past four are as they were.
func test_the_garage_follows_the_clock() -> void:
	_after(NIGHTS[0])
	var light := SeasonLight.new()
	var march: int = GameDate.day_of(2009, 3, 10)
	light.set_day(march)
	light.set_clock(16 * 60 + 10)
	var afternoon: float = light._by_the_clock(light._amount)
	light.set_clock(18 * 60 + 30)
	check(afternoon > 0.3 and light._by_the_clock(light._amount) < 0.08, "the sun has gone: %.2f, %.2f" % [afternoon, light._by_the_clock(light._amount)])
	var january: int = GameDate.day_of(2009, 1, 30)
	light.set_day(january)
	light.set_clock(10 * 60 + 15)
	check(light._by_the_clock(light._amount) > 0.35, "day at a quarter past ten: %.2f" % light._by_the_clock(light._amount))
	for day: int in [0, 20, 110, 150, 200, GameDate.day_of(2008, 12, 10), january]:
		light.set_day(day)
		light.set_clock(16 * 60 + 10)
		check(absf(light._by_the_clock(light._amount) - SeasonLight.amount_for(day)) < 0.05, "ten past four on day %d: %.2f, and %.2f" % [day, light._by_the_clock(light._amount), SeasonLight.amount_for(day)])
	light.free()


func test_the_story_brings_it() -> void:
	var h: GameHost = at("night")
	called_out(h)
	SeasonLight.follow(firm(h))
	equal(SeasonLight.first_snow, -1, "no snow while it goes on")
	hold(h)
	for _evening: int in 4:
		if not care_of(h).is_done("night"):
			end_day(h)
	var today: int = int(firm(h)["day"])
	SeasonLight.follow(firm(h))
	check(SeasonLight.first_snow > 0 and SeasonLight.first_snow <= today and SeasonLight.snow_lies(today), "it lies there the first day after it: %d, %d" % [SeasonLight.first_snow, today])
	SeasonLight.first_snow = -1
	SeasonLight.follow(firm(reloaded(h)))
	check(SeasonLight.snow_lies(today), "and in the saved game")


# ---------------------------------------------------------------------------
# The places

func _clinic() -> ClinicRoom:
	var room := (load("res://game/places/clinic.tscn") as PackedScene).instantiate() as ClinicRoom
	room._find_outside()
	return room


func _sawmill() -> SawmillRoom:
	var room := (load("res://game/places/sawmill.tscn") as PackedScene).instantiate() as SawmillRoom
	for probe: String in SawmillRoom.LOW_AMBIENT:
		room._probes[probe] = room.get_node("Lights/" + probe) as ReflectionProbe
	room._find_outside()
	return room


func _school() -> SchoolRoom:
	var room := (load("res://game/places/school.tscn") as PackedScene).instantiate() as SchoolRoom
	room.show_all()
	return room


## Late in November there is something to see by between the lamps of the saw house, and a summer evening there is left as it was.
func test_the_saw_house_can_be_seen_in_november() -> void:
	_after(NIGHTS[0])
	var mill: SawmillRoom = _sawmill()
	mill._low = false
	mill.set_day(299)
	for probe_name: String in SawmillRoom.HALL_PROBES:
		var probe := mill.get_node("Lights/" + probe_name) as ReflectionProbe
		check(probe.ambient_mode == ReflectionProbe.AMBIENT_COLOR and probe.ambient_color_energy > 0.08, "%s has something to see by: %f" % [probe_name, probe.ambient_color_energy])
		check(probe.ambient_color_energy < float(SawmillRoom.LOW_AMBIENT[probe_name][1]), "%s leaves the lamps their light" % probe_name)
	mill.set_day(130)
	for probe_name: String in SawmillRoom.HALL_PROBES:
		equal((mill.get_node("Lights/" + probe_name) as ReflectionProbe).ambient_mode, ReflectionProbe.AMBIENT_DISABLED, "%s needs none in the summer" % probe_name)
	mill._low = true
	mill.set_day(299)
	for probe_name: String in SawmillRoom.HALL_PROBES:
		var energy: float = (mill.get_node("Lights/" + probe_name) as ReflectionProbe).ambient_color_energy
		check(is_equal_approx(energy, float(SawmillRoom.LOW_AMBIENT[probe_name][1])), "%s keeps its own on Low: %f" % [probe_name, energy])
	mill.free()


## In late November there is something to see by in the red shed and in the yard, and still it is evening.
func test_the_sawmill_can_be_seen_in_november() -> void:
	_after(NIGHTS[0])
	var mill: SawmillRoom = _sawmill()
	var shed := mill.get_node("Lights/ShedReflections") as ReflectionProbe
	var gaps := mill.get_node("Lights/ShedGapsWest") as OmniLight3D
	mill.set_day(130)
	var summer: Array[float] = [shed.ambient_color_energy, gaps.light_energy, mill.sky_light().length()]
	mill.set_day(299)
	var november: Array[float] = [shed.ambient_color_energy, gaps.light_energy, mill.sky_light().length()]
	check(november[0] > 0.18 and november[1] > 0.15, "the shed is not black: %s" % [november])
	for i: int in 3:
		check(november[i] < summer[i] * 0.5, "and it is no summer evening: %s, %s" % [november, summer])
	mill.free()


## All five are asked on the same days, so none can have a weather of its own.
func test_every_window_shows_the_same() -> void:
	var garage: Node = (load("res://game/garage/garage.tscn") as PackedScene).instantiate()
	var season := SeasonLight.new()
	season.setup(garage)
	var clinic: ClinicRoom = _clinic()
	var office := (load("res://game/places/office.tscn") as PackedScene).instantiate() as OfficeRoom
	office.show_all()
	var mill: SawmillRoom = _sawmill()
	var school: SchoolRoom = _school()
	for night_day: int in NIGHTS:
		_after(night_day)
		for entry: Array in [[60, false], [130, false], [258, false], [night_day, false], [night_day + 1, true], [night_day + 3, true], [299, true], [320, true]]:
			var day: int = entry[0]
			season.set_day(day)
			clinic.set_day(day)
			office.set_day(day)
			mill.set_day(day)
			school.set_day(day)
			var ground: Vector3 = SeasonLight.ground_for(day)
			for one: Array in [["garage", season._outside[0]], ["clinic", clinic._hedge], ["office", office._outside[0]], ["sawmill", mill._yard[0]], ["school", school._yard[0]]]:
				var seen: ShaderMaterial = one[1]
				var label: String = "%s on day %d, the night on %d" % [one[0], day, night_day]
				# Nobody drives in the school yard, so the first thin snow covers more of it. In spring it goes as everywhere.
				var melt: float = lerpf(ground.y * SchoolRoom.YARD_THAW, ground.y, ground.x) if one[0] == "school" else ground.y
				check(absf(float(seen.get_shader_parameter("melt")) - melt) < 0.0001 and absf(float(seen.get_shader_parameter("green")) - ground.z) < 0.0001, "the same ground: " + label)
				if day > 250:
					equal(float(seen.get_shader_parameter("melt")) < 0.5, entry[1], "snow: " + label)
			var lawn: Color = SeasonLight.lawn_for(day, ground)
			check(season._ground.albedo_color.is_equal_approx(lawn) and clinic._lawn.albedo_color.is_equal_approx(lawn), "both lawns on day %d" % day)
			if day > 250:
				equal([season._sill_snow.visible, mill._bounce.albedo_color.is_equal_approx(SeasonLight.SNOW), school._bounce.albedo_color.is_equal_approx(SeasonLight.SNOW)], [entry[1], entry[1], entry[1]], "the sill and the light from the yard on day %d" % day)
	# The night at the clinic goes on when there is snow already: it is not taken away again.
	clinic._day = 305
	clinic.show_sky(Color.BLACK, Color.BLACK, Color.BLACK, Vector3.ZERO, 0.0)
	equal(float(clinic._hedge.get_shader_parameter("melt")), 0.0, "snow in the night too")
	clinic._day = NIGHTS[1]
	clinic.show_sky(Color.BLACK, Color.BLACK, Color.BLACK, Vector3.ZERO, 0.0)
	equal(float(clinic._hedge.get_shader_parameter("melt")), 1.0, "and bare ground the night before the first")
	season.free()
	for room: Node in [garage, clinic, office, mill, school]:
		room.free()


## What is seen from the computer room, as numbers.
func _seen_at_school(room: SchoolRoom) -> Array:
	var sky: ProceduralSkyMaterial = room._sky
	var out: Array = [sky.sky_top_color, sky.sky_horizon_color, room.environment.background_energy_multiplier, room._sun.light_energy, room._sun.light_color, room._bounce.albedo_color]
	for one: String in ["sky_light", "haze", "melt", "green", "leaves", "autumn"]:
		out.append(room._yard[0].get_shader_parameter(one))
		out.append(room._leaves.get_shader_parameter(one))
	for i: int in 3:
		out.append((room.get_node("Lights/WindowLight%d" % (i + 1)) as Light3D).light_energy)
	return out


## The place says the clock and the day first, and the time of the day after that. Whatever comes last, it looks the same.
func test_the_school_looks_the_same_in_any_order() -> void:
	_after(NIGHTS[0])
	for day: int in [217, 250, 277, 299, 320]:
		for time: String in ["morning", "evening"]:
			var hour: int = 10 if time == "morning" else 17
			var seen: Array = []
			for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
				var room: SchoolRoom = _school()
				var steps: Array[Callable] = [room.set_day.bind(day), room.set_clock.bind(hour, 20), room.set_time.bind(time)]
				for i: int in order:
					steps[i].call()
				seen.append(_seen_at_school(room))
				room.free()
			for i: int in range(1, seen.size()):
				equal(seen[i], seen[0], "%s on day %d, order %d" % [time, day, i])


func test_the_school_goes_dark_and_loses_its_leaves() -> void:
	_after(NIGHTS[0])
	var room: SchoolRoom = _school()
	# The first days of September are as the room was built for.
	room.set_time("evening")
	room.set_clock(16, 25)
	room.set_day(217)
	check(room._sky.sky_horizon_color.is_equal_approx(Color("e6c9a6")) and is_equal_approx(room._sun.light_energy, 0.55) and is_equal_approx(room.environment.background_energy_multiplier, 0.85), "the evening in September")
	room.set_time("morning")
	room.set_clock(10, 2)
	check(room._sky.sky_top_color.is_equal_approx(Color("4f7fae")) and is_equal_approx(room._sun.light_energy, 5.0) and is_equal_approx(room.environment.background_energy_multiplier, 2.1), "the morning in September")
	check(room._leaf_mesh.visible and float(room._leaves.get_shader_parameter("autumn")) == 0.0, "with green trees")
	var before: float = float(room._cloth.get_shader_parameter("lit"))
	room.set_day(250)
	check(float(room._leaves.get_shader_parameter("autumn")) > 0.3, "they have turned in October")
	room.set_day(299)
	check(not room._leaf_mesh.visible, "and are bare in November")
	check(float(room._cloth.get_shader_parameter("lit")) < before, "less comes through the curtains")
	room.set_time("evening")
	room.set_clock(16, 0)
	var dusk: float = room._sky.sky_horizon_color.get_luminance()
	room.set_clock(17, 30)
	check(room._sky.sky_horizon_color.get_luminance() < dusk and not room._sun.visible, "half past five is darker than four")
	# Each leaf has a number of its own, or none of them would ever fall.
	var numbers: Dictionary = {}
	for uv: Vector2 in room._leaf_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] as PackedVector2Array:
		if uv.x > 3.5:
			numbers[snappedf(uv.y, 0.01)] = true
	check(numbers.size() > 50, "they fall one after the other: %d" % numbers.size())
	room.free()


func test_every_street_sounds_the_same() -> void:
	var here := RoomAmbience.new()
	var there := PlaceMix.new()
	_after(NIGHTS[0])
	for day: int in range(0, 339):
		here.set_day(day)
		there.set_day(day)
		var road: String = SeasonLight.road_for(day)
		equal([str(here._new_row("car")[0][0]), there.road()], ["car_" + road, road], "the cars on day %d" % day)
		equal([here._can("drip"), there._can("drip")], [road == "wet", road == "wet"], "the eaves on day %d" % day)
		check(CarTrip.ground("garage", day) == ("asphalt" if road == "dry" else road), "the own car on day %d" % day)
	here.free()
	there.free()
