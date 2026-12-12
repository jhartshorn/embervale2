extends RefCounted
## Shared between the title, standalone settings and the two pause menus.
const Preferences := preload("res://src/input/preferences.gd")
const UI := preload("res://src/app/journey_ui.gd")


class VolumeRow extends HBoxContainer:
	var slider := HSlider.new()
	var minus: Button
	var plus: Button
	var dragging := false
	var pending_save := false
	var save: Callable

	func configure(title: String, key: String, settings: Dictionary, save_changes: Callable,
			add_button: Callable) -> void:
		save = save_changes
		add_theme_constant_override("separation", 10)
		var scale := float(settings.get("text_scale", 1.0))
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio = 1.2 * scale
		label.add_theme_font_size_override("font_size", roundi(30 * scale))
		add_child(label)
		minus = add_button.call(self, "−", func(): slider.value -= 0.1)
		add_child(slider)
		plus = add_button.call(self, "+", func(): slider.value += 0.1)
		for button: Button in [minus, plus]:
			button.custom_minimum_size = Vector2(72, maxf(48, button.custom_minimum_size.y))
			button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.tooltip_text = ("Decrease " if button == minus else "Increase ") + title.to_lower()
			button.accessibility_name = button.tooltip_text

		slider.name = title.to_pascal_case() + "Slider"
		slider.accessibility_name = title
		slider.focus_mode = Control.FOCUS_NONE
		slider.scrollable = false
		slider.custom_minimum_size = Vector2(96, 48)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_FILL
		slider.add_theme_stylebox_override("slider", UI.surface(Color("405650"), UI.MUTED, Vector2(0, 4)))
		for style in ["grabber_area", "grabber_area_highlight"]:
			slider.add_theme_stylebox_override(style, UI.surface(UI.GOLD, UI.GOLD, Vector2(0, 4)))
		slider.add_theme_icon_override("grabber", _knob(UI.GOLD))
		slider.add_theme_icon_override("grabber_highlight", _knob(UI.IVORY))
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = settings.get(key, Preferences.DEFAULTS[key])
		_refresh_label(label, title)
		slider.value_changed.connect(func(value: float):
			_refresh_label(label, title)
			settings[key] = value
			pending_save = true
			if not dragging: _flush())
		# Preview continuously without writing a preferences file for every
		# pixel. Also finish a drag interrupted by Back or a page rebuild.
		slider.drag_started.connect(func(): dragging = true)
		slider.drag_ended.connect(func(_changed: bool):
			dragging = false
			_flush())
		tree_exiting.connect(_flush)

	func _refresh_label(label: Label, title: String) -> void:
		var percent := "%d%%" % roundi(100 * slider.value)
		label.text = title + " · " + percent
		for button in [minus, plus]:
			button.accessibility_description = "Muted" if slider.value == 0.0 else percent

	func _knob(colour: Color) -> GradientTexture2D:
		var knob := GradientTexture2D.new()
		knob.width = 24
		knob.height = 24
		knob.fill = GradientTexture2D.FILL_RADIAL
		knob.fill_from = Vector2(0.5, 0.5)
		knob.fill_to = Vector2(1, 0.5)
		knob.gradient = Gradient.new()
		knob.gradient.offsets = PackedFloat32Array([0, 0.50, 0.58, 0.71, 0.79, 0.91, 1.0])
		knob.gradient.colors = PackedColorArray([colour, colour, UI.INK, UI.INK, colour, colour, Color.TRANSPARENT])
		return knob

	func _flush() -> void:
		if pending_save and save.is_valid():
			pending_save = false
			save.call()


static func build(column: Control, settings: Dictionary, save: Callable, add_button: Callable,
		audio: Node = null) -> Button:
	var effects := VolumeRow.new()
	column.add_child(effects)
	effects.configure("Sound effects", "volume", settings, save, add_button)
	if audio != null: effects.slider.value_changed.connect(audio.set_volume)
	var music := VolumeRow.new()
	column.add_child(music)
	music.configure("Music", "music_volume", settings, save, add_button)
	return effects.minus


static func save_warning(column: Control) -> Label:
	var notice := Label.new()
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.text = "Could not save settings. Changes apply for this session."
	notice.add_theme_color_override("font_color", UI.GOLD)
	notice.hide()
	column.add_child(notice)
	notice.visibility_changed.connect(_reveal_adjustment.bind(notice))
	return notice


static func _reveal_adjustment(notice: Label) -> void:
	if not notice.is_visible_in_tree(): return
	# Wait for the notice to wrap before revealing the displaced slider.
	await notice.get_tree().process_frame
	if not is_instance_valid(notice) or not notice.is_visible_in_tree(): return
	var focused := notice.get_viewport().gui_get_focus_owner()
	if focused == null or not focused.get_parent() is VolumeRow: return
	var scroll := notice.get_parent()
	while scroll and not scroll is ScrollContainer: scroll = scroll.get_parent()
	if scroll and scroll.is_ancestor_of(focused):
		scroll.ensure_control_visible.call_deferred(focused.get_parent())


# Move vertically from the edge of the current row, skipping the other
# stepper. Left and Right already give access to both changes.
static func row_edge(focused: Control, direction: int) -> Control:
	if not focused.get_parent() is VolumeRow: return focused
	var row := focused.get_parent() as VolumeRow
	return row.minus if direction < 0 else row.plus


static func adjust(focused: Control, direction: int) -> bool:
	if focused == null or not focused.get_parent() is VolumeRow: return false
	var row := focused.get_parent() as VolumeRow
	var button := row.minus if direction < 0 else row.plus
	UI.activate(button)
	button.grab_focus()
	return true
