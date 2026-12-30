extends SceneTree
## The player's shadow is that of a whole person, or there is none.
##
##   godot --headless --path . --script res://tests/shadow_smoke.gd
##
## No picture is looked at: what throws a shadow is asked, and where each piece of the body is. It needs the scene tree, so it is a
## script of its own. Pictures of it are taken by walk_shadow.gd.

const BODY := "res://game/player/own_shadow.gd"
const LADDER := {"foot": Vector3(1.0, 0, 0), "top": Vector3(0.1, 3.5, 0), "out": Vector3(1, 0, 0), "rung": 0.29, "first": 0.25, "highest": 2.0}
const STEP := 1.0 / 60.0

var passed: int = 0
var failed: int = 0
var player: Player
var body: Node


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAILED  %s   %s" % [what, detail])


func _run() -> void:
	await process_frame
	await _no_parts_alone()
	if not ResourceLoader.exists(BODY):
		check("there is a body that throws a shadow", false)
	else:
		_make_player()
		await process_frame
		await process_frame
		_nothing_to_click()
		await _stands_and_walks()
		_crouches_and_bows()
		_climbs()
		await _carries()
		await _sits_or_is_not_there()
	print("SHADOW_SMOKE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Everything that throws a shadow under this node.
func throwers(under: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in under.find_children("*", "Node3D", true, false):
		if node is JoinedShadow and (node as JoinedShadow).is_used() and not bool(node.get("_held_back")):
			out.append(str(node.get_parent().name))
		elif node is GeometryInstance3D and (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			out.append(str(node.name))
	return out


## The hands and arms in the picture are cut off where one does not see it. Their shadow would be parts of somebody.
func _no_parts_alone() -> void:
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.position = Vector3(0, 1.6, 0)
	var rungs := LadderHands.new()
	root.add_child(rungs)
	await process_frame
	check("the hands on a ladder throw no shadow of their own", throwers(rungs).is_empty(), str(throwers(rungs)))
	for model: String in [DeskHands.BEAM, DeskHands.EDGE, DeskHands.POLE, ""]:
		var hands := DeskHands.new()
		root.add_child(hands)
		if model == "":
			hands.hold_between(AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.3, 0.4)))
		else:
			hands.hold_with(model, [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(-0.3, 0, 0))] as Array[Transform3D])
		hands.follow(Transform3D(Basis.IDENTITY, Vector3(0, 1.1, -0.5)), 1.0, eye)
		await process_frame
		check("nor do they round " + (model.get_file() if model != "" else "a box"), throwers(hands).is_empty(), str(throwers(hands)))
		hands.queue_free()
	var box: Node3D = (load("res://assets/models/router_r5.glb" if ResourceLoader.exists("res://assets/models/router_r5.glb") else "res://assets/models/switch.glb") as PackedScene).instantiate() as Node3D
	root.add_child(box)
	await process_frame
	var arms: InArms = InArms.take(box)
	await process_frame
	check("nor when a box is carried", throwers(arms).is_empty(), str(throwers(arms)))
	InArms.let_go(box)
	box.queue_free()
	rungs.queue_free()
	eye.queue_free()
	await process_frame


func _make_player() -> void:
	player = Player.new()
	var eye := Camera3D.new()
	eye.name = "Camera"
	player.add_child(eye)
	var solid := CollisionShape3D.new()
	solid.name = "Body"
	solid.shape = CapsuleShape3D.new()
	player.add_child(solid)
	root.add_child(player)
	eye.make_current()
	for child: Node in player.get_children():
		if child.get_script() != null and (child.get_script() as Script).resource_path == BODY:
			body = child
	# This test moves everything itself.
	player.set_physics_process(false)
	player.set_process(false)


func at(piece: String) -> Vector3:
	return ((body.get("pose") as Dictionary)[piece] as Transform3D).origin


## Every piece begins where the one before it ends.
func whole(when: String) -> void:
	var wrong := PackedStringArray()
	for pair: Array in [["Thigh%s", "Shin%s", 0.42, 0.42], ["Shin%s", "Foot%s", 0.0, 0.421], ["Upper%s", "Lower%s", 0.285, 0.285], ["Lower%s", "Hand%s", 0.262, 0.262], ["Hips", "Thigh%s", 0.09, 0.10], ["Chest", "Upper%s", 0.20, 0.215]]:
		for side: String in ["L", "R"]:
			var a: String = str(pair[0]).replace("%s", side)
			var b: String = str(pair[1]).replace("%s", side)
			# On a ladder an arm or a leg may be longer, and then the piece is.
			var longer: float = ((body.get("pose") as Dictionary)[a] as Transform3D).basis.y.length()
			var far: float = at(a).distance_to(at(b)) / longer
			if longer > 1.001 and not player.is_climbing():
				wrong.append(a + " is stretched")
			if far < float(pair[2]) - 0.004 or far > float(pair[3]) + 0.004:
				wrong.append("%s to %s %.3f" % [a, b, far])
	var back: float = at("Hips").distance_to(at("Chest"))
	if back < 0.47 or back > 0.64:
		wrong.append("the back is %.3f" % back)
	if at("Head").distance_to(at("Chest")) > 0.001:
		wrong.append("the head is off")
	var eye: Vector3 = player.camera().global_position
	if at("Head").distance_to(eye) > 0.20:
		wrong.append("the head is %.2f from the eyes" % at("Head").distance_to(eye))
	for piece: String in body.get("pose") as Dictionary:
		var turned: Basis = ((body.get("pose") as Dictionary)[piece] as Transform3D).basis
		if not turned.is_finite() or absf(turned.determinant() - 1.0) > (0.46 if player.is_climbing() else 0.01):
			wrong.append(piece + " is out of shape")
	check("in one piece: " + when, wrong.is_empty(), ", ".join(wrong))


func go_on(seconds: float, speed := Vector3.ZERO, when: String = "") -> void:
	for i: int in roundi(seconds / STEP):
		player.global_position += speed * STEP
		body.call("update", STEP)
		if when != "" and i % 7 == 0:
			whole("%s %.2f" % [when, i * STEP])


func _nothing_to_click() -> void:
	check("nobody can click on it, and nothing runs into it", body.find_children("*", "CollisionObject3D", true, false).is_empty() and body.find_children("*", "CollisionShape3D", true, false).is_empty()
			and not body.get_children().any(func(node: Node) -> bool: return node is Interactable))
	var seen := PackedStringArray()
	for node: Node in body.find_children("*", "GeometryInstance3D", true, false):
		if (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			seen.append(str(node.name))
	check("none of it is in the picture", seen.is_empty(), str(seen))


func _stands_and_walks() -> void:
	go_on(0.5)
	whole("standing")
	for side: String in ["L", "R"]:
		check("standing on foot " + side, absf(at("Foot" + side).y - 0.08) < 0.005, str(at("Foot" + side)))
		check("a hand beside the leg " + side, at("Hand" + side).y < 1.0 and at("Hand" + side).y > 0.7, str(at("Hand" + side)))
	check("the left is on the left", at("FootL").x < at("FootR").x and at("HandL").x < at("HandR").x)
	check("it is shown", (body as Node3D).visible)
	var in_the_air: int = 0
	var slid: float = 0.0
	var steps: int = 0
	var stood: Dictionary = {}
	for i: int in 180:
		player.global_position += Vector3(0, 0, -1.75) * STEP
		body.call("update", STEP)
		if i % 9 == 0:
			whole("walking %d" % i)
		var up: int = 0
		for side: String in ["L", "R"]:
			var foot: Vector3 = at("Foot" + side)
			if foot.y > 0.14:
				up += 1
			if foot.y > 0.085:
				if stood.has(side):
					steps += 1
				stood.erase(side)
			elif stood.has(side):
				slid = maxf(slid, foot.distance_to(stood[side]))
			else:
				stood[side] = foot
		if up == 2:
			in_the_air += 1
	check("one foot is always on the ground", in_the_air == 0, "%d frames" % in_the_air)
	check("a foot that stands does not slide", slid < 0.08, "%.3f m" % slid)
	check("as many steps as one hears", steps >= 6 and steps <= 10, str(steps))
	# Over open ground he strides out.
	go_on(2.0, Vector3(0, 0, -3.4), "striding")
	go_on(0.8)
	check("he ends with his feet together", Vector2(at("FootL").x - at("FootR").x, at("FootL").z - at("FootR").z).length() < 0.36, "%s %s" % [at("FootL"), at("FootR")])
	player.global_position = Vector3(5, 0, 5)
	body.call("update", STEP)
	whole("moved to somewhere else")
	check("the feet come along", at("FootL").distance_to(player.global_position) < 0.4)
	await process_frame


func _crouches_and_bows() -> void:
	for down: float in [0.3, 0.7, 1.0]:
		var high: float = lerpf(Player.EYE_HEIGHT, Player.CROUCH_EYE_HEIGHT, down)
		player.set("_eye", high)
		player.camera().position = Vector3(0, high, 0)
		go_on(0.3)
		whole("crouching %.1f" % down)
		check("the knees are above the floor %.1f" % down, at("ShinL").y > 0.1 and at("Hips").y > 0.18, "%s %s" % [at("ShinL"), at("Hips")])
	player.set("_eye", Player.EYE_HEIGHT)
	for pitch: float in [-1.35, -0.7, 0.8, 1.35]:
		player.camera().position = Vector3(0, Player.EYE_HEIGHT, 0)
		player.camera().rotation = Vector3(pitch, 0, 0)
		go_on(0.2)
		whole("looking %.1f" % pitch)
	# Bent over something low, as Player.bend_over does it.
	player.camera().rotation = Vector3(-0.9, 0, 0)
	for bent: Vector3 in [Vector3(0, -0.3, -0.3), Vector3(0, -0.55, -0.6), Vector3(0.3, -0.6, -0.6)]:
		player.camera().position = Vector3(0, Player.EYE_HEIGHT, 0) + bent
		go_on(0.2)
		check("bent over, the feet stay: %s" % bent, at("FootL").y < 0.09 and at("Hips").y > 0.3, "%s %s" % [at("FootL"), at("Hips")])
	player.camera().rotation = Vector3.ZERO
	player.camera().position = Vector3(0, Player.EYE_HEIGHT, 0)


func _climbs() -> void:
	var hands := LadderHands.new()
	root.add_child(hands)
	var way: Vector3 = ((LADDER["top"] as Vector3) - (LADDER["foot"] as Vector3)).normalized()
	player.climb_on(LADDER["foot"], LADDER["top"], LADDER["out"], LADDER["rung"], LADDER["highest"], LADDER["first"])
	hands.hold(LADDER["foot"], LADDER["top"], LADDER["out"], LADDER["rung"], LADDER["first"])
	var climbed: float = 0.29
	var off_hand: float = 0.0
	var off_foot: float = 0.0
	var both: int = 0
	for i: int in 260:
		climbed = minf(climbed + 0.55 * STEP, 2.0)
		player.set("_climbed", climbed)
		player.global_position = (LADDER["foot"] as Vector3) + way * climbed + (LADDER["out"] as Vector3) * Player.FROM_LADDER
		# He looks round on the way up, and over his shoulder.
		player.camera().global_rotation = Vector3(-0.2, PI * 0.5 + sin(i * 0.03) * 2.4, 0)
		hands.follow(climbed, STEP, Vector3.ONE, player.camera())
		body.call("update", STEP)
		if i % 13 == 0:
			whole("on the ladder at %.2f" % climbed)
		if i < 40:
			continue
		var there: Array = hands.call("own_hands")
		for n: int in 2:
			var side: String = "RL"[n]
			off_hand = maxf(off_hand, at("Hand" + side).distance_to(there[n]))
		var lifted: int = 0
		for side: String in ["L", "R"]:
			var foot: Vector3 = at("Foot" + side) - Vector3(0.10, 0.075, 0)
			var along: float = ((foot - (LADDER["foot"] as Vector3)).dot(way) - float(LADDER["first"])) / float(LADDER["rung"])
			if absf(along - roundf(along)) > 0.08:
				lifted += 1
			else:
				off_foot = maxf(off_foot, absf(foot.x - ((LADDER["foot"] as Vector3) + way * (float(LADDER["first"]) + float(LADDER["rung"]) * roundf(along))).x))
		if lifted == 2:
			both += 1
	check("the hands are on the rungs", off_hand < 0.16, "%.3f m from the wrist" % off_hand)
	check("the feet are on the rungs", off_foot < 0.07, "%.3f m" % off_foot)
	check("one foot stands while the other goes up", both == 0, "%d frames with none" % both)
	check("he got up", at("FootL").y > 1.6 and at("FootR").y > 1.6, "%s %s" % [at("FootL"), at("FootR")])
	hands.let_go()
	hands.queue_free()
	player.stop_climbing()
	player.global_position = Vector3(1.8, 0, 0)
	go_on(0.6)
	whole("down again")
	check("both feet on the ground again", at("FootL").y < 0.09 and at("FootR").y < 0.09)


func _carries() -> void:
	player.camera().global_rotation = Vector3.ZERO
	player.camera().position = Vector3(0, Player.EYE_HEIGHT, 0)
	var box: Node3D = (load("res://assets/models/switch.glb") as PackedScene).instantiate() as Node3D
	root.add_child(box)
	box.global_position = player.camera().global_position + Vector3(0, -0.39, -0.54)
	var arms: InArms = InArms.take(box)
	await process_frame
	go_on(0.4)
	whole("carrying")
	var there: Array = arms.call("own_hands")
	check("the arms are round what is carried", at("HandR").distance_to(there[0]) < 0.16 and at("HandL").distance_to(there[1]) < 0.16, "%s %s, %s" % [at("HandR"), at("HandL"), there])
	body.call("_show")
	check("and that throws a shadow too", (body.get("_box") as Node3D).visible)
	InArms.let_go(box)
	box.queue_free()
	await process_frame
	go_on(0.4)
	body.call("_show")
	check("not after it is set down", not (body.get("_box") as Node3D).visible)
	check("and the arms hang", at("HandR").y < 1.0 and at("HandL").y < 1.0)


func _sits_or_is_not_there() -> void:
	player.lean_to(Transform3D(Basis.IDENTITY, player.global_position + Vector3(0, 1.18, -0.5)), 50.0, 0.1)
	await create_timer(0.4).timeout
	go_on(0.8)
	whole("sitting")
	check("on a chair", at("Hips").y > 0.40 and at("Hips").y < 0.70, str(at("Hips")))
	check("with the feet on the floor", at("FootL").y < 0.09 and at("FootR").y < 0.09, "%s %s" % [at("FootL"), at("FootR")])
	check("he is there while he sits", bool(body.call("is_there")))
	player.lean_back(0.05)
	await create_timer(0.3).timeout
	go_on(0.8)
	whole("up again")
	player.lean_to(Transform3D(Basis.IDENTITY, Vector3(3, 0.4, 3)), 50.0, 0.05, false)
	await create_timer(0.2).timeout
	check("nobody where only the eyes went", not (body as Node3D).visible)
	player.lean_back(0.05)
	await create_timer(0.3).timeout
	check("and back again", (body as Node3D).visible)
