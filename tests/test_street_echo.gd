extends "res://tests/case.gd"
## The man who falls off his ladder is heard from where he is. What the houses give back is weaker, wherever the
## player stands.


func test_he_is_louder_than_the_houses() -> void:
	var places: Dictionary[String, Vector3] = {"doorway": Vector3(-0.35, 1.62, 2.55), "generator": Vector3(-0.75, 1.62, 7.6), "bench": Vector3(0.2, 1.62, -1.3)}
	var up_there: Vector3 = Lineman.POLE + Vector3(-Lineman.FEET.x, Lineman.FEET.y + 1.6, 0)
	for name: String in places:
		var here: Vector3 = places[name]
		var together: float = 0.0
		for echo: Array in StreetSurge.ECHOES:
			var under: float = _heard(StreetSurge.YELL_DB, StreetSurge.HIS_REACH, here.distance_to(up_there)) - _heard(float(echo[2]), StreetSurge.ECHO_REACH, here.distance_to(echo[0] as Vector3))
			check(under >= 9.0 and under <= 20.0, "%s: the echo after %.2f s is %.1f dB under him" % [name, float(echo[1]), under])
			together += db_to_linear(-under) ** 2
		check(linear_to_db(sqrt(together)) < -5.0, "%s: all of them together are %.1f dB under him" % [name, -linear_to_db(sqrt(together))])


## As AudioStreamPlayer3D does it with the distance the other way round.
func _heard(volume: float, reach: float, away: float) -> float:
	return volume + linear_to_db(reach / away)
