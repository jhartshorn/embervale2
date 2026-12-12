extends ColorRect

const UI = preload("res://src/app/journey_ui.gd")


class Spinner extends Control:
	var angle := -PI * 0.5

	func _process(delta: float) -> void:
		angle = fposmod(angle + delta * TAU / 1.25, TAU)
		queue_redraw()

	func _draw() -> void:
		var centre := size * 0.5
		var radius := minf(size.x, size.y) * 0.39
		# A stationary compass rose inside a moving arc of light.
		draw_arc(centre, radius, 0, TAU, 64, Color("876f47"), 1.5, true)
		draw_arc(centre, radius, angle - 3.0, angle, 36, UI.BRASS, 2.5, true)
		draw_arc(centre, radius, angle - 1.7, angle, 24, UI.GOLD, 3.0, true)
		var tip := centre + Vector2.from_angle(angle) * radius
		draw_circle(tip, radius * 0.18, UI.GOLD, true, -1, true)
		draw_circle(tip, radius * 0.09, UI.IVORY, true, -1, true)
		for i in 8:
			var direction := Vector2.from_angle(i * TAU / 8.0)
			var side := direction.orthogonal() * radius * 0.19
			var point := centre + direction * radius * (0.65 if i % 2 == 0 else 0.43)
			draw_colored_polygon(PackedVector2Array([centre - side, point, centre + side]),
				UI.GOLD if i % 2 == 0 else UI.BRASS)
		draw_circle(centre, radius * 0.13, UI.INK, true, -1, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	color = Color("041312a8")
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.name = "JourneyLoadingPanel"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UI.panel(Vector2(28, 19)))
	centre.add_child(card)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	# Both Story Mode and the legacy loaders pass their scaled menu theme.
	var font_size := theme.default_font_size if theme != null else UI.BUTTON_SIZE
	var spinner := Spinner.new()
	spinner.name = "Spinner"
	spinner.custom_minimum_size = Vector2.ONE * maxi(42, roundi(font_size * 1.8))
	spinner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spinner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spinner)

	var message := Label.new()
	message.text = "Preparing your journey…"
	message.accessibility_live = AccessibilityServer.LIVE_POLITE
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message.add_theme_font_override("font", UI.DISPLAY)
	message.add_theme_font_size_override("font_size", font_size + 4)
	message.add_theme_color_override("font_color", UI.IVORY)
	row.add_child(message)


func wait_for_frame() -> void:
	# Let layout settle and present the modal before mounting the world. A
	# headless or minimised window can skip draws, but still processes frames.
	var tree := get_tree()
	await tree.process_frame
	if DisplayServer.get_name() != "headless" and DisplayServer.window_can_draw() and RenderingServer.is_render_loop_enabled():
		await RenderingServer.frame_post_draw
	await tree.process_frame
