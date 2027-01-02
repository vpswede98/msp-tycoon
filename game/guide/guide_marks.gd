class_name GuideMarks
extends Node3D
## Marks in the room for the current step: a strip of yellow tape framing a socket or a
## group of sockets, and a sticky tag with a number and a few words that can be read from
## across the room. They show what the guide says. They decide nothing.
##
## While a tag is out of the picture, a yellow dot at the edge of it says which way to turn.
##
## The tags are the one thing in the room drawn through other objects, because the
## sockets they point at are on the back of a PC.

const NOTE_YELLOW := Color("e9d877")
const INK := Color("1b1a18")
const TEXT_PX := 48
const PIXEL := 0.00068        # metres per font pixel, at one metre from the eye
const FRAME := Vector2(0.011, 0.010)  # from the middle of a socket to the tape round it
const TAPE := 0.0028          # width of the frame's tape, metres
const DOT := 0.0095           # half the width of the dot at the edge, metres at one metre from the eye
const DOT_EDGE := 0.0022      # the ink round it
## What a tag says while there is a wall between it and the player, such as "that way". Its own words on a bare wall mean nothing. "" leaves them.
var behind_a_wall: String = ""
const WALL_HIGH := 2.0        # what is lower is furniture, and what is thicker is a cupboard or a heap
const WALL_THICK := 0.37
const WALL_LONG := 0.4
const ON_THE_WALL := 0.3      # what hangs on a wall is not behind it
const LOOKED_AGAIN := 0.2     # seconds
const ONE_WAY := 0.25         # heights of the picture: tags nearer to each other than this show the same way
const DOT_INSET := 0.036      # how far in from the edge of the picture it stands, in heights of the picture

var _signature: String = ""
var _marks: Array[Node3D] = []
var _clock: float = 0.0
var _hand: FontVariation
const IN_FRONT := 5.0  ## metres: no tag is drawn further off. It is as large from anywhere, and fog lies over what is far away
const APART := 8.0  ## pixels between two tags
## The part of the screen the task card covers.
var keep_off: Rect2 = Rect2()
var _paper: StandardMaterial3D
var _edge: StandardMaterial3D
var _tape: StandardMaterial3D


func _ready() -> void:
	process_priority = 1  # after the head has turned, or the dot lags behind it
	_hand = PaperTheme.spaced_hand(false, 8)
	_paper = _tag_material(NOTE_YELLOW, 10)
	_edge = _tag_material(INK, 9)
	_tape = StandardMaterial3D.new()
	_tape.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tape.albedo_color = NOTE_YELLOW


## Show these marks and no others. Each is
##   {"text": String, "mouths": Array[Transform3D]}  a socket, or a group of sockets
##        with "over": Vector3, the tag points there instead, at the edge the hand goes over
##   {"text": String, "at": Vector3}                 a place, such as a monitor
## With "around", the corners of the thing it belongs to, the tag stands clear of all of it and
## a string goes from the tag to the place it means.
## With "below": true it hangs under all of it, when something else that can be clicked is right above.
## With "past", an Array[AABB] of the houses and heaps it can be hidden behind, the tag stands over the top of what hides it:
## out of doors a tag drawn through a wall looks as if it hung on that wall. With "far", words that name the thing, the tag says
## those while it is hidden. A mouth has +Z out of the socket. Nothing is rebuilt while the list stays the same.
## Indoors the tag stays where it is, and says `behind_a_wall` while a wall is in between.
## With "stays": true the tag waits at the edge of the picture, on the side to turn to, while the place itself is out of sight.
func show_marks(marks: Array[Dictionary]) -> void:
	var signature: String = var_to_str(marks)
	if signature == _signature:
		return
	_signature = signature
	for mark: Node3D in _marks:
		mark.queue_free()
	_marks.clear()
	for i: int in marks.size():
		var mark: Dictionary = marks[i]
		var holder := Node3D.new()
		add_child(holder)
		_marks.append(holder)
		var out := Vector3.UP
		# The tag of a whole group hangs under it, so that it does not cover the front.
		var under: bool = mark.has("mouths") and (mark["mouths"] as Array).size() > 1 and not mark.has("over")
		var tip: Vector3 = mark.get("at", Vector3.ZERO)
		if mark.has("mouths"):
			var mouths: Array = mark["mouths"]
			var frame: Transform3D = mouths[0] as Transform3D
			var low := Vector2(INF, INF)
			var high := Vector2(-INF, -INF)
			for raw: Variant in mouths:
				var local: Vector3 = frame.affine_inverse() * (raw as Transform3D).origin
				low = low.min(Vector2(local.x, local.y))
				high = high.max(Vector2(local.x, local.y))
			low -= FRAME
			high += FRAME
			_frame(holder, frame, low, high)
			out = frame.basis.z
			tip = frame * Vector3((low.x + high.x) * 0.5, low.y if under else high.y, 0.004)
		if mark.has("over"):
			# What it points at is behind the thing, for whoever stands in front of it.
			tip = mark["over"]
			out = Vector3.UP
		holder.set_meta("tip", tip)
		holder.set_meta("out", out)
		holder.set_meta("phase", float(i) * 1.7)
		if not (mark.get("around", PackedVector3Array()) as PackedVector3Array).is_empty() and not under:
			holder.set_meta("around", mark["around"])
			holder.set_meta("below", bool(mark.get("below", false)))
			_string(holder)
		if mark.has("targets"):
			holder.set_meta("use", {"kind": mark["kind"], "targets": mark["targets"], "free": mark.get("free", false), "tip": tip})
		_tag(holder, str(mark["text"]), under)
		holder.set_meta("shown", "Tag")
		if bool(mark.get("stays", false)):
			holder.set_meta("stays", true)
		if mark.has("past"):
			holder.set_meta("past", mark["past"])
		if mark.has("far"):
			holder.set_meta("far", mark["far"])
		_dot(holder)
	_place()


## Somebody who moves takes the tag along. `kind` and `target` are as they were given with the mark.
func carry(kind: String, target: String, at: Vector3) -> void:
	for holder: Node3D in _marks:
		var use: Dictionary = holder.get_meta("use", {})
		if str(use.get("kind", "")) == kind and (use["targets"] as Array).has(target):
			holder.set_meta("tip", at)


func _process(delta: float) -> void:
	if _marks.is_empty() or not visible:
		return
	_clock += delta
	_place()


## Above what it belongs to, or under it when there is no room above. The tag keeps its shape
## and is moved, and the string fills what is between it and the place it means.
func _keep_clear(holder: Node3D, tag: Node3D, tip: Vector3) -> void:
	var string: MeshInstance3D = holder.get_node("String") as MeshInstance3D
	string.visible = false
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(tip):
		return
	var high: float = INF
	var low: float = -INF
	for corner: Vector3 in (holder.get_meta("around") as PackedVector3Array):
		if camera.is_position_behind(corner):
			return
		var y: float = camera.unproject_position(corner).y
		high = minf(high, y)
		low = maxf(low, y)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var metre: float = screen.y * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	var paper: Rect2 = tag.get_meta("paper")
	var at: Vector2 = camera.unproject_position(tip)
	var where: float = minf(high + 0.018 * metre, at.y)
	# Hanging under the thing, its point is on top and the paper starts one point further down.
	var hung: float = low + (paper.end.y + paper.position.y + 0.006) * metre
	var hangs: bool = false
	if goes_below(bool(holder.get_meta("below", false)), hung, where - paper.end.y * metre, screen.y):
		# It was asked to hang, or from so near there is only the other side left, or the edge of the picture.
		where = hung
		hangs = where <= screen.y - 6.0
		if not hangs:
			where = minf(at.y, paper.end.y * metre + 6.0)
	var tag_there := Rect2(at + Vector2(paper.position.x * metre, where - at.y - paper.end.y * metre), paper.size * metre)
	if keep_off.has_area() and tag_there.intersects(keep_off.grow(8.0)):
		# The task card lies on top of everything: under the thing, or else beside the card.
		if hung < screen.y - 6.0 and low > keep_off.end.y:
			where = hung
			hangs = true
		else:
			at.x = keep_off.end.x + 8.0 - paper.position.x * metre
	if at.x >= 0.0 and at.x <= screen.x:
		# The thing is in sight, so all of the words are.
		at.x = clampf(at.x, 6.0 - paper.position.x * metre, screen.x - 6.0 - paper.end.x * metre)
	for part: Node in tag.get_children():
		if part.has_meta("hangs"):
			(part as Node3D).visible = bool(part.get_meta("hangs")) == hangs
	var depth: float = -(camera.global_transform.affine_inverse() * tip).z
	tag.global_position = camera.project_position(Vector2(at.x, where), maxf(depth, 0.1))
	var length: float = (at.y - where) / metre
	if length > 0.012:
		string.global_position = tip
		string.scale = Vector3(1.0, length, 1.0)
		string.visible = true


## Whether a tag leaves its place above the thing: it was asked to hang and there is room for it, or there is no room above. `hung` is how far
## down the picture it would reach, and `top` where it begins when it stands above.
static func goes_below(asked: bool, hung: float, top: float, height: float) -> bool:
	return top < 6.0 or (asked and hung <= height - 6.0)


## Somebody on a ladder looks at the rungs, and what he came for is beside him.
func _stay_in_view(tag: Node3D, camera: Camera3D) -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var metre: float = screen.y * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	var paper: Rect2 = tag.get_meta("paper")
	var room := Rect2(Vector2(12.0 - paper.position.x * metre, 12.0 + paper.end.y * metre), Vector2.ZERO)
	room.end = Vector2(screen.x - 12.0 - paper.end.x * metre, screen.y - 12.0)
	var own: Vector3 = camera.global_transform.affine_inverse() * tag.global_position
	var is_behind: bool = own.z > -0.05
	var at: Vector2 = screen * 0.5 + Vector2(own.x, -own.y).normalized() * screen.length() if is_behind else camera.unproject_position(tag.global_position)
	if not is_behind and room.has_point(at):
		return
	at = at.clamp(room.position, room.end)
	if keep_off.has_area() and Rect2(at + Vector2(paper.position.x, -paper.end.y) * metre, paper.size * metre).intersects(keep_off.grow(8.0)):
		at.y = keep_off.end.y + 12.0 + paper.end.y * metre
	tag.global_position = camera.project_position(at, 1.0)


func _string(holder: Node3D) -> void:
	var string := MeshInstance3D.new()
	string.name = "String"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.0022, 1.0)
	quad.center_offset = Vector3(0, 0.5, 0)
	string.mesh = quad
	string.material_override = _edge
	string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	string.extra_cull_margin = 4.0
	string.visible = false
	holder.add_child(string)


## The tags lift and settle, a slow breath, so the eye finds them without them shouting.
func _place() -> void:
	for holder: Node3D in _marks:
		var beat: float = 0.5 - 0.5 * cos(_clock * 2.6 + float(holder.get_meta("phase")))
		var camera: Camera3D = get_viewport().get_camera_3d()
		var tag: Node3D = _shown(holder)
		tag.global_position = (holder.get_meta("tip") as Vector3) + (holder.get_meta("out") as Vector3) * (0.012 + 0.016 * beat * beat)
		if holder.has_meta("past") and camera != null:
			_look_past(holder, camera)
			if _shown(holder) != tag:
				_shown(holder).global_position = tag.global_position
				_look_past(holder, camera)
		elif camera != null and _names_the_way(holder, camera):
			if _shown(holder) != tag:
				_shown(holder).global_position = tag.global_position
		elif holder.has_meta("around"):
			_keep_clear(holder, tag, tag.global_position)
		elif holder.has_meta("stays") and camera != null:
			_stay_in_view(tag, camera)
		if camera != null:
			_whole_or_not(holder, camera)
		var frame: Node3D = holder.get_node_or_null("Frame") as Node3D
		if frame != null:
			frame.scale = Vector3.ONE * (1.0 + 0.05 * beat)
	_say_the_way_once()
	_keep_apart()
	_place_dots()
	_out_of_the_fog()


## The same place in the picture, and near.
func _out_of_the_fog() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for holder: Node3D in _marks:
		var tag: Node3D = _shown(holder)
		var away: float = -(camera.global_transform.affine_inverse() * tag.global_position).z
		if away > IN_FRONT:
			tag.global_position = camera.global_position + (tag.global_position - camera.global_position) * (IN_FRONT / away)


## Two sockets on the same computer in the next room are one way to go: only the first of the tags says so.
func _say_the_way_once() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var near: float = get_viewport().get_visible_rect().size.y * ONE_WAY
	var said: PackedVector2Array = []
	for holder: Node3D in _marks:
		var tag: Node3D = _shown(holder)
		var is_said: bool = false
		if camera != null and tag.visible and bool(holder.get_meta("walled", false)) and str(holder.get_meta("shown")) == "Far":
			var at: Vector2 = _tag_on_screen(holder, camera).get_center()
			is_said = Array(said).any(func(other: Vector2) -> bool: return at.distance_to(other) < near)
			if is_said:
				tag.visible = false
			else:
				said.append(at)
		holder.set_meta("is_said", is_said)


## Two tags that would lie on top of each other are moved apart, up or down, and each can be read.
func _keep_apart() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _marks.size() < 2:
		return
	var high: float = get_viewport().get_visible_rect().size.y
	var taken: Array[Rect2] = []
	for holder: Node3D in _marks:
		var tag: Node3D = _shown(holder)
		if not tag.visible:
			continue
		var there: Rect2 = _tag_on_screen(holder, camera)
		var was: float = there.position.y
		for other: Rect2 in taken:
			if not there.grow(APART * 0.5).intersects(other):
				continue
			var above: float = other.position.y - APART - there.size.y
			var below: float = other.end.y + APART
			var goes_down: bool = there.get_center().y > other.get_center().y
			if goes_down and below + there.size.y > high - 6.0:
				goes_down = false
			elif not goes_down and above < 6.0:
				goes_down = true
			there.position.y = below if goes_down else above
		taken.append(there)
		if there.position.y == was:
			continue
		var depth: float = maxf(-(camera.global_transform.affine_inverse() * tag.global_position).z, 0.1)
		tag.global_position = camera.project_position(camera.unproject_position(tag.global_position) + Vector2(0, there.position.y - was), depth)


## A dot for each tag that cannot be seen, on the edge of the picture, on the side to turn to. Two that
## would lie on top of each other are one.
func _place_dots() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var metre: float = screen.y * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	var round_it: float = (DOT + DOT_EDGE) * metre
	var taken: PackedVector2Array = []
	for holder: Node3D in _marks:
		var dot: Node3D = holder.get_node("Dot") as Node3D
		dot.visible = not _shown(holder).visible and not bool(holder.get_meta("is_said", false))
		if not dot.visible:
			continue
		var own: Vector3 = camera.global_transform.affine_inverse() * (holder.get_meta("tip") as Vector3)
		var at: Vector2 = dot_point(own, screen, screen.y * DOT_INSET)
		var card: Rect2 = keep_off.grow(round_it + 8.0)
		if keep_off.has_area() and card.has_point(at):
			# The task card lies on top of everything: under it on the side, beside it along the top.
			if at.x <= screen.y * DOT_INSET + 1.0:
				at.y = card.end.y
			else:
				at.x = card.end.x
		for other: Vector2 in taken:
			if at.distance_to(other) < round_it * 2.5:
				dot.visible = false
		if not dot.visible:
			continue
		taken.append(at)
		var beat: float = 0.5 - 0.5 * cos(_clock * 2.6 + float(holder.get_meta("phase")))
		dot.global_position = camera.project_position(at, 1.0)
		dot.scale = Vector3.ONE * (1.0 + 0.22 * beat * beat)


## Where on the edge of the picture the dot for a place stands: the way the head has to turn to see it. `own` is the place seen
## from the eyes, +x to the right, +y up and -z ahead. What is behind is turned to sideways, not looked for under the floor.
static func dot_point(own: Vector3, screen: Vector2, inset: float) -> Vector2:
	var turn := Vector2(atan2(own.x, -own.z), -atan2(own.y, Vector2(own.x, own.z).length()))
	if turn.length() < 0.001:
		turn = Vector2.RIGHT
	var half: Vector2 = screen * 0.5 - Vector2(inset, inset)
	var reach: float = minf(half.x / maxf(absf(turn.x), 0.0001), half.y / maxf(absf(turn.y), 0.0001))
	return screen * 0.5 + turn * reach


## Where the dots are on the screen now.
func dots_on_screen(camera: Camera3D) -> Array[Vector2]:
	var all: Array[Vector2] = []
	if not visible:
		return all
	for holder: Node3D in _marks:
		var dot: Node3D = holder.get_node("Dot") as Node3D
		if dot.visible:
			all.append(camera.unproject_position(dot.global_position))
	return all


## The dot, as crooked as a piece of the tags' paper cut out with scissors.
func _dot(holder: Node3D) -> void:
	var dot := Node3D.new()
	dot.name = "Dot"
	dot.visible = false
	holder.add_child(dot)
	for layer: int in 2:
		var radius: float = DOT + (DOT_EDGE if layer == 0 else 0.0)
		var shape := PackedVector3Array()
		for i: int in 18:
			shape.append(Vector3.ZERO)
			for k: int in [i, i + 1]:
				var turned: float = TAU * float(k % 18) / 18.0
				shape.append(Vector3(cos(turned), sin(turned), 0) * radius * (1.0 + 0.05 * sin(float(k % 18) * 2.3)))
		_tag_part(dot, shape, 1.0, layer)


## A tag is read whole or not at all. While the place is in the picture its tag is moved in from the edge, and when the place is outside,
## a strip of yellow paper without its words says nothing.
func _whole_or_not(holder: Node3D, camera: Camera3D) -> void:
	var tag: Node3D = _shown(holder)
	var there: Rect2 = _tag_on_screen(holder, camera)
	var view := Rect2(Vector2.ZERO, camera.get_viewport().get_visible_rect().size)
	var tip: Vector3 = holder.get_meta("tip")
	var in_sight: bool = there.has_area() and not camera.is_position_behind(tip) and view.has_point(camera.unproject_position(tip))
	if in_sight and not view.encloses(there):
		var inner: Rect2 = view.grow(-6.0)
		var move := Vector2(maxf(inner.position.x - there.position.x, 0.0) + minf(inner.end.x - there.end.x, 0.0),
				maxf(inner.position.y - there.position.y, 0.0) + minf(inner.end.y - there.end.y, 0.0))
		var depth: float = -(camera.global_transform.affine_inverse() * tag.global_position).z
		tag.global_position = camera.project_position(camera.unproject_position(tag.global_position) + move, maxf(depth, 0.1))
		there.position += move
	tag.visible = there.has_area() and view.encloses(there)
	var string: Node3D = holder.get_node_or_null("String") as Node3D
	if string != null and not tag.visible:
		string.visible = false


## Each tag that is seen now, on the screen.
func each_on_screen(camera: Camera3D) -> Array[Rect2]:
	var all: Array[Rect2] = []
	if not visible:
		return all
	for holder: Node3D in _marks:
		if _shown(holder).visible:
			all.append(_tag_on_screen(holder, camera))
	return all


## Where the tags are on the screen, all of them in one rectangle. No area when one of them
## is behind the player.
func on_screen(camera: Camera3D) -> Rect2:
	var all := Rect2()
	for holder: Node3D in _marks:
		var there: Rect2 = _tag_on_screen(holder, camera)
		if not there.has_area():
			return Rect2()
		all = all.merge(there) if all.has_area() else there
	return all


## What the tag in the middle of the view stands for: {"kind", "targets", "free", "tip"}. Empty when
## there is none, or it only shows the way to something that is pressed itself.
func aimed_at(camera: Camera3D) -> Dictionary:
	var middle: Vector2 = camera.get_viewport().get_visible_rect().size * 0.5
	for holder: Node3D in _marks:
		if holder.has_meta("use") and _shown(holder).visible and _tag_on_screen(holder, camera).has_point(middle):
			return holder.get_meta("use")
	return {}


## What every tag that is up points at: {"kind", "targets"}.
func uses() -> Array:
	return _marks.filter(func(holder: Node3D) -> bool: return holder.has_meta("use")).map(func(holder: Node3D) -> Dictionary: return holder.get_meta("use") as Dictionary)


func _tag_on_screen(holder: Node3D, camera: Camera3D) -> Rect2:
	var tag: Node3D = _shown(holder)
	if camera.is_position_behind(tag.global_position):
		return Rect2()
	# The tags keep their size, as if they were always one metre away.
	var scale_there: float = camera.get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	var point: Vector2 = camera.unproject_position(tag.global_position)
	var paper: Rect2 = tag.get_meta("paper")
	return Rect2(point + Vector2(paper.position.x, -paper.end.y) * scale_there, paper.size * scale_there)


func _tag_material(colour: Color, priority: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.fixed_size = true
	material.no_depth_test = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = priority
	return material


## The tag that is shown now: its own, or the one that names it from behind a house.
func _shown(holder: Node3D) -> Node3D:
	return holder.get_node(str(holder.get_meta("shown"))) as Node3D


## What the player has between himself and the place.
func _in_the_way(holder: Node3D, camera: Camera3D) -> Array[AABB]:
	var tip: Vector3 = holder.get_meta("tip")
	var eye: Vector3 = camera.global_position
	var over: Array[AABB] = []
	for box: AABB in (holder.get_meta("past") as Array):
		if box.intersects_segment(eye, tip) != null:
			over.append(box)
	return over


## How high up the picture the top of these things is, straight above or below that point. -INF when one is too near to see over.
func _top_of(boxes: Array[AABB], camera: Camera3D, x: float) -> float:
	var top: float = INF
	for box: AABB in boxes:
		var points: PackedVector2Array = []
		for k: int in 8:
			var corner: Vector3 = box.get_endpoint(k)
			if camera.is_position_behind(corner):
				return -INF
			points.append(camera.unproject_position(corner))
		for a: Vector2 in points:
			for b: Vector2 in points:
				if a.x <= x and b.x > x:
					top = minf(top, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return top


func _look_past(holder: Node3D, camera: Camera3D) -> void:
	var tip: Vector3 = holder.get_meta("tip")
	var over: Array[AABB] = _in_the_way(holder, camera)
	var settled: bool = _settle(holder, not over.is_empty())
	if not settled or over.is_empty() or camera.is_position_behind(tip):
		return
	var tag: Node3D = _shown(holder)
	var metre: float = get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	var paper: Rect2 = tag.get_meta("paper")
	var at: Vector2 = camera.unproject_position(tag.global_position)
	var highest: float = paper.end.y * metre + 10.0
	at.y = maxf(minf(at.y, _top_of(over, camera, at.x) + at.y - camera.unproject_position(tip).y), highest)
	var there := Rect2(at + Vector2(paper.position.x * metre, -paper.end.y * metre), paper.size * metre)
	if keep_off.has_area() and there.intersects(keep_off.grow(8.0)):
		at.x = keep_off.end.x + 8.0 - paper.position.x * metre
	tag.global_position = camera.project_position(at, maxf(-(camera.global_transform.affine_inverse() * tip).z, 0.1))


## Whether the tag stands for something hidden, after a moment: a post or the corner of a roof that is passed on the way does not make it jump.
## While it does, the tag with the other words is the one that is shown.
func _settle(holder: Node3D, is_hidden: bool) -> bool:
	if is_hidden != bool(holder.get_meta("wanted", false)):
		holder.set_meta("wanted", is_hidden)
		holder.set_meta("since", _clock)
	if _clock - float(holder.get_meta("since", -1.0)) >= 0.25 or not holder.has_meta("settled"):
		holder.set_meta("settled", is_hidden)
	var settled: bool = holder.get_meta("settled")
	var tag_name: String = "Tag"
	if settled and holder.has_meta("far"):
		tag_name = "Far"
		if not holder.has_node(tag_name):
			_tag(holder, str(holder.get_meta("far")), false, tag_name)
	if tag_name != str(holder.get_meta("shown")):
		_shown(holder).visible = false
		holder.set_meta("shown", tag_name)
		_shown(holder).visible = true
	return settled


## True while a wall is between the player and the place, and the tag says which way it is instead of what to do with it.
func _names_the_way(holder: Node3D, camera: Camera3D) -> bool:
	if behind_a_wall == "":
		return false
	if _clock - float(holder.get_meta("looked", -INF)) >= LOOKED_AGAIN:
		holder.set_meta("looked", _clock)
		holder.set_meta("walled", is_wall_between(camera.get_world_3d(), camera.global_position, holder.get_meta("tip")))
	if not holder.has_meta("far"):
		holder.set_meta("far", behind_a_wall)
	var is_named: bool = _settle(holder, bool(holder.get_meta("walled")))
	var string: Node3D = holder.get_node_or_null("String") as Node3D
	if is_named and string != null:
		string.visible = false
	return is_named


## A wall, an inner wall or a door that is shut: what is tall, thin and stops whoever walks.
static func is_wall_between(world: World3D, eye: Vector3, tip: Vector3) -> bool:
	var way: Vector3 = (tip - eye).normalized()
	var to: Vector3 = tip - way * ON_THE_WALL
	var from: Vector3 = eye
	for _more: int in 12:
		if (to - from).dot(way) <= 0.0:
			return false
		var hit: Dictionary = world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
		if hit.is_empty():
			return false
		var body := hit["collider"] as CollisionObject3D
		var solid := body.shape_owner_get_owner(body.shape_find_owner(int(hit["shape"]))) as CollisionShape3D if body != null else null
		if solid != null and solid.shape is BoxShape3D:
			var size: Vector3 = (solid.shape as BoxShape3D).size
			if size.y >= WALL_HIGH and minf(size.x, size.z) <= WALL_THICK and maxf(size.x, size.z) >= WALL_LONG:
				return true
		from = (hit["position"] as Vector3) + way * 0.01
	return false


## A sticky tag whose point is at the node's origin. It always faces the player and is
## the same size on screen from anywhere.
func _tag(holder: Node3D, text: String, under: bool = false, called: String = "Tag") -> void:
	var tag := Node3D.new()
	tag.name = called
	holder.add_child(tag)
	var width: float = _hand.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX).x * PIXEL + 0.016
	var height: float = float(TEXT_PX) * PIXEL * 1.45
	var foot: float = 0.026
	var way: float = -1.0 if under else 1.0
	tag.set_meta("paper", Rect2(-width * 0.5, -foot - height if under else foot, width, height))
	for layer: int in 2:
		var grow: float = 0.0016 if layer == 0 else 0.0
		var shape := PackedVector3Array()
		var left: float = -width * 0.5 - grow
		var right: float = width * 0.5 + grow
		var bottom: float = foot - grow
		var top: float = foot + height + grow
		# A slightly crooked rectangle with a point under it.
		var corners: Array[Vector3] = [Vector3(left, bottom, 0), Vector3(right, bottom + 0.001, 0),
				Vector3(right - 0.001, top, 0), Vector3(left + 0.001, top - 0.001, 0)]
		shape.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
		_tag_part(tag, shape, way, layer)
		var point := PackedVector3Array([Vector3(-0.006 - grow, bottom + 0.0005, 0), Vector3(0.006 + grow, bottom + 0.0005, 0),
				Vector3(0, -grow * 1.6, 0)])
		_tag_part(tag, point, way, layer).set_meta("hangs", false)
		if not under:
			# The other point, for when there is no room above the thing.
			for corner: int in point.size():
				point[corner].y = foot * 2.0 + height - point[corner].y
			var above: MeshInstance3D = _tag_part(tag, point, way, layer)
			above.set_meta("hangs", true)
			above.visible = false
	var words := Label3D.new()
	words.text = text
	words.font = _hand
	words.font_size = TEXT_PX
	words.pixel_size = PIXEL
	words.modulate = INK
	words.outline_size = 0
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.fixed_size = true
	words.no_depth_test = true
	words.render_priority = 11
	words.extra_cull_margin = 4.0      # as the paper it is written on
	words.offset = Vector2(0, way * (foot + height * 0.5) / PIXEL)
	tag.add_child(words)


func _tag_part(tag: Node3D, shape: PackedVector3Array, way: float, layer: int) -> MeshInstance3D:
	var points: PackedVector3Array = shape.duplicate()
	for corner: int in points.size():
		points[corner].y *= way
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _edge if layer == 0 else _paper
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 4.0
	tag.add_child(part)
	return part


## Four strips of tape round a rectangle in the plane of the sockets.
func _frame(holder: Node3D, plane: Transform3D, low: Vector2, high: Vector2) -> void:
	var frame := Node3D.new()
	frame.name = "Frame"
	holder.add_child(frame)
	var centre := Vector2((low.x + high.x) * 0.5, (low.y + high.y) * 0.5)
	frame.global_transform = Transform3D(plane.basis, plane * Vector3(centre.x, centre.y, 0.0015))
	var half: Vector2 = (high - low) * 0.5
	var strips: Array = [
		[Vector3(0, half.y, 0), Vector3(half.x * 2.0 + TAPE * 2.6, TAPE, 0.0006), 1.2],
		[Vector3(0, -half.y, 0), Vector3(half.x * 2.0 + TAPE * 1.4, TAPE, 0.0006), -0.8],
		[Vector3(-half.x, 0, 0), Vector3(TAPE, half.y * 2.0 + TAPE * 2.2, 0.0006), 0.9],
		[Vector3(half.x, 0, 0), Vector3(TAPE, half.y * 2.0 + TAPE * 1.2, 0.0006), -1.4],
	]
	for strip: Array in strips:
		var box := BoxMesh.new()
		box.size = strip[1] as Vector3
		var part := MeshInstance3D.new()
		part.mesh = box
		part.material_override = _tape
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame.add_child(part)
		part.position = strip[0] as Vector3
		part.rotation_degrees.z = float(strip[2]) * (0.25 if half.x > 0.05 else 1.0)  # put on by hand, never square
