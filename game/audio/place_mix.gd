class_name PlaceMix
extends Node3D
## What the dentist's clinic and the firm's premises sound like: which sounds belong to which place,
## where in it they come from, how loud they are and how often they are heard. All of it is here.
## The garage has its own: room_ambience.gd and room_mix.gd.
##
## Add one to the place, call setup() when the place is in the tree, and tell it the day, the hour, when
## somebody speaks and when Eva has a patient. It decides nothing about the game.
##
##   var mix := PlaceMix.new()
##   clinic.add_child(mix)
##   mix.setup("clinic", clinic, sounds)
##   mix.set_day(day); mix.set_hour(17.5); mix.set_treating(true)
##   mix.say("eva", eva.mouth())     # one syllable
##
## The files have the same loudness (tools/audio/make_place_sounds.py), so the numbers can be compared
## with each other and with those in room_mix.gd.

signal happened(source: String, stream: AudioStream)  ## one sound began by itself

## What goes on: [marker, metres from it, dB, where it is that loud, where it is gone]. 0 is never gone.
const LOOPS: Dictionary[String, Dictionary] = {
	"clinic": {
		"aquarium_pump": ["Waiting/Aquarium", Vector3(0, 0.45, 0), -26.0, 1.0, 5.0],
		"outside_low": ["Room/WindowWaiting", Vector3(0, 0.6, 0), -33.0, 2.5, 0.0],
		"tube_hum": ["Lights/LampCupboard", Vector3.ZERO, -26.0, 1.0, 3.0],
		# The night in November: heads at work over the network, and the fan behind them. See set_disks().
		"disk_net": ["Reception/RecPc", Vector3(0, 0.2, 0), -17.0, 3.0, 0.0],
		"disk_net_far": ["Treatment/TreatPc", Vector3(0, 0.2, 0), -21.0, 2.5, 0.0],
		"night_fan": ["Reception/RecPc", Vector3(0, 0.2, 0), -28.0, 1.5, 0.0],
	},
	"office": {
		"outside_low": ["Room/Window", Vector3(0, 0.8, 0), -29.0, 2.5, 0.0],
		# The drying hood, when it is plugged in. There is no place in the room where it is not heard.
		"hood_run": ["Salon/DryingHood", Vector3(0, 1.55, 0), -11.0, 2.2, 0.0],
	},
	# The yard is 60 m across, so every sound here has its own end of it.
	"mill": {
		"outside_low": ["Places/AtYard", Vector3(0, 1.2, 0), -32.0, 8.0, 0.0],
		"tube_hum": ["Places/HoleOffice", Vector3(-2.6, 0.3, 1.3), -30.0, 1.0, 4.0],
	},
	# The computers only run in a lesson. In the evening it is the tubes, and the boiler under the floor.
	"school": {
		"school_pcs": ["Places/RoomMiddle", Vector3(0, 0.6, 0), -23.0, 3.0, 0.0],
		"tube_buzz": ["Lights/LampD", Vector3.ZERO, -29.0, 1.2, 6.0],
		"boiler": ["Places/Boiler", Vector3.ZERO, -25.0, 3.5, 0.0],
	},
	# The gate is 1.7 m in front of Start, and its left leaf moves. No music, no wind and no birds: a car far off, now and then.
	"churchyard": {"outside_low": ["Start", Vector3(0, 3.0, -7.0), -34.0, 8.0, 0.0]},
	# Rooms that somebody has given up. What still runs is the cooling of a server room with no servers in it.
	"auction": {
		"auction_fan": ["Places/Fan", Vector3.ZERO, -21.0, 1.8, 0.0],
		"outside_low": ["Places/Middle", Vector3(0, 0.5, -3.3), -31.0, 3.0, 0.0],
	},
	# The whole town, from above it, and nothing in the way.
	"roof": {"roof_air": ["Start", Vector3(-3.0, 2.0, 1.0), -19.0, 14.0, 0.0]},
	# People live here. It is quiet, and nowhere silent.
	"barometerboden": {},          # thirty clocks have a sound of their own: ClockWallMix
	"home": {
		"outside_low": ["Hall/Mat", Vector3(0, 1.4, 1.8), -36.0, 2.5, 0.0],
		"fridge_hum": ["Kitchen/Fridge", Vector3(0, 0.5, 0), -25.0, 1.0, 5.5],
	},
	"track": {},
}

## What happens: [marker, metres from it, dB, where it is that loud, where it is gone].
const EVENTS: Dictionary[String, Dictionary] = {
	"clinic": {
		"bubbles": ["Waiting/Aquarium", Vector3(0, 0.90, 0), -21.0, 1.0, 7.0],
		"drill": ["Room/TreatmentDoor", Vector3(-0.2, 1.1, -0.42), -21.0, 1.8, 0.0],
		"compressor": ["Treatment/Unit", Vector3(0, -1.6, 0), -15.0, 3.0, 0.0],
		"radiator": ["Room/RadiatorWaiting", Vector3(0, 0.35, 0), -20.0, 1.0, 7.0],
		"car": ["Outside/Hedge", Vector3(-19.0, 0.6, 0), -20.0, 16.0, 0.0],
		"bird": ["Outside/Hedge", Vector3(-7.0, 2.2, 0), -21.0, 6.0, 0.0],
		"drip": ["Room/WindowWaiting", Vector3(-0.35, 0.1, 0), -25.0, 1.4, 6.0],
		"disk_alone": ["Reception/RecPc", Vector3(0, 0.2, 0), -19.0, 3.0, 0.0],
	},
	"office": {
		"shift": ["", Vector3.ZERO, -19.0, 1.2, 7.0],
		"hood_tick": ["Salon/DryingHood", Vector3(-0.16, 1.50, 0), -24.0, 1.0, 5.0],
		"hood_bell": ["Salon/DryingHood", Vector3(-0.16, 1.50, 0), -9.0, 3.5, 0.0],
		"bell": ["Salon/Hooks", Vector3(0.9, 0.4, 0.5), -28.0, 3.0, 0.0],
		"car": ["Outside/Square", Vector3(0, 0.6, 11.5), -19.0, 9.0, 0.0],
		"walker": ["Outside/Square", Vector3(-1.6, 0.1, 4.7), -21.0, 3.0, 0.0],
		"radiator": ["Room/Radiator", Vector3(0, 0.35, 0), -23.0, 1.0, 7.0],
		"bird": ["Outside/Square", Vector3(-7.0, 6.0, 10.0), -21.0, 10.0, 0.0],
		"drip": ["Room/Window", Vector3(0, 0.1, 0.5), -23.0, 1.6, 7.0],
	},
	"mill": {
		"saw": ["Places/SawBehindWall", Vector3.ZERO, -11.0, 3.0, 45.0],
		"saw_near": ["Places/SawBehindCurtain", Vector3.ZERO, -5.0, 3.0, 22.0],
		"loader": ["Places/AtShed", Vector3(9.0, 0.8, -15.0), -17.0, 9.0, 0.0],
		"boards": ["Places/AtShed", Vector3(-4.0, 1.0, -12.0), -20.0, 8.0, 0.0],
		"trickle": ["Places/HoleOffice", Vector3(-0.05, -0.4, 0), -30.0, 0.8, 4.0],
		"strips": ["Places/SawBehindCurtain", Vector3(0, 0, 1.8), -21.0, 1.2, 9.0],
		"wind": ["Places/AtShed", Vector3(2.0, 3.0, -2.0), -22.0, 9.0, 0.0],
		"bird": ["Places/AtYard", Vector3(-4.0, 7.0, 13.0), -20.0, 10.0, 0.0],
		"printer": ["Office/Printer", Vector3(0, 0.08, 0), -15.0, 1.2, 12.0],
		# After rain, under the roofs.
		"drip": ["Outside/Eaves/HutDoor", Vector3(2.2, -2.8, 0), -19.0, 1.6, 9.0],
		"drip_shed": ["Outside/Eaves/Shed", Vector3(0, -3.7, 0), -20.0, 1.6, 9.0],
		"drip_saw": ["Outside/Eaves/SawHouse", Vector3(0, -4.1, 0), -21.0, 1.6, 9.0],
		"drip_barn": ["Outside/Eaves/ShedRoof", Vector3(0, -4.4, 0), -12.0, 1.6, 8.0],
		# From behind the wood, where it went.
		"thunder": ["Places/AtShed", Vector3(60.0, 20.0, -35.0), -9.0, 90.0, 0.0],
	},
	"school": {
		"fires": ["Places/Boiler", Vector3.ZERO, -19.0, 3.5, 0.0],
		"bell": ["Places/HoleBell", Vector3.ZERO, -13.0, 3.0, 0.0],
		"break": ["Room/Door", Vector3(0, 1.3, 0.6), -20.0, 2.5, 0.0],
		"lesson": ["Room/Door", Vector3(0, 1.2, 0.8), -22.0, 2.5, 0.0],
		"typing": ["Places/StandPupilA", Vector3(0, 0.75, 0), -20.0, 1.5, 0.0],
		"chair": ["Places/SeatPupil", Vector3.ZERO, -19.0, 2.0, 0.0],
	},
	"churchyard": {"car": ["Start", Vector3(0, 0.6, 40.0), -24.0, 36.0, 0.0]},
	# Those who talk low stand where the crowd stands, and the places move with them.
	"auction": {
		"murmur_a": ["Places/Crowd3", Vector3(0, 1.5, 0), -15.0, 1.7, 0.0],
		"murmur_b": ["Places/Crowd6", Vector3(0, 1.5, 0), -16.0, 1.7, 0.0],
		"murmur_c": ["Places/Crowd1", Vector3(0, 1.5, 0), -16.0, 1.7, 0.0],
		"cough": ["Places/Crowd8", Vector3(0, 1.5, 0), -14.0, 1.7, 0.0],
		"feet": ["Places/Middle", Vector3(0, -1.2, 0), -11.0, 1.7, 0.0],
		"car": ["Places/Middle", Vector3(0, -0.6, -15.0), -22.0, 10.0, 0.0],
	},
	# The rink is a few streets away to the left, the church behind the houses to the right, and the street three floors down.
	"roof": {
		"roof_gust": ["Places/StandChimney", Vector3(0.5, 1.9, 0), -18.0, 4.0, 0.0],
		"skates_far": ["Start", Vector3(-46.0, -14.0, 40.0), -25.0, 60.0, 0.0],
		"bell_far": ["Start", Vector3(-70.0, 8.0, -20.0), -23.0, 75.0, 0.0],
		"car": ["Start", Vector3(0, -10.5, -9.0), -25.0, 13.0, 0.0],
	},
	"barometerboden": {},
	"home": {
		"tv": ["DayRoom/Tv", Vector3(0, 0.9, 0), -21.0, 2.0, 11.0],
		"budgie": ["DayRoom/Cage/Bird", Vector3.ZERO, -17.0, 1.6, 14.0],
		"tick": ["Hall/Clock", Vector3.ZERO, -27.0, 1.0, 4.5],
		"radiator": ["DayRoom/RadiatorB", Vector3(0, 0.35, 0), -22.0, 1.0, 7.0],
		"car": ["Hall/Mat", Vector3(0, 0.6, 27.0), -25.0, 22.0, 0.0],
	},
	"track": {},
}

## Seconds between two of them, or between two rows: from, to.
const PAUSE: Dictionary[String, Dictionary] = {
	"clinic": {
		"bubbles": Vector2(0.0, 1.3), "drill": Vector2(38, 115), "compressor": Vector2(150, 330), "radiator": Vector2(70, 200),
		"car": Vector2(80, 260), "bird": Vector2(45, 140), "drip": Vector2(20, 80),
		"disk_alone": Vector2(0.3, 1.6),
	},
	"office": {
		"hood_tick": Vector2(0.98, 1.02), "hood_bell": Vector2(40, 85),
		"shift": Vector2(25, 95), "bell": Vector2(150, 480), "car": Vector2(35, 150), "walker": Vector2(60, 240),
		"radiator": Vector2(55, 170), "bird": Vector2(45, 140), "drip": Vector2(18, 70),
	},
	"mill": {
		"saw": Vector2(6, 22), "saw_near": Vector2(6, 22), "loader": Vector2(70, 190), "boards": Vector2(35, 120), "trickle": Vector2(20, 75),
		"strips": Vector2(14, 60), "wind": Vector2(50, 160), "bird": Vector2(30, 110), "printer": Vector2(150, 420),
		"drip": Vector2(0, 5), "drip_shed": Vector2(0, 6), "drip_saw": Vector2(1, 8), "drip_barn": Vector2(0, 3), "thunder": Vector2(1000, 2000),
	},
	"school": {
		"fires": Vector2(45, 150), "bell": Vector2(240, 600), "break": Vector2(600, 1500), "lesson": Vector2(18, 60), "typing": Vector2(4, 16), "chair": Vector2(40, 140),
	},
	"churchyard": {"car": Vector2(90, 240)},
	"auction": {"murmur_a": Vector2(0.3, 4.0), "murmur_b": Vector2(1.0, 7.0), "murmur_c": Vector2(3.0, 14.0), "cough": Vector2(25, 90), "feet": Vector2(2.5, 11.0), "car": Vector2(30, 110)},
	"roof": {"roof_gust": Vector2(9, 34), "skates_far": Vector2(3.0, 14.0), "bell_far": Vector2(170, 420), "car": Vector2(28, 90)},
	"barometerboden": {},
	"home": {"tv": Vector2(0.6, 5.0), "budgie": Vector2(3.0, 26.0), "tick": Vector2(0.99, 1.01), "radiator": Vector2(60, 190), "car": Vector2(70, 220)},
	"track": {},
}

## What goes past goes this far, half on each side of its place.
const PASSES: Dictionary[String, Dictionary] = {
	"clinic": {"car": Vector3(0, 0, 32.0)},
	"office": {"car": Vector3(26.0, 0, 0), "walker": Vector3(6.4, 0, 0)},
	"mill": {},
	"school": {},
	"churchyard": {"car": Vector3(36.0, 0, 0)},
	"auction": {"car": Vector3(34.0, 0, 0)},
	"roof": {"car": Vector3(44.0, 0, 0)},
	"barometerboden": {},
	"home": {"car": Vector3(40.0, 0, 0)},
	"track": {},
}

## What people do, and what they do it with: [marker, metres from it, dB]. The rest is given a place by whoever plays it.
const HANDS: Dictionary[String, Dictionary] = {
	"clinic": {
		"card_key": ["Reception/CardMachine", Vector3(0, 0.05, 0), -5.0],
		"card_print": ["Reception/CardMachine", Vector3(0, 0.07, 0), -13.0],
		"cupboard_open": ["Cupboard/Shelf", Vector3(0, -0.25, 0.95), -2.0], "cupboard_shut": ["Cupboard/Shelf", Vector3(0, -0.25, 0.95), -2.0],
		"clinic_door_open": ["Room/TreatmentDoor", Vector3(0, 1.0, -0.42), -5.0], "clinic_door_shut": ["Room/TreatmentDoor", Vector3(0, 1.0, -0.42), -3.0],
		"clinic_switch": ["Room/LightSwitch", Vector3(0, 0, 0.02), -3.0],
		"candle_light": ["Night/Candle", Vector3(0, 0.12, 0), -8.0], "candle_counter": ["Night/Candle", Vector3.ZERO, -7.0],
	},
	"office": {
		"glass_door_open": ["Room/Door", Vector3(0.45, 1.1, 0.05), -5.0], "glass_door_shut": ["Room/Door", Vector3(0.45, 1.1, 0.05), -4.0],
		"paper_tear": ["Room/Window", Vector3(0, 0.9, 0), -4.0],
		"lamp_hang": ["Firm/StartLamp", Vector3.ZERO, -4.0], "relay_old": ["Firm/StartLamp", Vector3.ZERO, -7.0],
	},
	"mill": {
		"sawmill_door_open": ["Room/EntranceDoor", Vector3(0.4, 1.0, 0), -5.0], "sawmill_door_shut": ["Room/EntranceDoor", Vector3(0.4, 1.0, 0), -4.0],
		"shed_door_open": ["Shed/Door", Vector3(1.4, 1.6, 0), 0.0], "shed_door_shut": ["Shed/Door", Vector3(1.4, 1.6, 0), 0.0],
		"old_switch": ["Shed/LampSwitch", Vector3.ZERO, -3.0],
		"strips": ["SawHouse/StripCurtain", Vector3(0, 1.2, 0), -9.0],
	},
	"school": {
		"school_door_open": ["Room/Door", Vector3(0, 1.0, 0), -5.0], "school_door_shut": ["Room/Door", Vector3(0, 1.0, 0), -4.0],
	},
	"churchyard": {"gate_iron": ["Start", Vector3(-0.5, 0.6, -2.1), -6.0]},
	"auction": {"steel_door_open": ["YardDoor", Vector3(0.4, 1.0, 0), -3.0], "steel_door_shut": ["YardDoor", Vector3(0.4, 1.0, 0), -1.0]},
	"roof": {},
	"barometerboden": {},
	"home": {},
	"track": {},
}

## Seats of vinyl, by the name of their place. Everybody else sits on cloth, which says nothing.
const VINYL: Array[String] = ["SeatMicke", "SeatWindow", "SeatMirrors", "SeatSink", "SeatEva"]
const VINYL_DB := -7.0

## Whose voice is whose: in the room, and at the other end of a call.
const VOICES: Dictionary[String, Array] = {
	"eva": ["voice_eva", "voice_eva_phone"], "birgitta": ["voice_birgitta", "voice_birgitta_phone"], "zeb": ["voice_zeb", "voice_zeb_phone"], "gittan": ["voice_gittan", "voice_gittan_phone"],
	"rolf": ["voice_sawyer", "voice_sawyer_phone"], "tomas": ["voice_tomas", "voice_tomas_phone"], "solveig": ["", "voice_solveig_phone"], "stellan": ["", "voice_stellan_phone"],
	"agneta": ["voice_agneta", "voice_agneta_phone"], "teacher": ["voice_birgitta", ""], "barbro": ["voice_birgitta", ""], "pupil": ["voice_pupil", ""],
	"moa": ["voice_pupil", ""], "linus": ["voice_pupil", ""], "sara": ["voice_pupil", ""], "josef": ["voice_pupil", ""], "erik": ["voice_pupil", ""], "ali": ["voice_pupil", ""],
	"malin": ["voice_malin", "voice_malin_phone"], "kent_ove": ["voice_kent_ove", "voice_kent_ove_phone"], "dragan": ["voice_dragan", "voice_dragan_phone"], "marita": ["voice_marita", "voice_marita_phone"],
	"jocke": ["voice_low", "voice_jocke_phone"], "micke": ["voice_high", "voice_phone"],
	"marja": ["voice_marja", "voice_marja_phone"],
	"manager": ["voice_manager", "voice_manager_phone"], "lagerlund": ["voice_lagerlund", "voice_lagerlund_phone"], "nurse": ["voice_night_nurse", ""], "electrician": ["voice_electrician", ""],
	"aunt": ["voice_aunt", ""],
	"nephew": ["voice_nephew", ""], "polisher": ["voice_polisher", ""], "driver": ["voice_driver", ""], "alarm_centre": ["", "voice_alarm_centre_phone"],
	"majvor": ["voice_majvor", ""], "auction_clerk": ["voice_auction_clerk", ""], "blue_jacket": ["voice_blue_jacket", ""], "ann_christine": ["voice_ann_christine", ""], "p_o": ["voice_p_o", ""],
	"bengan": ["voice_blue_jacket", ""], "lasse": ["voice_p_o", ""],
}
## The five in Gävle by what they are there, which is what the rest of the game calls them.
const AT_THE_AUCTION: Dictionary[String, String] = {"auctioneer": "majvor", "clerk": "auction_clerk", "jacket": "blue_jacket", "harbour": "ann_christine", "po": "p_o",
		"crowd_1": "blue_jacket", "crowd_2": "p_o", "crowd_3": "kent_ove", "crowd_4": "pupil", "crowd_5": "p_o", "crowd_6": "auction_clerk", "crowd_7": "marita", "crowd_8": "birgitta"}
## Those who have a voice in common have it higher or lower.
const PITCH: Dictionary[String, float] = {"teacher": 1.16, "barbro": 0.88, "moa": 0.86, "linus": 1.20, "sara": 1.08, "josef": 0.74, "erik": 0.66, "ali": 0.94,
		"crowd_1": 0.92, "crowd_2": 0.88, "crowd_3": 0.93, "crowd_4": 0.86, "crowd_5": 1.09, "crowd_6": 0.85, "crowd_7": 1.06, "crowd_8": 1.12, "bengan": 1.05, "lasse": 0.90}
const VOICE_DB := -5.0
const PHONE_DB := -9.0
const VACUUM_DB := -9.0      ## as PHONE_DB: in the files it is 10 dB under whoever speaks
const VACUUM_CUT := 0.04
const RELAYS_APART := Vector2(0.06, 0.12)  ## seconds between two relays when several lamps change at once
const AFTER_SYLLABLE := 0.6  ## a pause inside a sentence is not an end of it

const EVENING_ENDS := 20.5   ## from here there are fewer cars and people
const BIRD_ENDS := 21.5
const SHOP_ENDS := 19.0      ## Gittan locks: no bell after this
const SAW_FROM := 6.75       ## the sawmill: from quarter to seven until four
const SAW_ENDS := 16.0
const SAWS: PackedStringArray = ["saw", "saw_near"]
## One take of the saw lies over the end of the one before, or it would stop between two logs: JOIN and TAIL in
## tools/audio/make_sawmill_sounds.py.
const SAW_JOIN := -1.05
const YARD_ENDS := 18.5      ## nobody drives or stacks anything after this
const LATE_STREET := 3.0     ## that many times longer between them
const LATE_OUTSIDE := -4.0
const OPEN_AIR := 9.0        ## how much louder the evening is out in the sawmill's yard than behind its walls
const NEARER := 4.0          ## and what happens in it
const IN_THE_HUT: PackedStringArray = ["printer", "trickle", "strips"]
const IN_THE_HALL: PackedStringArray = ["murmur_a", "murmur_b", "murmur_c", "cough", "feet"]
const BEHIND_THE_WALL := -13.0 ## what goes on in the hall in Gävle, heard from its yard
const COUGH_IN_QUIET := 0.3    ## how often somebody has to cough just when the hammer is up
const DISKS: PackedStringArray = ["disk_net", "disk_net_far", "night_fan"]
const DISK_CUT := 0.035      ## a bare stop() clicks
const AFTER_PULL := 1.6      ## nothing new is heard for so long after the right plug
const NOT_AT_NIGHT: PackedStringArray = ["car", "radiator", "bird"]  ## would ring into that silence

var _place: String = ""
var _room: Node3D
var _bank: SoundBank
var _rng := RandomNumberGenerator.new()
var _loops: Dictionary[String, AudioStreamPlayer3D] = {}
var _wait: Dictionary[String, float] = {}  # seconds until each source is heard from again
var _row: Dictionary[String, Array] = {}   # what is left of the row it is in: [sound, seconds after it]
var _spot: Dictionary[String, Vector3] = {}
var _drilling: Array[AudioStreamPlayer3D] = []
var _sitting: Array[String] = []
var _amount: float = 0.0
var _road: String = "snow"
var _thaws: bool = false
var _hour: float = 18.0
var _treating: bool = false
var _worked: int = 0            # rows of drilling since the compressor last ran
var _cupboard_lit: bool = false
var _here: bool = true
var _hood: bool = false         # the drying hood runs
var _hush: float = 0.0
var _lesson: bool = false        # the school: a class is in the building, and the computers are on
var _wet: float = 0.0           # it has rained at the sawmill: how much still drips
var _open: float = 0.0          # how far out in the yard of the sawmill the player is, 0 to 1
var _prints: bool = false       # the orders get to the sawmill, and its printer writes them
var _disks: Dictionary[String, String] = {}   # what each computer's disk does in the night: see set_disks()
var _alone: Array[AudioStreamPlayer3D] = []   # that disk, while it works on its own files
var _crowd: int = 0             # how many there are in the hall in Gävle
var _quiet: bool = false        # the hammer is up, and nobody says anything
var _talking: Array[AudioStreamPlayer3D] = []
var _snow: bool = false         # it has snowed, whatever the calendar says
var _vacuum: AudioStreamPlayer  # behind Marja-Leena on the telephone


## `place` is "clinic" or "office", `room` its scene in the tree. Calling it again changes nothing.
func setup(place: String, room: Node3D, bank: SoundBank) -> void:
	place = "home" if place == "sippbacken" else place      # the same house, another day
	if _room != null:
		return
	if not EVENTS.has(place):
		push_error("PlaceMix knows no place called " + place)
		return
	_place = place
	_room = room
	_bank = bank
	_rng.randomize()
	if room.has_signal("door_moved") and not place in [ShopDay.SITE, RaceDay.SITE]:      # ClockWallMix and TrackMix have those doors
		room.connect("door_moved", _on_school_door if place == "school" else _on_yard_door if place == "auction" else _on_home_door if place == "home" else _on_door_moved)
	if room.has_signal("door_refused"):
		room.connect("door_refused", func(which: String) -> void:
			if _here:
				_bank.play_at("door_locked", _home_door(which), -4.0))
	if room.has_signal("strips_moved"):
		room.connect("strips_moved", func() -> void:
			if _here:
				play("strips"))
	if room.has_signal("cupboard_lamp_changed"):
		room.connect("cupboard_lamp_changed", _on_cupboard_lamp)
	if room.has_signal("paper_changed"):
		room.connect("paper_changed", _on_paper_changed)
	if room.has_signal("gate_moved"):
		room.connect("gate_moved", func(_is_open: bool) -> void:
			if _here:
				play("gate_iron"))
	if room.has_signal("candle_put"):
		room.connect("candle_put", func(spot: String) -> void:
			if _here:
				happen_at("candle_down", _room.global_transform * (_room.call("spot_at", spot) as Transform3D).origin, -8.0))
	for source: String in PAUSE[place]:
		# Not everything at once when the door has just been closed behind one.
		_wait[source] = _pause(source) * _rng.randf_range(0.15, 0.7)
	if _wait.has("drill"):
		_wait["drill"] = _rng.randf_range(4.0, 14.0)  # it says why the door is shut, so it says so soon
	_follow()


# ---------------------------------------------------------------------------
# What the game tells

## The day of the story, as for the light: it decides what lies on the street and who sings.
func set_day(day: int) -> void:
	_amount = SeasonLight.amount_for(day)
	_road = SeasonLight.road_for(day)
	_thaws = SeasonLight.is_thawing(day)


## The hour as a number, 17.5 is half past five.
func set_hour(hour: float) -> void:
	_hour = hour
	_follow()


## The drying hood is plugged in, or pulled out. `heard` when somebody does it now.
func set_hood(on: bool, heard: bool = true) -> void:
	if on == _hood or not LOOPS[_place].has("hood_run"):
		return
	_hood = on
	if on:
		_wait["hood_bell"] = _pause("hood_bell")
	if heard and _here:
		_bank.play_at("hood_start" if on else "hood_stop", _at(LOOPS[_place]["hood_run"] as Array), -4.0)
	_follow()
	if on and heard and _loops.has("hood_run"):
		# The motor comes up first. What goes on comes in under it.
		var player: AudioStreamPlayer3D = _loops["hood_run"]
		var level: float = player.volume_db
		player.volume_db = -60.0
		var rise: Tween = player.create_tween()
		rise.tween_interval(0.55)
		rise.tween_method(func(part: float) -> void: player.volume_db = level + linear_to_db(maxf(part, 0.001)), 0.0, 1.0, 1.1)


## The bell in the hood's timer, now: somebody goes home and has forgotten it.
func ring_hood() -> void:
	if _hood:
		let_happen("hood_bell")


## The orders come in over the internet, so the needle printer wakes now and then.
func set_printing(on: bool) -> void:
	_prints = on


## The school has a lesson, or it is evening there.
func set_lesson(on: bool) -> void:
	_lesson = on
	_follow()


## Something somebody has with them, heard where they are: Agneta's keys.
func happen_at(sound: String, where: Vector3, volume_db: float = -9.0) -> void:
	_bank.play_at(sound, where, volume_db)


## It has rained there. 1 just after it, 0 when it is dry.
func set_wet(wet: float) -> void:
	_wet = wet


## At the sawmill one walks out and in. 0 is behind a shut door, 1 in the open. What goes on out there is round the
## player and not at one place in a yard of 60 metres.
func set_open(open: float, ears: Vector3) -> void:
	if not _place in ["mill", "auction"]:
		return
	if not is_equal_approx(open, _open):
		_open = open
		_follow()
	if _loops.has("outside_low"):
		var above: Vector3 = ears + Vector3(0, 3.0, 0)
		# Indoors in Gävle it stays at the windows, and comes over the player on the way out.
		_loops["outside_low"].global_position = _at(LOOPS[_place]["outside_low"]).lerp(above, open) if _place == "auction" else above


## So many are in the hall in Gävle. They talk low about what things cost.
func set_crowd(people: int) -> void:
	_crowd = people


## The hammer is lifted, and what was being said is not said to the end. Or it has fallen.
func set_quiet(on: bool) -> void:
	if on == _quiet or _place != "auction":
		return
	_quiet = on
	if not on:
		for source: String in ["murmur_a", "murmur_b", "murmur_c"]:
			_wait[source] = _rng.randf_range(0.5, 3.0)
		return
	for player: AudioStreamPlayer3D in _talking.duplicate():
		_talking.erase(player)
		var fade: Tween = player.create_tween()
		fade.tween_property(player, "volume_db", -70.0, _rng.randf_range(0.25, 0.7))
		fade.tween_callback(player.queue_free)
	if _here and _rng.randf() < COUGH_IN_QUIET:
		await get_tree().create_timer(_rng.randf_range(0.5, 1.3)).timeout
		if _quiet and _here:
			_sound("cough", "auction_cough")


func is_quiet() -> bool:
	return _quiet


## Thunder, a long way off. It is never heard by itself: whoever counts the seconds after the light calls for it.
func roll() -> void:
	if _here:
		_sound("thunder", "thunder_far")


## The night in November: {"k_rec": "net" | "own" | "", "k_treat": the same}. "net" works over the network, "own" on its
## own files, "" is switched off. An empty dictionary is an ordinary evening, and none of this is heard.
func set_disks(disks: Dictionary) -> void:
	if _place != "clinic":
		return
	var before: Dictionary[String, String] = _disks.duplicate()
	_disks.clear()
	for device: String in disks:
		_disks[device] = str(disks[device])
	_follow()
	if _disks.get("k_rec", "") != "own":
		_stop_alone()
	for device: String in _disks:
		var was: String = before.get(device, "")
		if was == "net" and _disks[device] == "own":
			hush(AFTER_PULL)
			_wait["disk_alone"] = AFTER_PULL
		elif was != "" and _disks[device] == "" and _here:
			var entry: Array = LOOPS[_place]["disk_net" if device == "k_rec" else "disk_net_far"]
			_bank.play_at("disk_stop", _at(entry), -9.0 if device == "k_rec" else -16.0)


## Snow has fallen, whatever the calendar says: the clinic's morning after.
func set_snow(on: bool) -> void:
	_snow = on


## Eva has a patient. The drill is heard now and then for as long as the door is shut.
func set_treating(on: bool) -> void:
	_treating = on
	if not on:
		_stop_drill()


## Somebody speaks for this long. Nothing new begins in the meantime, and the drill stops at once.
func hush(seconds: float) -> void:
	_hush = maxf(_hush, seconds)
	_stop_drill()


## One syllable of a line. `where` is the speaker's mouth; on the phone it is at the ear.
func say(who: String, where: Vector3 = Vector3.ZERO, on_phone: bool = false) -> void:
	hush(AFTER_SYLLABLE)
	var sound: String = voice_of(who, on_phone)
	if sound == "":
		return
	if on_phone:
		_bank.play(sound, PHONE_DB)
	else:
		_bank.play_at(sound, where, VOICE_DB, PITCH.get(who, 1.0))


## The sound of somebody's voice in the sound bank, or "" for somebody who never rings.
static func voice_of(who: String, on_phone: bool = false) -> String:
	who = AT_THE_AUCTION.get(who, who)
	if not VOICES.has(who) or str(VOICES[who][int(on_phone)]) == "":
		push_error("PlaceMix has no voice for %s%s" % [who, " on the phone" if on_phone else ""])
		return ""
	return str(VOICES[who][int(on_phone)])


## Something somebody does: "card_key", "card_print", "glass_door_open" ... See HANDS. The doors of the
## clinic and the paper in the window are heard by themselves.
func play(sound: String) -> void:
	if not HANDS[_place].has(sound):
		push_error("PlaceMix has no %s in the %s" % [sound, _place])
		return
	var entry: Array = HANDS[_place][sound]
	_bank.play_at(sound, _at(entry), float(entry[2]))


## So many of the start lamp's relays change now: one after another, never at once.
func click_relays(count: int) -> void:
	for i: int in count:
		if i > 0:
			await get_tree().create_timer(_rng.randf_range(RELAYS_APART.x, RELAYS_APART.y)).timeout
		if not _here:
			return
		play("relay_old")


## The vacuum cleaner in the clinic's cupboard, heard in the telephone. It goes on until stop_vacuum() or end_vacuum().
func start_vacuum() -> void:
	if _vacuum != null:
		return
	_vacuum = _in_the_phone(RoomMix.looped("vacuum_phone"), VACUUM_DB)
	_vacuum.play(_rng.randf() * _vacuum.stream.get_length())


## She switches it off, and it runs down. Gives how many seconds that takes, or 0 when it was not on.
func stop_vacuum() -> float:
	if _vacuum == null:
		return 0.0
	end_vacuum()
	var down: AudioStreamPlayer = _in_the_phone(_bank.take("vacuum_down_phone"), VACUUM_DB)
	down.finished.connect(down.queue_free)
	down.play()
	return down.stream.get_length()


## The call is over: nothing more is heard from there.
func end_vacuum() -> void:
	if _vacuum == null:
		return
	var player: AudioStreamPlayer = _vacuum
	_vacuum = null
	var fade: Tween = player.create_tween()
	fade.tween_property(player, "volume_db", -70.0, VACUUM_CUT)
	fade.tween_callback(player.queue_free)


## The router's plug goes back in the wall, heard in the telephone.
func plug_back() -> void:
	_bank.play("plug_in_phone", PHONE_DB)


## At the ear. The run-down leads on from the loop, so neither is played higher or lower.
func _in_the_phone(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	return player


## Somebody sits down on one of the room's seats ("SeatMicke"), or gets up. On vinyl it is heard, and now
## and then while they sit there.
func set_sitting(seat: String, on: bool, heard: bool = true) -> void:
	if not VINYL.has(seat) or not _room.has_node("Places/" + seat) or _sitting.has(seat) == on:
		return
	if on:
		_sitting.append(seat)
	else:
		_sitting.erase(seat)
	if heard:
		_bank.play_at("vinyl_sit" if on else "vinyl_stand", _seat(seat), VINYL_DB)


## The player is in the place, or not. When not, nothing is heard and nothing happens.
func set_here(on: bool) -> void:
	_here = on
	if not on:
		_row.clear()
		for player: Node in get_children():
			player.queue_free()
		_loops.clear()
		_drilling.clear()
		_alone.clear()
		_vacuum = null
	_follow()


## Let a source be heard now, whatever its pause says.
func let_happen(source: String) -> void:
	_wait[source] = 0.0
	_hush = 0.0


## What lies on the street, as the picture outside shows it: "snow", "wet" or "dry".
func road() -> String:
	return "snow" if _snow or _place == "churchyard" else _road


func is_drilling() -> bool:
	return not _drilling.is_empty()


func is_looping(sound: String) -> bool:
	return _loops.has(sound)


func loop_count() -> int:
	return _loops.size()


# ---------------------------------------------------------------------------
# What goes on

func _process(delta: float) -> void:
	advance(delta)


## Time passes. The tests let it pass faster.
func advance(seconds: float) -> void:
	if _room == null or not _here:
		return
	_hush = maxf(_hush - seconds, 0.0)
	for source: String in _wait:
		_wait[source] -= seconds
		# The water does not stop for anybody.
		if _wait[source] <= 0.0 and (_hush <= 0.0 or source in ["bubbles", "hood_tick", "tick"] or (source in SAWS and _row.has(source))):
			_next(source)


func _follow() -> void:
	if _room == null:
		return
	for sound: String in LOOPS[_place]:
		var entry: Array = LOOPS[_place][sound]
		var on: bool = _here and (sound != "tube_hum" or _cupboard_lit or _place == "mill") and (sound != "school_pcs" or _lesson) \
				and (sound != "hood_run" or _hood) and (not DISKS.has(sound) or _disk_on(sound))
		var level: float = float(entry[2]) + (LATE_OUTSIDE if sound == "outside_low" and _hour >= EVENING_ENDS else 0.0)
		if sound == "outside_low":
			level += OPEN_AIR * _open
		if on and not _loops.has(sound):
			var player: AudioStreamPlayer3D = _voice(RoomMix.looped(sound), level, entry)
			add_child(player)
			player.global_position = _at(entry)
			# Not from the same place in it every time one comes in.
			player.play(_rng.randf() * player.stream.get_length())
			_loops[sound] = player
			if sound == "outside_low":
				_wander(player)
		elif on:
			_loops[sound].volume_db = level
		elif _loops.has(sound) and DISKS.has(sound):
			_cut(sound)
		elif _loops.has(sound):
			_loops[sound].stop()
			_loops[sound].queue_free()
			_loops.erase(sound)


func _disk_on(sound: String) -> bool:
	match sound:
		"disk_net":
			return _disks.get("k_rec", "") == "net"
		"disk_net_far":
			return _disks.get("k_treat", "") == "net"
	return _disks.get("k_rec", "") != ""


func _cut(sound: String) -> void:
	var player: AudioStreamPlayer3D = _loops[sound]
	_loops.erase(sound)
	_fade_out(player)


func _stop_alone() -> void:
	_row.erase("disk_alone")
	for player: AudioStreamPlayer3D in _alone.duplicate():
		_alone.erase(player)
		_fade_out(player)


func _fade_out(player: AudioStreamPlayer3D) -> void:
	var fade: Tween = player.create_tween()
	fade.tween_property(player, "volume_db", -70.0, DISK_CUT)
	fade.tween_callback(player.queue_free)


## The town goes round in 61 s. In the garage the server covers that; here nothing does. So it never goes
## round at the same pace twice.
func _wander(player: AudioStreamPlayer3D) -> void:
	var pace: Tween = player.create_tween()
	pace.tween_property(player, "pitch_scale", _rng.randf_range(0.92, 1.08), _rng.randf_range(8.0, 20.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pace.tween_callback(_wander.bind(player))


func _on_cupboard_lamp(on: bool) -> void:
	_cupboard_lit = on
	_follow()


# ---------------------------------------------------------------------------
# What happens

func _next(source: String) -> void:
	if not _can(source) and source in SAWS and _row.has(source):
		# It is four o'clock: what turns is switched off, and runs out.
		_row[source] = [(_row[source] as Array).back()]
	elif not _can(source):
		_row.erase(source)
		_wait[source] = _pause(source)
		return
	if not _row.has(source):
		_row[source] = _new_row(source)
	var row: Array = _row[source]
	var now: Array = row.pop_front()
	var length: float = _sound(source, str(now[0]))
	_wait[source] = float(now[1])
	if source in ["drill", "bubbles", "saw", "saw_near", "disk_alone"]:
		_wait[source] += length
	if row.is_empty():
		_row.erase(source)
		_wait[source] += _pause(source)
		if source == "drill":
			_worked += 1
		elif source == "compressor":
			_worked = 0


func _can(source: String) -> bool:
	if NOT_AT_NIGHT.has(source) and _disks.values().has("net"):
		return false
	match source:
		"disk_alone":
			return _disks.get("k_rec", "") == "own"
		"drill":
			return _treating and not bool(_room.call("is_door_open", "treatment"))
		"compressor":
			return _treating and _worked > 0
		"thunder":
			return false
		"drip_shed", "drip_saw", "drip_barn":
			return _wet > 0.0
		"drip":
			if _place == "mill":
				return _wet > 0.0
			return _thaws and not _snow
		"bird":
			return _amount > RoomAmbience.BIRD_FROM and _hour < BIRD_ENDS and not _snow
		"saw", "saw_near":
			return _hour >= SAW_FROM and _hour < SAW_ENDS
		"loader", "boards":
			return _hour < YARD_ENDS
		"skates_far":
			return _snow and _hour < EVENING_ENDS
		"printer":
			return _prints
		"bell":
			return _lesson if _place == "school" else _hour < SHOP_ENDS
		"hood_tick", "hood_bell":
			return _hood
		"shift":
			return not _sitting.is_empty()
		"lesson", "break", "typing", "chair":
			return _lesson
		"murmur_a", "murmur_b", "feet", "cough":
			return _crowd > 0 and not _quiet
		"murmur_c":
			return _crowd > 4 and not _quiet
	return true


func _pause(source: String) -> float:
	var span: Vector2 = PAUSE[_place][source]
	var seconds: float = _rng.randf_range(span.x, span.y)
	if source in ["car", "walker"] and _hour >= EVENING_ENDS:
		seconds *= LATE_STREET
	elif source == "radiator":
		seconds *= lerpf(1.0, 4.0, clampf(_amount / RoomAmbience.HEATING_TO, 0.0, 1.0))
	return seconds


## What a source does before it is quiet again: sounds, each with the seconds after it.
func _new_row(source: String) -> Array:
	var row: Array = []
	match source:
		"bubbles":
			row.append(["aquarium_bubbles", _rng.randf_range(-0.5, 0.2)])  # often into the end of the last one
		"drill":
			# A tooth: the hose hangs in the mouth between the turns with the drill.
			for i: int in _rng.randi_range(1, 3):
				row.append(["tooth_drill", _rng.randf_range(0.5, 2.6)])
				if _rng.randf() < 0.6:
					row.append(["suction", _rng.randf_range(0.6, 3.0)])
		"compressor":
			row.append(["compressor", 0.0])
		"disk_alone":
			row.append(["disk_alone", 0.0])
		"radiator":
			row.append(["radiator_click", _rng.randf_range(3.0, 9.0)])
			var gap: float = _rng.randf_range(1.2, 3.0)
			for i: int in _rng.randi_range(4, 11):
				row.append(["radiator_tick", gap * _rng.randf_range(0.35, 1.9)])
				gap *= _rng.randf_range(1.05, 1.45)
		"car":
			# The clinic lies behind a hedge, as far from its street as the garage. The square is just outside.
			row.append([("pane_car_" if _place == "office" else "car_") + road(), 0.0])
		"walker":
			row.append(["pane_steps_snow" if road() == "snow" else "pane_steps_dry", 0.0])
		"saw", "saw_near":
			# It is started, cuts a log in as many boards as there are in it, and goes free between them.
			var near: String = "_near" if source == "saw_near" else ""
			row.append(["saw_start" + near, SAW_JOIN])
			for i: int in _rng.randi_range(3, 8):
				row.append(["saw_work" + near, SAW_JOIN])
				row.append(["saw_free" + near, SAW_JOIN])
			row.append(["saw_stop" + near, 0.0])
		"loader":
			row.append(["yard_loader", 0.0])
		"boards":
			for i: int in _rng.randi_range(1, 4):
				row.append(["yard_boards", _rng.randf_range(1.5, 7.0)])
		"trickle":
			for i: int in _rng.randi_range(1, 3):
				row.append(["sawdust_trickle", _rng.randf_range(0.6, 4.0)])
		"strips":
			row.append(["strips", 0.0])
		"wind":
			row.append(["wind_gust", 0.0])
		"printer":
			row.append(["needle_printer", 0.0])
		"bell":
			if _place == "school":
				row.append(["school_bell", 0.0])
				# And then they come out.
				_wait["break"] = 3.0
				return row
			# In, and out again with the yarn, or only one of them.
			row.append(["shop_bell", _rng.randf_range(35.0, 110.0)])
			if _rng.randf() < 0.6:
				row.append(["shop_bell", 0.0])
		"fires":
			row.append(["boiler_fires", 0.0])
		"break":
			for i: int in _rng.randi_range(3, 5):
				row.append(["corridor_break", _rng.randf_range(1.5, 4.0)])
		"lesson":
			row.append(["corridor_lesson", 0.0])
		"typing":
			# With two fingers.
			for i: int in _rng.randi_range(4, 16):
				row.append(["key", _rng.randf_range(0.14, 0.7)])
		"chair":
			row.append(["chair_scrape", 0.0])
		"hood_tick", "hood_bell":
			row.append([source, 0.0])
		"murmur_a", "murmur_b", "murmur_c":
			for i: int in _rng.randi_range(1, 3):
				row.append(["auction_murmur", _rng.randf_range(2.2, 4.2)])
		"tv":
			for i: int in _rng.randi_range(2, 5):
				row.append(["tv_talk", _rng.randf_range(4.6, 7.4)])
		"budgie":
			for i: int in _rng.randi_range(1, 4):
				row.append(["budgie", _rng.randf_range(1.6, 4.0)])
		"tick":
			row.append(["clock_second", 0.0])
		"cough":
			row.append(["auction_cough", 0.0])
		"feet":
			# Somebody shifts from one foot to the other, or goes two steps to see better.
			_spot["feet"] = Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.0, 2.0))
			for i: int in _rng.randi_range(1, 3):
				row.append(["carpet_step", _rng.randf_range(0.45, 0.9)])
		"skates_far":
			# Somebody takes a few strokes and glides. It is never the same one twice, or from the same end of the ice.
			_spot["skates_far"] = Vector3(_rng.randf_range(-22.0, 22.0), 0, _rng.randf_range(-9.0, 9.0))
			var stroke: float = _rng.randf_range(0.75, 1.25)
			for i: int in _rng.randi_range(2, 6):
				row.append(["skates_far", stroke * _rng.randf_range(0.85, 1.2)])
		"roof_gust", "bell_far":
			row.append([source, 0.0])
		"shift":
			row.append(["vinyl_shift", 0.0])
		"drip", "drip_shed", "drip_saw":
			_spot[source] = Vector3(_rng.randf_range(-0.7, 0.7), 0, 0) if _place != "clinic" else Vector3(0, 0, _rng.randf_range(-0.6, 0.6))
			var beat: float = _rng.randf_range(0.9, 2.4)
			for i: int in _rng.randi_range(6, 22):
				row.append(["drip", beat * _rng.randf_range(0.82, 1.22)])
				beat *= _rng.randf_range(0.99, 1.07)
		"drip_barn":
			for i: int in _rng.randi_range(4, 14):
				row.append(["drip_sack", _rng.randf_range(0.9, 1.7)])
		"bird":
			_spot["bird"] = Vector3(0, 0, _rng.randf_range(-5.0, 5.0)) if _place == "clinic" else Vector3(_rng.randf_range(-4.0, 4.0), 0, 0)
			for i: int in _rng.randi_range(3, 9):
				row.append(["blackbird", _rng.randf_range(4.0, 8.5)])
	return row


func _where(source: String) -> Vector3:
	if source == "shift":
		return _seat(_sitting[_rng.randi_range(0, _sitting.size() - 1)])
	return _at(EVENTS[_place][source]) + (_spot.get(source, Vector3.ZERO) as Vector3)


func _at(entry: Array) -> Vector3:
	return (_room.get_node(str(entry[0])) as Node3D).to_global(entry[1] as Vector3)


func _seat(seat: String) -> Vector3:
	return (_room.get_node("Places/" + seat) as Node3D).global_position


func _voice(stream: AudioStream, volume_db: float, entry: Array) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.unit_size = float(entry[3])
	player.max_distance = float(entry[4])
	player.max_db = 0.0
	# The door, the wall and the pane are in the files already.
	player.attenuation_filter_cutoff_hz = 20500.0
	return player


## Starts one sound and gives how long it is.
func _sound(source: String, sound: String) -> float:
	var stream: AudioStream = _bank.take(sound)
	if stream == null:
		return 0.0
	var entry: Array = EVENTS[_place][source]
	# It is one and the same blade from log to log, and one disk, so it keeps its pitch and its strength.
	var same: bool = source in SAWS or source == "disk_alone"
	var player: AudioStreamPlayer3D = _voice(stream, float(entry[2]) + (-1.5 if same else _rng.randf_range(-3.0, 0.0)) + (0.0 if IN_THE_HUT.has(source) else NEARER * _open), entry)
	if IN_THE_HALL.has(source):
		player.volume_db += (BEHIND_THE_WALL - NEARER) * _open
		_talking.append(player)
		player.tree_exiting.connect(func() -> void: _talking.erase(player))
	player.pitch_scale = 1.0 if same else _rng.randf_range(0.95, 1.05)
	add_child(player)
	player.global_position = _where(source)
	player.finished.connect(player.queue_free)
	if source == "drill":
		_drilling.append(player)
		player.tree_exiting.connect(func() -> void: _drilling.erase(player))
	if source == "disk_alone":
		_alone.append(player)
		player.tree_exiting.connect(func() -> void: _alone.erase(player))
	player.play()
	if PASSES[_place].has(source):
		# One way or the other. The tween belongs to the sound and ends with it.
		var half: Vector3 = (PASSES[_place][source] as Vector3) * (0.5 if _rng.randf() < 0.5 else -0.5)
		var middle: Vector3 = player.global_position
		player.global_position = middle - half
		player.create_tween().tween_property(player, "global_position", middle + half, stream.get_length())
	happened.emit(source, stream)
	return stream.get_length()


## She lifts it: what is left of the row is not finished afterwards.
func _stop_drill() -> void:
	if _row.has("drill"):
		_row.erase("drill")
		_wait["drill"] = _pause("drill")
		_worked += 1
	for player: AudioStreamPlayer3D in _drilling.duplicate():
		_drilling.erase(player)
		var fade: Tween = player.create_tween()
		fade.tween_property(player, "volume_db", -70.0, 0.06)
		fade.tween_callback(player.queue_free)


# ---------------------------------------------------------------------------
# What the room says has moved

func _on_door_moved(which: String, open: bool) -> void:
	if not _here:
		return
	if which == "entrance":
		play("sawmill_door_" + ("open" if open else "shut"))
		return
	if which == "shed":
		play("shed_door_" + ("open" if open else "shut"))
		return
	if which == "treatment" and open:
		_stop_drill()
	play(("cupboard_" if which == "cupboard" else "clinic_door_") + ("open" if open else "shut"))


func _on_school_door(open: bool) -> void:
	if _here:
		play("school_door_" + ("open" if open else "shut"))


func _on_yard_door(open: bool) -> void:
	if _here:
		play("steel_door_" + ("open" if open else "shut"))


## Every door in the home is heard where it hangs. The one to the street is of glass.
func _on_home_door(which: String, open: bool) -> void:
	if _here:
		_bank.play_at(("glass_door_" if which == "entrance" else "clinic_door_") + ("open" if open else "shut"), _home_door(which), -5.0)


func _home_door(which: String) -> Vector3:
	return (_room.get_node("Doors").get_node(which) as Node3D).global_position + Vector3(0, 1.0, 0)


func _on_paper_changed(on: bool) -> void:
	if _here and not on:
		play("paper_tear")
