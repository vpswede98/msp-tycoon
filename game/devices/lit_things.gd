class_name LitThings
extends OmniLight3D
## A weak light that only reaches the things it is there for: what has been left just
## inside the garage door. The door itself, the walls and the floor stay as dark as they
## are, and so does everything else in the room.

const LAYER := 1 << 5

@export var things: Array[NodePath] = []


func _ready() -> void:
	light_cull_mask = LAYER
	for path: NodePath in things:
		var thing: Node = get_node_or_null(path)
		if thing == null:
			continue
		for part: Node in [thing] + thing.find_children("*", "VisualInstance3D", true, false):
			if part is VisualInstance3D:
				(part as VisualInstance3D).layers |= LAYER
