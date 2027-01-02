extends "res://tests/case.gd"
## How the antenna turns in the hands, and that somebody who only hears the numbers finds the garage with it. No scene, no window.

const FRAME := 1.0 / 60.0


func near(actual: float, expected: float, by: float, message: String) -> void:
	check(absf(actual - expected) <= by, "%s: expected %s, got %s" % [message, expected, actual])


## Pulls so far in so many frames, and gives how many degrees it went before it stood still.
func pull(dish: DishAim, way: Vector2, frames: int) -> Vector2:
	var before: Vector2 = dish.at
	for _frame: int in frames:
		dish.pull(way / frames)
		dish.step(FRAME)
	dish.let_go()
	until_still(dish)
	return dish.at - before


## It has stopped when it has stood for as long as the game waits, since it also stands for a moment where it catches.
func until_still(dish: DishAim) -> int:
	var stood: int = 0
	for frame: int in 900:
		stood = stood + 1 if not dish.step(FRAME) and dish.is_still() else 0
		if stood > RoofPlay.STANDS_FOR / FRAME:
			return frame
	check(false, "it never stands still")
	return 900


## Somebody who pulls it all at once has to hold on until it has come along.
func test_many_small_pulls_go_as_far_as_a_long_one() -> void:
	var small := DishAim.new(-37.0, -3.0)
	for _pull: int in 25:
		pull(small, Vector2(20, 0), 6)
	var long := DishAim.new(-37.0, -3.0)
	for _part: int in 2:
		for _frame: int in 100:
			long.pull(Vector2(2.5, 0))
			long.step(FRAME)
		until_still(long)
	long.let_go()
	check(small.at.x > -21.0 and long.at.x > -21.0, "both have gone a good way: %.1f and %.1f" % [small.at.x, long.at.x])
	check(absf(small.at.x - long.at.x) < 3.5, "and about as far")
	near(small.at.y, -3.0, 0.01, "sideways is only sideways")


func test_it_is_heavy() -> void:
	var dish := DishAim.new()
	var speeds: Array[float] = []
	for _frame: int in 120:
		dish.pull(Vector2(9, 0))
		dish.step(FRAME)
		speeds.append(dish.speed.x)
	check(speeds[0] < 0.5, "it does not leave at once")
	check(speeds.max() <= DishAim.FASTEST.x + 0.001, "and is never quicker than somebody can push it")
	var kinds: Dictionary = {}
	for speed: float in speeds:
		kinds[snappedf(speed, 0.1)] = true
	check(kinds.size() > 15, "never at the same speed for long: %d of them" % kinds.size())
	check(speeds.slice(10).has(0.0), "somewhere it catches")
	dish.let_go()
	for _frame: int in 100:
		dish.step(FRAME)
	var soon: float = dish.at.x
	until_still(dish)
	check(dish.at.x - soon < 0.3, "and it as good as stops soon when it is let go: %.2f degrees are left" % (dish.at.x - soon))


func test_it_goes_no_further_than_the_holder() -> void:
	var most: Dictionary = Roofs.value("most")
	var dish := DishAim.new()
	for _pull: int in 40:
		pull(dish, Vector2(400, -400), 30)
	near(dish.at.x, float(most["side"]), 0.001, "all the way to the right")
	near(dish.at.y, float(most["up"]), 0.001, "and all the way up")
	check(pull(dish, Vector2(-300, 0), 60).x < -4.0, "and it comes back from there")


## Somebody who knows nothing but what he says. First sideways, a hand's breadth at a time, for as long as there is something better further on, and then up and down.
func test_somebody_who_only_listens_finds_it() -> void:
	for step: float in [70.0, 110.0, 160.0]:
		var dish := DishAim.new(float(Roofs.value("hangs")["side"]), float(Roofs.value("hangs")["up"]))
		var spent: float = 0.0
		var best: int = heard(dish)
		var at_best: Vector2 = dish.at
		# Right, until it has got worse and stayed worse. A false top does not stop somebody who goes on a little.
		var worse_for: float = 0.0
		while worse_for < 34.0 and dish.at.x < 55.0:
			var moved: float = pull(dish, Vector2(step, 0), 30).x
			spent += 0.5 + 0.9  # the pull, and hearing what he says
			if heard(dish) < best:
				best = heard(dish)
				at_best = dish.at
				worse_for = 0.0
			elif best < int(Roofs.value("signal")["none"]):
				worse_for += moved
		while dish.at.x > at_best.x + 0.8 and spent < 400.0:
			pull(dish, Vector2(-minf(step, (dish.at.x - at_best.x) / DishAim.PER_PIXEL.x + 12.0), 0), 30)
			spent += 1.4
		for way: float in [-1.0, 1.0]:
			for _try: int in 8:
				var before: int = heard(dish)
				pull(dish, Vector2(0, step * way), 30)
				spent += 1.4
				if heard(dish) > before:
					pull(dish, Vector2(0, -step * way), 30)
					spent += 1.4
					break
		check(heard(dish) <= int(Roofs.value("signal")["good"]), "with pulls of %d it hears %d at %s" % [step, heard(dish), dish.at])
		check(spent < 120.0, "within two minutes: %.0f s" % spent)


func heard(dish: DishAim) -> int:
	return Roofs.signal_at(dish.at.x, dish.at.y)
