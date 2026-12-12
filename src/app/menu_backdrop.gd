extends RefCounted
## One set of paintings follows the visible menu between the title canvas and
## the Survival HUD. The menu owns the nodes, so starting a game frees the art.
const TITLE := "Title"
const STORY := "Story"
const SURVIVAL := "Survival"
const PAINTINGS := {
	TITLE: "res://assets/ui/valley_dawn.png",
	STORY: "res://assets/ui/village_bridge.png",
	SURVIVAL: "res://assets/ui/turnip_twilight.png",
}
const FADE_SECONDS := 0.65

var _stack: Control
var _mode := ""
var _fade: Tween


func mount(parent: Control, mode: String) -> void:
	if not is_instance_valid(_stack):
		_stack = Control.new()
		_stack.name = "MenuBackdrop"
		_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(_stack)
		_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_add_painting(TITLE)
		if mode != TITLE:
			_add_painting(mode)
		else:
			_prepare(STORY)
			_prepare(SURVIVAL)
		_mode = mode
		return

	_stack.reparent(parent, false)
	if _mode == mode:
		return
	_mode = mode
	if not _stack.has_node(mode):
		_add_painting(mode).modulate.a = 0.0
	# A quick Back or a change of mode starts from the current blend. Keep
	# the title opaque underneath so a fade never exposes the clear colour.
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = _stack.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade.set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for layer: TextureRect in _stack.get_children():
		if layer.name != TITLE:
			_fade.tween_property(layer, "modulate:a", 1.0 if layer.name == mode else 0.0, FADE_SECONDS)


func _prepare(mode: String) -> void:
	# Decode while the title is up, so the first button press can start the
	# fade immediately. Opening a mode straight away can still load it above.
	var path: String = PAINTINGS[mode]
	if ResourceLoader.load_threaded_request(path) != OK: return
	var stack := _stack
	var tree := stack.get_tree()
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	var painting := ResourceLoader.load_threaded_get(path) as Texture2D
	if is_instance_valid(stack) and stack == _stack and not stack.has_node(mode) and painting:
		_add_painting(mode, painting).modulate.a = 0.0


func _add_painting(mode: String, texture: Texture2D = null) -> TextureRect:
	var painting := TextureRect.new()
	painting.name = mode
	painting.texture = texture if texture else load(PAINTINGS[mode])
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_child(painting)
	painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return painting
