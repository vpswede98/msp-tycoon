extends "res://tests/orders_home_day.gd"
## Every order of the six pieces of work at Sippbacken with these: see orders_home_day.gd. One method for each case, so that they can be run side by side.


func test_nobody_everything_seen() -> void:
	every_order_with("nobody", EVERYTHING, false)


func test_nobody_nothing_seen() -> void:
	every_order_with("nobody", [], false)
