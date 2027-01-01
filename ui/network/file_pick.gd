class_name FilePick
extends RefCounted
## The system's own window for choosing a file. A test puts something in its place, so that no window comes up on somebody's screen.

## Called with (is_saving: bool, suggested name: String) and returns a path, or "" for "changed my mind".
static var stand_in: Callable


## `done` is called with the path that was chosen, and not at all when the window was closed. Returns false when this system has no such window.
static func ask(title: String, is_saving: bool, called: String, filters: PackedStringArray, done: Callable) -> bool:
	if stand_in.is_valid():
		var path: String = str(stand_in.call(is_saving, called))
		if path != "":
			done.call(path)
		return true
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return false
	var mode: DisplayServer.FileDialogMode = DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if is_saving else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	return DisplayServer.file_dialog_show(title, OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), called, false, mode, filters,
			func(chosen: bool, paths: PackedStringArray, _filter: int) -> void:
				if chosen and not paths.is_empty():
					done.call(paths[0])) == OK


## A sheet's name as the name of a file: what no system takes in one is left out.
static func file_name(called: String, ending: String) -> String:
	var out: String = called.validate_filename().strip_edges().trim_suffix(".")
	return "%s.%s" % [out if out != "" else "sheet", ending]
