extends "res://tests/case.gd"
## The hands and what they hold have a light of their own. In a dark room it lights up nothing else, and it is as weak as the room is dark.
## That the dark rooms say so, and what it looks like, is in walk_hand_dark.gd.


func _own_lamps(thing: Node) -> Array[Node]:
	return thing.find_children("*", "OmniLight3D", true, false)


## The layer alone is not enough. Bounced light and mist reach the walls whatever the layer says.
func _only_for_the_hands(thing: Node, label: String) -> void:
	var lamps: Array[Node] = _own_lamps(thing)
	check(not lamps.is_empty(), "%s has a light of its own" % label)
	for one: Node in lamps:
		var lamp := one as OmniLight3D
		equal([lamp.light_cull_mask, lamp.shadow_enabled], [InArms.LAYER, false], "%s: the lamp is for the hands" % label)
		equal([lamp.light_indirect_energy, lamp.light_volumetric_fog_energy], [0.0, 0.0], "%s: nothing of it is thrown back by the walls or hangs in the air" % label)


func test_no_hand_lights_up_the_room() -> void:
	var desk := DeskHands.new()
	desk.hold_with("res://assets/models/own_hand_right.glb", [Transform3D.IDENTITY] as Array[Transform3D])
	_only_for_the_hands(desk, "the hand round a plug")
	desk.hold_between(AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.2, 0.4)))
	_only_for_the_hands(desk, "two hands round a box")
	desk.free()
	var ladder := LadderHands.new()
	ladder._ready()
	_only_for_the_hands(ladder, "the hands on a ladder")
	ladder.free()
	var bag := Node3D.new()
	InArms.take(bag, true)
	_only_for_the_hands(bag, "a bag")
	bag.free()


func _brightest(thing: Node) -> float:
	return _own_lamps(thing).reduce(func(most: float, one: Node) -> float: return maxf(most, (one as OmniLight3D).light_energy), 0.0)


func test_it_is_weak_where_it_is_dark() -> void:
	var was: float = InArms.dark
	InArms.dark = 0.0
	var box := Node3D.new()
	var arms: InArms = InArms.take(box)
	var lit: float = _brightest(box)
	InArms.dark = 1.0
	arms._process(0.016)
	var dark: float = _brightest(box)
	check(lit > 0.0 and dark > 0.0 and dark < lit * 0.2, "the lamps go out while it is carried: %.3f, and %.3f with them lit" % [dark, lit])
	InArms.dark = 0.0
	arms._process(0.016)
	equal(_brightest(box), lit, "and they are lit again")
	box.free()
	InArms.dark = was
