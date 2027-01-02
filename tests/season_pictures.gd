extends SceneTree
## The view out of every window through the autumn, on one sheet: a row for each place and a column for each day.
## It only looks: no game, no save. The garage is put up without its script.
##   godot --audio-driver Dummy --path . --script res://tests/season_pictures.gd -- out=C:/pictures
## More, all optional:
##   days=130,258,277,285,299,320   places=garage,clinic,office,mill,school   size=1920x1080   preset=High
##   night=277   the day the night at the clinic was done, -1 for not yet
##   clock=18:30  what time it is, in the garage and in the office
##   full        every picture by itself in full size as well
##   tag=_low    last in the names of the files

const SCENES: Dictionary[String, String] = {
	"garage": "res://game/garage/garage.tscn", "clinic": "res://game/places/clinic.tscn",
	"office": "res://game/places/office.tscn", "mill": "res://game/places/sawmill.tscn", "school": "res://game/places/school.tscn",
}
## [eyes, what is looked at]
const VIEWS: Dictionary[String, Array] = {
	"garage": [Vector3(-0.75, 1.62, -1.35), Vector3(-1.95, 1.42, -1.62)],
	"clinic": [Vector3(-0.75, 1.62, 2.55), Vector3(-2.3, 1.45, 2.85)],
	"office": [Vector3(1.32, 1.62, 2.45), Vector3(1.52, 1.35, 4.2)],
	"mill": [Vector3(6.0, 1.07, -6.0), Vector3(6.0, 0.4, -26.0)],
	"school": [Vector3(-0.55, 1.62, 2.55), Vector3(-1.20, 1.20, 9.0)],
}
const SETTLE := 50      ## bounced light takes its time after a jump
const SMALL := 640

var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	var size: PackedStringArray = _args.get("size", "1920x1080").split("x")
	var full := Vector2i(int(size[0]), int(size[1]))
	var small := Vector2i(SMALL, roundi(float(SMALL) * full.y / full.x))
	var days: PackedStringArray = _args.get("days", "130,258,277,285,299,320").split(",")
	var places: PackedStringArray = _args.get("places", "garage,clinic,office,mill,school").split(",")
	var night_day: int = int(_args.get("night", "277"))
	SeasonLight.follow({"care": {"done": {} if night_day < 0 else {"night": night_day}}})
	var out: String = _args.get("out", "user://season")
	DirAccess.make_dir_recursive_absolute(out)
	var tag: String = _args.get("tag", "")
	var sheet: Image = Image.create_empty(small.x * days.size(), small.y * places.size(), false, Image.FORMAT_RGB8)
	for row: int in places.size():
		var place: String = places[row]
		var view := SubViewport.new()
		view.size = full
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var set_day: Callable = _put_up(place, view)
		for column: int in days.size():
			set_day.call(int(days[column]))
			for i: int in SETTLE:
				await process_frame
			await RenderingServer.frame_post_draw
			var picture: Image = view.get_texture().get_image()
			if _args.has("full"):
				picture.save_png(out.path_join("%s_%s%s.png" % [place, days[column], tag]))
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(small.x, small.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, small), Vector2i(column * small.x, row * small.y))
		view.queue_free()
		await process_frame
	sheet.save_png(out.path_join("season%s.png" % tag))
	print("SEASON_PICTURES_OK ", places.size() * days.size())
	quit(0)


## The place in the view, as the player sees it. Returns what sets its day.
func _put_up(place: String, view: SubViewport) -> Callable:
	var room: Node3D = (load(SCENES[place]) as PackedScene).instantiate() as Node3D
	var environment: Environment
	var season: SeasonLight
	if place == "garage":
		room.set_script(null)
		var player: Node = room.get_node("Player")
		room.remove_child(player)
		player.free()
		season = SeasonLight.new()
		environment = (room.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	else:
		environment = room.get("environment") as Environment
	view.add_child(room)
	var camera := Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.03
	camera.far = Places.reach(place)  # as the player's own
	camera.environment = environment
	view.add_child(camera)
	camera.look_at_from_position(VIEWS[place][0] as Vector3, VIEWS[place][1] as Vector3)
	camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), environment, view)
	if season != null:
		room.add_child(season)
		season.setup(room)
		if _args.has("clock"):
			var at: PackedStringArray = _args["clock"].split(":")
			season.set_clock(int(at[0]) * 60 + int(at[1]))
		return season.set_day
	if place == "office":
		var office := room as OfficeRoom
		office.set_paper(false)
		office.set_lights(true)
		var at: PackedStringArray = _args.get("clock", "16:30").split(":")
		office.set_clock(int(at[0]), int(at[1]))
	if place == "school":
		(room as SchoolRoom).set_time("evening")
		(room as SchoolRoom).set_clock(16, 30)
	return Callable(room, "set_day")
