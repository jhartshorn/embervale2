extends SceneTree

const Router = preload("res://src/input/router.gd")
const Glyphs = preload("res://src/input/glyphs.gd")

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)


func _run() -> void:
	var router := Router.new()
	# Exercise Android prompt policy on the Mac without connecting a device.
	router._controller_first = true
	router.active_device = -1
	router.set_emulation(false)
	var back := InputEventKey.new()
	back.physical_keycode = KEY_ESCAPE
	back.pressed = true
	_check(router.uses_controller() and router.parse(back, true) == "ui_cancel" and router.uses_controller(),
		"Android Back keeps gamepad prompts active")
	_check(not router.accept_system_back(router.last_system_back_ms + 1), "Back key and OS callback count once")
	router.last_system_back_ms = Time.get_ticks_msec()
	_check(router.parse(back, false).is_empty(), "the OS callback also suppresses the duplicate key")
	var pointer := InputEventMouseButton.new()
	pointer.button_index = MOUSE_BUTTON_LEFT
	pointer.pressed = true
	router.parse(pointer, true)
	_check(router.uses_controller(), "menu clicks keep the handheld layout")

	var label := Label.new()
	label.add_theme_font_override("font", Glyphs.FONT)
	label.add_theme_font_size_override("font_size", 26)
	root.add_child(label)
	Glyphs.prompt(label, "A  Select     B  Back", true)
	var layer := label.get_node("BindingGlyphs") as Glyphs
	_check(layer._caps == ["A", "B"] and layer._pads == [true, true], "Select is a caption after A")
	_check(layer.mouse_filter == Control.MOUSE_FILTER_IGNORE and label.text == "A  Select     B  Back",
		"glyphs leave accessibility text and touch controls intact")
	router.profile = "south_b"
	Glyphs.prompt(label, router.hint("ui_accept") + "  Select", true)
	_check(layer._caps == ["B"], "south-B profile uses B for confirmation")
	router.settings.joy = {"interact": JOY_BUTTON_DPAD_DOWN, "ready": JOY_BUTTON_A}
	Glyphs.prompt(label, router.hint("ui_accept") + "  Select", true)
	_check(layer._caps == ["▼"], "remapped confirmation uses the directional pad")
	for code in JOY_BUTTON_MAX:
		var name := router._button_hint(code)
		Glyphs.prompt(label, name + "  Confirm", true)
		_check(layer._caps == [name], "render registered or numbered button " + name)
	Glyphs.prompt(label, "Left stick  Pan    ·    R2 / L2  Zoom    ·    Start  Pause", true)
	_check(layer._caps == ["Left stick", "R2", "L2", "Start"], "map controls render together")
	Glyphs.plain(label, "A  place to rest")
	_check(layer._caps.is_empty(), "notice prose does not become a keycap")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size.x = 780
	for row in router.control_reference(true):
		Glyphs.control_reference(label, row)
		_check(layer._pads.has(false) and layer._pads.has(true), "both layouts shown for " + row)
		if row.begins_with("Journal"):
			_check(layer._caps == ["J", "Start"] and layer._paragraph.get_line_count() == 1
				and layer._paragraph.get_line_object_rect(0, 1).position.x >= label.size.x * 0.65,
				"the controller column shows the pause binding for Journal")
	router._controller_first = false
	router.parse(back, true)
	Glyphs.prompt(label, router.hint("primary") + " Quick", router.uses_controller())
	_check(layer._caps == ["X", "LMB"] and layer._pads == [false, false], "desktop keyboard and mouse return")

	var button := Button.new()
	root.add_child(button)
	Glyphs.binding(button, "Pause / Back", "I", false)
	_check(button.get_node("BindingGlyphs")._caps == ["I"], "Pause and Back are names in the keyboard binding list")
	Glyphs.binding(button, "Guard key", "Tab", false)
	_check(button.get_node("BindingGlyphs")._caps == ["Tab"], "only the binding becomes a keycap")
	Glyphs.button(button, "B  Back", true)
	_check(button.get_node("BindingGlyphs")._caps == ["B"] and button.text == "B  Back",
		"button retains its text after switching layouts")

	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2.ZERO
	label.size.x = 185
	label.add_theme_font_size_override("font_size", 34)
	Glyphs.prompt(label, "A  Select     B  Back", true)
	await process_frame
	_check(layer._paragraph.get_line_count() == 2 and layer._paragraph.get_line_objects(1) == [1],
		"large captions wrap together with their glyphs")
	_check(label.size.y >= layer._paragraph.get_size().y, "wrapped glyphs fit the host")
	print("GLYPHS_RESULT ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
