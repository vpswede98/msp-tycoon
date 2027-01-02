class_name GarageGame
extends Node3D
## The garage, played. This node listens to the player, sends commands
## to the host and shows what the host says. It never changes the network itself.
##
## Children it expects (made by tools/godot/build_garage.gd): Player, Sounds, Ui (a
## CanvasLayer), WorldEnvironment, and under them devices in group "device", monitors in
## group "monitor", and the nodes named in the constants below.

enum Mode { WALK, SEATED }

const GuideMarksScript := preload("res://game/guide/guide_marks.gd")
const SeasonLightScript := preload("res://game/garage/season_light.gd")
const SaveFileScript := preload("res://net/save_file.gd")
const SAVE_AGAIN := 6.0    ## seconds until a save that failed is tried again
## Whatever is done is on the disk a moment later, however the game ends. One save for all that is done in one go, and never later than this.
const SAVE_AFTER := 2.0
const SAVE_LATEST := 12.0
const SAVE_TOLD: Array[float] = [60.0, 180.0, 300.0]  ## and until the player is told once more that it does not work, each time a longer while
const NEW_ROUTER := "router5"
const THING_PROMPTS: Dictionary = {"mail": "Read the printed mail", "leaflet": "Read the leaflet from Gästrike Stadsnät",
		"pricelist": "Read Datorhallen's price list", "cashbook": "Open the cash book", "calendar": "Look at the calendar",
		"letter": "Read the letter from Gästrike Stadsnät", "advert": "Read the page from the newspaper",
		"puck": "Take the hockey puck", "invoice": "Fill in a blank invoice", "invoice_copy": "Read the copies of the invoices",
		"parts": "Fit the parts from Datorhallen", "network": "Change the switch and the router", "shelf": "Move the server to the shelf", "tyre_note": "Read the note on the tyres",
		"paper_letter": "Read the letter", "offer": "Write the offer to Eva", "log": "Read the router's log", "letter_eva": "Read the letter from Eva", "catalogue": "Read the catalogue from Gävle"}
## Shop items that arrive in a box, the box's node, and the device inside.
const BOXES: Dictionary = {
	"r5": {"box": "ShopBoxRouter", "device": "router5"},
	"r5g": {"box": "ShopBoxRouter", "device": "router5"},
	"s8": {"box": "ShopBoxSwitch", "device": "switch8"},
	"t140": {"box": "ServerBox", "device": "server"},
	"g240": {"box": "ServerBox", "device": "server2"},
	"shelf": {"box": "ShelfBox", "device": "shelf"},
}
const SERVER := "server"
const LAPTOP := "laptop"
const SHELF := "shelf"
const PUCK_FIRST := "Put the puck down first. Right click puts it back on the bench."

## Where the game is saved. Tests point this somewhere else before the room is made.
static var save_path: String = "user://save.json"
## A click from up to this many metres too far away is answered.
const TOO_FAR := 3.5
## What the step asks for is meant this many metres beside it too, when it is somebody who is in the way.
const ASKED_FOR_NEAR := 0.06
const RINGING_NEAR := 0.11  ## it is no longer than a finger, and somebody is waiting
const JUST_RANG := 3000     ## milliseconds. Whoever was about to click when it went quiet still means the telephone
const PEOPLE: Array[String] = ["person", "friend", "micke"]
## Whoever has not turned or walked further than this since they looked at somebody has not looked away.
const SAME_LOOK := 0.01    ## about half a degree
const SAME_PLACE := 0.02   ## metres
const SAME_SPOT := 0.25    ## metres: whoever has not walked further than this has the same things in his way
## What only opens, or answers. One click from a step away goes up to it and does it. A socket, a cable, a box and whatever else changes when it
## is clicked get one click for the way there and one for themselves.
const OPENS: Array[String] = ["person", "friend", "micke", "cat", "pc", "door", "gate", "leave", "phone", "jobs", "trace", "calendar", "cashbook", "leaflet", "letter", "mail", "paper", "pricelist", "thing", "errand", "zeb_folder", "zeb_note", "card", "care_paper", "care_label", "stellan", "lamp_note"]
## Things on the bench that are worked with, and not read.
const WORKED_WITH: Array[String] = ["parts", "shelf", "network"]
const SAME_CLICK := 0.45  ## seconds: a click this soon after something opened by itself is the end of a double click
## A door is seen from the other end of the room, and is answered from there too.
const ACROSS_THE_ROOM := 12.0
## A screen, a server or a telephone is small from there. A click this many metres beside it is answered as well.
const BESIDE_FROM_AFAR := 0.2
## How long it says that a job is done. He speaks at the same time, so it outlasts him.
const TICK_SHOWN := 12.0
## So close to being in reach that it says to step closer, metres.
const NEARLY := 1.0
const BESIDE_A_SOCKET := 0.05    ## metres: with a cable in the hand, a look at the box this near a free socket is meant for the socket
const AT_A_SOCKET := "To plug the cable in, click a free socket on it. Right click puts the cable away."
const HIS_PC := "Jocke's PC. He sets it up himself."
const ROUND_THE_BACK := 0.4  ## how much further an arm gets over a computer, metres
const SECOND_SOCKETS := "Port 1 and port 2 are side by side on the left, halfway down."
const PC_SOCKET := "The cable goes in the network port at the back of it. Right click puts the cable away."
const KEYS_NOTE := "W A S D  walk      mouse  look\nleft click  use      Left Ctrl  crouch\nF1  ask Jocke      Esc  menu"

var _host: GameHost
var _state: Dictionary = {}
var _devices: Dictionary[String, DeviceView] = {}
var _monitors: Dictionary[String, MonitorScreen] = {}
var _rang_at: int = -1  ## when the telephone was last heard, in milliseconds
var _cables: Dictionary[int, CableView] = {}
var _next_colour: int = 0

var _held: CableView
var _held_end: int = 1
var _held_fixed_port: String = ""
var _held_was_in: String = ""    ## the port this end was pulled out of, or "" for a new cable
var _no_way_to: Interactable     ## what he could not walk up to the last time he tried
var _no_way_from := Vector3.INF

var _mode: Mode = Mode.WALK
var _seated_at: String = ""
var _open_sheet: Sheet
var _sheet_closed_frame: int = -1
var _last_ping: Dictionary = {}
var _jobs: Array = []
var _firm_done: Dictionary = {}   ## the ids of the firm's jobs that are ticked
var _jobs_done: Array = [false, false, false]
var _flags: Array[Node3D] = []
var _reached: int = 0
var _marks: Node3D
var _paper_is_up: bool = false       ## a paper is held up before the eyes
var _sheets: Array[Sheet] = []
var _job_words: Dictionary = {}
var _online_done: Array = [false, false, false, false]
var _isp_sheet: Sheet
var _shop_sheet: Sheet
var _cashbook_sheet: Sheet
var _calendar_sheet: Sheet
var _router5_sheet: Sheet
var _paper_sheet: Sheet
var _advert_sheet: Sheet
var _server_sheet: Sheet
var _name_sheet: Sheet
var _invoice_sheet: Sheet
var _switch_sheet: Sheet
var _advert: Dictionary = {}
var _name_words: Dictionary = {}
var _stop_sheet: Sheet
var _month_sheet: Sheet
var _power_sheet: Sheet
var _offer_sheet: OfferSheet
var _sketch_sheet: SketchSheet
var _power_words: Dictionary = {}
var _night: NightScene
var _on_phone: bool = false       ## Micke is talking in the phone
var _letters: Dictionary = {}
var _stop_words: Dictionary = {}
var _month_words: Dictionary = {}
var _tries: Dictionary = {}      ## customer id -> the code of their latest try
var _try_traces: Dictionary = {} ## customer id -> that try, for Why
var _tried: Dictionary = {}      ## customer id -> {"title", "text", "seal"}: how their last try failed
var _fails: Dictionary = {}      ## customer id -> how many times in a row they have tried in vain
var _shown_in_full: String = ""  ## the step and part the player has asked for every click of
var _said_ask: String = ""       ## what there was to do when he told of the step, in one line
var _said_part: String = ""      ## the part of a customer's work he has spoken about
var _invoice_words: Dictionary = {}
var _micke_words: Dictionary = {}
var _micke: Node3D
var _micke_at: int = 0                 ## how far he has come in what he wants to say
var _micke_ready_at: float = 0.0
var _speaker: Node3D
var _pending_by_micke: bool = false
var _next_by_micke: bool = false
var _first_done: Array = [false, false, false, false]
var _last_try: Dictionary = {}
var _told_wide_open: bool = false
var _isp: Dictionary = {}
var _shop: Dictionary = {}
var _papers: Dictionary = {}
var _day_words: Dictionary = {}
var _season: Node
var _things: Dictionary[String, Node3D] = {}
var _boxes: Dictionary[String, Node3D] = {}
var _carry: Node3D
var _mug_home: Transform3D
var _carry_order: int = -1
var _carry_item: String = ""
var _carry_words: float = 0.0    ## seconds the words about what is carried still show
var _wanted_ports: Array = []    ## the sockets the yellow tags point at
var _box_homes: Dictionary[String, Transform3D] = {}
var _puck_spot: Interactable      ## under the server's low corner, while the puck is in hand
var _puck_held: bool = false
var _puck_home: Transform3D
var _server_on_at: float = -INF   ## when the power button was pressed
var _server_words: Dictionary = {}
var _seen_light: bool = false     ## he has said that everything is lit again this night
var _said_stopped: bool = false   ## and what it means to switch the generator off
var _stop_told_at: float = -INF   ## when the game last said why somebody cannot walk on
var _place_spots: Dictionary[String, Interactable] = {}
var _router_home: Transform3D
var _start_place: Transform3D
var _day_card: ColorRect
var _day_label: Label
var _save_again_at: float = -1.0   ## when what has been done, or could not be saved, is saved
var _unsaved_since: float = -1.0   ## when the first of what is not on the disk yet was done
var _is_waiting: bool = false      ## for the saved game, which another program holds. There is no game yet
var _save_told_at: float = 0.0     ## he is not told again before this
var _save_told: int = 0            ## how often he has been told
var _save_trouble: String = ""     ## what he was told, until it works
var _saved_as: String = ""         ## the game as it was when it was read, begun or last saved. What is the same has nothing to save
var _is_gone: bool = false         ## the player has decided to leave, whatever could not be saved
var _has_save: bool = false      ## there was one when the game started
var _day_busy: bool = false
var _lifting: bool = false       ## the server is on its way up, or the shelf is held to the wall
var _intro_up: bool = false
var _first_look: FirstLook        ## the slip that says what a paper on the screen is for
var _looks: Dictionary = {}       ## its words, from data/first_look.json
var _look_ready_at: float = 0.0
var _wrong_field: String = ""     ## what the PC turned down in Network settings
var _met: Interactable            ## whoever the player looked at last, and from where
var _met_from := Transform3D.IDENTITY
var _wanted_thing: String = ""    ## the thing in the room the step is about
var _tyres_go: bool = false
var _right_down_at: float = -INF
var _opened_at: float = -INF      ## when something opened at the end of a walk that one click began
var _wanted_device: String = ""   ## or the device: "router5", "switch" or "server"
var _mark_frame: Control          ## where the tag it is about is on the screen
var _look_from: float = 0.0
var _after_day: PackedStringArray = PackedStringArray()
var _book_lines: int = -1
var _shop_quiet_until: float = 0.0
var _clipboard_heading: Label3D
var _clipboard_page: int = -1
var _voice: String = "voice_low"
var _bed: BedroomRoom  ## only while the owner lies in it
var _rng := RandomNumberGenerator.new()

var _player: Player
var _sounds: SoundBank
var _ambience: RoomAmbience
var _hud: Hud
var _ui: CanvasLayer
var _trace_sheet: TraceSheet
var _router_sheet: RouterSheet
var _note_sheet: NoteSheet
var _under_note: Sheet            ## what the note was opened from, with everything typed in it
var _jobs_sheet: JobsSheet
var _pause: PauseMenu
var _trace_paper: Node3D
var _clipboard: Node3D
var _job_labels: Array[Label3D] = []
var _job_ticks: Array[Label3D] = []
var _hand_font: FontVariation
var _friend: FriendView
var _friend_data: Dictionary = {}
var _guide_step: String = ""
var _asked: int = 0               ## how many times he has been rung about the same step
var _asked_step: String = ""
var _explained: String = ""       ## the last thing he explained in more than a line, until it has been asked for again
var _counting: bool = false       ## a ping with a count is being written out on a screen
var _remarks_at: float = 0.0      ## when he next looks for something to remark on
var _step_said: String = ""       ## what he says about it now
var _said_key: String = ""        ## which words he used for it
var _mails_known: Dictionary = {}  ## the mails that have been there already, by id
var _repeated: String = ""        ## the line he has already said once more
var _told: Dictionary = {}        ## the explanations he has given since the game was started
var _pending_line: String = ""
## The bench as it was when the evening began, "" when that is not known, as after a loaded game.
var _evening_shape: String = ""
var _pending_at_once: bool = false
var _next_line: String = ""       ## the step's line, waiting for an answer to be given first
var _line_ready_at: float = 0.0
var _line_shown_at: float = -10.0
var _friend_check_queued: bool = false
var _check_again_at: float = INF   ## when a step he held back is looked at again
var _last_change_at: float = -INF  ## when something was last changed
var _remark: String = ""
var _part_remark: String = ""     ## the one that is about a part of the work, and ends with it
var _remark_ready_at: float = 0.0
var _line_ends_at: float = 0.0
var _last_key_sound: float = 0.0

## The parts of the game, each with one job. What they know stays up here, where all can see it.
var _talk: Talk
var _steps: StepView
var _list: ClipboardView
var _hands: Hands
var _desk: Desk
var _pc: PcSeat
var _mail: MailRound
var _work: ServerWork
var _room: GarageRoom
var _roof_garage: RoofGarage
var _evenings: Evenings
var _in_the_night: NightPlay
var _phone_night: PhoneNightPlay
var _traces: TraceRoom
var _places: Places
var _errands: ErrandPlay
var _zeb: ZebPlay
## The router and the switch whose pages are open, or were last.
var _router_at: String = NEW_ROUTER
var _switch_at: String = "switch"


func _ready() -> void:
	# Before anything else: what is built here is built for the game that is saved.
	_host = GameHost.new(2008)
	var load_trouble: String = _load_saved()
	if SaveFileScript.is_unread(save_path):
		load_trouble = await _wait_for_the_save()
	if load_trouble != "" and not _has_save:
		_send_back.call_deferred()
		return
	_saved_as = JSON.stringify(_host.to_save())
	_talk = Talk.new(self)
	_steps = StepView.new(self)
	_list = ClipboardView.new(self)
	_hands = Hands.new(self)
	_desk = Desk.new(self)
	_pc = PcSeat.new(self)
	_mail = MailRound.new(self)
	_work = ServerWork.new(self)
	_room = GarageRoom.new(self)
	_roof_garage = RoofGarage.new(self)
	_evenings = Evenings.new(self)
	_in_the_night = NightPlay.new(self)
	_phone_night = PhoneNightPlay.new(self)
	_traces = TraceRoom.new(self)
	_rng.randomize()
	_hand_font = PaperTheme.spaced_hand(true, 9)
	_player = get_node("Player") as Player
	_sounds = get_node("Sounds") as SoundBank
	_ui = get_node("Ui") as CanvasLayer
	_trace_paper = get_node("Firm/TracePaper") as Node3D
	_clipboard = get_node("Firm/Clipboard") as Node3D
	_trace_paper.visible = false
	CableMath.in_garage(self)

	for node: Node in get_tree().get_nodes_in_group("device"):
		var device := node as DeviceView
		_devices[device.device_id] = device
	for node: Node in get_tree().get_nodes_in_group("monitor"):
		var monitor := node as MonitorScreen
		_monitors[monitor.device_id] = monitor
		monitor.screen.apply_requested.connect(_pc._on_pc_apply.bind(monitor.device_id))
		monitor.screen.renew_requested.connect(_pc._on_pc_renew.bind(monitor.device_id))
		monitor.screen.ping_requested.connect(_pc._on_pc_ping.bind(monitor.device_id))
		monitor.screen.count_requested.connect(_pc._on_pc_count.bind(monitor.device_id))
		monitor.screen.lookup_requested.connect(_pc._on_pc_lookup.bind(monitor.device_id))
		monitor.screen.mail_reply_sent.connect(_mail._on_mail_reply_sent)
		monitor.screen.mail_action.connect(_mail._on_mail_action)
		monitor.screen.server_connect_requested.connect(_pc._on_server_connect.bind(monitor.device_id))
		monitor.screen.machine_create_requested.connect(_work._on_machine_create)
		monitor.screen.machine_change_requested.connect(_work._on_machine_change)
		monitor.screen.watch_requested.connect(_work._on_watch)
		monitor.screen.machine_power_requested.connect(_pc._on_machine_power)
		monitor.screen.machine_delete_requested.connect(_pc._on_machine_delete)
		monitor.screen.why_requested.connect(_desk._open_trace)
		monitor.screen.note_requested.connect(_desk._open_note)
		monitor.screen.stand_up_requested.connect(_pc._stand_up)
		monitor.screen.mail_opened.connect(_mail._on_mail_opened)
		monitor.screen.key_typed.connect(_pc._on_key_typed.bind(monitor.device_id))
		monitor.screen.mouse_clicked.connect(_pc._on_screen_click.bind(monitor.device_id))

	_room._mark_his_pc()
	_friend = get_node("Firm/Jocke") as FriendView
	_friend.listener = _player.camera()
	(_friend.find_child("AskFriend", true, false) as Interactable).answer_as_somebody(_friend)
	_friend.key_struck.connect(_on_friend_key)
	_friend_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary
	_isp = _read_data("res://data/isp.json")
	_shop = _read_data("res://data/shop.json")
	_papers = _read_data("res://data/papers.json")
	_day_words = _read_data("res://data/days.json")
	_advert = _read_data("res://data/advert.json")
	_name_words = _read_data("res://data/firm_names.json")
	_invoice_words = _read_data("res://data/invoice.json")
	_micke_words = _read_data("res://data/micke.json")
	_letters = _read_data("res://data/letters.json")
	_stop_words = _read_data("res://data/stop.json")
	_month_words = _read_data("res://data/month.json")
	_power_words = _read_data("res://data/power.json")
	_server_words = (_read_data("res://data/server.json") as Dictionary).get("boot", {}) as Dictionary
	_micke = get_node("Firm/Micke") as Node3D
	(_micke.find_child("AskMicke", true, false) as Interactable).answer_as_somebody(_micke)
	_micke.set("listener", _player.camera())
	_micke.set("server", _devices.get(SERVER))
	_micke.set("laptop", _devices.get(LAPTOP))
	_speaker = _friend
	_start_place = _player.global_transform
	_room._find_things()
	_season = SeasonLightScript.new() as Node
	_season.name = "SeasonLight"
	add_child(_season)
	_season.call("setup", self)
	_night = NightScene.new()
	_night.name = "NightScene"
	add_child(_night)
	_marks = GuideMarksScript.new() as Node3D
	_marks.name = "GuideMarks"
	add_child(_marks)
	_places = Places.new()
	_places.shown.connect(_desk._on_place_shown)
	_places.name = "Places"
	add_child(_places)
	_places.setup(self)
	_errands = ErrandPlay.new(self)
	_zeb = ZebPlay.new(self)
	_build_ui()
	_places.build()
	_list._load_jobs()
	_list._build_clipboard_text()

	GameSettings.load_settings()
	if GameSettings.is_new and DisplayServer.get_name() != "headless":
		GameSettings.choose_preset(FirstLevel.for_card(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type(),
				RenderingServer.get_video_adapter_api_version()))
		GameSettings.save_settings()
	_apply_settings()

	_ambience = RoomAmbience.new()
	_ambience.name = "RoomAmbience"
	add_child(_ambience)
	_night.setup(self, _season, _ambience, _sounds, _player)
	_night.gave_up.connect(_in_the_night._on_generator_gave_up)
	_night.surged.connect(_in_the_night._on_street_was_fed)
	_night.struck.connect(_hud.clear_speech)
	_night.micke_rings.connect(_in_the_night._on_micke_rings)
	_night.rang_out.connect(_in_the_night._on_rang_out)
	_night.server_starts.connect(func() -> void:
		_server_on_at = _now()
		_devices[SERVER].call("start_up", _desk._server_for_sheet(), _server_words))

	_host.state_changed.connect(_on_state)
	_on_state(_host.get_state())
	_host.state_changed.connect(_save_soon)
	_season.call("set_day", int(_state["firm"]["day"]))
	_evenings._show_late_hour()
	if load_trouble != "":
		_hud.keep(load_trouble)
		_save_told_at = _now() + SAVE_TOLD[0]
		_save_told = 1
	var new_game: bool = load_trouble == "" and not _has_save

	_player.stepped.connect(_on_step)
	_player.connect("blocked_standing", _on_blocked_standing)
	_ambience.set_day(int(_state["firm"]["day"]))
	_ambience.setup(self, _season, _sounds)
	if Guide.is_night(_state):
		# The save was made in the middle of it.
		_in_the_night.enter()
		_player.place_at(_in_the_night._night_place())
		if bool(_firm()["night"]["door"]):
			_host.submit(NightLookCommand.new(NightCall.STREET))
	Pointer.hold()
	_hud.set_note(KEYS_NOTE)
	_hud.spoke.connect(_talk._on_spoke)
	_line_ready_at = _now() + 2.5  # let the player look around before he starts
	if new_game:
		_evenings._show_intro()
		if GameSettings.is_new:
			_try_first_level()
	_places.open_there()
	# From here on the window asks before it closes: see _notification().
	get_tree().auto_accept_quit = false


static func _read_data(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("GarageGame: could not read " + path)
	return {}


## Take up the saved game, if there is one. Returns a sentence for the player when the
## save could not be used, otherwise "".
func _load_saved() -> String:
	var saved: Dictionary = SaveFileScript.read(save_path, func(one: Dictionary) -> bool: return _host.load_save(one), true)
	var trouble: String = str(SaveFileScript.last_error)
	_has_save = not saved.is_empty()
	Playthroughs.taken_up(save_path, saved)
	return trouble


## There is a save, and nothing in it can be played. No new game is begun in its place, and no file is moved: the start screen says what it is.
func _send_back() -> void:
	_stand_still()
	Playthroughs.refuse(save_path)
	SceneChange.go(self, SceneChange.START)


## Nothing in the room moves or listens. Returns what has to be woken again.
func _stand_still() -> Array[Node]:
	_is_waiting = true
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	var out: Array[Node] = get_children().filter(func(node: Node) -> bool: return node.name != "Ui" and node.process_mode == Node.PROCESS_MODE_INHERIT)
	for node: Node in out:
		node.process_mode = Node.PROCESS_MODE_DISABLED
	return out


## Another program holds the saved game. A sheet lies over everything until it can be read, and no game is begun behind it: all that is in
## the room stands still, and without a game nothing can be saved. Returns what _load_saved() says in the end.
func _wait_for_the_save() -> String:
	GameSettings.load_settings()
	GameSettings.apply_audio_and_window()
	var stands_still: Array[Node] = _stand_still()
	var dark := ColorRect.new()
	dark.color = Evenings.DARK
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_node("Ui").add_child(dark)
	var sheet := SaveHeldSheet.new()
	get_node("Ui").add_child(sheet)
	sheet.quit_wanted.connect(func() -> void: get_tree().quit())
	Pointer.let_go()
	sheet.still_held()
	sheet.open_sheet()
	var trouble: String = ""
	SaveFileScript.patience = SaveFileScript.QUICK
	while SaveFileScript.is_unread(save_path):
		await sheet.again_wanted
		trouble = _load_saved()
		if SaveFileScript.is_unread(save_path):
			sheet.still_held()
	SaveFileScript.patience = SaveFileScript.PATIENCE
	sheet.queue_free()
	dark.queue_free()
	for node: Node in stands_still:
		node.process_mode = Node.PROCESS_MODE_INHERIT
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	_is_waiting = false
	return trouble


## Write the game to disk. `told` shows a line, for when the player asked for it.
func _save(told: bool = false) -> void:
	var save: Dictionary = _host.to_save()
	var ok: bool = SaveFileScript.write(save, save_path)
	if ok:
		Playthroughs.saved(save_path, save)
		_saved_as = JSON.stringify(save)
	var clock: Dictionary = Time.get_time_dict_from_system()
	# In the small hours the calendar is on the next page, though the day at work is not over.
	var at_night: bool = str((_state["firm"].get("night", {}) as Dictionary).get("state", "")) == "on" or GuidePhone.is_night(_state) and int(_state["firm"]["clock"]) >= 24 * 60
	var text: String = "Last saved at %02d:%02d. In the game it's %s." % [int(clock["hour"]), int(clock["minute"]), str(GameDate.of(int(_state["firm"]["day"]) + int(at_night))["text"])]
	if not ok:
		text = str(SaveFileScript.last_error)
	_pause.set_saved_text(text)
	_pause.set_others(text if SaveFileScript.is_others(save_path) else "")
	# While it goes on failing he is told now and then, and once when it works again.
	if ok:
		if told or _save_trouble != "":
			if _save_trouble != "":
				_hud.keep("")
			_hud.say(text, 4.0)
		_save_trouble = ""
		if _now() >= _save_told_at:
			_save_told = 0
	elif told or _now() >= _save_told_at:
		if not _pause.is_open:  # there it stands under the button
			_hud.keep(text + (" Press Esc and choose what to do with yours." if SaveFileScript.is_others(save_path) else ""))
		_save_trouble = text
		_save_told_at = _now() + SAVE_TOLD[mini(_save_told, SAVE_TOLD.size() - 1)]
		_save_told += 1
	_save_again_at = -1.0 if ok else _now() + SAVE_AGAIN
	_unsaved_since = -1.0


## Something has been done. While saving does not work it is tried again by itself, and that is soon enough.
func _save_soon(_new: Dictionary) -> void:
	if _save_trouble != "" and _save_again_at > 0.0:
		return
	if _unsaved_since < 0.0:
		_unsaved_since = _now()
	_save_again_at = minf(_now() + SAVE_AFTER, _unsaved_since + SAVE_LATEST)


## While the owner's note is up nothing has begun, and a new game must still begin with it. While the days pass the picture is dark or easing in,
## and what they brought is saved by itself.
func _can_save_now() -> bool:
	return not _intro_up and not _is_waiting and not _day_busy


func _build_ui() -> void:
	_hud = Hud.new()
	_ui.add_child(_hud)
	_desk._build_sheets()
	_evenings._build_card()
	_looks = _read_data("res://data/first_look.json")
	_mark_frame = Control.new()
	_mark_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_mark_frame)
	_first_look = FirstLook.new()
	_first_look.closed.connect(_talk._on_look_closed)
	_ui.add_child(_first_look)


func _apply_settings() -> void:
	_on_graphics_changed(GameSettings.graphics_preset)
	GameSettings.apply_audio_and_window()
	_player.sensitivity = GameSettings.mouse_sensitivity


func _on_graphics_changed(preset: String) -> void:
	var world: WorldEnvironment = get_node("WorldEnvironment") as WorldEnvironment
	GraphicsPresets.apply(preset, world.environment, get_viewport(), GameSettings.sharpness)
	LampShadows.apply(self)
	_season.call("show_level")
	_places.apply_graphics(preset)


## Somebody's very first evening, while they read the first paper and nothing of the garage is seen: how
## long the card takes for a picture. When it is too long the level goes down, twice at most.
func _try_first_level() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var card: RID = get_viewport().get_viewport_rid()
	for turn: int in 2:
		var level: String = GameSettings.graphics_preset
		await get_tree().create_timer(1.2).timeout
		RenderingServer.viewport_set_measure_render_time(card, true)
		var times: Array[float] = []
		for i: int in 40:
			await get_tree().process_frame
			if i >= 4:
				times.append(RenderingServer.viewport_get_measured_render_time_gpu(card))
		RenderingServer.viewport_set_measure_render_time(card, false)
		times.sort()
		var slower: String = FirstLevel.after_measuring(level, times[times.size() / 4])
		# Seen it must not be, and what the player has chosen meanwhile stays.
		if slower == level or not _intro_up or GameSettings.graphics_preset != level:
			return
		GameSettings.choose_preset(slower)
		GameSettings.save_settings()
		_on_graphics_changed(slower)


func _on_sensitivity_changed(value: float) -> void:
	_player.sensitivity = value


func _on_guidance_changed(_on: bool) -> void:
	_steps._refresh_guide()


func _on_blocked_standing() -> void:
	_hud.say("No room to stand up here.", 2.5)


# ---------------------------------------------------------------------------
# State from the host

func _on_state(state: Dictionary) -> void:
	var before: Dictionary = _state
	_state = state
	SeasonLightScript.follow(state["firm"] as Dictionary)  # before anything asks what the weather is
	var devices: Dictionary = state["devices"]
	var firm: Dictionary = state["firm"]
	_room._show_what_is_there(before.is_empty())
	_roof_garage.show()
	for device_id: String in devices:
		var view: DeviceView = _devices.get(device_id)
		if view == null:
			continue
		var ports: Dictionary = devices[device_id]["ports"]
		for port_name: String in ports:
			if not view.has_port(port_name):
				continue
			var link: bool = ports[port_name]["link"]
			view.show_port(port_name, ports[port_name])
			if link and not _port_state(before, device_id, port_name).get("link", false):
				_sounds.play_at("switch_relay", view.mouth(port_name).origin, -6.0)
		if _monitors.has(device_id) and str(devices[device_id].get("site", Places.GARAGE)) == Places.GARAGE:
			_pc._show_on_screen(device_id, before.is_empty())
			if device_id == "pc1":
				_work._show_on_screen(_monitors[device_id].screen)

	_hands._show_cables()
	_list._note_jobs(before)
	var box: Dictionary = devices[NEW_ROUTER]
	if bool(box.get("wide_open", false)) and not _told_wide_open and not before.is_empty():
		_talk._friend_remark(_talk._lines().wide_open())
	_told_wide_open = bool(box.get("wide_open", false))
	_router5_sheet.call("set_features", _router_features())
	_talk._note_net_done(before)
	_talk._note_stop_done(before)
	_note_money(firm, not before.is_empty())
	_list._note_firm_jobs(before.is_empty())
	_list._refresh_clipboard_text()
	_desk._refresh_open_sheet()
	_night.show_state(firm["night"], _day_busy)
	_places.on_state(before)
	_errands.on_state()
	_phone_night.on_state()
	_zeb.on_state()
	# His reaction waits until the host has finished the command that caused this.
	_last_change_at = _now()
	if not _friend_check_queued:
		_friend_check_queued = true
		_talk._friend_check.call_deferred()


## What the page of the router in question has on it.
func _router_features() -> Dictionary:
	var firm: Dictionary = _firm()
	var box: Dictionary = _state["devices"][_router_at]
	if str(box.get("site", Places.GARAGE)) != Places.GARAGE:
		return {"dhcp": true, "outside": true, "second": str((((firm["lines"] as Dictionary).get(str(box["site"]), {}) as Dictionary).get("extra", {}) as Dictionary).get("state", "")) == "active",
				"nets": str(box.get("model", "")) == "r8", "routes": Routes.room_for(str(box.get("model", ""))), "lending": str(box["site"]) == SchoolDay.SITE,
				"log": false, "called": _places.errands.called(_router_at)}
	return {"dhcp": bool(firm["first"][0]), "outside": str(firm["visit"]["state"]) == "gone",
			"second": str(firm["fibre"]["extra"]["state"]) == "active", "nets": str(box.get("model", "")) == "r8", "routes": Routes.room_for(str(box.get("model", ""))), "log": _places.errands.has_log()}


## Say what moved in the cash book since the last look.
func _note_money(firm: Dictionary, tell: bool) -> void:
	var book: Array = firm["book"]
	var play: PlacePlay = _places.play()
	if tell and _book_lines >= 0 and book.size() > _book_lines and not _day_busy and not (play != null and play.tells_money(book.slice(_book_lines))):
		var words := PackedStringArray()
		for i: int in range(_book_lines, book.size()):
			var line: Dictionary = book[i]
			words.append("%s, %s" % [str(line["text"]), PaperTheme.kr(int(line["amount"]))])
		_hud.say("In the cash book: " + "; ".join(words) + ".", 6.0)
	_book_lines = book.size()


func _port_state(state: Dictionary, device_id: String, port_name: String) -> Dictionary:
	if state.is_empty():
		return {}
	return state["devices"].get(device_id, {}).get("ports", {}).get(port_name, {})


func _port_info(port_id: String) -> Dictionary:
	var parts: PackedStringArray = port_id.split("/")
	return _port_state(_state, parts[0], parts[1])


func _mouth(port_id: String) -> Transform3D:
	var parts: PackedStringArray = port_id.split("/")
	return _devices[parts[0]].mouth(parts[1])


## True for a socket in the room that is shown.
func _has_socket(port_id: String) -> bool:
	var view: DeviceView = _devices.get(port_id.get_slice("/", 0))
	return view != null and view.has_port(port_id.get_slice("/", 1))


func _firm() -> Dictionary:
	return _state["firm"]


func _port_label(port_id: String) -> String:
	var parts: PackedStringArray = port_id.split("/")
	if parts[0] in [Roofs.OURS, Roofs.THEIRS]:
		return RoofThings.say("power_box")  # the antenna is on the roof, and this is what one has in front of one
	if _places.play() != null and _places.play().owns(parts[0]):
		return _places.play().port_label(port_id)
	var device_name: String = DeviceNames.in_text(str(_state["devices"][parts[0]]["name"]))
	match str(_state["devices"][parts[0]]["kind"]):
		"switch":
			return "%s, port %s" % [device_name, parts[1]]
		"router":
			return "%s, %s" % [device_name, parts[1].to_upper().replace("ETH", "ETH ")]
		"nat_router":
			return "%s, %s" % [device_name, "INTERNET" if parts[1] == "wan" else "LAN " + parts[1].trim_prefix("lan")]
		"server" when parts[0] == Hosting.SECOND:
			return "%s, port %d" % [device_name, parts[1].trim_prefix("eth").to_int() + 1]
		_:
			return device_name


# ---------------------------------------------------------------------------
# Looking and clicking

func _process(delta: float) -> void:
	if _save_again_at > 0.0 and _now() >= _save_again_at and _save_trouble == "" and not _is_unsaved():
		# Something was done, and all is as it was. A window that only stands there never writes.
		_save_again_at = -1.0
		_unsaved_since = -1.0
	if _save_again_at > 0.0 and _now() >= _save_again_at and _can_save_now():
		# One try at each name. Waiting for the other program here would stop the picture for seconds.
		SaveFileScript.patience = SaveFileScript.QUICK
		_save()
		SaveFileScript.patience = SaveFileScript.PATIENCE
	_hud.kept_waits = _on_phone or _first_look.is_open or (_day_card.visible and _day_card.modulate.a > 0.3)
	_talk._friend_process()
	_places.process(delta)
	_player.holding = _held != null or _puck_held or _places.is_holding()
	_hands._hold(delta)
	if _mode != Mode.WALK or _open_sheet != null or _day_busy:
		return
	if _places.play() != null and _places.play().is_at_a_sight():
		_hud.set_dot(false)
		return
	# Whatever hid it on the way here, such as a map that was put away behind the black card: who walks has a dot.
	_hud.set_dot(true)
	_hud.set_marks((_marks as GuideMarks).each_on_screen(_player.camera()))
	if _lifting:
		_hud.open_dot(false)
		_hud.set_prompt("", false, "")
		return
	_in_the_night._tell_what_stops()
	var paper: Array = _places.paper_prompt()
	if _paper_is_up == paper.is_empty():
		_paper_is_up = not paper.is_empty()
		_steps._refresh_guide()          # no yellow tag hangs in front of what is read
	if not paper.is_empty():
		_hud.set_dot(false)
		_hud.low_prompt()
		_hud.set_prompt(paper[0], paper[1], paper[2])
		return
	var target: Interactable = _look_target()
	var tag: Dictionary = _look_at_tag(target)
	if not tag.is_empty():
		if tag["far"] != "":
			var tagged: Interactable = tag["item"]
			# Somebody at the other end of the room is walked up to first. A step away the click is already for them.
			var is_across: bool = tagged.kind == "person" and _player.camera().global_position.distance_to(tagged.global_position) > tagged.reach + NEARLY
			_say_what_is_near(tagged if tag["far"] == _places.too_far_words() and not is_across else null, tag["far"])
			return
		target = tag["item"]
	target = _behind_the_computer(target)
	_hud.open_dot(target != null and target.kind == "port" and tag.is_empty())
	if target == null and _puck_held:
		var corner: Interactable = _look_target(NEARLY)
		_hud.set_prompt("Holding the hockey puck", false, "Step closer to push it in." if corner == _puck_spot and corner != null
				else "Click under the server's low corner. Right click puts it back on the bench.")
		return
	if target == null:
		if _carry != null:
			var near: Interactable = _look_target(NEARLY)
			_carry_words -= delta
			if _carry_words <= 0.0 and near == null:
				_hud.set_prompt("", false)
				return
			_hud.set_prompt("Carrying the server" if _carry_item in ["t140", "g240"] else "Carrying the box from " + str(_shop.get("name", "the shop")), false,
					"Step closer to put it down." if near != null and near.kind == "place" else "Click the place with the yellow tag. Right click puts it back by the door.")
		elif _held != null:
			var own: Array = _places.play().holding() if _places.play() != null else []
			if own.is_empty():
				own = ["Holding a patch cable from " + _port_label(_held_fixed_port), "Get close to a free port and click it. Right click puts the cable away."]
			_hud.set_prompt(own[0], false, _places.too_far_words() if _look_target(NEARLY) != null else own[1])
		else:
			var close: Interactable = _look_target(NEARLY)
			if close == null and _asked_for_across_the_room() != null:
				_hud.set_prompt(_places.too_far_words(), false, "")
				return
			_say_what_is_near(close, _places.too_far_words() if close != null else "")
		return
	var words: Array = _prompt_for(target)
	_hud.set_prompt(words[0], words[1], words[2])


func _look_target(further: float = 0.0) -> Interactable:
	var camera: Camera3D = _player.camera()
	var origin: Vector3 = camera.global_position
	var direction: Vector3 = -camera.global_basis.z
	var best: Interactable = null
	var best_score: float = INF
	var device: Interactable = null  # the one the step is about, when it is behind something else
	var plugged: Interactable = null  # the one whose plug or cable is what is seen there
	var least_beside: float = INF
	var rings: bool = _is_ringing()
	var phone_first: bool = _held == null and _carry == null and not _puck_held and (rings or _is_phone_marked())
	if phone_first and further == 0.0:
		var under_its_tag: Interactable = _phone_under_tag(origin)
		if under_its_tag != null:
			return under_its_tag
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if _carry != null and item.kind == "box":
			continue  # the one in the hands is in the way of the eye
		# The paper the step is about wins over what lies on it and around it.
		var wanted: bool = _held == null and item.kind == "thing" and item.target == _wanted_thing
		# So does the telephone. It lies on the last trace, and while it rings a look close by is meant for it.
		var calls: bool = phone_first and item.kind == "phone"
		var closer: bool = wanted or (calls and rings)
		# Half a step further away too, so that nothing nearer is taken for it.
		# Inside the taped frame it is always the framed socket, however close the next one is.
		var framed: bool = item.kind == "port" and _wanted_ports.size() == 1 and _wanted_ports.has(item.target) and _is_in_frame(item.target, origin, direction)
		# A socket the step is about is easier to hit than the box it sits in.
		var wider: float = RINGING_NEAR if calls and rings else 0.05 if closer else (0.022 if item.kind == "port" and _wanted_ports.has(item.target) else 0.0)
		var behind: bool = item.kind == "port" and (_held != null or _wanted_ports.has(item.target)) and _is_round_the_back(item)
		var score: float = item.pick_score(origin, direction, further + (0.6 if closer else (ROUND_THE_BACK if behind else 0.0)), wider, behind)
		if _held == null and item.kind == "port" and item.along.is_empty() and int(_port_info(item.target).get("cable_id", -1)) != -1:
			var on_plug: float = item.plug_score(origin, direction, further)
			if on_plug >= 0.0 and (score < 0.0 or on_plug < score):
				score = on_plug
			var seen: float = item.plug_seen(origin, direction, _cable_out_of(item.target), further)
			if seen < least_beside and not _places.hides(item, origin):
				least_beside = seen
				plugged = item
		if score < 0.0 or _places.hides(item, origin):
			continue
		if _held != null and item.kind == "port" and not item.along.is_empty() and _is_behind_its_screen(item, origin, direction):
			continue
		if wanted or calls or framed:
			score -= 100.0
		score -= 500.0 * item.goes_first
		if _wanted_device != "" and item.kind == _wanted_device:
			device = item
		if score < best_score:
			best_score = score
			best = item
	# A free socket behind a plug or its cable cannot be seen, and is not what is meant. The one the step is about is always meant.
	if plugged != null and best != null and best.kind == "port" and not _wanted_ports.has(best.target) and int(_port_info(best.target).get("cable_id", -1)) == -1:
		best = plugged
	if _places.play() != null and _places.play().means_a_socket(best, origin, direction):
		return _places.play().free_socket(origin, direction, further)
	if best != null and PEOPLE.has(best.kind):
		var asked_for: Interactable = _asked_for_beside(origin, direction, further)
		if asked_for != null:
			return asked_for
	if further == 0.0:
		best = _or_who_swayed(best, camera.global_transform)
	if best == null and further == 0.0 and _held == null and _carry == null and _places.play() != null:
		best = _places.play().close_by()
	if best == null or (best.kind == "server" and best.target == Hosting.SECOND):
		var behind_it: Interactable = _socket_in_the_back(origin, direction, further)
		if behind_it != null:
			return behind_it
	if best == null:
		return _socket_of_the_case(origin, direction, further)
	# With a cable in the hand the box is not there to be opened. A free socket close to the dot is what is meant.
	if _held != null and best.kind in ["router", "router5", "switch"]:
		var beside: Interactable = _free_socket_beside(origin, direction, further)
		if beside != null:
			return beside
	# The casing of a computer means the socket on its back first, when that is what the step or the hand is about.
	if best.kind == "pc" and best_score >= Interactable.BODY:
		var socket: Interactable = _socket_of_the_case(origin, direction, further)
		if socket != null:
			return socket
	# A paper that happens to lie on it does not catch the click meant for the switch.
	return device if device != null and best.kind in ["thing", "trace", "jobs"] else best


## Whoever looks at the back of the new server, down there in the shade, means the free one of its two sockets that is nearest to the dot.
func _socket_in_the_back(origin: Vector3, direction: Vector3, further: float) -> Interactable:
	var view: Server2View = _devices.get(Hosting.SECOND) as Server2View
	if view == null or _carry != null or _puck_held or not view.is_visible_in_tree() or not view.is_on_the_back(origin, direction):
		return null
	var best: Interactable = null
	var least: float = INF
	for port_name: String in view.port_names:
		var port: Interactable = view.get_node("Port_" + port_name) as Interactable
		var way: Vector3 = port.global_position - origin
		if not port.enabled or int(_port_info(port.target).get("cable_id", -1)) != -1 or way.length() > port.reach + further:
			continue
		var beside: float = direction.angle_to(way)
		if beside < least and not _places.hides(port, origin):
			least = beside
			best = port
	return best


## The dot is on the back of the new server, and not on the socket that a click there means.
func _is_beside_its_socket(port: Interactable) -> bool:
	var camera: Camera3D = _player.camera()
	return port.target.get_slice("/", 0) == Hosting.SECOND and port.pick_score(camera.global_position, -camera.global_basis.z, 0.0) < 0.0


## The first bit of the cable that sits in this socket, from the plug on.
func _cable_out_of(port_id: String) -> PackedVector3Array:
	var view: CableView = _cables.get(int(_port_info(port_id).get("cable_id", -1)))
	if view == null:
		return _places.play().cable_out_of(port_id) if _places.play() != null else PackedVector3Array()
	return view.from_plug(0 if view.port_a == port_id else 1, Interactable.CABLE_LONG)


## The free socket nearest to where the player looks, or null when none is near enough.
func _free_socket_beside(origin: Vector3, direction: Vector3, further: float) -> Interactable:
	var best: Interactable = null
	var least: float = INF
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind != "port" or item.target == _held_fixed_port or int(_port_info(item.target).get("cable_id", -1)) != -1:
			continue
		var score: float = item.pick_score(origin, direction, further, BESIDE_A_SOCKET)
		if score >= 0.0 and score < least and not _places.hides(item, origin):
			least = score
			best = item
	return best


## People shift their weight while they stand there. Whoever is looked at does not get out from under a dot that is held still, or the click
## would go past them and nobody would answer.
func _or_who_swayed(best: Interactable, from: Transform3D) -> Interactable:
	if best != null:
		_met = best if PEOPLE.has(best.kind) else null
		_met_from = from
		return best
	if not is_instance_valid(_met):
		return null
	var is_same_look: bool = from.origin.distance_to(_met_from.origin) < SAME_PLACE and from.basis.z.distance_to(_met_from.basis.z) < SAME_LOOK
	if is_same_look and _met.has_only_swayed(from.origin, -from.basis.z) and not _places.hides(_met, from.origin):
		return _met
	_met = null
	return null


## Somebody is calling, and it can be heard here.
func _is_ringing() -> bool:
	if _night.is_on() or _night.is_starting():
		return false
	if _zeb.is_ringing() or _places.outing.is_ringing():
		_rang_at = Time.get_ticks_msec()
	return _rang_at >= 0 and Time.get_ticks_msec() - _rang_at < JUST_RANG


## The step is about the telephone. When it has rung off, what lies under it is as easy to hit as before.
func _is_phone_marked() -> bool:
	return not _night.is_on() and not _night.is_starting() and not _places.outing.has_rung_off() \
			and _steps.marks_now().any(func(mark: Dictionary) -> bool: return str(mark.get("kind", "")) == "phone")


## The telephone, when its yellow tag is in the middle of the view and it is within reach. The tag hangs over the papers.
func _phone_under_tag(origin: Vector3) -> Interactable:
	if not _marks.visible or str((_marks.call("aimed_at", _player.camera()) as Dictionary).get("kind", "")) != "phone":
		return null
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind == "phone" and item.enabled and item.is_visible_in_tree() and item.global_position.distance_to(origin) <= item.reach and not _places.hides(item, origin):
			return item
	return null


## Whoever the step is about, when they are looked at from the other end of the room: they, or their yellow tag.
func _asked_for_across_the_room() -> Interactable:
	if not _marks.visible or _held != null or _carry != null or _puck_held or _places.play() == null or _places.play().has_hands_full():
		return null
	var camera: Camera3D = _player.camera()
	for mark: Dictionary in _steps.marks_now():
		if str(mark.get("kind", "")) != "person":
			continue
		for node: Node in get_tree().get_nodes_in_group("interactable"):
			var item := node as Interactable
			if item.kind == "person" and (mark["targets"] as Array).has(item.target) and not _places.hides(item, camera.global_position) \
					and item.pick_score(camera.global_position, -camera.global_basis.z, ACROSS_THE_ROOM) >= 0.0:
				return item
	return null


## What the yellow tags point at goes before somebody who stands beside it or in front of it.
func _asked_for_beside(origin: Vector3, direction: Vector3, further: float) -> Interactable:
	if not _marks.visible:
		return null
	var best: Interactable = null
	var best_score: float = INF
	var uses: Array = _marks.call("uses")
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if PEOPLE.has(item.kind) or not uses.any(func(use: Dictionary) -> bool: return str(use["kind"]) == item.kind and (use["targets"] as Array).has(item.target)):
			continue
		var score: float = item.pick_score(origin, direction, further, ASKED_FOR_NEAR)
		if score >= 0.0 and score < best_score and not _places.hides(item, origin):
			best_score = score
			best = item
	return best


## Whoever looks at a computer from the front means the one socket on the back of it, when the step is about that
## one or there is a cable in the hand. From too far off it is only asked whether it is meant.
func _socket_of_the_case(origin: Vector3, direction: Vector3, further: float) -> Interactable:
	for id: String in _devices:
		if str(_state["devices"].get(id, {}).get("kind", "")) != "pc" or _devices[id].port_names.size() != 1 or not _devices[id].is_visible_in_tree():
			continue
		var socket := _devices[id].get_node_or_null("Port_" + _devices[id].port_names[0]) as Interactable
		if socket == null or not socket.enabled:
			continue
		if not _wanted_ports.has(socket.target) and (_held == null or int(_port_info(socket.target).get("cable_id", -1)) != -1):
			continue
		var into: Transform3D = _devices[id].global_transform.affine_inverse()
		if _devices[id].case_box().intersects_ray(into * origin, into.basis * direction) == null or not _is_on_the_case(id, origin, direction):
			continue
		if (further > 0.0 or _is_round_the_back(socket)) and not _places.hides(socket, origin):
			return socket
	return null


## True when the middle of the view is inside the frame round this socket.
func _is_in_frame(port_id: String, origin: Vector3, direction: Vector3) -> bool:
	var parts: PackedStringArray = port_id.split("/")
	var local: Transform3D = (_devices[parts[0]].hand(parts[1]) as Transform3D).affine_inverse()
	var from: Vector3 = local * origin
	var way: Vector3 = local.basis * direction
	if from.z <= 0.0 or way.z >= 0.0:
		return false
	var at: Vector3 = from - way * (from.z / way.z)
	return absf(at.x) <= GuideMarks.FRAME.x and absf(at.y) <= GuideMarks.FRAME.y


## A yellow tag is pressed like the thing it marks. Empty when none is in the middle of the view,
## or when something else there is what the player means. "far" is why it cannot be used from here.
func _look_at_tag(behind: Interactable) -> Dictionary:
	var camera: Camera3D = _player.camera()
	if not _marks.visible or (behind != null and not behind.kind in ["pc", "his_pc"] and not behind.is_only_the_rest(camera.global_position, -camera.global_basis.z)):
		return {}
	var use: Dictionary = _marks.call("aimed_at", camera)
	if use.is_empty():
		return {}
	var best: Interactable = null
	var nearest: float = INF
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind != str(use["kind"]) or not item.enabled or not item.is_visible_in_tree() or not (use["targets"] as Array).has(item.target):
			continue
		if bool(use.get("free", false)) and _port_info(item.target).get("cable_id", -1) != -1:
			continue
		var away: float = item.global_position.distance_to(use["tip"])
		if away < nearest:
			nearest = away
			best = item
	if best == null:
		return {}
	var far: String = ""
	var to_eye: Vector3 = camera.global_position - best.nearest_to(camera.global_position)
	if _is_round_the_back(best):
		far = ""
	elif best.faces_out and best.global_basis.z.dot(to_eye) <= 0.0:
		far = "It's on the other side. Go round to it."
	elif to_eye.length() > best.reach:
		far = _places.too_far_words()
	return {} if far != "" and behind != null else {"item": best, "far": far}


## The socket at the back of a computer can be felt for from the front, over the top of it. A desk
## against a wall leaves no room to stand behind it.
func _is_round_the_back(socket: Interactable) -> bool:
	return _is_a_pc_socket(socket) and _player.camera().global_position.distance_to(socket.global_position) <= socket.reach + ROUND_THE_BACK


func _is_a_pc_socket(item: Interactable) -> bool:
	return item.kind == "port" and str(_state["devices"].get(item.target.get_slice("/", 0), {}).get("kind", "")) == "pc"


## With a cable in the hand a computer means its network port, when that one is free.
func _behind_the_computer(target: Interactable) -> Interactable:
	if _held == null or target == null or target.kind == "port":
		return target
	if target.kind != "pc":
		return _free_port_on(target)
	if not _is_on_the_case(target.target, _player.camera().global_position, -_player.camera().global_basis.z):
		return target
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind == "port" and item.target.get_slice("/", 0) == target.target and item.enabled and item.is_visible_in_tree() \
				and int(_port_info(item.target).get("cable_id", -1)) == -1 and _is_round_the_back(item):
			return item
	return target


## The screen of a computer whose socket is reached round the side of its case, or null for every other computer.
func _screen_beside(id: String) -> Interactable:
	var screen: Interactable = null
	var has_side: bool = false
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind == "port" and not item.along.is_empty() and item.target.get_slice("/", 0) == id:
			has_side = true
		elif item.kind == "pc" and item.target == id and _devices.has(id) and item.has_part(_devices[id]):
			screen = item
	return screen if has_side else null


## True when the look meets the case itself. With a cable in the hand the screen and the keyboard before such a computer do not mean the socket on its
## back: whoever looks at them is told where it is. Where the socket is only felt for over the top, all of the computer means it.
func _is_on_the_case(id: String, origin: Vector3, direction: Vector3) -> bool:
	var screen: Interactable = _screen_beside(id)
	if screen == null:
		return true
	var place: Transform3D = _devices[id].global_transform
	var into: Transform3D = place.affine_inverse()
	var hit: Variant = _devices[id].case_box().intersects_ray(into * origin, into.basis * direction)
	return hit != null and not screen.stands_before(_devices[id], origin, direction, (place * (hit as Vector3) - origin).dot(direction))


## True when the plug at the side of a case is looked at through the screen, the keyboard or the counter.
func _is_behind_its_screen(socket: Interactable, origin: Vector3, direction: Vector3) -> bool:
	var id: String = socket.target.get_slice("/", 0)
	var screen: Interactable = _screen_beside(id)
	return screen != null and screen.stands_before(_devices[id], origin, direction, (socket.point_for(origin, direction) - origin).dot(direction))


## At a customer's, a cable in the hand that is aimed at a box means the free port on it that is nearest to where the player looks.
func _free_port_on(box: Interactable) -> Interactable:
	if _places.is_garage() or not _devices.has(box.target) or box.target == _held_fixed_port.get_slice("/", 0):
		return box
	var camera: Camera3D = _player.camera()
	var best: Interactable = box
	var widest: float = INF
	for port_name: String in _devices[box.target].port_names:
		var port := _devices[box.target].get_node_or_null("Port_" + port_name) as Interactable
		if port == null or not port.enabled or not port.is_visible_in_tree() or int(_port_info(port.target).get("cable_id", -1)) != -1:
			continue
		var to: Vector3 = port.global_position - camera.global_position
		var angle: float = (-camera.global_basis.z).angle_to(to)
		if to.length() <= port.reach and angle < widest:
			widest = angle
			best = port
	return best


## For something a step away: what one click will do when it does it all, and otherwise `far`.
func _say_what_is_near(item: Interactable, far: String) -> void:
	if item == null:
		_hud.set_prompt(far, false, "")
		return
	var words: Array = _prompt_for(item) if _opens_on_arrival(item) and not _was_no_way_to(item) else [far, false, ""]
	_hud.set_prompt(words[0], words[1], words[2])


## He has just tried to walk up to this from here, and something stood in the way. Until he has moved, the dot does not say again that a click
## does it, over the line that says that it is too far away.
func _was_no_way_to(item: Interactable) -> bool:
	return is_instance_valid(_no_way_to) and item == _no_way_to and is_same_spot(_player.global_position, _no_way_from)


static func is_same_spot(here: Vector3, there: Vector3) -> bool:
	return Vector2(here.x - there.x, here.z - there.z).length() < SAME_SPOT


func _opens_on_arrival(item: Interactable) -> bool:
	if not OPENS.has(item.kind) or (item.kind == "thing" and WORKED_WITH.has(item.target)) or _held != null or _carry != null or _puck_held or _player.is_climbing():
		return false
	if _places.play() != null and _places.play().has_hands_full():
		return false
	return bool(_prompt_for(item)[1])


## Why a cable can't go into this kind of device when its other end is there. "" for the sockets in a wall, that it may go between.
static func same_box(kind: String) -> String:
	var called: String = str({"panel": "", "switch": "switch", "router": "router", "nat_router": "router", "pc": "computer", "server": "server"}.get(kind, "box"))
	return "" if called == "" else "The other end of this cable is already in this %s." % called


## [text, usable, second line]
func _prompt_for(target: Interactable) -> Array:
	var free_hands: String = ""
	if _carry != null:
		free_hands = "Put the %s down first. Right click puts it back by the door." % ("server" if _carry_item in ["t140", "g240"] else "box")
	elif _held != null and not _gives_it_to(target):
		free_hands = "Put the cable away first. Right click."
		if target.kind in ["router", "router5", "switch"]:
			free_hands = AT_A_SOCKET
		elif target.kind in ["pc", "his_pc"]:
			free_hands = PC_SOCKET
	elif _puck_held:
		free_hands = PUCK_FIRST if target.kind != "server" else "The puck goes in under the low corner, at the yellow tag."
	if _night.is_on():
		if _on_phone and target.kind == "phone":
			return [str(_night.words["prompts"]["phone_busy"]), false, ""]
		if NightScene.owns(target.kind):
			return _night.prompt_for(target, _firm()["night"], free_hands)
		var dark: String = _in_the_night._dark_device(target)
		if dark != "":
			return [_night.dark_text(str(_state["devices"][dark]["name"])), free_hands == "", free_hands]
	var letter: Array = _places.spring.prompt_for(target, free_hands) + _places.price.prompt_for(target, free_hands) + _places.race.prompt_for(target, free_hands)
	if not letter.is_empty():
		return letter
	var call: Array = _zeb.prompt_for(target, free_hands)
	if not call.is_empty():
		return call
	var errand: Array = _errands.prompt_for(target, free_hands)
	if not errand.is_empty():
		return errand
	var elsewhere: Array = _places.play().prompt_for(target, free_hands) if _places.play() != null else _places.outing.prompt_for(target, free_hands)
	if not elsewhere.is_empty():
		return elsewhere
	match target.kind:
		"puckspot":
			return ["Push the puck in under the low corner", true, ""]
		"place":
			return [{SERVER: "Put the server down here", Hosting.SECOND: "Put the server down here", SHELF: "Put the shelf up here"}.get(target.target, "Unpack the box here"), true, ""]
		"port":
			var used: bool = _port_info(target.target).get("cable_id", -1) != -1
			var label: String = _port_label(target.target)
			var own_box: String = same_box(str(_state["devices"][target.target.get_slice("/", 0)]["kind"]))
			if _held != null and not used and own_box != "" and target.target != _held_fixed_port and target.target.get_slice("/", 0) == _held_fixed_port.get_slice("/", 0):
				return [label, false, own_box]
			if _carry != null or _puck_held:
				return [label, false, free_hands]
			if _held != null:
				if target.target == _held_fixed_port:
					return ["Pull this end out: " + label, true, "That puts the cable away."]
				if used:
					return ["In use: " + label, false, "Needs a free port."]
				return ["Plug in: " + label, true, SECOND_SOCKETS if _is_beside_its_socket(target) else ""]
			if used:
				return ["Pull the plug: " + label, true, ""]
			return ["Plug in a new cable: " + label, true, SECOND_SOCKETS if _is_beside_its_socket(target) else ""]
		"pc":
			return ["Sit down at " + DeviceNames.in_text(str(_state["devices"][target.target]["name"])), free_hands == "", free_hands]
		"his_pc":
			return [HIS_PC, false, free_hands]
		"router":
			if _old_router_can_go():
				return ["Put the old router away on the top shelf", free_hands == "", free_hands]
			return ["Router settings", free_hands == "", free_hands]
		"router5":
			return [_places.outing.settings(str(_state["devices"][NEW_ROUTER]["name"])), free_hands == "", free_hands]
		"friend":
			return ["Ask %s what is next" % str(_friend_data["name"]), _carry == null, "" if _carry == null else free_hands]
		"server":
			if target.target == SERVER and _work._is_time_to_work() and _guide_step == "fit_in":
				return ["Open the server and put the parts in", free_hands == "", free_hands]
			if target.target == Hosting.SECOND:
				return ["The " + DeviceNames.in_text(str(_state["devices"][Hosting.SECOND]["name"])), free_hands == "", free_hands]
			return ["The server", free_hands == "", free_hands]
		"switch":
			return [_places.outing.settings(str(_state["devices"]["switch"]["name"])), free_hands == "", free_hands]
		"micke":
			return [_talk._micke_prompt(), free_hands == "", free_hands]
		"jobs":
			return ["Read the job list", free_hands == "", free_hands]
		"trace":
			return ["Read the last trace", free_hands == "", free_hands if free_hands != "" else "The way the last ping took." if int(_last_ping.get("port", 0)) == 0 else "The way the last connection took."]
		"thing":
			if target.target == "invoice_copy" and Guide.waits_for_stamp(_state):
				return ["Stamp the copy of invoice 1", free_hands == "", free_hands]
			if target.target == "invoice_copy" and (_firm()["invoices"] as Array).size() == 1:
				return ["Read the copy of invoice 1", free_hands == "", free_hands]
			if target.target in ["parts", "shelf"] and _work._is_time_to_work():
				return ["Put the parts in the server" if target.target == "parts" else "Lift the server onto the shelf", free_hands == "", free_hands]
			if _desk.wall_prompt(target.target) != "":
				return [_desk.wall_prompt(target.target), free_hands == "", free_hands]
			return [str(THING_PROMPTS.get(target.target, "Read this")), free_hands == "", free_hands]
		"box":
			return ["Pick up the server" if target.target == "ServerBox" else "Pick up the box from " + str(_shop.get("name", "the shop")), free_hands == "", free_hands]
	return ["", false, ""]


func _input(event: InputEvent) -> void:
	if _phone_night != null and _phone_night.is_on():
		return  # in bed and in the street everything is taken there, and the pause menu takes its own
	if _day_busy and _open_sheet != _pause and not ((_bed != null or _errands.is_calling) and _open_sheet != null):
		# Between two evenings nothing is in reach, but in bed the pause menu is, and so is a telephone that rings at ten.
		if event is InputEventKey or event is InputEventMouseButton:
			if event.is_pressed() and not event.is_echo():
				_evenings.put_card_away()
			get_viewport().set_input_as_handled()
		return
	var again := event as InputEventMouseButton
	if again != null and again.pressed and _now() - _opened_at < SAME_CLICK:
		# The end of a double click on something a step away is not a click on what it opened.
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and _open_sheet == _sketch_sheet and _sketch_sheet != null and _sketch_sheet.is_open and key.keycode in [KEY_TAB, KEY_F1]:
		# The drawing is put away with the key that took it out. Whoever rings Jocke puts it down first.
		_sketch_sheet.close_sheet()
		get_viewport().set_input_as_handled()
		if key.keycode == KEY_F1 and _guide_step != "":
			await _sketch_sheet.closed
			_talk._say_again()
		return
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F1 and _hud.visible and _guide_step != "":
		# His last instruction again, from anywhere: walking, at the screen, at the router.
		_talk._say_again()
		get_viewport().set_input_as_handled()
		return
	if _mode == Mode.SEATED and _open_sheet == null:
		if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
			_pc._stand_up()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey or event is InputEventMouse:
			_monitors[_seated_at].forward(event, _player.camera())
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _open_sheet != null or _mode != Mode.WALK or _day_busy or _lifting:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		if Engine.get_process_frames() == _sheet_closed_frame:
			return
		if _held != null:
			_hands._put_cable_away()
		elif _carry != null:
			_hands._put_box_back()
		elif _puck_held:
			_hands._put_puck_back()
		elif _places.put_back():
			return
		else:
			_pause.set_has_drawing(_places.play() != null and _places.play().has_drawing())
			_pause.set_own_keys(_places.play().own_keys() if _places.play() != null else [])
			_desk._show_sheet(_pause)
		return
	if key != null and key.pressed and not key.echo and _places.play() != null and _places.play().key(key.keycode):
		get_viewport().set_input_as_handled()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _places.play() != null and Pointer.is_held():
		_places.play().moved(motion.relative)
	var button := event as InputEventMouseButton
	if button == null:
		return
	if button.button_index == MOUSE_BUTTON_LEFT and not button.pressed and _places.play() != null:
		_places.play().button_up()
	if button.button_index == MOUSE_BUTTON_RIGHT and not button.pressed:
		# Held down it is for looking closer, and then nothing is put away.
		var is_tap: bool = _now() - _right_down_at < Player.TAP
		_right_down_at = -INF
		if is_tap and _held != null:
			_hands._put_cable_away()
		elif is_tap and _puck_held:
			_hands._put_puck_back()
		elif is_tap:
			_places.put_back()
		return
	if not button.pressed:
		return
	if not Pointer.is_held():
		Pointer.hold()
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		_right_down_at = _now()
		if _carry != null:
			_hands._put_box_back()
	elif button.button_index == MOUSE_BUTTON_LEFT:
		if _player.is_stepping():
			return  # he is on his way there already
		if _places.click():
			return
		var target: Interactable = _look_target()
		var tag: Dictionary = _look_at_tag(target)
		if not tag.is_empty() and tag["far"] == "":
			target = tag["item"]
		target = _behind_the_computer(target)
		if target != null:
			_use(target)
		elif not tag.is_empty() and tag["far"] == "Step closer":
			_go_up_to(tag["item"])
		elif not tag.is_empty():
			_hud.nudge_prompt()
		elif _look_target(NEARLY) != null and (_held == null or _is_a_pc_socket(_look_target(NEARLY))) and _carry == null and not _puck_held:
			_go_up_to(_look_target(NEARLY))
		elif _asked_for_across_the_room() != null:
			_go_up_to(_asked_for_across_the_room())
		elif _look_target(TOO_FAR) != null or _is_known_from_afar(_look_target(ACROSS_THE_ROOM)) or _is_by_something_known():
			_hud.say("That's too far away. Step closer.", 2.5)


## One click walks the last steps up to a thing. Whoever clicked the place for what is in the hands wanted it
## put down, so that is done on arrival.
func _go_up_to(item: Interactable) -> void:
	var look := Vector3.INF
	if _is_a_pc_socket(item):
		# The socket is behind the case. What one goes up to is the case.
		var view: DeviceView = _devices[item.target.get_slice("/", 0)]
		look = view.global_transform * view.case_box().get_center()
	var opens: bool = _opens_on_arrival(item)
	var said: String = str(_prompt_for(item)[0]) if opens else ""
	var item_is_person: bool = item.kind == "person"
	_no_way_to = null
	_player.step_to(item.global_position, item.reach, look)
	if not opens and item.kind != "put" and item.target != DeskShow.HERE:
		return
	while _player.is_stepping():
		await get_tree().process_frame
	# One step is not enough across a room. He goes on as long as he gets nearer.
	var away: float = INF
	while item_is_person and not _player.gave_up_stepping() and is_instance_valid(item) and _mode == Mode.WALK and _open_sheet == null and not _day_busy:
		var now_away: float = _player.camera().global_position.distance_to(item.global_position)
		if now_away <= item.reach or now_away > away - 0.3:
			break
		away = now_away
		_player.step_to(item.global_position, item.reach, look)
		while _player.is_stepping():
			await get_tree().process_frame
	if not _player.gave_up_stepping() and is_instance_valid(item) and _mode == Mode.WALK and _open_sheet == null \
			and _player.camera().global_position.distance_to(item.global_position) > item.reach + 0.05:
		# Something stood in the way. He has walked first, so it stays a little longer.
		_no_way_to = item
		_no_way_from = _player.global_position
		_hud.say("That's too far away. Step closer.", 4.0)
		return
	if opens:
		# Only what the dot said when it was clicked, and only when he got there without turning away.
		var cam: Camera3D = _player.camera()
		var to_item: Vector3 = item.global_position - cam.global_position
		var still_facing: bool = _what_is_looked_at() == item or (item.enabled and item.is_visible_in_tree() and to_item.length() <= item.reach + 0.05 and (-cam.global_basis.z).dot(to_item.normalized()) >= 0.94)
		if _player.gave_up_stepping() or not is_instance_valid(item) or _mode != Mode.WALK or _open_sheet != null or _day_busy or _lifting or not still_facing \
				or not _opens_on_arrival(item) or str(_prompt_for(item)[0]) != said:
			return
		_opened_at = _now()
		_use(item)
		return
	if is_instance_valid(item) and item.enabled and item.is_visible_in_tree() and _mode == Mode.WALK and _open_sheet == null \
			and _player.camera().global_position.distance_to(item.global_position) <= item.reach:
		_use(item)


## What a click means here, or null when it is too far away.
func _what_is_looked_at() -> Interactable:
	var target: Interactable = _look_target()
	var tag: Dictionary = _look_at_tag(target)
	if not tag.is_empty() and tag["far"] == "":
		target = tag["item"]
	return _behind_the_computer(target)


## A door, a computer or a server is known for what it is from the other end of the room, so a click on it never goes unanswered.
func _is_known_from_afar(item: Interactable) -> bool:
	return item != null and item.kind in ["gate", "leave", "door", "pc", "server"]


## A computer, a server or a telephone that is out of reach is at the dot or just beside it, also when only the back of the screen is seen.
func _is_by_something_known() -> bool:
	var camera: Camera3D = _player.camera()
	var origin: Vector3 = camera.global_position
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind in ["pc", "phone", "server"] and item.global_position.distance_to(origin) > item.reach \
				and item.pick_score(origin, -camera.global_basis.z, ACROSS_THE_ROOM, BESIDE_FROM_AFAR, true) >= 0.0 and not _places.hides(item, origin):
			return true
	return false


## The cable in the hand is Barbro's to have, and she is clicked with it still there.
func _gives_it_to(target: Interactable) -> bool:
	return _held != null and _guide_step == "last_give" and target.kind == "person" and target.target == WalkIn.WHO


func _use(target: Interactable) -> void:
	if _carry != null:
		if target.kind == "place" and target.target == Hosting.SECOND:
			_work._put_second_down()
		elif target.kind == "place":
			_hands._put_device_down(target.target)
		else:
			_hud.nudge_prompt()  # the tag says why already
		return
	if target.kind == "friend":
		if _held != null or _puck_held or not _errands.talk_to_jocke():
			_talk._say_again()
		return
	if _puck_held:
		if target.kind == "puckspot":
			_hands._push_puck_in()
		else:
			_hud.nudge_prompt()
		return
	if _places.play() != null and _places.play().has_hands_full():
		_places.play().use(target)
		return
	if target.kind == "port":
		if not _places.race.use(target):       # one of them is only looked at, when Jocke has asked for it
			_hands._click_port(target.target)
		return
	if _gives_it_to(target):
		_hands._give_cable_away()
	elif _held != null:
		_hud.nudge_prompt()
		return
	if _night.is_on():
		if NightScene.owns(target.kind):
			_in_the_night._use_in_the_night(target)
			return
		var dark: String = _in_the_night._dark_device(target)
		if dark != "":
			_host.submit(NightLookCommand.new(dark))
			_hud.say(_night.dark_text(str(_state["devices"][dark]["name"])) + ".", 4.0)
			return
	if _places.spring.use(target) or _places.price.use(target) or _places.race.use(target) or _zeb.use(target) or _errands.use(target):
		return
	if _places.play().use(target) if _places.play() != null else _places.outing.use(target):
		return
	match target.kind:
		"his_pc":
			_hud.nudge_prompt()
		"pc":
			_pc._sit_down(target.target)
		"router":
			if _old_router_can_go():
				var stored: Dictionary = _host.submit(StoreDeviceCommand.new("router"))
				_hud.say("The old router is on the top shelf." if stored["ok"] else str(stored["text"]), 4.0)
				return
			var device: Dictionary = (_state["devices"]["router"] as Dictionary).duplicate(true)
			_router_sheet.open_router(device)
			_desk._show_sheet(_router_sheet)
		"router5":
			_router_at = NEW_ROUTER
			_router5_sheet.call("set_features", _router_features())
			_router5_sheet.call("show_router", (_state["devices"][NEW_ROUTER] as Dictionary).duplicate(true), _firm())
			_desk._show_sheet(_router5_sheet)
		"switch":
			_switch_at = "switch"
			_switch_sheet.call("show_switch", (_state["devices"]["switch"] as Dictionary).duplicate(true), _desk._plugged_in_switch())
			_desk._show_sheet(_switch_sheet)
		"server":
			if target.target == Hosting.SECOND:
				_desk._open_server(Hosting.SECOND)
				return
			if _work._is_time_to_work() and _guide_step == "fit_in":
				_work._do_the_work()
				return
			if bool(_devices[SERVER].call("is_moving")):
				return
			_desk._open_server(SERVER)
		"micke":
			_talk._use_micke()
		"jobs":
			_jobs_sheet.show_jobs(_list._job_pages())
			_desk._show_sheet(_jobs_sheet)
		"trace":
			_desk._open_trace()
		"thing":
			_desk._open_thing(target.target)
		"box":
			_hands._pick_up_box(target.target)
			_player.heavy = _player.heavy or (_carry != null and _carry_item == "g240")


## The old router can be put away once the new one stands there and nothing is plugged
## into the old one.
func _old_router_can_go() -> bool:
	var devices: Dictionary = _state["devices"]
	if not bool(devices[NEW_ROUTER].get("present", false)) or bool(devices["router"].get("stored", false)):
		return false
	for port_name: String in devices["router"]["ports"]:
		if bool(devices["router"]["ports"][port_name]["link"]) or int(devices["router"]["ports"][port_name].get("cable_id", -1)) != -1:
			return false
	return true


func _quit() -> void:
	_leave(get_tree().quit)


func _to_the_start_screen() -> void:
	_leave(func() -> void: SceneChange.go(self, SceneChange.START))


## Save, and then go. When it cannot be saved the player is asked first.
func _leave(go: Callable) -> void:
	if _before_quit():
		go.call()
	else:
		_pause.ask_to_leave(str(SaveFileScript.last_error), func() -> void:
			_is_gone = true
			go.call())


## What was done since the last step is kept too, also when the window is closed. While the owner's note is
## up nothing has begun, and a new game must still begin with it. False when there was something to save and it did not work. When nothing has been
## done nothing is written: a window that was forgotten must not put back how it was yesterday.
func _before_quit() -> bool:
	if _host == null or _intro_up or _is_waiting or _is_gone or not _is_unsaved():
		return true
	_save()
	return _save_again_at < 0.0


func _is_unsaved() -> bool:
	return JSON.stringify(_host.to_save()) != _saved_as


## The game as it is now, as a playthrough of its own. The player goes on in the one they are in. When somebody else has saved that one, the
## copy is the only place this game has, and the player goes on in the copy.
func _save_copy(copy_name: String) -> void:
	var is_mine: bool = SaveFileScript.is_others(save_path)
	var id: String = Playthroughs.put_down(_host.to_save(), copy_name)
	if is_mine and id != "":
		save_path = Playthroughs.path_of(id)
		_pause.own_save = save_path
		_has_save = true
		_save()
		_pause.show_copy(true, "Yours is saved as \"%s\", and you go on in that one. The other one is as it was." % Playthroughs.clean_name(copy_name))
		_pause.go_on_leaving()
		return
	_pause.show_copy(id != "", str(Playthroughs.last_error) if id == "" else "The copy is saved as \"%s\". You find it under My playthroughs on the start screen." % Playthroughs.clean_name(copy_name))


## The player wants this game to stay under its name. The other one becomes a playthrough of its own first, so that neither is lost.
func _save_over_the_other() -> void:
	var other: Dictionary = {}
	if FileAccess.file_exists(save_path):
		other = Playthroughs.keep_others(save_path)
		if other.is_empty():
			_pause.set_others(str(Playthroughs.last_error))
			return
		SaveFileScript.accept(save_path, str(other["sum"]))
	_save()
	if _save_again_at > 0.0:
		return
	if not other.is_empty():
		_pause.set_saved_text("Yours is saved here. The other one is under My playthroughs on the start screen, as \"%s\"." % other["name"])
	_pause.go_on_leaving()


## The window is closed from outside. What cannot be saved is asked about first, wherever the player is.
func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		get_tree().auto_accept_quit = true
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	var is_saved: bool = _before_quit()
	if get_tree().auto_accept_quit:
		return
	if is_saved:
		get_tree().quit()
		return
	if _bed != null:
		_bed.hold(true)
	if _phone_night.is_on():
		_phone_night.room.hold(true)
	_ui.move_child(_pause, -1)
	Pointer.let_go()
	_desk._show_sheet(_pause)
	_leave(get_tree().quit)


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func _on_step() -> void:
	_sounds.play_at("step" if _places.play() == null else _places.play().step_sound(), _player.global_position + Vector3(0, 0.05, 0), -9.0)


# ---------------------------------------------------------------------------
# Asked for by name from outside: the tests and the tools

func _refresh_guide() -> void:
	_steps._refresh_guide()


func _on_friend_key() -> void:
	_talk._on_friend_key()


func _show_what_is_there(at_once: bool) -> void:
	_room._show_what_is_there(at_once)
