class_name Places
extends Node3D
## Which place is shown. The garage stays the root of everything, because the light, the sounds and
## much else find it by path. Another place is a scene that stands under this node, at the same
## origin, while the player is there. The garage is then hidden, solid no more, and stands still.
## Only one other place is in the tree at a time.
##
## A place's scene may have, all of it optional:
##   Start            a Marker3D. The player comes in here and looks along its -Z.
##   meta "environment"      its own Environment. It goes on the player's camera and wins over the garage's.
##   meta "cable_surfaces"   what its cables lie on, as in the garage.
##   meta "cable_case"       on a device's model: the box its cables go round.
##
## Whoever adds a place registers its scene and its PlacePlay in setup().

signal shown(place: String)  ## the place has changed. The picture may still be black.

const GARAGE := "garage"
## Longer on the black card than this, and the words on it have been read.
const CARD_SECONDS := 0.9
## After a drive they have been read long before, and the light comes with the car door.
const DRIVE_CARD_SECONDS := 0.1
## The key is turned while the place is still in sight, and the engine catches as it goes dark.
const DRIVE_FADE_SECONDS := 1.15
## How far the player sees in each place, in metres. What lies further off is not drawn, so it has to be past the last
## tree and roof, or they are cut to pieces when somebody turns. tests/reach.gd draws every place both ways.
const REACH: Dictionary[String, float] = {
	GARAGE: 130.0,
	OutWork.CLINIC: 80.0,
	OutWork.OFFICE: 120.0,
	MillWork.MILL: 180.0,
	SchoolDay.SITE: 200.0,
	ChurchyardPlay.PLACE: 90.0,
	Auction.SITE: 130.0,
	Roofs.SITE: RoofRoom.REACH,
	SpringJob.SITE: 160.0,
	RaceDay.SITE: 260.0,
	ShopDay.SITE: 90.0,
	"sippbacken": 160.0,
}

var scenes: Dictionary[String, String] = {}  ## the other places: name -> scene file
var plays: Dictionary[String, PlacePlay] = {} ## what can be done there
var outing: Outing                           ## the phone, the door, the map and the drive
var talks: Conversation
var errands: CareErrands                     ## the router's log and what else the clinic's autumn leaves in the garage
var auction: AuctionErrand                   ## the catalogue from Gävle
var spring: SpringCalls                      ## the telephone in January
var price: SpringPad                         ## the price for the three homes, in the garage and in the office
var race: RaceErrand                         ## the yellow lamp, the start lamp and the drums before race day
var shop: ShopPhone                          ## who is called on the day at Barometerboden, and what they say
var shop_evening: ShopEvening                ## the pad when that day is over
var evening: HomeEvening                     ## what it took at Sippbacken, on the pad, when the player is home again
var at: String = GARAGE
var took: Dictionary = {}                    ## the last change: seconds to "load", and to "swap"

var _game: GarageGame
var _place: Node3D
var _changing: bool = false
var _hidden: Dictionary[int, Array] = {}  ## the garage's own things by their instance id: [seen, process mode] before
var _hushed: Array[Node] = []                ## sounds stopped in the middle
var _stood: Transform3D                      ## where the player left the garage
var _sight: Environment                      ## what the camera had in the garage


func setup(game: GarageGame) -> void:
	_game = game
	talks = Conversation.new(game)
	outing = Outing.new(game)
	errands = CareErrands.new(game)
	auction = AuctionErrand.new(game)
	spring = SpringCalls.new(game)
	price = SpringPad.new(game)
	race = RaceErrand.new(game)
	shop = ShopPhone.new(game)
	shop_evening = ShopEvening.new(game)
	evening = HomeEvening.new(game)
	add_place(OutWork.CLINIC, "res://game/places/clinic.tscn", ClinicPlay.new(game))
	add_place(OutWork.OFFICE, "res://game/places/office.tscn", OfficePlay.new(game))
	add_place(MillWork.MILL, "res://game/places/sawmill.tscn", MillPlay.new(game))
	add_place(SchoolDay.SITE, "res://game/places/school.tscn", SchoolPlay.new(game))
	add_place(ChurchyardPlay.PLACE, "res://game/places/churchyard.tscn", ChurchyardPlay.new(game))
	add_place(Auction.SITE, AuctionPlay.scene, AuctionPlay.new(game))
	add_place(Roofs.SITE, RoofPlay.SCENE, RoofPlay.new(game))
	add_place(SpringJob.SITE, HomePlay.SCENE, HomePlay.new(game))
	add_place(RaceDay.SITE, RacePlay.scene, RacePlay.new(game))
	add_place(ShopDay.SITE, BaroPlay.SCENE, BaroPlay.new(game))
	add_place(HomeDay.place(), HomePlay.SCENE, HomeDayPlay.new(game))


func add_place(place: String, scene: String, its_play: PlacePlay) -> void:
	scenes[place] = scene
	plays[place] = its_play
	its_play.place = place


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_let_go()


## The game is over, for this time. The jobs of a place know each other in circles, and nobody ever lets go of a circle: what they keep, such as the
## pictures of the papers on a wall, would be there for as long as the program runs.
func _let_go() -> void:
	var parts: Array[GamePart] = []
	parts.append_array(plays.values())
	var i: int = 0
	while i < parts.size():
		for property: Dictionary in parts[i].get_property_list():
			if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(property["type"]) == TYPE_OBJECT:
				var other: Variant = parts[i].get(str(property["name"]))
				if is_instance_valid(other) and other is GamePart:
					parts[i].set(str(property["name"]), null)
					if not parts.has(other):
						parts.append(other)
		i += 1


## The picture tests ask this too, so that they never show more than the player gets to see.
static func reach(place: String) -> float:
	return float(REACH.get(place, REACH[GARAGE]))


## When the garage has made its own pages.
func build() -> void:
	_game._player.camera().far = reach(GARAGE)
	talks.build()
	_game._router5_sheet.connect("save_requested", func() -> void:
		_game._router5_sheet.call("show_result", _game._host.submit(SaveSettingsCommand.new(_game._router_at))))
	outing.build()
	errands.build()
	auction.build()
	spring.build()
	price.build()
	shop.build()
	for its_play: PlacePlay in plays.values():
		its_play.build()
	_game._errands.build()
	_game._zeb.build()


## A page of a place's. It opens and closes like the garage's own.
func add_sheet(sheet: Sheet, keeps_column: bool = false) -> void:
	if keeps_column:
		sheet.set_meta("keeps_column", true)
	_game._sheets.append(sheet)
	_game._ui.add_child(sheet)
	_game._ui.move_child(sheet, _game._trace_sheet.get_index())
	sheet.opened.connect(_game._desk._on_sheet_opened.bind(sheet))
	sheet.closed.connect(_game._desk._on_sheet_closed.bind(sheet))


## What can be done where the player is, or null in the garage.
## What the card says away from the garage while a cable is in the hand. `held` is where its other end is, and `was_in` the port it has just
## been pulled out of, or "" for a new one.
func held_line(held: String, was_in: String = "") -> String:
	if play() != null and not play().holding().is_empty():
		return "%s. %s" % play().holding()
	if play() != null and play().held_words() != "":
		return play().held_words()
	return cable_words(outing.words, play().port_label(held), play().port_label(was_in) if was_in != "" else "")


## A pulled cable says where it was, so that nobody takes a new one for it, or thinks that it goes back by itself.
static func cable_words(words: Dictionary, from: String, was: String) -> String:
	return str(words["held" if was == "" else "held_pulled"]).format({"from": from, "was": was})


## What stands at the foot of the view while a paper is held up before the eyes, wherever that is: as Hud.set_prompt() takes it, or [].
func paper_prompt() -> Array:
	var ours: Array = price.paper_prompt() + evening.paper_prompt() + shop_evening.paper_prompt()
	return ours if not ours.is_empty() else play().paper_prompt() if play() != null else []


## The left button, before what is under the dot. True when what is in the hands took it.
func click() -> bool:
	return price.click() or evening.click() or shop_evening.click() or play() != null and play().click()


## The right button, and Escape. True when something was put back.
func put_back() -> bool:
	return price.put_back() or evening.put_back() or shop_evening.put_back() or play() != null and play().put_back()


## Both hands are about something, and the right button is for that.
func is_holding() -> bool:
	return price.is_held() or evening.is_held() or shop_evening.is_held() or play() != null and play().is_holding()


## Nothing is clicked through a wall. The garage has none inside.
func hides(item: Interactable, eye: Vector3) -> bool:
	return play() != null and play().is_behind_a_wall(item, eye)


func too_far_words() -> String:
	return play().too_far_words() if play() != null else "Step closer"


func play() -> PlacePlay:
	return plays.get(at) as PlacePlay if _place != null else null


## The PCs in the room that is shown.
func own_pcs() -> Array[String]:
	return ["pc1", "pc2"] as Array[String] if play() == null else play().screens()


## Where new cables hang.
func cable_home() -> Node:
	if _place == null:
		return _game.get_node("Cables")
	if not _place.has_node("Cables"):
		var home := Node3D.new()
		home.name = "Cables"
		_place.add_child(home)
	return _place.get_node("Cables")


## Where a cable from this device hangs. Somebody can join something in the garage while the player is elsewhere, and that cable is not in the other room.
func cable_home_of(device_id: String) -> Node:
	return cable_home() if play() == null or play().owns(device_id) else _game.get_node("Cables")


func on_state(before: Dictionary) -> void:
	auction.on_state()
	price.on_state()
	race.on_state()
	shop.on_state()
	shop_evening.on_state()
	if is_garage():
		outing.on_state()
		errands.on_state()
	elif play() != null:
		play().on_state(before)


func process(delta: float) -> void:
	if _game._state.is_empty():
		return
	outing.process()
	_game._zeb.process()
	talks.process()
	price.process(delta)
	shop.process()
	shop_evening.process(delta)
	evening.process(delta)
	if play() != null and not _changing:
		play().process(delta)


## The saved game was left somewhere else. The room is shown before the player sees anything.
func open_there() -> void:
	var place: String = str(_game._state["place"]["at"])
	# The churchyard is a room and no place on the map, and the host still says the clinic.
	if CareLines.is_on(_game._state) and str(CareLines.care_night(_game._state).get("state", "")) == NightGuest.DAWN:
		place = ChurchyardPlay.PLACE
	if place == GARAGE or not scenes.has(place):
		return
	_game._evenings._behind_a_card("", 0.1, [], func() -> void: await show_place(place))
	_game._day_card.modulate.a = 1.0


func is_garage() -> bool:
	return at == GARAGE


func is_changing() -> bool:
	return _changing


## The scene of the other place, or null in the garage.
func current() -> Node3D:
	return _place


## Nobody leaves in the middle of something, or in the night without power.
func can_go(place: String) -> bool:
	if place == at or _changing or not (place == GARAGE or scenes.has(place)):
		return false
	if _game._day_busy or _game._on_phone or _game._lifting or _game._intro_up or _game._night.is_on() or _game._night.is_starting():
		return false
	# Nobody goes away from a server that lies open.
	return not str(_game._firm()["stop"].get("hands", "")) in [Upkeep.OPEN, Upkeep.IN]


## Go there, behind the black card with `words` on it. What is in the hands is put back first, as
## when going home. False when it could not be done.
## `ask` is asked in the dark, and nobody goes when it says no. The light comes back when `until_there` is over.
func go(place: String, words: String = "", ask: Callable = Callable(), until_there: Callable = Callable()) -> bool:
	if not can_go(place):
		return false
	_game._day_busy = true
	_game._desk._close_sheet()
	_game._pc._stand_up()
	if _game._held != null:
		_game._hands._put_cable_away()
	_game._hands._put_box_back(false)
	if _game._puck_held:
		_game._hands._put_puck_back(false)
	var there: Array[bool] = [false]
	var drives: bool = until_there.is_valid()
	await _game._evenings._behind_a_card(words, DRIVE_CARD_SECONDS if drives else CARD_SECONDS, [], func() -> void:
		if ask.is_valid() and not bool(ask.call()):
			return
		there[0] = await show_place(place)
		if until_there.is_valid():
			await until_there.call(),
		DRIVE_FADE_SECONDS if drives else Evenings.FADE_SECONDS)
	return there[0]


## The change itself, at once and in plain view: only for behind a black card. False, and nothing
## has changed, when the scene could not be loaded.
func show_place(place: String) -> bool:
	if place == at or _changing:
		return false
	_changing = true
	var began: int = Time.get_ticks_usec()
	var scene: Node3D = null
	if place != GARAGE:
		scene = await _load_scene(str(scenes.get(place, "")))
		if scene == null:
			_changing = false
			return false
	var loaded: int = Time.get_ticks_usec()
	if is_garage():
		_leave_garage()
	if _place != null:
		if plays.has(at):
			plays[at].leave()
		remove_child(_place)
		_place.queue_free()
		_place = null
	at = place
	if scene == null:
		_back_to_garage()
	else:
		outing.leave_phone()
		_show_scene(scene)
		if plays.has(place):
			plays[place].enter(scene)
	took = {"load": float(loaded - began) / 1e6, "swap": float(Time.get_ticks_usec() - loaded) / 1e6}
	shown.emit(place)
	_game._steps._refresh_guide()
	await _forget_bounced_light()
	_changing = false
	return true


## The graphics setting was changed. The place that is shown follows it as the garage does.
func apply_graphics(preset: String) -> void:
	if _place != null:
		GraphicsPresets.apply(preset, _game._player.camera().environment, null)


# ---------------------------------------------------------------------------
# The other place

## Loaded beside the game, so that the card does not stand still.
func _load_scene(path: String) -> Node3D:
	if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path) != OK:
		push_error("Places: there is no scene " + path)
		return null
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var packed: PackedScene = ResourceLoader.load_threaded_get(path) as PackedScene
	var scene: Node3D = packed.instantiate() as Node3D if packed != null else null
	if scene == null:
		push_error("Places: could not load " + path)
	return scene


func _show_scene(scene: Node3D) -> void:
	_place = scene
	add_child(scene)
	var player: Player = _game._player
	var own: Environment = scene.get_meta("environment", null) as Environment
	# A copy, so that the graphics setting is not written into the scene.
	player.camera().environment = own.duplicate() as Environment if own != null else null
	player.camera().far = reach(at)
	apply_graphics(GameSettings.graphics_preset)
	LampShadows.apply(scene)
	CableMath.surfaces.assign(scene.get_meta("cable_surfaces", []) as Array)
	CableMath.holes.assign(scene.get_meta("cable_holes", []) as Array)
	CableMath.gates.assign(scene.get_meta("cable_gates", []) as Array)
	CableMath.look_round(scene)
	var start: Node3D = scene.get_node_or_null("Start") as Node3D
	player.place_at(start.global_transform if start != null else Transform3D.IDENTITY)


# ---------------------------------------------------------------------------
# The garage, while nobody is there

func _leave_garage() -> void:
	_stood = _game._player.global_transform
	_sight = _game._player.camera().environment
	_game._ambience.set_paused(true)
	_game._season.call("set_still", true)
	var things: Array[Node] = _game.get_children()
	# What belongs to the night hangs under a node that is no place itself, so it is not hidden with it.
	things.append_array(_game._night.get_children())
	for child: Node in things:
		var thing: Node3D = child as Node3D
		# The player's own hand comes along. Left behind it would stand still in the air of the next place.
		if thing == null or thing is DeskHands or thing == self or thing == _game._player or thing == _game._ambience or thing == _game._marks:
			continue
		_hidden[thing.get_instance_id()] = [thing.visible, thing.process_mode]
		for sound: Node in thing.find_children("*", "AudioStreamPlayer3D", true, false):
			var voice: AudioStreamPlayer3D = sound as AudioStreamPlayer3D
			if voice.playing and not voice.stream_paused:
				voice.stream_paused = true
				_hushed.append(voice)
		thing.visible = false
		# What does not run is not solid either, and its own shapes keep what they were set to.
		thing.process_mode = Node.PROCESS_MODE_DISABLED


func _back_to_garage() -> void:
	for id: int in _hidden:
		var thing: Node3D = instance_from_id(id) as Node3D      # null for a cable that was taken away meanwhile
		if thing != null:
			thing.visible = _hidden[id][0]
			thing.process_mode = _hidden[id][1]
	_hidden.clear()
	for voice: Node in _hushed:
		if is_instance_valid(voice):
			(voice as AudioStreamPlayer3D).stream_paused = false
	_hushed.clear()
	_game._player.camera().environment = _sight
	_game._player.camera().far = reach(GARAGE)
	CableMath.surfaces.assign(_game.get_meta("cable_surfaces", []) as Array)
	CableMath.holes.clear()
	CableMath.gates.clear()
	CableMath.forget_things()
	_game._season.call("set_still", false)
	_game._ambience.set_paused(false)
	_game._player.place_at(_stood)
	_game._hands._show_cables()
	outing.on_state()
	errands.on_state()
	auction.on_state()
	price.on_state()


## Bounced light fades over several seconds, so the last room would still hang on these walls.
## SeasonLight does the same for the night.
func _forget_bounced_light() -> void:
	var seen: Environment = _game._player.camera().environment
	if seen == null:
		await _game._season.call("_forget_bounced_light")
		return
	if not seen.sdfgi_enabled:
		return
	seen.sdfgi_enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	# Low has none, and may have been chosen in the meantime.
	seen.sdfgi_enabled = seen.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR
