extends "res://tests/case.gd"
## What stands in the way close up: Eva before the cupboard, a tag over the switch, a socket behind a plug, a head bent down over somebody, and
## a cable in the hand that nobody knows where it came from.

const FAR := 0.6   ## metres from the eye to what is looked at


# ---------------------------------------------------------------------------
# Eva

func test_eva_never_waits_in_the_passage() -> void:
	for state: String in ["called", "seen", "mended", "apart", "rest"]:
		for day: int in [3, 4]:
			var at: String = ClinicPlay.eva_stands({"state": state, "day": 3}, day, true, "")
			var is_out: bool = state in ["mended", "apart"] and day == 3
			equal(at, "StandEvaReception" if is_out else "StandEvaTreatment", "%s on day %d" % [state, day])
	equal(ClinicPlay.eva_stands({"state": "mended", "day": 3}, 3, false, "StandEvaPictures"), "StandEvaTreatment", "behind her shut door she has a patient")
	equal(ClinicPlay.eva_stands({"state": "mended", "day": 3}, 3, true, "StandEvaPictures"), "StandEvaPictures", "the evening's own work comes first")


## From the front door to the cupboard there is room for whoever walks, past both places where she can stand.
func test_the_way_to_the_cupboard_is_free() -> void:
	var place: Node = (load("res://game/places/clinic.tscn") as PackedScene).instantiate()
	for mark: String in ["StandEvaTreatment", "StandEvaReception"]:
		var there: Vector3 = (place.get_node("Places/" + mark) as Node3D).position
		var feet := Vector2(there.x, there.z)
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(feet, Vector2(1.50, 3.02), Vector2(1.38, -2.36))
		check(feet.distance_to(near) > 0.75, "%s is %.2f m from the way" % [mark, feet.distance_to(near)])
	place.free()


## The same way in the night, and from the desk to the cupboard. Marja-Leena's bag stands clear of it as well.
func test_marja_leena_is_not_in_the_way() -> void:
	var place: Node = (load("res://game/places/clinic.tscn") as PackedScene).instantiate()
	var way: PackedVector2Array = [Vector2(1.50, 3.02), Vector2(1.38, -2.36)]
	for one: Array in [["StandMarjaPassage", 0.55], ["StandMarjaReception", 0.75]]:
		var there: Vector3 = (place.get_node("Places/" + str(one[0])) as Node3D).position
		var feet := Vector2(there.x, there.z)
		var away: float = feet.distance_to(Geometry2D.get_closest_point_to_segment(feet, way[0], way[1]))
		check(away >= float(one[1]), "%s is %.2f m from the way" % [one[0], away])
		check(there.z > 0.2, "%s is not in the passage" % one[0])
	var bag := Vector2(ClinicNight.BAG_FLOOR.x, ClinicNight.BAG_FLOOR.z)
	check(bag.distance_to(Geometry2D.get_closest_point_to_segment(bag, way[0], way[1])) > 0.55, "nobody walks into her bag")
	check((place.get_node("Night/Bag") as Node3D).position.is_equal_approx(Vector3(bag.x, ClinicNight.BAG_FLOOR.y, bag.y)), "it was built where it is put")
	place.free()


## The note on the keyboard is read from the chair, and not through the desk.
func test_the_note_on_the_keyboard_is_read_from_the_chair() -> void:
	var place: Node3D = (load("res://game/places/clinic.tscn") as PackedScene).instantiate() as Node3D
	var spot := place.get_node("Night/Note/ReadNote") as Interactable
	var at: Transform3D = (place.get_node("Night") as Node3D).transform * (place.get_node("Night/Note") as Node3D).transform * spot.transform
	check(spot.faces_out and spot.radius < 0.08 and spot.reach < 1.7, "it is no larger than the paper")
	check(at.basis.z.dot(Vector3(-1.37, 1.62, 0.75) - at.origin) > 0.0, "from the chair it is read")
	for eye: Vector3 in [Vector3(0.3, 1.62, 2.6), Vector3(-1.0, 1.62, 2.5)] as Array[Vector3]:
		check(at.basis.z.dot(eye - at.origin) < 0.0, "but not from the waiting room, %s" % eye)
	place.free()


## She says what to do about the door for as long as it stands ajar, and after that something else.
func test_marja_leena_does_not_ask_for_an_open_door() -> void:
	var words: Dictionary = CareLines.words()["marja"]
	var first: String = " ".join(PackedStringArray(words["there"] as Array))
	check(first.contains("open a little") and not first.contains("Then I open"), first)
	var seen: String = " ".join(PackedStringArray(words["there_seen"] as Array))
	check(seen != "" and not seen.contains("door"), seen)


# ---------------------------------------------------------------------------
# The back of a computer against the wall

func test_every_plug_on_the_back_means_the_network_plug() -> void:
	for side: float in [1.0, -1.0]:
		var spot := Interactable.new()
		spot.priority = 0
		spot.radius = ClinicPlay.BACK_EDGE_ROUND
		var edge: Transform3D = ClinicPlay.back_edge(side)
		check(edge.basis.z.is_equal_approx(Vector3(side, 0, 0)), "it is seen from that side")
		var half: float = (ClinicPlay.PLUGS_HIGH.y - ClinicPlay.PLUGS_HIGH.x) * 0.5
		var eye: Vector3 = Vector3(side * 1.0, 0.75, 0.5)
		# Beside the network plug, the screen's, the keyboard's and the power lead, as high as they sit in tools/blender.
		for high: float in [0.252, 0.292, 0.323, 0.367]:
			var way: Vector3 = (Vector3(side * 0.094, high, -0.240) - eye).normalized()
			var on_edge: Vector3 = Geometry3D.get_closest_points_between_segments(eye, eye + way * 3.0, edge * Vector3(0, -half, 0), edge * Vector3(0, half, 0))[1]
			check(spot._score(on_edge, spot.radius, eye, way, 1.0, 0.0, true) >= 0.0, "a look %.3f up, side %d" % [high, int(side)])
		# The middle of the casing is still the computer itself.
		var middle: Vector3 = (Vector3(side * 0.094, 0.25, 0.0) - eye).normalized()
		var near: Vector3 = Geometry3D.get_closest_points_between_segments(eye, eye + middle * 3.0, edge * Vector3(0, -half, 0), edge * Vector3(0, half, 0))[1]
		check(spot._score(near, spot.radius, eye, middle, 1.0, 0.0, true) < 0.0, "and the middle of the case is not a plug")
		spot.free()


## The computer in the treatment room stands with its back to the room, and the head of the X-ray hangs where somebody would bend down to it. From the
## floor before the worktop its plug is reached all the same.
func test_the_plug_in_the_treatment_room_is_reached_past_the_x_ray() -> void:
	check(ClinicPlay.ROUND_THE_SIDE.has("k_treat"), "it is reached round the side")
	var place: Node = (load("res://game/places/clinic.tscn") as PackedScene).instantiate()
	var tower: Transform3D = (place.get_node("Treatment") as Node3D).transform * (place.get_node("Treatment/TreatPc") as Node3D).transform
	place.free()
	var edge: Transform3D = tower * ClinicPlay.back_edge(ClinicPlay.ROUND_THE_SIDE["k_treat"])
	var half: float = (ClinicPlay.PLUGS_HIGH.y - ClinicPlay.PLUGS_HIGH.x) * 0.5
	var plug: Vector3 = tower * Vector3(0.0716, 0.252, -0.2215)
	var spot := Interactable.new()
	spot.priority = 0
	spot.radius = ClinicPlay.BACK_EDGE_ROUND
	spot.reach = 2.1
	for eye: Vector3 in [Vector3(0.42, 1.62, -2.80), Vector3(0.10, 1.62, -2.75), Vector3(0.10, 1.62, -2.10), Vector3(0.35, 1.62, -1.80), Vector3(-0.30, 1.62, -2.60)] as Array[Vector3]:
		var way: Vector3 = (plug - eye).normalized()
		var on_edge: Vector3 = Geometry3D.get_closest_points_between_segments(eye, eye + way * 3.0, edge * Vector3(0, -half, 0), edge * Vector3(0, half, 0))[1]
		check(edge.basis.z.dot(eye - on_edge) > 0.0, "%s is on the right side of it" % eye)
		check(spot._score(on_edge, spot.radius, eye, way, 0.0, 0.0, true) >= 0.0, "from %s it can be pulled" % eye)
	spot.free()


# ---------------------------------------------------------------------------
# The tag

func test_a_tag_hangs_when_it_is_asked_to_and_there_is_room() -> void:
	check(GuideMarks.goes_below(true, 700.0, 300.0, 1080.0), "under the box, clear of the switch")
	check(not GuideMarks.goes_below(false, 700.0, 300.0, 1080.0), "every other tag stands above as before")
	check(not GuideMarks.goes_below(true, 1079.0, 300.0, 1080.0), "but it does not leave the picture")
	check(GuideMarks.goes_below(false, 700.0, 2.0, 1080.0), "and without room above any tag goes down")


# ---------------------------------------------------------------------------
# A plug and the empty socket beside it, both facing +z

func _scores(eye: Vector3, at: Vector3, free: Vector3) -> Array[float]:
	var spot := Interactable.new()
	spot.priority = 0
	spot.reach = 1.5
	var way: Vector3 = (at - eye).normalized()
	var plug: float = spot._score(Interactable.plug_point(eye, way, Vector3.ZERO, Vector3.BACK), Interactable.PLUG_ROUND, eye, way, 0.0, 0.0, true)
	var empty: float = spot._score(free, 0.0105, eye, way, 0.0, 0.0, true)
	spot.free()
	return [plug, empty]


func test_a_look_at_a_plug_means_the_plug() -> void:
	# From above and from the side, with an empty socket straight behind the end of the plug.
	var end := Vector3(0, 0, 0.030)
	var out: Vector3 = Vector3(0.4, 0.3, 0.87).normalized()
	var behind: Vector3 = end - out * (end.z / out.z)
	var scores: Array[float] = _scores(end + out * FAR, end, behind)
	check(scores[1] >= 0.0, "the empty one is in the line of the look too")
	check(scores[0] >= 0.0 and scores[0] < scores[1], "the plug is what is seen, and it wins: %s" % [scores])


func test_a_free_socket_beside_a_plug_can_still_be_taken() -> void:
	var free := Vector3(0.014, 0, 0)
	var eye := Vector3(0.007, 0, FAR)
	var on_free: Array[float] = _scores(eye, free, free)
	check(on_free[1] >= 0.0 and (on_free[0] < 0.0 or on_free[1] < on_free[0]), "looked at, it is the free one: %s" % [on_free])
	var nearly: Array[float] = _scores(eye, free * 0.75, free)
	check(nearly[1] >= 0.0 and (nearly[0] < 0.0 or nearly[1] < nearly[0]), "and a little beside it: %s" % [nearly])
	var between: Array[float] = _scores(eye, free * 0.5, free)
	check(between[0] >= 0.0 and between[0] < between[1], "halfway it is the plug: %s" % [between])


## A screen player at the clinic's switch: a look at the lower part of the boot, or at the cable where it turns up again, gave the free
## sockets behind them. The sockets here are as far apart as on the S24.
func test_the_lower_part_of_a_plug_hides_the_sockets_behind_it() -> void:
	var cable: PackedVector3Array = [Vector3(0, 0, 0.0355), Vector3(0, -0.004, 0.060), Vector3(0, 0.010, 0.072), Vector3(0, 0.040, 0.070)]
	var out: Vector3 = Vector3(0.45, 0.35, 0.82).normalized()
	for on: Vector3 in [Vector3(0, 0, 0.005), Vector3(0, 0, 0.020), Vector3(0.004, -0.003, 0.034), cable[1], cable[2], Vector3(0.002, 0.025, 0.071)] as Array[Vector3]:
		var eye: Vector3 = on + out * FAR
		check(Interactable.on_the_plug(eye, (on - eye).normalized(), Vector3.ZERO, Vector3.BACK, cable, 1.5) < INF, "%s is the plug or its cable" % on)
		check(Interactable.on_the_plug(eye, (on - eye).normalized(), Vector3.ZERO, Vector3.BACK, cable, 0.3) == INF, "%s, and out of reach it is nothing" % on)
	# The sockets round it, for somebody who stands before the box: they are seen, so they can be clicked.
	for free: Vector3 in [Vector3(0.014, 0, 0), Vector3(-0.014, 0, 0), Vector3(0.014, -0.0124, 0), Vector3(-0.014, -0.0124, 0), Vector3(0, -0.0124, 0)] as Array[Vector3]:
		var eye := Vector3(free.x, free.y, FAR)
		check(Interactable.on_the_plug(eye, Vector3.FORWARD, Vector3.ZERO, Vector3.BACK, cable, 1.5) == INF, "%s is free, and nothing hangs before it" % free)
	check(Interactable.on_the_plug(Vector3(0, 0, FAR), Vector3.FORWARD, Vector3.ZERO, Vector3.BACK, PackedVector3Array(), 1.5) < INF, "a plug without a cable is a plug")


# ---------------------------------------------------------------------------
# Too far away

func test_the_dot_promises_again_only_after_a_step() -> void:
	check(GarageGame.is_same_spot(Vector3(1, 0, 1), Vector3(1.1, 0.3, 1.1)), "whoever has only bent down stands where he stood")
	check(not GarageGame.is_same_spot(Vector3(1, 0, 1), Vector3(1.3, 0, 1)), "a step away it may be tried again")
	check(not GarageGame.is_same_spot(Vector3.ZERO, Vector3.INF), "and nothing is remembered from the start")


# ---------------------------------------------------------------------------
# The eyes in a talk

func test_nobody_is_talked_to_with_the_eyes_on_the_floor() -> void:
	var most: float = Conversation.TALK_PITCH
	equal(Conversation.pitch_to(Vector3(0.05, -0.5, 0.15), most), -most, "right over somebody who sits")
	equal(Conversation.pitch_to(Vector3(0.05, 0.9, 0.15), most), most, "right under somebody on a ladder")
	check(is_equal_approx(Conversation.pitch_to(Vector3(0, -0.1, -1.4), most), atan2(-0.1, 1.4) - 0.10), "from where one usually stands it is as before")
	check(Conversation.pitch_to(Vector3(0, -0.9, -0.3), PI / 2.0) < -most, "a thing on the floor is still looked at")


# ---------------------------------------------------------------------------
# The cable in the hand

func test_a_box_says_that_it_has_the_other_end() -> void:
	for one: Array in [["switch", "switch"], ["nat_router", "router"], ["router", "router"], ["pc", "computer"], ["server", "server"], ["fibrebox", "box"]]:
		equal(GarageGame.same_box(str(one[0])), "The other end of this cable is already in this %s." % one[1], str(one[0]))
	equal(GarageGame.same_box("panel"), "", "a cable may go from one socket in the wall to another")


func test_a_pulled_cable_says_where_it_was() -> void:
	var words: Dictionary = OutWork.read_file("res://data/place_prompts.json")
	var fresh: String = Places.cable_words(words, "the switch, port 10", "")
	check(fresh.begins_with("One end of the cable is in the switch, port 10.") and fresh.contains("put the cable away"), fresh)
	var pulled: String = Places.cable_words(words, "the wall, socket 2", "the Tallnet S8 under the desk, port 3")
	check(pulled.contains("out of the Tallnet S8 under the desk, port 3") and pulled.contains("Click a free port"), pulled)
	# The right button takes the cable away, both ends of it. Nothing may say that it goes back in its socket.
	check(pulled.contains("right click to put the whole cable away") and not pulled.contains("put it back"), pulled)
	check(pulled.length() <= 140, "short enough for the card: %d (%s)" % [pulled.length(), pulled])
	check(not (fresh + pulled).contains("{"), "nothing is left to fill in")


# ---------------------------------------------------------------------------
# The routers that stand on each other in the clinic's cupboard

## [[the bottom of each, is it an R8]], from below.
const STACKS: Array[Array] = [
	[[0.0, false], [0.041, true]],
	[[0.0, false], [0.041, false]],
	[[0.0, true], [0.048, false]],
	[[0.0, false], [0.041, true], [0.090, false]],
]

func test_a_click_on_a_router_means_that_router() -> void:
	for stack: Array in STACKS:
		var spots: Array[Interactable] = []
		for one: Array in stack:
			var spot := Interactable.new()
			spot.reach = 1.8
			ClinicPlay.on_its_own_case(spot, one[1])
			spot.position.y += float(one[0])
			spots.append(spot)
		for i: int in stack.size():
			var size: Vector3 = ClinicPlay.R8_CASE if stack[i][1] else ClinicPlay.R5_CASE
			var bottom: float = stack[i][0]
			var top: float = bottom + size.y
			var box: AABB = _case_of(spots[i])
			check(is_equal_approx(box.position.y, bottom) and is_equal_approx(box.end.y, top), "what answers is the case itself: %s" % box)
			var half: float = spots[i].half.y + spots[i].radius
			check(spots[i].position.y - half >= bottom - 0.0001 and spots[i].position.y + half <= top + 0.0001, "and its front no higher or lower: %s" % half)
			if i > 0:
				check(box.position.y >= _case_of(spots[i - 1]).end.y - 0.0001, "nothing of it lies in the one below")
			for height: float in [0.06, 0.3, 0.5, 0.7, 0.94]:
				for x: float in [-0.09, 0.0, 0.09]:
					for eye: Vector3 in [Vector3(0, bottom, 0.7), Vector3(0.25, bottom + 0.27, 0.6), Vector3(-0.3, bottom - 0.2, 0.6)]:
						equal(_hit(spots, eye, Vector3(x, lerpf(bottom, top, height), size.z)), i, "%s of the way up router %d in %s, from %s" % [height, i, stack, eye])
			if i == stack.size() - 1:
				equal(_hit(spots, Vector3(0, top + 0.4, 0.4), Vector3(0, top, 0)), i, "from above it is the one on top")
		for spot: Interactable in spots:
			spot.free()


func _case_of(spot: Interactable) -> AABB:
	return AABB(spot.position + spot.rest_box.position, spot.rest_box.size)


## The one that answers best to a look at this place, or -1: first its front and then the rest of it, as pick_score() has it. There is no room here
## for them to stand in, so where the look meets them is worked out by hand.
func _hit(spots: Array[Interactable], eye: Vector3, at: Vector3) -> int:
	var way: Vector3 = (at - eye).normalized()
	var best: int = -1
	var least: float = INF
	for i: int in spots.size():
		var spot: Interactable = spots[i]
		var on_front: Vector3 = eye + way * ((spot.position.z - eye.z) / way.z) - spot.position
		var near := spot.position + Vector3(clampf(on_front.x, -spot.half.x, spot.half.x), clampf(on_front.y, -spot.half.y, spot.half.y), 0)
		var score: float = spot._score(near, spot.radius, eye, way, 0.0, 0.0, true)
		if score < 0.0:
			var on_case: Variant = _case_of(spot).intersects_ray(eye, way)
			if on_case != null:
				score = spot._score(on_case as Vector3, spot.rest_radius, eye, way, 0.0, 0.0, true) + Interactable.REST
		if score >= 0.0 and score < least:
			least = score
			best = i
	return best


# ---------------------------------------------------------------------------
# The treatment room in the night

## One of the weak lights reaches the computer and the cables behind it. It is no lamp, and the cupboard next door stays as dark as it was.
func test_the_treatment_room_can_be_made_out_at_night() -> void:
	var place: Node = (load("res://game/places/clinic.tscn") as PackedScene).instantiate()
	var pc: Vector3 = (place.get_node("Treatment/TreatPc") as Node3D).position
	var shelf: Vector3 = (place.get_node("Cupboard/Router") as Node3D).position
	place.free()
	var near: Array = ClinicNight.DIM.filter(func(one: Array) -> bool: return pc.distance_to(one[0]) < float(one[2]) * 0.8)
	equal(near.size(), 1, "one light over the worktop")
	for one: Array in ClinicNight.DIM:
		check(float(one[1]) <= ClinicNight.CANDLE * 0.5, "fainter than half a candle: %s" % [one])
	if not near.is_empty():
		check(shelf.distance_to(near[0][0]) > float(near[0][2]) * 0.95, "the cupboard gets next to nothing: %.2f m" % shelf.distance_to(near[0][0]))


## The same in the cupboard, for its sockets. It is weaker on them than the lamps on the switch are on the wall, and it stays in there.
func test_the_sockets_in_the_cupboard_can_be_made_out_at_night() -> void:
	var place: Node = (load("res://game/places/clinic.tscn") as PackedScene).instantiate()
	var glow: Vector3 = (place.get_node("Lights/SwitchGlow") as Node3D).position
	var shelf: Vector3 = (place.get_node("Cupboard/Switch") as Node3D).position
	place.free()
	var inside: Array = ClinicNight.DIM.filter(func(one: Array) -> bool: return AABB(Vector3(0.85, 0, -3.40), Vector3(1.10, 2.5, 0.90)).has_point(one[0]))
	equal(inside.size(), 1, "one light in there")
	if inside.is_empty():
		return
	var at: Vector3 = inside[0][0]
	check(at.z > shelf.z + 0.2, "it comes from before the shelf, where the sockets face")
	check(at.distance_to(shelf) < float(inside[0][2]) * 0.8, "and reaches it")
	check(float(inside[0][1]) / at.distance_to(shelf) < ClinicNight.GLOW / glow.distance_to(shelf), "the lamps on the switch are still stronger")
	check(at.distance_to(Vector3(1.40, 1.55, -1.15)) > float(inside[0][2]), "and the passage does not get any of it")


# ---------------------------------------------------------------------------
# The computers at the clinic, and a box over the cupboard's shelf

## A screen player clicked the computer in the treatment room itself, and nothing answered. Whether it is met in the room, and that nothing
## else there is harder to hit, is in tests/clinic_desk_smoke.gd.
func test_the_case_of_every_computer_at_the_clinic_answers() -> void:
	var place: Node = (load("res://game/places/clinic.tscn") as PackedScene).instantiate()
	equal(ClinicPlay.COMPUTERS.size(), Care.CLINIC_PCS.size(), "all of them")
	for id: String in Care.CLINIC_PCS:
		check(ClinicPlay.COMPUTERS.has(id), id + " has its parts")
		if not ClinicPlay.COMPUTERS.has(id):
			continue
		var facts: Array = ClinicPlay.COMPUTERS[id]
		equal(str(place.get_node(str(facts[0])).get("device_id")), id, "its screen")
		for path: String in facts[1] + facts[2]:
			check(place.has_node(path), "%s: %s is there" % [id, path])
		check((facts[1] as Array).any(func(path: String) -> bool: return str(place.get_node(path).get("device_id")) == id and not path.contains("Monitor")), id + ": the computer itself is one of them")
	place.free()
	# A plug, with the worst that it can score, comes before the case it sits in: on it, beside it, and on the edge of the case.
	check(Interactable.BODY > Interactable.REST * 2.0 + 1.0 + 2.5 * 0.02, "the plugs at the back come first")


func test_a_place_on_the_shelf_is_one_place() -> void:
	var words: Dictionary = OutWork.read_file("res://data/place_prompts.json")
	for text: String in [words["prompts"]["beside"], words["marks"]["beside"]]:
		check(text.contains("on top of") and not text.contains("next to"), text)
	check(str(words["prompts"]["beside"]).contains("{device}"), "it says on top of what")
