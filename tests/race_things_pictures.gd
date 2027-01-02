extends SceneTree
## Pictures of the race day's things in their own yard, from where a player stands, and what they cost. No game, no save. The window is
## outside the screens.
##   godot --audio-driver Dummy --path . --script res://tests/race_things_pictures.gd -- <folder> <size>
## More, all optional: preset=High  views=a,b  tag=x (put after the name)  rate (the cost of each view)  light=fog|day|evening
##   look=x,y,z,x,y,z,fov;... (from where to where, as own1, own2 ..)  mud=0.8  out=45 (metres gone from the drum)  crowd (twenty people)

const VIEWS: Dictionary[String, Array] = {
	"all": [Vector3(-0.6, 1.62, 8.6), Vector3(0.0, 1.0, -4.0), 78.0],
	"cars": [Vector3(-5.2, 1.62, 19.6), Vector3(0.6, 0.6, 12.8), 74.0],
	"cars_near": [Vector3(-4.6, 1.62, 8.6), Vector3(-5.2, 0.7, 13.0), 70.0],
	"cars_far": [Vector3(6.4, 1.62, 8.9), Vector3(5.6, 0.7, 13.0), 70.0],
	"caravan": [Vector3(-1.4, 1.62, -0.6), Vector3(0.1, 1.2, -5.0), 70.0],
	"caravan_door": [Vector3(-0.86, 1.62, -2.95), Vector3(-0.1, 1.15, -5.6), 70.0],
	"caravan_in": [Vector3(-1.05, 2.08, -4.55), Vector3(0.75, 1.15, -5.05), 72.0],
	"caravan_back": [Vector3(-0.60, 2.08, -4.65), Vector3(-0.75, 1.35, -6.0), 72.0],
	"switch": [Vector3(-0.98, 2.02, -4.62), Vector3(-0.15, 1.38, -4.35), 60.0],
	"kiosk": [Vector3(6.6, 1.62, 0.4), Vector3(8.5, 1.15, -3.2), 70.0],
	"kiosk_table": [Vector3(7.95, 1.62, -1.55), Vector3(8.35, 0.95, -2.9), 66.0],
	"kiosk_in": [Vector3(9.65, 1.62, -3.98), Vector3(7.95, 0.72, -3.42), 76.0],
	"screen": [Vector3(-5.8, 1.62, 1.6), Vector3(-7.5, 1.25, -3.4), 60.0],
	"horsebox_side": [Vector3(-5.35, 1.62, -5.3), Vector3(-7.7, 0.95, -4.9), 72.0],
	"finish": [Vector3(-2.7, 1.62, 6.9), Vector3(-6.4, 1.25, 5.1), 70.0],
	"time_box": [Vector3(-7.35, 1.62, 5.75), Vector3(-7.85, 0.86, 4.75), 56.0],
	"time_back": [Vector3(-8.2, 1.62, 3.75), Vector3(-7.75, 0.84, 4.65), 56.0],
	"drum": [Vector3(4.25, 1.55, -0.1), Vector3(3.5, 0.2, -1.6), 52.0],
	"roads": [Vector3(-4.6, 1.62, 2.6), Vector3(-2.8, 0.1, 0.8), 66.0],
	"ramp": [Vector3(0.0, 1.62, 6.4), Vector3(2.0, 0.05, 8.0), 66.0],
}
## Their light: from where the sun is, its colour and strength, the sky high and low, what the open sky gives, the fog.
const LIGHTS: Dictionary[String, Array] = {
	"day": [Vector3(-5, 6, 7), Color("fff0d8"), 1.55, Color(0.30, 0.46, 0.72), Color(0.66, 0.75, 0.83), Color(0.50, 0.56, 0.65), 0.55, 0.001],
	"fog": [Vector3(6, 3, 7), Color("ffe9cf"), 0.16, Color(0.60, 0.64, 0.67), Color(0.66, 0.68, 0.70), Color(0.70, 0.735, 0.765), 0.95, 0.030],
	"evening": [Vector3(-7, 1.7, 4), Color("ffb676"), 1.60, Color(0.24, 0.35, 0.55), Color(0.72, 0.62, 0.53), Color(0.42, 0.46, 0.55), 0.50, 0.002],
}

var _args: Dictionary[String, String] = {}
var _room: Node3D
var _view: SubViewport
var _camera: Camera3D


func _initialize() -> void:
	var plain: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		if parts.size() > 1 or arg in ["rate", "crowd"]:
			_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
		else:
			plain.append(arg)
	_args["to"] = plain[0] if plain.size() > 0 else "user://race_things"
	_args["size"] = plain[1] if plain.size() > 1 else "1920x1080"
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_args["to"])
	var size: PackedStringArray = _args["size"].split("x")
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_room = (load("res://game/places/race_things.tscn") as PackedScene).instantiate() as Node3D
	_view.add_child(_room)
	_camera = Camera3D.new()
	_camera.near = 0.03
	_camera.far = Places.reach(RaceDay.SITE)  # their yard is no place in the game: the player only ever sees them in the gravel pit, with the camera from there
	_camera.environment = _air(LIGHTS[_args.get("light", "day")])
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), _camera.environment, _view)
	_camera.environment.sdfgi_enabled = false       # as the track itself does
	_camera.environment.volumetric_fog_enabled = false
	_show()
	var views: PackedStringArray = _args.get("views", "" if _args.has("look") else ",".join(PackedStringArray(VIEWS.keys()))).split(",", false)
	for i: int in _args.get("look", "").split(";", false).size():
		views.append("own%d" % (i + 1))
	_set_up(views[0])
	await _frames(40)
	for view: String in views:
		_set_up(view)
		await _frames(10)
		if _args.has("rate"):
			await _rate(view)
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_jpg(_args["to"].path_join("%s%s.jpg" % [view, _args.get("tag", "")]), 0.90)
	print("RACE_THINGS_PICTURES OK %d" % views.size())
	quit(0)


func _air(of: Array) -> Environment:
	var sun := _room.get_node("Lights/Sun") as DirectionalLight3D
	sun.look_at_from_position(of[0] as Vector3, Vector3.ZERO, Vector3.UP)
	sun.light_color = of[1]
	sun.light_energy = of[2]
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = of[3]
	sky.sky_horizon_color = of[4]
	sky.ground_horizon_color = of[4]
	sky.ground_bottom_color = Color("4a4238")
	var air := Environment.new()
	air.background_mode = Environment.BG_SKY
	air.sky = Sky.new()
	air.sky.sky_material = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = of[5]
	air.ambient_light_energy = of[6]
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	air.ssao_enabled = true
	air.ssao_radius = 0.6
	air.fog_enabled = true
	air.fog_density = of[7]
	air.fog_light_color = of[4]
	air.fog_sky_affect = 1.0 if float(of[7]) > 0.01 else 0.0
	return air


## The things as they are in the middle of the day.
func _show() -> void:
	RaceThings.show_time(_room.get_node("Things/TimeBox") as Node3D, "0:58.4")
	RaceThings.set_lamp(_room.get_node("Things/TimeBox") as Node3D, "LampClear", 1.4)
	RaceThings.set_lamp(_room.get_node("Things/FinishA") as Node3D, "Eye", 1.2)
	RaceThings.set_drum(_room.get_node("Things/Drum") as Node3D, float(_args.get("out", "45")))
	RaceThings.set_picture(_room.get_node("Things/Horsebox") as Node3D, _list(), 1.0)
	RaceThings.set_ceiling(_room.get_node("Things/Caravan") as Node3D, true)
	RaceThings.set_mud(_room.get_node("Things"), float(_args.get("mud", "0.35")))
	if _args.has("mud"):
		for car: Node in _room.get_node("Cars").get_children():
			(car as RaceCar).mud = float(_args["mud"])
	(_room.get_node("Cars/Car2") as RaceCar).brake()
	if _args.has("crowd"):
		for i: int in 20:
			var body := (load("res://assets/models/auction_crowd_%d.glb" % (i % 8 + 1)) as PackedScene).instantiate() as Node3D
			_room.add_child(body)
			body.position = Vector3(-9.0 + 0.95 * i, 0, 10.4 + 0.5 * sin(i * 2.1))
			body.rotation.y = i * 1.3


## Something to throw on the sheet: names and times, written by hand here so that one sees how much of it can be read.
func _list() -> Texture2D:
	var paper := SubViewport.new()
	paper.size = Vector2i(1024, 768)
	paper.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var page := ColorRect.new()
	page.color = Color("16223a")
	page.size = Vector2(1024, 768)
	paper.add_child(page)
	var y: float = 40.0
	for line: Array in [["HEAT 3", "", 88], ["1  MICKE", "0:58.4", 72], ["2  ANKI", "0:59.1", 72], ["3  BENGAN", "1:01.7", 72], ["4  LILLEN", "1:04.0", 72], ["5  ROFFE", "", 72]]:
		for side: int in 2:
			var word := Label.new()
			word.text = line[side]
			word.add_theme_font_size_override("font_size", line[2])
			word.add_theme_color_override("font_color", Color("f2ead2"))
			word.position = Vector2(60 if side == 0 else 700, y)
			page.add_child(word)
		y += float(line[2]) * 1.45
	root.add_child(paper)
	return paper.get_texture()


func _set_up(view: String) -> void:
	var entry: Array = []
	if view.begins_with("own"):
		var n: PackedFloat64Array = _args["look"].split(";", false)[int(view.trim_prefix("own")) - 1].split_floats(",")
		entry = [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]]
	else:
		entry = VIEWS[view]
	_camera.fov = float(entry[2])
	_camera.look_at_from_position(entry[0] as Vector3, entry[1] as Vector3, Vector3.UP)


func _rate(view: String) -> void:
	var viewport: RID = _view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _frames(20)
	var start: int = Time.get_ticks_usec()
	var gpu := PackedFloat32Array()
	var cpu: float = 0.0
	for i: int in 60:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	var rate: float = 60.0e6 / float(Time.get_ticks_usec() - start)
	gpu.sort()
	print("RATE %s %s %s  %.1f pictures a second, graphics card %.2f ms (middle), %.2f at its best, processor %.2f ms, %d triangles, %d draws" % [view, _args["size"], _args.get("preset", "High"), rate, gpu[30], gpu[12], cpu / 60.0,
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
