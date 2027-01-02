extends "res://tests/orders_home_day.gd"
## Every order of the six pieces of work at Sippbacken with these: see orders_home_day.gd. One method for each case, so that they can be run side by side.


func test_dragan_everything_seen_and_holds() -> void:
	every_order_with("dragan", EVERYTHING, false)


func test_dragan_everything_seen_and_hangs() -> void:
	every_order_with("dragan", EVERYTHING, true)


func test_dragan_nothing_seen_and_holds() -> void:
	every_order_with("dragan", [], false)


func test_dragan_nothing_seen_and_hangs() -> void:
	every_order_with("dragan", [], true)


func test_marita_everything_seen_and_holds() -> void:
	every_order_with("marita", EVERYTHING, false)


func test_marita_everything_seen_and_hangs() -> void:
	every_order_with("marita", EVERYTHING, true)


func test_marita_nothing_seen_and_holds() -> void:
	every_order_with("marita", [], false)


func test_marita_nothing_seen_and_hangs() -> void:
	every_order_with("marita", [], true)
