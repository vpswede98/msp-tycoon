class_name LongPing
extends RefCounted
## ping with -c, from any PC in the game. Every question is a command of its own, so each answer is what the network does at
## that moment. A real one sends one a second. Here they come faster, and `on_second` is told how much was left out, so that
## what goes by the clock in the room keeps up.


## `on_first` gets the first result and how long the whole count takes, in seconds.
static func run(game: GarageGame, id: String, target: String, count: int, on_first: Callable, on_second: Callable = Callable()) -> void:
	var screen: PcScreen = game._monitors[id].screen
	var host: GameHost = game._host
	var step: float = PcScreen.count_step(count)
	var came_back: int = 0
	var sent: int = 0
	var last: Dictionary = {}
	var lost: Dictionary = {}
	var light: Dictionary = {"on": false}
	while sent < count or sent == 0:
		var reply: Dictionary = host.submit(PingCommand.new(id, target, sent + 1, count))
		if not reply.has("ping"):
			if sent == 0:
				screen.show_ping({"text": reply.get("text", "")})
				return
			break  # the PC is not where it was
		last = reply["ping"]
		if sent == 0:
			if str(last["code"]) in ["NO_DNS_SERVER", "DNS_NO_ANSWER", "NAME_NOT_FOUND"]:
				# There is no address, so nothing is sent.
				on_first.call(last, PcScreen.PING_STEP * 1.4)
				game._last_ping = last
				screen.show_ping(last)
				game._traces._note_trace(id)
				return
			var whole: float = step * (count + 1)
			on_first.call(last, whole)
			game._line_ready_at = maxf(game._line_ready_at, game._now() + whole)
			screen.begin_count(last)
			game._counting = true
		sent += 1
		await game.get_tree().create_timer(step).timeout
		if not is_instance_valid(screen) or not screen.is_inside_tree():
			game._counting = false
			return
		if str(last["code"]) == "OK":
			came_back += 1
			_light(game, last, light)
		else:
			lost = last
		screen.show_one(last, sent)
		if on_second.is_valid():
			on_second.call(1.0 - step)
		if screen.is_stopped():
			break
	game._last_ping = lost if not lost.is_empty() else last
	if not lost.is_empty():
		game._traces.show_once(lost)
	game._traces._note_trace(id)
	screen.end_count(sent, came_back, lost)
	game._counting = false
	game._talk._friend_check()
	# Whoever waits to say something about it need not wait for what was never sent.
	if sent < count:
		game._line_ready_at = minf(game._line_ready_at, game._now() + 0.4)


## A light goes along the cables for one answer at a time, however fast they come.
static func _light(game: GarageGame, ping: Dictionary, light: Dictionary) -> void:
	if bool(light["on"]):
		return
	light["on"] = true
	await game._traces.show_once(ping)
	light["on"] = false
