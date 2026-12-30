extends SceneTree
## What every test with a window stands on. A script that stops half way with an error has
## tested nothing after that place, so the run fails whatever it says itself.


class Crashes extends Logger:
	var _lock := Mutex.new()
	var _seen := PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_lock.lock()
		_seen.append("%s (%s, %s:%d)" % [rationale if rationale != "" else code, function, file, line])
		_lock.unlock()

	func seen() -> PackedStringArray:
		_lock.lock()
		var out: PackedStringArray = _seen.duplicate()
		_lock.unlock()
		return out


var crashes: Crashes = _watch()


## Somebody may be using the computer meanwhile: the window lies outside the screens, never comes to the
## front and leaves the mouse alone. With `-- ... watch` it is shown where it can be looked at.
func _keep_away() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.set_flag(Window.FLAG_MOUSE_PASSTHROUGH, true)
	if not OS.get_cmdline_user_args().has("watch"):
		var right: int = 0
		for screen: int in DisplayServer.get_screen_count():
			right = maxi(right, DisplayServer.screen_get_position(screen).x + DisplayServer.screen_get_size(screen).x)
		root.position = Vector2i(right + 200, 0)
	if root.mode == Window.MODE_MINIMIZED:
		root.mode = Window.MODE_WINDOWED
		# A window that lies down does not take a size.
		if get("window_size") != null:
			root.size = get("window_size")


func _watch() -> Crashes:
	var logger := Crashes.new()
	OS.add_logger(logger)
	Pointer.is_real = false
	_keep_away.call_deferred()
	return logger


func _finalize() -> void:
	OS.remove_logger(crashes)
	var seen: PackedStringArray = crashes.seen()
	if seen.is_empty():
		return
	print("FAILED: %d script errors, so not everything was tested" % seen.size())
	for line: String in seen.slice(0, 8):
		print("  stopped by an error: " + line)
	quit(1)
