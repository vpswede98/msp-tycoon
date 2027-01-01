extends "res://tests/orders_home_day.gd"
## Every order of the six pieces of work at Sippbacken with these: see orders_home_day.gd. One method for each case, so that they can be run side by side.


func test_malin_everything_seen_and_holds() -> void:
	every_order_with("malin", EVERYTHING, false)


func test_malin_everything_seen_and_hangs() -> void:
	every_order_with("malin", EVERYTHING, true)


func test_malin_nothing_seen_and_holds() -> void:
	every_order_with("malin", [], false)


func test_malin_nothing_seen_and_hangs() -> void:
	every_order_with("malin", [], true)


func test_kent_ove_everything_seen_and_holds() -> void:
	every_order_with("kent_ove", EVERYTHING, false)


func test_kent_ove_everything_seen_and_hangs() -> void:
	every_order_with("kent_ove", EVERYTHING, true)


func test_kent_ove_nothing_seen_and_holds() -> void:
	every_order_with("kent_ove", [], false)


func test_kent_ove_nothing_seen_and_hangs() -> void:
	every_order_with("kent_ove", [], true)
