class_name LampShadows
extends RefCounted
## Which lamps throw shadows on which graphics level. Every lamp with a shadow has the processor draw
## what is near it once more, a bulb up to six times, and on a cheap computer the processor is what is
## slow. The ones a player notices always stay: the tube in the ceiling, the lamp over the bench, the
## torch, the sun. So do all where nothing moves, as in the office: a shadow that is drawn once costs
## nothing afterwards. A lamp that is not named here throws its shadow on every level.

## The lowest level on which the lamp throws a shadow: 1 Medium, 2 High. By the lamp's name.
const FROM: Dictionary[StringName, int] = {
	&"HandLampLight": 2,       # the inspection lamp on the wall. It is weak
	&"TubeScreenLight": 2,     # Jocke's old screen
	&"DoorLampLight": 2,       # the globe by the door
}
## What a lamp reaches when it throws no shadow, so that it does not shine through what it stands behind.
const REACHES: Dictionary[StringName, float] = {&"TubeScreenLight": 0.62}
const WANTED := "wants_shadow"  ## what the scene says, kept on the lamp
const SPLITS := "wants_splits"

static var level: int = 2


## Whether this lamp may throw a shadow on the level that is used now.
static func allowed(lamp: Light3D) -> bool:
	return level >= int(FROM.get(lamp.name, 0))


## How far a lamp shines, with or without its shadow. Whoever changes its range asks this.
static func reach(lamp: Light3D, wanted: float) -> float:
	return wanted if lamp.shadow_enabled else minf(wanted, float(REACHES.get(lamp.name, wanted)))


## Called when the level changes, and when a room comes in.
static func apply(room: Node) -> void:
	for node: Node in room.find_children("*", "Light3D", true, false):
		var lamp := node as Light3D
		if lamp is DirectionalLight3D:
			_simpler_sun(lamp as DirectionalLight3D)
		if not FROM.has(lamp.name):
			continue
		if not lamp.has_meta(WANTED):
			lamp.set_meta(WANTED, lamp.shadow_enabled)
		lamp.shadow_enabled = bool(lamp.get_meta(WANTED)) and allowed(lamp)


## The shadow of the sun is drawn in up to four pieces, fine near by and coarse far away. Two do on Low.
static func _simpler_sun(sun: DirectionalLight3D) -> void:
	if not sun.has_meta(SPLITS):
		sun.set_meta(SPLITS, sun.directional_shadow_mode)
	var wanted: int = int(sun.get_meta(SPLITS))
	if level == 0:
		wanted = mini(wanted, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	sun.directional_shadow_mode = wanted as DirectionalLight3D.ShadowMode
