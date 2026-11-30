extends PanelContainer

const FONT = preload("res://assets/fonts/Barlow-Regular.ttf")
const INK = Color("f0ecdb")
const LOW_RESOURCE = Color("aebdb2")
const FOCUS = Color("c7d487")
const MANA = Color("91c8ec")

var framed := true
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
		add_theme_stylebox_override("panel", _style(Color(0.062, 0.092, 0.078, 0.91), Color("69786a"), Vector2(9, 5)))
	else:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var layout := VBoxContainer.new()
	layout.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 1)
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
	meter.custom_minimum_size = Vector2(86, 8)
	meter.size_flags_horizontal = SIZE_EXPAND_FILL
	meter.size_flags_vertical = SIZE_SHRINK_CENTER
	meter.add_theme_stylebox_override("background", _style(Color("202e28"), Color("879d92")))
	row.add_child(meter)
	var bindings := HBoxContainer.new()
	bindings.mouse_filter = MOUSE_FILTER_IGNORE
	bindings.add_theme_constant_override("separation", 10)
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
	if meter.max_value != maximum: meter.max_value = maximum
	if meter.value != value: meter.value = value
	var quick := "%s Quick" % quick_hint
	var special := "%s Special" % special_hint
	if quick_control.text != quick: quick_control.text = quick
	if special_control.text != special: special_control.text = special
	if special_available != (value >= special_cost):
		special_available = value >= special_cost
		special_control.add_theme_color_override("font_color", INK if special_available else LOW_RESOURCE)
	if last_scale == text_scale: return
	last_scale = text_scale
	resource_title.add_theme_font_size_override("font_size", roundi(20.0 * text_scale))
	for label in [quick_control, special_control]:
		label.add_theme_font_size_override("font_size", roundi(18.0 * text_scale))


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
