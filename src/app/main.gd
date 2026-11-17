extends Node

func _ready() -> void:
	var background = ColorRect.new()
	background.color = Color("18241f")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var title = Label.new()
	title.text = "EMBERVALE 2\nThe roads remember."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.add_theme_font_size_override("font_size", 36)
	background.add_child(title)
