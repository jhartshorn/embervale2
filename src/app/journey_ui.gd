extends RefCounted
## Shared materials, typography and focus for the front end and in-world pages.
const BODY := preload("res://assets/fonts/Barlow-Regular.ttf")
const DISPLAY := preload("res://assets/fonts/CrimsonText-Regular.ttf")
const INK := Color("0c201f")
const IVORY := Color("fff3db")
const GOLD := Color("ffda91")
const BRASS := Color("be995e")
const MUTED := Color("c0d1c8")
const BUTTON_SIZE := 26


static func surface(fill: Color, border: Color, padding: Vector2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = padding.x
	style.content_margin_right = padding.x
	style.content_margin_top = padding.y
	style.content_margin_bottom = padding.y
	return style


static func panel(padding := Vector2(26, 18)) -> StyleBoxFlat:
	var style := surface(Color("0b1c1bf5"), Color("b79b64bc"), padding)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 4)
	style.shadow_color = Color("040f0e7f")
	return style


static func menu_theme(scale: float) -> Theme:
	var theme := Theme.new()
	theme.default_font = BODY
	theme.default_font_size = roundi(BUTTON_SIZE * scale)
	theme.set_color("font_color", "Label", IVORY)
	theme.set_color("font_color", "Button", IVORY)
	theme.set_color("font_focus_color", "Button", GOLD)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", IVORY)
	theme.set_color("font_hover_pressed_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color("98aba2"))
	var padding := Vector2(16, 6)
	theme.set_stylebox("normal", "Button", surface(Color("203732ce"), Color("40534a80"), padding))
	theme.set_stylebox("hover", "Button", surface(Color("314942"), BRASS, padding))
	theme.set_stylebox("pressed", "Button", surface(Color("605138"), GOLD, padding))
	theme.set_stylebox("disabled", "Button", surface(Color("142624"), Color("34443c"), padding))
	var focus := surface(Color("d6a55226"), GOLD, padding)
	focus.border_width_left = 5
	theme.set_stylebox("focus", "Button", focus)
	var rail := surface(Color("081716"), Color.TRANSPARENT, Vector2(3, 0))
	theme.set_stylebox("scroll", "VScrollBar", rail)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", surface(BRASS, Color.TRANSPARENT, Vector2(3, 4)))
	return theme


# A swipe or the right stick can scroll the selection out of sight.
# Reveal it before accepting a potentially destructive command.
static func activate(button: Button) -> void:
	if button.disabled or not button.is_visible_in_tree(): return
	var content: Node = button
	while content.get_parent() != null:
		var scroll := content.get_parent() as ScrollContainer
		if scroll and content is Control:
			# follow_focus updates the scroll value immediately, then moves
			# the content on the next layout pass. Use the pending position.
			var center: Vector2 = button.get_global_rect().get_center() - content.global_position
			if not Rect2(Vector2(scroll.scroll_horizontal, scroll.scroll_vertical), scroll.size).has_point(center):
				scroll.ensure_control_visible(button)
				return
		content = content.get_parent()
	button.pressed.emit()


static func backdrop(parent: Control, title: bool) -> void:
	# Load only while the front end is open. Keep the field free of this texture.
	var painting := TextureRect.new()
	painting.texture = load("res://assets/ui/valley_dawn.png")
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(painting)
	painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0.0, 0.32, 0.57, 1.0])
	wash.gradient.colors = PackedColorArray([Color("071819a8"), Color("0718198a"),
		Color("07181900"), Color("07181900")]) if title else PackedColorArray([
			Color("071819c8"), Color("071819ab"), Color("0718198a"), Color("07181958")])
	if title and (parent.size.x < 900.0 or parent.size.y < 530.0):
		wash.gradient.offsets = PackedFloat32Array([0.0, 0.63, 0.84, 1.0])
		wash.gradient.colors = PackedColorArray([Color("071819e5"), Color("071819ce"),
			Color("07181900"), Color("07181900")])
	wash.width = 256
	wash.height = 1
	var shade := TextureRect.new()
	shade.texture = wash
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func rule(parent: Control, sun := false) -> void:
	var line := Control.new()
	line.custom_minimum_size.y = 24 if sun else 8
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	line.resized.connect(line.queue_redraw)
	line.draw.connect(func():
		var y := 19.0 if sun else 4.0
		var x := roundf(line.size.x * 0.5) if sun else 5.0
		var centre := Vector2(x, y)
		if sun:
			line.draw_arc(centre, 10, PI, TAU, 30, GOLD, 1.6, true)
			line.draw_arc(centre, 6, PI, TAU, 24, GOLD, 2.0, true)
			for i in range(1, 10):
				var ray := Vector2.LEFT.rotated(PI * i / 10.0)
				line.draw_line(centre + ray * 13, centre + ray * (16 if i % 2 == 0 else 19), GOLD, 1.5, true)
			line.draw_line(Vector2(0, y), Vector2(line.size.x, y), BRASS, 1.25)
			line.draw_line(centre + Vector2(-22, 4), centre + Vector2(22, 4), GOLD, 1.2)
		else:
			_diamond(line, centre, BRASS, 4)
			line.draw_line(centre + Vector2(10, 0), Vector2(line.size.x, y), Color("c6a36199"), 1)
	)


static func _diamond(item: CanvasItem, centre: Vector2, colour: Color, radius: float) -> void:
	item.draw_colored_polygon(PackedVector2Array([centre + Vector2.UP * radius, centre + Vector2.RIGHT * radius,
		centre + Vector2.DOWN * radius, centre + Vector2.LEFT * radius]), colour)


static func section(parent: Control, caption: String, scale: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var label := Label.new()
	label.text = caption.to_upper()
	var font := FontVariation.new()
	font.base_font = BODY
	font.spacing_glyph = 2
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_font_size_override("font_size", roundi(17 * scale))
	row.add_child(label)
	rule(row)


static func option(button: Button, bare: bool = false) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 48 if bare else 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not bare: return
	var inset := Vector2(36, 4)
	var normal := surface(Color.TRANSPARENT, Color.TRANSPARENT, inset)
	var hot := surface(Color("28413ce0"), Color.TRANSPARENT, inset)
	var selected := surface(Color("385044e0"), GOLD, inset)
	selected.border_width_left = 0
	selected.border_width_right = 0
	selected.set_corner_radius_all(0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hot)
	button.add_theme_stylebox_override("focus", selected)
	button.add_theme_stylebox_override("pressed", selected)
	button.draw.connect(func():
		if not button.has_focus(): return
		var centre := Vector2(17, roundf(button.size.y * 0.5))
		_diamond(button, centre, GOLD, 8)
		_diamond(button, centre, INK, 3)
	)
