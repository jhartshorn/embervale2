extends VBoxContainer
## A temporary view of the atlas. Keep the original sheet (including its
## pan, zoom, inspected symbol and journal return path) alive underneath.

const Atlas := preload("res://src/app/authored_atlas.gd")
const UI := preload("res://src/app/journey_ui.gd")

class TravelMap extends Atlas:
	signal picked(index: int)

	var places: Array[Dictionary] = []
	var selection := 0

	func chart_sheet() -> Rect2:
		return Rect2(Vector2.ZERO, size).grow(-8)

	func map_area() -> Rect2:
		# Keep every destination on the same sheet, with room for the
		# selection ring even at the end of a long, narrow trail.
		var sheet := chart_sheet()
		if not sheet.has_area(): return Rect2()
		var bounds := exploration.bounds()
		for site in places: bounds = bounds.expand(site.point)
		var available := (sheet.size - Vector2.ONE * 52).max(Vector2.ONE)
		var metres := maxf(bounds.size.x / available.x, bounds.size.y / available.y)
		var span := sheet.size * metres
		return Rect2(bounds.get_center() - span * 0.5, span)

	func _draw_landmarks(sheet: Rect2, projection: Transform2D) -> void:
		_markers.clear()
		var player := projection * player_point
		var target: Vector2 = player if places[selection].here else projection * places[selection].point
		var occupied: Array[Rect2] = [Rect2(player, Vector2.ZERO).grow(14), Rect2(target, Vector2.ZERO).grow(20)]
		var radius := 6 if sheet.size.y < 260 else 9
		for i in places.size():
			var site := places[i]
			var point: Vector2 = player if site.here else projection * site.point
			# The list keeps every place selectable. Let the selected icon
			# take priority when a world-scale cluster would obscure it.
			var box := Rect2(point, Vector2.ZERO).grow(radius + 3)
			var hidden: bool = i != selection and not site.here and occupied.any(func(other): return box.intersects(other))
			_markers.append({"point": point, "hidden": hidden, "title": site.title})
			if i != selection and not site.here and not hidden:
				occupied.append(box)
				Map.icon(self, point, site.kind, radius)
				Map.icon(self, point, "travel", radius)
		var direction := player.direction_to(target)
		if player.distance_to(target) > 52:
			draw_dashed_line(player + direction * 18, target - direction * 21, Map.GOLD, 2, 6, true, true)
		Map.player(self, player, player_yaw)
		if target.distance_to(player) > 16: Map.icon(self, target, places[selection].kind, 13)
		draw_circle(target, 18, Map.INK, false, 6, true)
		draw_circle(target, 18, Map.GOLD, false, 3, true)

	func _gui_input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
			return
		var distance := 20.0
		var nearest := -1
		for index in _markers.size():
			if _markers[index].hidden: continue
			var d: float = _markers[index].point.distance_to(event.position)
			if d < distance:
				distance = d
				nearest = index
		if nearest >= 0:
			picked.emit(nearest)
			accept_event()


var chart := TravelMap.new()
var rows: Array[Button] = []
var details: Label
var status: Label
var scroll: ScrollContainer
var confirmation: VBoxContainer
var _journey: Node
var _blocked := ""


func _input(event: InputEvent) -> void:
	# The new confirmation can occupy the same pixels as the selected row.
	if event is InputEventMouseButton and event.double_click and confirmation.visible:
		get_viewport().set_input_as_handled()


func open(journey: Node, atlas: Atlas, blocked: String) -> void:
	_journey = journey
	_blocked = blocked
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 16)
	split.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(split)
	chart.geography = atlas.geography
	chart.exploration = atlas.exploration
	chart.chart = atlas.chart
	chart.details = atlas.details
	chart.shore_trail = atlas.shore_trail
	chart.player_point = atlas.player_point
	chart.player_yaw = atlas.player_yaw
	chart.text_scale = atlas.text_scale
	chart.size_flags_horizontal = SIZE_EXPAND_FILL
	chart.size_flags_stretch_ratio = 1.65 if journey.overlay.size.x >= 900 * atlas.text_scale else 1.1
	split.add_child(chart)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	split.add_child(column)
	status = journey._text(column, "", 20, UI.GOLD)
	scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	confirmation = VBoxContainer.new()
	confirmation.hide()
	column.add_child(confirmation)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	add_child(footer)
	details = journey._text(footer, "", 19, UI.IVORY)
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.size_flags_vertical = SIZE_SHRINK_CENTER
	var back: Button = journey._button(footer, "Back", journey._back)
	back.focus_mode = FOCUS_NONE
	back.size_flags_horizontal = SIZE_SHRINK_CENTER
	back.autowrap_mode = TextServer.AUTOWRAP_OFF
	back.add_theme_font_size_override("font_size", roundi(20 * atlas.text_scale))
	if journey.overlay.size.x < 830 * atlas.text_scale:
		details.add_theme_font_size_override("font_size", roundi(16 * atlas.text_scale))
		status.add_theme_font_size_override("font_size", roundi(17 * atlas.text_scale))
	# Use the stable site ID for travel. A journal marker can name a story
	# prop, a second objective or a lead in uncharted territory.
	for site in atlas.geography.landmarks():
		if not journey.session.visited.has(site.id): continue
		site.here = journey.session.near_site(site.id, chart.player_point)
		chart.places.append(site)
	chart.places.sort_custom(func(a, b): return a.title < b.title)
	var inspected := atlas.inspected_site()
	var first := -1
	for i in chart.places.size():
		var site := chart.places[i]
		if not site.here and (first < 0 or inspected == site.id): first = i
		var row: Button = journey._button(list, site.title, _choose.bind(i))
		row.add_theme_font_size_override("font_size", roundi(21 * atlas.text_scale))
		row.focus_entered.connect(_select.bind(i))
		rows.append(row)
	chart.picked.connect(_focus)
	_select(maxi(first, 0))
	_journey._focus_button.call_deferred(rows[chart.selection])


func _select(index: int) -> void:
	chart.selection = index
	chart.queue_redraw()
	var site := chart.places[index]
	status.text = "Visited  ·  %d / %d" % [index + 1, rows.size()]
	if not _blocked.is_empty():
		details.text = _blocked
	elif site.here:
		details.text = "You’re here. Visit other places to unlock them." if rows.size() == 1 else "You’re here."
	else:
		var metres: float = chart.player_point.distance_to(site.point)
		var length := "%d m" % roundi(metres) if metres < 1000 else "%.1f km" % (metres / 1000)
		var kind := "Settlement" if site.kind == "settlement" else ("Entrance" if site.kind == "quest" else "Landmark")
		details.text = "%s  ·  %s  ·  %s" % [kind, chart.geography.region_at(site.point.x, site.point.y), length]


func _focus(index: int) -> void:
	if confirmation.visible: return
	if rows[index].has_focus(): scroll.ensure_control_visible(rows[index])
	else: rows[index].grab_focus()


func navigate(action: String) -> void:
	if confirmation.visible: return
	var step := -1 if action in ["ui_up", "ui_left", "ui_prev"] else 1
	var next := chart.selection + step
	# Stop at the last partial page before wrapping. Small lists cycle one
	# row at a time, even when the whole list fits on screen.
	if action in ["ui_prev", "ui_next"] and scroll.get_v_scroll_bar().visible and next >= 0 and next < rows.size():
		var page := maxi(1, floori(scroll.size.y / rows[chart.selection].size.y))
		next = clampi(chart.selection + step * page, 0, rows.size() - 1)
	_focus(posmod(next, rows.size()))


func _choose(index: int) -> void:
	_focus(index)
	var site := chart.places[index]
	if site.here or not _blocked.is_empty(): return
	scroll.hide()
	status.text = "Travel to %s?" % site.title
	details.text = "Arrival sets your new checkpoint."
	confirmation.show()
	_journey._button(confirmation, "Travel", _journey._fast_travel.bind(site.id), true)
	_journey._button(confirmation, "Cancel", cancel)


func cancel() -> void:
	for button in confirmation.get_children():
		confirmation.remove_child(button)
		button.queue_free()
	confirmation.hide()
	scroll.show()
	_focus(chart.selection)
