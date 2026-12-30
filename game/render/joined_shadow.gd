class_name JoinedShadow
extends Node3D
## The shadow of a thing, drawn in one go. A model has one piece for every material, and each piece is
## drawn once more for every lamp that throws its shadow, six times for a bulb. A shadow has no colour,
## so tools/godot/model_post_import.gd joins the pieces to one shape that is never seen itself. The
## shadow is the same, and the processor has a tenth of the work.
##
## A lamp keeps its shadows until something in its reach moves. Somebody who sits and breathes moves less
## than a shadow can show, so the shape follows only when the thing has moved a little.

## How far a thing moves before its shadow follows, in metres, from Low to Ultra.
const FOLLOWS: Array[float] = [0.006, 0.004, 0.002, 0.001]

## The joined shape.
@export var shape: ArrayMesh
## What it stands for. When one of them throws no shadow, or not its own, they are all left as they are.
@export var parts: Array[NodePath] = []

var _drawn: RID
var _ends: PackedVector3Array = []  ## corners of the shape: how far they have moved says how far it has
var _was: Transform3D
var _held_back: bool = false


func _ready() -> void:
	var stands_for: Array[MeshInstance3D] = []
	for path: NodePath in parts:
		var part: MeshInstance3D = get_node_or_null(path) as MeshInstance3D
		if part == null or part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or part.material_override != null:
			return
		stands_for.append(part)
	for part: MeshInstance3D in stands_for:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var size: AABB = shape.get_aabb()
	_ends = [size.position, size.end, Vector3(size.end.x, size.position.y, size.position.z)]
	_was = global_transform
	_drawn = RenderingServer.instance_create2(shape.get_rid(), get_world_3d().scenario)
	RenderingServer.instance_set_layer_mask(_drawn, stands_for[0].layers)
	RenderingServer.instance_geometry_set_cast_shadows_setting(_drawn, RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	RenderingServer.instance_set_transform(_drawn, _was)
	RenderingServer.instance_set_visible(_drawn, is_visible_in_tree())
	set_notify_transform(true)


func _notification(what: int) -> void:
	if not _drawn.is_valid():
		return
	match what:
		NOTIFICATION_TRANSFORM_CHANGED:
			var now: Transform3D = global_transform
			for end: Vector3 in _ends:
				if (now * end).distance_to(_was * end) > FOLLOWS[LampShadows.level]:
					_was = now
					RenderingServer.instance_set_transform(_drawn, now)
					break
		NOTIFICATION_VISIBILITY_CHANGED:
			RenderingServer.instance_set_visible(_drawn, is_visible_in_tree() and not _held_back)
		NOTIFICATION_ENTER_WORLD:
			RenderingServer.instance_set_scenario(_drawn, get_world_3d().scenario)
		NOTIFICATION_EXIT_WORLD:
			RenderingServer.instance_set_scenario(_drawn, RID())
		NOTIFICATION_PREDELETE:
			_stop()


## Whether it draws the shadow of its parts.
func is_used() -> bool:
	return _drawn.is_valid()


## For as long as the player has the thing in the arms it throws no shadow.
func hold_back(yes: bool) -> void:
	_held_back = yes
	if _drawn.is_valid():
		RenderingServer.instance_set_visible(_drawn, is_visible_in_tree() and not yes)


func _stop() -> void:
	if _drawn.is_valid():
		RenderingServer.free_rid(_drawn)
		_drawn = RID()


## Nothing in this thing throws a shadow any more.
static func none(thing: Node) -> void:
	for node: Node in [thing] + thing.find_children("*", "Node3D", true, false):
		if node is JoinedShadow:
			(node as JoinedShadow)._stop()
		elif node is GeometryInstance3D:
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
