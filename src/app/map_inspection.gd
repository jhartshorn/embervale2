extends Label
## The full map reports one visible marker in a fixed line outside the terrain.
## Mouse motion points directly. Panning by stick or keys aims at the centre.

const HINT := "Hover or centre a pin"
const PAN_STEP := 16.0
const PAPER := Color("fff4d9")
const INK := Color("17231f")

var _pointer := Vector2.INF
var _centred := false


func setup(map: Control, text_scale: float) -> void:
	name = "MapInspection"
	text = HINT
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", roundi(22 * text_scale))
	add_theme_color_override("font_color", PAPER)
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mouse_filter = MOUSE_FILTER_IGNORE
	map.mouse_exited.connect(func():
		if _pointer.is_finite():
			_pointer = Vector2.INF
			map.queue_redraw())


func aim_at_centre() -> void:
	_pointer = Vector2.INF
	_centred = true


func point_at(position: Vector2) -> void:
	_pointer = position
	_centred = false


func draw_focus(map: Control, markers: Array[Dictionary]) -> void:
	var aim := map.size / 2.0 if _centred else _pointer
	var name_text := ""
	var centre := aim
	# Include a diagonal half-step of the D-pad so every icon is reachable.
	var nearest := 13.0 ** 2
	if aim.is_finite():
		# Markers are in paint order. On a tie the topmost symbol wins.
		for marker in markers:
			var distance := aim.distance_squared_to(marker.point)
			if distance > nearest or marker.name.is_empty(): continue
			nearest = distance
			centre = marker.point
			name_text = marker.name
			if marker.kind == "active_respawn_refuge": name_text += " · Active refuge"
			elif marker.kind == "respawn_refuge": name_text += " · Refuge"
	text = HINT if name_text.is_empty() else name_text
	if not name_text.is_empty():
		map.draw_circle(centre, 13.0, INK, false, 4.0, true)
		map.draw_circle(centre, 13.0, PAPER, false, 2.0, true)
	elif _centred:
		for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			map.draw_line(centre + direction * 6, centre + direction * 11, INK, 4.0, true)
			map.draw_line(centre + direction * 6, centre + direction * 11, PAPER, 2.0, true)
