class_name SceneChange
extends CanvasLayer
## From the start screen into a playthrough and back, behind a black card. The old scene is gone before the new one is built, and the card stays until the
## new one has been drawn, so there is never an empty picture between them.

const START := "res://game/start/start_screen.tscn"
const GARAGE := "res://game/garage/garage.tscn"
const DARK := Color("0b0d10")
const FADE_OUT := 0.45
const FADE_IN := 0.8
const WORDS_IN := 0.25
const SETTLE := 6      ## frames the new scene is drawn behind the card
const BY_NAME := &"SceneChange"

var _card: ColorRect
var _words: Label
var _is_done: bool = false
var _leaving: Node           ## the scene that is on its way out
var _next: Array = []        ## what was asked for while this went on: the new scene can want to leave before the card has gone


## Leave `from` for the scene in the file. `words` stand on the card meanwhile. `between` is called when the old scene is gone and the new one
## is read, before it is made. Asked again by the scene that is on its way out, nothing happens. Asked by the new one, it is done as soon as it can be.
static func go(from: Node, scene: String, words: String = "", between: Callable = Callable()) -> void:
	var tree: SceneTree = from.get_tree()
	if is_on(tree):
		var on := tree.root.get_node(NodePath(BY_NAME)) as SceneChange
		if on._leaving != from and on._next.is_empty():
			on._next = [from, scene, words, between]
		return
	var change := SceneChange.new()
	change.name = BY_NAME
	tree.root.add_child(change)
	change._run(from, scene, words, between)


static func is_on(tree: SceneTree) -> bool:
	return tree.root.has_node(NodePath(BY_NAME))


## Begin to read a scene while nobody waits for it.
static func have_ready(scene: String) -> void:
	if not ResourceLoader.has_cached(scene) and ResourceLoader.load_threaded_get_status(scene) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(scene)


func _init() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_card = ColorRect.new()
	_card.color = DARK
	_card.modulate.a = 0.0
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	_words = Label.new()
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_override("font", PaperTheme.hand_font())
	_words.add_theme_font_size_override("font_size", 40)
	_words.add_theme_color_override("font_color", PaperTheme.PAPER)
	_words.add_theme_constant_override("line_spacing", 12)
	_words.modulate.a = 0.0
	_card.add_child(_words)


## Nobody presses anything in what is on its way out.
func _input(_event: InputEvent) -> void:
	if not _is_done:
		get_viewport().set_input_as_handled()


func _run(from: Node, scene: String, words: String, between: Callable) -> void:
	await _change(from, scene, words, between)
	while not _next.is_empty():
		var next: Array = _next
		_next = []
		if is_instance_valid(next[0]):
			await _change(next[0] as Node, str(next[1]), str(next[2]), next[3] as Callable)
	queue_free()


## Returns when the card has gone, or when somebody wants to go on already.
func _change(from: Node, scene: String, words: String, between: Callable) -> void:
	var tree: SceneTree = get_tree()
	_leaving = from
	_is_done = false
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	have_ready(scene)
	_words.text = words
	_words.modulate.a = 0.0
	var out: Tween = create_tween()
	out.tween_property(_card, "modulate:a", 1.0, maxf(FADE_OUT * (1.0 - _card.modulate.a), 0.01)).set_trans(Tween.TRANS_SINE)
	if words != "":
		out.tween_property(_words, "modulate:a", 1.0, WORDS_IN)
	await out.finished
	from.get_parent().remove_child(from)
	from.queue_free()
	_leaving = null
	for i: int in 2:
		await tree.process_frame
	while ResourceLoader.load_threaded_get_status(scene) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	var packed: PackedScene = (ResourceLoader.load_threaded_get(scene) if ResourceLoader.load_threaded_get_status(scene) == ResourceLoader.THREAD_LOAD_LOADED
			else load(scene)) as PackedScene
	if between.is_valid():
		between.call()
	var next: Node = packed.instantiate()
	tree.root.add_child(next)
	tree.current_scene = next
	for i: int in SETTLE:
		await tree.process_frame
	if not _next.is_empty():
		return
	_is_done = true
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back: Tween = create_tween()
	if words != "":
		back.tween_property(_words, "modulate:a", 0.0, WORDS_IN)
	back.tween_property(_card, "modulate:a", 0.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	while back.is_running() and _next.is_empty():
		await tree.process_frame
	back.kill()
