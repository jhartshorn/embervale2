extends Control
## Inline, resolution-independent input hints. Keep the actual binding names on
## the host Label/Button for accessibility and focus. TextParagraph reserves each
## cap's real advance and places it alongside the text, including on wrapped lines.

const FACE := {"A": Color("96e6bb"), "B": Color("ffa58e"), "X": Color("96d5ff"), "Y": Color("ffda7d")}
const PAD := {"▲": Vector2.UP, "▼": Vector2.DOWN, "◀": Vector2.LEFT, "▶": Vector2.RIGHT}
const INK := Color("0a1b19")
const IVORY := Color("f5efda")
const GOLD := Color("ebc57c")
const FONT := preload("res://assets/fonts/Barlow-Regular.ttf")
const BUTTON_COLORS := {
	BaseButton.DRAW_NORMAL: "font_color", BaseButton.DRAW_HOVER: "font_hover_color",
	BaseButton.DRAW_PRESSED: "font_pressed_color", BaseButton.DRAW_DISABLED: "font_disabled_color",
	BaseButton.DRAW_HOVER_PRESSED: "font_hover_pressed_color",
}

static var _binding := RegEx.create_from_string(r"(^| *· +| {4,}| / | or )((?:Left|Right) stick|Arrow keys|Button \d+|\S+)")

var _paragraph := TextParagraph.new()
var _caps: Array[String] = []
var _pads: Array[bool] = []
var _colors := {}
var _initial_min := Vector2.ZERO
var _source := ""
var _pad := false
enum Format { PROMPT, PLAIN, REFERENCE, SHORTCUT, BINDING }
var _format := Format.PROMPT
var _columns := false


static func prompt(label: Label, text: String, controller: bool) -> void:
	_set_prompt(label, text, controller)


static func plain(label: Label, text: String) -> void:
	_set_prompt(label, text, false, Format.PLAIN)


static func button(target: Button, text: String, controller: bool) -> void:
	_set_prompt(target, text, controller)


# Keep the button's accessible action name separate from the active shortcut.
static func shortcut(target: Button, binding: String, controller: bool) -> void:
	_set_prompt(target, binding + "  " + target.text, controller, Format.SHORTCUT)


static func control_reference(label: Label, row: String) -> void:
	_set_prompt(label, row, false, Format.REFERENCE)


static func binding(target: Control, caption: String, key: String, controller: bool) -> void:
	_set_prompt(target, "%s  ·  %s" % [caption, key], controller, Format.BINDING)


static func _set_prompt(host: Control, text: String, controller: bool, format := Format.PROMPT) -> void:
	var layer := host.get_node_or_null("BindingGlyphs")
	if not layer:
		layer = new()
		layer.name = "BindingGlyphs"
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer._initial_min = host.custom_minimum_size
		if host is Label:
			host.self_modulate = Color.TRANSPARENT
		else:
			for key in BUTTON_COLORS.values() + ["font_focus_color"]:
				layer._colors[key] = host.get_theme_color(key)
				host.add_theme_color_override(key, Color.TRANSPARENT)
			host.draw.connect(layer.queue_redraw)
		host.add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		host.resized.connect(layer._fit)
		host.theme_changed.connect(layer._shape)
	elif layer._source == text and layer._pad == controller and layer._format == format:
		return
	layer._source = text
	layer._pad = controller
	layer._format = format
	if format != Format.SHORTCUT: host.text = text
	layer._shape()


func _shape() -> void:
	var host := get_parent() as Control
	_paragraph.clear()
	_caps.clear()
	_pads.clear()
	var font := host.get_theme_font("font")
	var px := host.get_theme_font_size("font_size")
	var cap_height := maxf(20.0, roundf(px * 1.16))
	# Hints are grouped by the same spaces and dividers used in the accessible
	# text. Only treat the binding part as input, never words in the caption.
	if _format == Format.PLAIN:
		_paragraph.add_string(_source, font, px)
		_fit()
		return
	var end := 0
	var controller_start := _source.rfind(" / ") + 3
	for token in _binding.search_all(_source):
		var key := token.get_string(2)
		var at := token.get_start(2)
		var pad := at >= controller_start if _format == Format.REFERENCE else _pad
		if _format in [Format.REFERENCE, Format.BINDING] and at < _source.find("·"): continue
		if pad and not (key in FACE or key in PAD or key in ["Start", "Select", "Left stick",
				"Right stick", "Stick", "L1", "R1", "L2", "R2", "L3", "R3"] or key.begins_with("Button ")):
			continue
		if not pad and not _keyboard_key(key): continue
		_paragraph.add_string(_caption_run(end, at - end), font, px)
		_paragraph.add_object(_caps.size(), Vector2(width(key, cap_height, pad), cap_height))
		_caps.append(key)
		_pads.append(pad)
		end = token.get_end(2)
	_paragraph.add_string(_caption_run(end), font, px)
	_fit()


# Wrap between prompts instead of leaving a button alone at a line end.
func _caption_run(start: int, length := -1) -> String:
	var run := _source.substr(start, length)
	if _columns:
		if start == 0: return run.get_slice("·", 0).strip_edges() + "\t"
		if start == _source.rfind(" / "): return "\t"
	if start == 0 or not run.begins_with(" "): return run
	var caption := run.lstrip(" ")
	var spaces := run.length() - caption.length()
	if spaces >= 4: return run
	return "\u00a0".repeat(spaces) + caption


static func _keyboard_key(key: String) -> bool:
	return key in ["WASD", "Arrow keys", "arrows", "Arrows", "Esc", "PgUp", "PgDn", "LMB", "RMB",
		"=", "+", "−", "-", "[", "]"] or OS.find_keycode_from_string(key) != KEY_NONE


func _fit() -> void:
	var host := get_parent() as Control
	# Keep a third of the line for the longest controller path (Start → Journal).
	# At compact sizes keep the separators and allow natural wrapping instead.
	var columns := _format == Format.REFERENCE and host.size.x >= host.get_theme_font_size("font_size") * 25.0
	if _columns != columns:
		_columns = columns
		_shape()
		return
	if _columns:
		_paragraph.tab_align(PackedFloat32Array([floorf(host.size.x * 0.38), floorf(host.size.x * 0.29)]))
	var padding := host.get_theme_stylebox("normal").get_minimum_size() if host is Button else Vector2.ZERO
	var wrap: bool = host.autowrap_mode != TextServer.AUTOWRAP_OFF
	_paragraph.width = maxf(1, host.size.x - padding.x) if wrap and host.size.x > padding.x else -1
	_paragraph.alignment = host.alignment if host is Button else host.horizontal_alignment
	var measured := _paragraph.get_size().ceil() + padding
	var minimum := host.custom_minimum_size
	minimum.y = maxf(measured.y, _initial_min.y)
	if not wrap: minimum.x = maxf(measured.x, _initial_min.x)
	if host.custom_minimum_size != minimum: host.custom_minimum_size = minimum
	queue_redraw()


func _draw() -> void:
	var host := get_parent() as Control
	var color := host.get_theme_color("font_color")
	var x := 0.0
	var available := size.x
	if host is Button:
		var style := host.get_theme_stylebox("normal")
		x = style.get_margin(SIDE_LEFT)
		available -= style.get_minimum_size().x
		var mode: int = host.get_draw_mode()
		color = _colors[BUTTON_COLORS[mode]]
		if mode == BaseButton.DRAW_NORMAL and host.has_focus(): color = _colors.font_focus_color
	var extent := _paragraph.get_size()
	if _paragraph.width < 0:
		if _paragraph.alignment == HORIZONTAL_ALIGNMENT_CENTER: x += (available - extent.x) * 0.5
		elif _paragraph.alignment == HORIZONTAL_ALIGNMENT_RIGHT: x += available - extent.x
	var origin := Vector2(x, (size.y - extent.y) * 0.5).round()
	_paragraph.draw(get_canvas_item(), origin, color)
	for line in _paragraph.get_line_count():
		for key in _paragraph.get_line_objects(line):
			var rect := _paragraph.get_line_object_rect(line, key)
			draw_glyph(self, origin + rect.position, _caps[key], rect.size.y, _pads[key])


static func _caption(hint: String) -> String:
	return {"Escape": "Esc", "BracketLeft": "[", "BracketRight": "]", "Left stick": "L",
		"Right stick": "R", "Stick": "L", "Arrow keys": "Arrows", "arrows": "Arrows"}.get(hint, hint.trim_prefix("Button "))


static func width(hint: String, height: float, controller: bool) -> float:
	if controller:
		if hint in ["Select", "Start"]: return roundf(height * 1.34)
		if hint in ["L1", "R1", "L2", "R2"]: return roundf(height * 1.38)
		if not hint.begins_with("Button "): return height
	var label := _caption(hint)
	var advance := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(height * 0.66)).x
	return maxf(height, ceilf(advance + height * 0.45))


static func draw_glyph(canvas: CanvasItem, top_left: Vector2, hint: String, height: float, controller: bool) -> void:
	var h := height
	var rect := Rect2(top_left.round(), Vector2(width(hint, h, controller), h))
	var c := rect.get_center()
	if controller and hint in PAD:
		for arm: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			var side := arm.orthogonal()
			var tip := c + arm * h * 0.5
			var color := GOLD if arm == PAD[hint] else Color("657876")
			canvas.draw_colored_polygon(PackedVector2Array([tip - side * h * 0.16, tip + side * h * 0.16,
				tip + side * h * 0.16 - arm * h * 0.28, c + arm * h * 0.05, tip - side * h * 0.16 - arm * h * 0.28]), color)
		return
	var caption := _caption(hint)
	var font_size := roundi(h * 0.66)
	if controller and (hint in FACE or hint in ["Left stick", "Right stick", "Stick", "L3", "R3"]):
		var face: Color = FACE.get(hint, IVORY)
		canvas.draw_circle(c, h * 0.50, INK, true, -1, true)
		canvas.draw_circle(c, h * 0.47, face.darkened(0.34), true, -1, true)
		c.y -= h * 0.035
		canvas.draw_circle(c, h * 0.43, face, true, -1, true)
		if hint in FACE:
			font_size = roundi(h * 0.77)
		else:
			canvas.draw_circle(c, h * 0.38, INK, false, 1.25, true)
			if caption.length() > 1: font_size = roundi(h * 0.48)
	else:
		var box := StyleBoxFlat.new()
		box.bg_color = IVORY
		box.border_color = Color("a5a38a")
		box.border_width_bottom = maxi(2, roundi(h * 0.08))
		box.set_corner_radius_all(roundi(h * 0.18))
		var system := controller and hint in ["Select", "Start"]
		if system:
			box.set_corner_radius_all(roundi(h * 0.38))
		elif controller and hint in ["L1", "R1", "L2", "R2"]:
			if hint.ends_with("2"): box.bg_color = GOLD
			if hint.begins_with("L"): box.corner_radius_top_left = roundi(h * 0.46)
			else: box.corner_radius_top_right = roundi(h * 0.46)
		canvas.draw_style_box(box, rect.grow_individual(0, -h * 0.08, 0, -h * 0.08))
		if system:
			var stroke := maxf(1.5, roundf(h * 0.075))
			if hint == "Start":
				for i in [-1, 0, 1]:
					var p := c + Vector2(0, h * i * 0.145).round()
					canvas.draw_line(p - Vector2(h * 0.26, 0), p + Vector2(h * 0.26, 0), INK, stroke)
			else:
				var back := Rect2(c - Vector2(0.15, 0.22) * h, Vector2(0.44, 0.30) * h)
				var front := Rect2(c - Vector2(0.29, 0.08) * h, back.size)
				canvas.draw_rect(back, INK, false, stroke)
				canvas.draw_rect(front, IVORY)
				canvas.draw_rect(front, INK, false, stroke)
			return
		c.y -= 0.04 * h
	var baseline := (FONT.get_ascent(font_size) - FONT.get_descent(font_size)) * 0.5
	var pos := Vector2(rect.position.x, c.y + baseline).round()
	canvas.draw_string_outline(FONT, pos, caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, 1, INK)
	canvas.draw_string(FONT, pos, caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, INK)
