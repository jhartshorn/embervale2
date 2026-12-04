extends ColorRect

func _ready() -> void:
	color = Color("101918")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message := Label.new()
	message.text = "Preparing your journey…"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func wait_for_frame() -> void:
	var tree := get_tree()
	# Let a frame finish drawing the message before world setup blocks the main thread.
	await tree.process_frame
	await tree.process_frame
