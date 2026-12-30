class_name RoomMix
extends RefCounted
## How loud and how often everything is that the garage sounds like by itself. All of it is here
## and nowhere else. To try another mix, change USE to "quiet", "room" or "lively".
##
## The files in assets/sounds/ have the same loudness, the loops among themselves and the events
## among themselves (tools/audio/make_room_sounds.py), so these numbers can be compared.
## They are for a listener at the distance NEAR says, in metres. Closer is louder.

const USE := "room"
const OFF := -100.0  ## not there at all

## dB for each loop.
const LOOPS: Dictionary[String, Dictionary] = {
	"quiet": {"tube_hum": OFF, "server_hum": -24.0, "pc_hum": OFF, "outside_low": OFF},
	"room": {"tube_hum": -26.0, "server_hum": -16.0, "pc_hum": OFF, "outside_low": -32.0},
	"lively": {"tube_hum": -20.0, "server_hum": -11.0, "pc_hum": -19.0, "outside_low": -24.0},
}

## dB for each thing that happens.
const EVENTS: Dictionary[String, Dictionary] = {
	"quiet": {"radiator": -24.0, "car": -26.0, "wind": -29.0, "drip": -27.0, "bird": -28.0, "disk": -36.0},
	"room": {"radiator": -21.0, "car": -18.0, "wind": -24.0, "drip": -22.0, "bird": -21.0, "disk": -31.0},
	"lively": {"radiator": -19.0, "car": -15.0, "wind": -18.0, "drip": -18.0, "bird": -19.0, "disk": -26.0},
}

## The pauses between events are divided by this.
const OFTEN: Dictionary[String, float] = {"quiet": 0.6, "room": 1.0, "lively": 1.8}

## Where a sound is exactly as loud as its number says.
const NEAR: Dictionary[String, float] = {
	"tube_hum": 1.0, "server_hum": 1.0, "pc_hum": 1.0, "outside_low": 2.5,
	"radiator": 1.0, "car": 14.0, "wind": 4.0, "drip": 1.6, "bird": 10.0, "disk": 1.0,
}

## Where it is gone. 0 is never: the outside is outside wherever one stands.
const GONE: Dictionary[String, float] = {
	"tube_hum": 3.2, "server_hum": 7.0, "pc_hum": 5.0, "outside_low": 0.0,
	"radiator": 8.0, "car": 0.0, "wind": 0.0, "drip": 8.0, "bird": 0.0, "disk": 4.0,
}

const NIGHT_OUTSIDE := -5.0  ## the town at twenty past two
const NIGHT_SERVER := 6.0    ## and the fans, when nothing else is heard

## For a recording of another mix. The game itself never changes it.
static var use: String = USE


static func loop_db(sound: String) -> float:
	return float(LOOPS[use][sound])


static func event_db(source: String) -> float:
	return float(EVENTS[use][source])


## A voice in the room for this source, not started and not added to anything.
static func voice(source: String, stream: AudioStream, volume_db: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.unit_size = NEAR[source]
	player.max_distance = GONE[source]
	player.max_db = 0.0
	# The walls are in the files already.
	player.attenuation_filter_cutoff_hz = 20500.0
	return player


## The whole file round and round.
static func looped(sound: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = (load(SoundBank.FOLDER + sound + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	# The engine plays the sample at loop_end too. One more than the last is a nought, and a click.
	stream.loop_end = roundi(stream.get_length() * float(stream.mix_rate)) - 1
	return stream
