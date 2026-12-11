extends PanelContainer

const Glyphs = preload("res://src/input/glyphs.gd")
const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK = Color("f0ecdb")
const LOW_RESOURCE = Color("b0bcb1")
const FOCUS = Color("c9de92")
const MANA = Color("89d4f1")

var framed := true
var controller := false
var _special_cost := 0
var _last_controller := false
var resource_title: Label
var meter: ProgressBar
var quick_control: Label
var special_control: Label
var last_scale := 0.0
var special_available := true


func _ready() -> void:
	name = "CombatHud"
	mouse_filter = MOUSE_FILTER_IGNORE
	if framed:
		add_theme_stylebox_override("panel", _style(Color("0b1b1af0"), Color("c7a467ab"), Vector2(12, 7)))
	else:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var layout := VBoxContainer.new()
	layout.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 4)
	add_child(layout)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	layout.add_child(row)
	resource_title = _label(row)
	resource_title.name = "ResourceTitle"
	meter = ProgressBar.new()
	meter.name = "ResourceMeter"
	meter.mouse_filter = MOUSE_FILTER_IGNORE
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(90, 10)
	meter.size_flags_horizontal = SIZE_EXPAND_FILL
	meter.size_flags_vertical = SIZE_SHRINK_CENTER
	meter.add_theme_stylebox_override("background", _style(Color("1c3432"), Color("718e83")))
	meter.draw.connect(_draw_threshold)
	row.add_child(meter)
	var bindings := HBoxContainer.new()
	bindings.mouse_filter = MOUSE_FILTER_IGNORE
	bindings.add_theme_constant_override("separation", 17)
	layout.add_child(bindings)
	quick_control = _label(bindings)
	quick_control.name = "QuickAttackBinding"
	special_control = _label(bindings)
	special_control.name = "SpecialAttackBinding"


func update_status(calling: String, value: int, maximum: int, quick_hint: String, special_hint: String,
		special_cost: int, text_scale: float) -> void:
	var mage := calling == "Mage"
	var title := "Mana" if mage else "Focus"
	if resource_title.text != title:
		resource_title.text = title
		var colour := MANA if mage else FOCUS
		resource_title.add_theme_color_override("font_color", colour)
		meter.add_theme_stylebox_override("fill", _style(colour, colour))
	if _special_cost != special_cost or meter.max_value != maximum:
		meter.max_value = maximum
		_special_cost = special_cost
		meter.queue_redraw()
	if meter.value != value: meter.value = value
	var quick := "%s Quick" % quick_hint
	var special := "%s Special" % special_hint
	var changed := controller != _last_controller or last_scale != text_scale
	if last_scale != text_scale:
		last_scale = text_scale
		resource_title.add_theme_font_size_override("font_size", roundi(20.0 * text_scale))
		for label in [quick_control, special_control]:
			label.add_theme_font_size_override("font_size", roundi(18.0 * text_scale))
	if special_available != (value >= special_cost):
		special_available = value >= special_cost
		special_control.add_theme_color_override("font_color", INK if special_available else LOW_RESOURCE)
		meter.queue_redraw()
		changed = true
	if changed or quick_control.text != quick: Glyphs.prompt(quick_control, quick, controller)
	if changed or special_control.text != special: Glyphs.prompt(special_control, special, controller)
	_last_controller = controller


# The same notch shows exactly when the special attack becomes available again.
func _draw_threshold() -> void:
	if _special_cost <= 0 or _special_cost >= meter.max_value: return
	var x := roundf(meter.size.x * _special_cost / meter.max_value)
	var top := Vector2(x, -1)
	var bottom := Vector2(x, meter.size.y + 1)
	meter.draw_line(top, bottom, Color("0b1b1a"), 4)
	meter.draw_line(top, bottom, Color("ffda89") if special_available else Color("e8946b"), 2)


func _label(parent: Container) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_color_override("font_color", INK)
	parent.add_child(label)
	return label


func _style(fill: Color, border: Color, padding := Vector2.ZERO) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	for side in [SIDE_LEFT, SIDE_RIGHT]: style.set_content_margin(side, padding.x)
	for side in [SIDE_TOP, SIDE_BOTTOM]: style.set_content_margin(side, padding.y)
	return style
