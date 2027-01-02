class_name TomasView
extends ApplicantView
## Tomas Hedlund: on a chair in our office with his cap on his knee, or on his feet in the door with it on. He sits still, looks at what is on the table and at whoever reads
## it, and his hands do nothing they have not been asked to. The cap is two pieces in the model, and only one of them is seen.

var has_cap_on: bool = false:
	set(value):
		has_cap_on = value
		_show_cap()

var _on_head: Node3D


func _begin() -> void:
	_look_away = Vector2(-0.34, 0.34)          # what lies on the table
	_on_head = _parts.get("CapOn") as Node3D
	if _on_head != null:
		_on_head.reparent(_parts["Head"])
		_parts.erase("CapOn")
	_show_cap()


func _show_cap() -> void:
	if _on_head == null:
		return
	_on_head.visible = has_cap_on or who == Who.TOMAS
	if _parts.has("Cap"):
		_parts["Cap"].visible = not _on_head.visible


func _act() -> void:
	var pick: float = _rng.randf()
	if pick < 0.55:
		_look(null, Vector2(-0.34 + _rng.randf_range(-0.12, 0.12), 0.36))
		_next_act = _rng.randf_range(2.6, 6.0)
	elif pick < 0.75:
		_look(player, Vector2(0.0, 0.02))
		_next_act = _rng.randf_range(1.6, 3.0)
	elif pick < 0.88:
		_look(null, Vector2(_rng.randf_range(0.2, 0.7), -0.06))    # the pipe under the washbasin: he can hear it
		_next_act = _rng.randf_range(1.8, 3.4)
	else:
		_lean.goal = _rng.randf_range(-0.02, 0.05)
		_next_act = _rng.randf_range(3.0, 6.0)


func _beat() -> void:
	_next_beat = _rng.randf_range(1.2, 2.8)
	if _rng.randf() < 0.6:
		_pitch.push(_rng.randf_range(0.4, 0.8))
	else:
		_tilt.goal = _rng.randf_range(-0.05, 0.05)
