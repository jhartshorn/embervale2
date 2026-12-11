extends Control

const HushWorld = preload("res://src/world/hush_world.gd")

const Generator = preload("res://src/world/generator.gd")
const MapExploration = preload("res://src/game/map_exploration.gd")
const WorldAtlas = preload("res://src/app/world_atlas.gd")
const LAND = Color("293b35")
const ROOM = Color("556d60")
const LANDMARK = Color("d1c8ae")
const OBJECTIVE = Color("ffd17a")
const HUSH_LANDMARKS = {
	"hush_entry": "Return to the Fane",
	"hush_gather": "Gathering point",
	"mere_square": "Mere’s End square",
	"mere_bell": "Bell",
	"mere_storehouse": "Storehouse",
}
const RESCUE_MARKERS = {
	"village_exit": "West road",
	"meadow_boundary": "Empty meadow",
	"fane_threshold": "Fane threshold",
	"surface_refuge": "Surface refuge",
	"fane_mark": "Survey mark",
	"fane_sluice": "Archive drain wheel",
	"fane_warden": "Bell Warden",
	"fane_upgrade": "Fane lens",
	"lysa": "Lysa at Wayfarer’s Rest",
}
const PLAYER = Color("fff8e8")
const INK = Color("131b19")
const SURFACE_IDS = ["inn", "reeve", "miller", "carter", "ferryman", "recipient", "fane", "stone", "officer"]
const CROSSING_IDS = ["bridge", "causeway", "footbridge"]
const MAJOR_LANDMARKS = ["inn", "miller", "recipient", "fane", "fort"]
const INSET = 8.0
const FRAME_WIDTH = 2
const ZOOM_STEP = 1.2

var session: RefCounted
var text_scale := 1.0
var world: Node3D
var pan = Vector2.ZERO
var zoom = 1.0
var frame_style: StyleBoxFlat
var atlas: Control
var dragging := false
var refuge_landmarks: Array[Dictionary] = []:
	set(value):
		if refuge_landmarks == value: return
		refuge_landmarks = value
		queue_redraw()
var death_gold_position := Vector3.INF:
	set(value):
		if death_gold_position == value: return
		death_gold_position = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	frame_style = map_frame()
	if session.data.space != "dungeon":
		atlas = new_atlas(world, false)
		add_child(atlas)
	resized.connect(_update_view)
	_update_view()

static func map_frame() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = Color("776c52")
	style.set_border_width_all(FRAME_WIDTH)
	style.set_corner_radius_all(8)
	return style

static func new_atlas(active_world: Node3D, follow_player: bool) -> Control:
	var view := WorldAtlas.new()
	view.world = active_world
	view.follow_player = follow_player
	view.draw_annotations = false
	view.show_behind_parent = true
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, FRAME_WIDTH)
	return view

func _update_view() -> void:
	if is_instance_valid(atlas) and size.x > 2.0 * INSET and size.y > 2.0 * INSET:
		var scale_factor := map_scale()
		atlas.centre = _world_centre() - pan / scale_factor
		atlas.span = (size.y - 2.0 * FRAME_WIDTH) / scale_factor
	queue_redraw()


const PLACE_NAMES = {
	"inn": "Wayfarer's Rest", "reeve": "Reeve's office", "miller": "Mill",
	"carter": "Carter", "ferryman": "Ferry landing", "recipient": "Mere's End",
	"fane": "Sunken Fane", "stone": "Old waystone", "officer": "Hold officer",
	"bridge": "Wagon bridge", "causeway": "Northern causeway", "footbridge": "South footbridge",
	"keeper": "Fane keeper", "innkeeper": "Innkeeper", "cart": "Grain wagon",
}
const CASTLE_SITES = {
	"west_watchtower": {"name": "West watchtower", "position": Vector3(-165, 0, 20)},
	"east_watchtower": {"name": "East watchtower", "position": Vector3(120, 0, -5)},
	"fort": {"name": "River March Fort", "position": Vector3(150, 0, 100)},
}

# Campaign guidance provides a waypoint in the current space. The prototype
# and tracked quests use the session's discovery rules.
static func resolve_quest_marker(active_session: RefCounted, active_world: Node3D) -> Dictionary:
	if active_session == null or not is_instance_valid(active_world): return {}
	if active_world.app != null and active_world.app.has_method("_hosted") and active_world.app._hosted():
		var primary: Dictionary = active_world.app.main_quest_marker()
		if not primary.is_empty(): return primary
	else:
		var rescue := _resolve_hush_marker(active_session, active_world)
		if not rescue.is_empty(): return rescue
	var id: String = active_session.marker_target()
	if id.is_empty(): return {}
	if active_session.data.space == "dungeon":
		if not id.begins_with("room/"): return {}
		var room_id = id.trim_prefix("room/")
		for room in active_session.manifest.rooms:
			if str(room.id) == room_id:
				return {"id": id, "position": Vector3(room.x, 0, room.z), "name": room_id.capitalize()}
		return {}
	if id.begins_with("room/"): return {}
	if id == "cart": return {"id": id, "position": active_session.cart_position(), "name": PLACE_NAMES.get(id, "Objective")}
	if active_world.npcs.has(id):
		var actor = active_world.npcs[id].node
		if is_instance_valid(actor): return {"id": id, "position": actor.global_position, "name": PLACE_NAMES.get(id, "Objective")}
	if active_session.manifest.positions.has(id):
		return {"id": id, "position": Generator.position(active_session.manifest, id), "name": PLACE_NAMES.get(id, "Objective")}
	if CASTLE_SITES.has(id): return {"id": id, "position": CASTLE_SITES[id].position, "name": CASTLE_SITES[id].name}
	return {}

static func resolve_surface_quest_marker(active_session: RefCounted, sites: Node3D) -> Dictionary:
	var id: String = active_session.marker_target()
	if id.is_empty(): return {}
	if id == "cart": return {"id": id, "position": active_session.cart_position(), "name": PLACE_NAMES[id]}
	if is_instance_valid(sites) and sites.npcs.has(id):
		var actor: Node3D = sites.npcs[id].node
		if is_instance_valid(actor):
			return {"id": id, "position": actor.position, "name": PLACE_NAMES.get(id, "Objective")}
	if active_session.manifest.positions.has(id):
		return {"id": id, "position": Generator.position(active_session.manifest, id), "name": PLACE_NAMES.get(id, "Objective")}
	var site: Dictionary = CASTLE_SITES.get(id, {})
	return {"id": id, "position": site.position, "name": site.name} if not site.is_empty() else {}

static func _resolve_hush_marker(active_session: RefCounted, active_world: Node3D) -> Dictionary:
	if not active_session.has_method("hush_objective"): return {}
	var objective: Dictionary = active_session.hush_objective()
	if objective.is_empty(): return {}
	var space: String = active_session.data.space
	var id: String = objective.anchor
	if objective.space != space:
		if space == "surface":
			id = "fane"
		elif space == "dungeon":
			return {"id": "fane_exit", "position": Vector3(0, 0, 5), "name": "Fane entrance stair"}
		else:
			id = "hush_entry"
	if space == "dungeon" and id.begins_with("room/"):
		for room in active_session.manifest.rooms:
			if id == "room/" + str(room.id):
				return {"id": id, "position": Vector3(room.x, 0, room.z), "name": str(room.id).capitalize()}
	var position: Vector3 = active_world.hush_anchor(id)
	if not position.is_finite() and space == "surface" and active_session.manifest.positions.has(id):
		position = Generator.position(active_session.manifest, id)
	if not position.is_finite(): return {}
	var name: String = HUSH_LANDMARKS.get(id, RESCUE_MARKERS.get(id, PLACE_NAMES.get(id, "Objective")))
	return {"id": id, "position": position, "name": name}

static func hush_landmarks(active_world: Node3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in HUSH_LANDMARKS:
		var position: Vector3 = active_world.hush_anchor(id)
		if position.is_finite(): result.append({"id": id, "position": position, "name": HUSH_LANDMARKS[id]})
	return result

func visible_quest_marker() -> Dictionary:
	return resolve_quest_marker(session, world)

func map_scale() -> float:
	if session.data.space == "dungeon": return minf(size.x / 95, size.y / 110) * zoom
	if session.data.space == "hush": return minf(size.x / 84, size.y / 52) * zoom
	return maxf(size.x / 440, size.y / 330) * zoom

func _world_centre() -> Vector2:
	if session.data.space == "dungeon":
		return Vector2(0, -36)
	if session.data.space == "hush":
		var centre: Vector3 = world.hush_anchor("hush_entry").lerp(world.hush_anchor("mere_square"), 0.65)
		return Vector2(centre.x, centre.z)
	return Vector2.ZERO

func point(position: Vector3) -> Vector2:
	return size / 2 + pan + (Vector2(position.x, position.z) - _world_centre()) * map_scale()

func pan_by(delta: Vector2) -> void:
	if delta.is_zero_approx(): return
	pan += delta
	_update_view()

func zoom_by(factor: float, anchor: Vector2) -> void:
	var next := clampf(zoom * factor, 0.5, 6.0)
	var offset := anchor - size / 2
	pan = offset + (pan - offset) * (next / zoom)
	zoom = next
	_update_view()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var factor := ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP
			zoom_by(factor, event.position)
		else: return
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		pan_by(event.relative)
		accept_event()

func _map_label(at: Vector2, label: String, font_size: int, colour: Color, bounds: Rect2, occupied: Array[Rect2]) -> void:
	var font = get_theme_default_font()
	var dimensions = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var ascent = font.get_ascent(font_size)
	var beside_y = at.y - dimensions.y / 2.0
	var centered_x = clampf(at.x - dimensions.x / 2.0, bounds.position.x + 3, bounds.end.x - dimensions.x - 3)
	var above = at.y - dimensions.y - 14
	var below = at.y + 14
	var right = at.x + 14
	var left = at.x - dimensions.x - 14
	# Place the whole name near its marker, including at the edge when panning.
	for origin in [
		Vector2(right, beside_y),
		Vector2(left, beside_y),
		Vector2(centered_x, above),
		Vector2(centered_x, below),
		Vector2(right, above),
		Vector2(left, above),
		Vector2(right, below),
		Vector2(left, below),
		Vector2(centered_x, above - 18),
		Vector2(centered_x, below + 18),
	]:
		var area = Rect2(origin, dimensions).grow(3)
		if not bounds.encloses(area) or occupied.any(func(other: Rect2): return area.intersects(other)): continue
		occupied.append(area)
		var edge = at.clamp(area.position, area.end)
		if edge.distance_squared_to(at) > 196:
			draw_line(at + at.direction_to(edge) * 8, edge, LANDMARK, 1.5, true)
		var baseline = origin + Vector2(0, ascent)
		draw_string_outline(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
		draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
		return

static func draw_icon(canvas: Control, shape: PackedVector2Array, colour: Color) -> void:
	canvas.draw_colored_polygon(shape, colour)
	var outline = shape.duplicate()
	outline.append(shape[0])
	canvas.draw_polyline(outline, INK, 2.5, true)

static func draw_player(canvas: Control, at: Vector2, yaw: float) -> void:
	var forward = Vector2.UP.rotated(-yaw)
	var side = forward.orthogonal()
	draw_icon(canvas, PackedVector2Array([at + forward * 11, at - forward * 7 + side * 7, at - forward * 4, at - forward * 7 - side * 7]), PLAYER)

static func draw_objective(canvas: Control, at: Vector2) -> void:
	draw_icon(canvas, PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 0), at + Vector2(0, 9), at + Vector2(-9, 0)]), OBJECTIVE)

static func draw_north(canvas: Control, bounds: Rect2, text_scale := 1.0) -> void:
	var font_size := roundi(23 * text_scale)
	var north := bounds.position + Vector2(8, font_size + 1)
	var font := canvas.get_theme_default_font()
	canvas.draw_string_outline(font, north, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, INK)
	canvas.draw_string(font, north, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PLAYER)

func _record_landmark(location: Vector2, name: String, major: bool, bounds: Rect2, labels: Array[Dictionary], occupied: Array[Rect2]) -> void:
	if not bounds.grow(-6).has_point(location): return
	draw_circle(location, 5, LANDMARK, true, -1, true)
	occupied.append(Rect2(location - Vector2.ONE * 5, Vector2.ONE * 10))
	if major or zoom >= 1.25:
		labels.append({"location": location, "name": name})

static func draw_room_shroud(canvas: Control, world: Node3D, map_origin: Vector2, scale_factor: float) -> void:
	if scale_factor <= 0.0: return
	# Draw the connecting passages under the same fog as the chambers.
	if not world.gallery_layout.is_empty():
		var layout: Dictionary = world.gallery_layout
		for link: Array in layout.links:
			var a: Vector3 = layout.rooms[link[0]].center
			var b: Vector3 = layout.rooms[link[1]].center
			canvas.draw_line(map_origin + Vector2(a.x, a.z) * scale_factor,
				map_origin + Vector2(b.x, b.z) * scale_factor, ROOM, 4.0 * scale_factor)
	var bounds := Rect2(Vector2.ZERO, canvas.size).grow(-FRAME_WIDTH)
	WorldAtlas.draw_shroud(canvas, bounds, Rect2((bounds.position - map_origin) / scale_factor, bounds.size / scale_factor),
		MapExploration.cells(world))

func _draw() -> void:
	if not is_instance_valid(atlas): draw_rect(Rect2(Vector2.ZERO, size), LAND)
	if frame_style != null: draw_style_box(frame_style, Rect2(Vector2.ZERO, size))
	var bounds = Rect2(Vector2.ONE * INSET, size - Vector2.ONE * INSET * 2.0)
	if not bounds.has_area() or session == null or not is_instance_valid(world) or not is_instance_valid(world.player): return
	var marker = visible_quest_marker()
	var player_point = point(world.player.global_position)
	var player_visible = bounds.grow(-12).has_point(player_point)
	var label_size := roundi(25 * text_scale)
	var labels: Array[Dictionary] = []
	var occupied: Array[Rect2] = [Rect2(bounds.position, Vector2.ONE * (12.0 + 23.0 * text_scale))]
	if player_visible:
		occupied.append(Rect2(player_point - Vector2.ONE * 12, Vector2.ONE * 24))
	if session.data.space == "hush":
		for landmark in hush_landmarks(world):
			if marker.get("id", "") != landmark.id and MapExploration.is_revealed(world, landmark.position):
				_record_landmark(point(landmark.position), landmark.name, true, bounds, labels, occupied)
	elif session.data.space == "dungeon":
		for room in session.manifest.rooms:
			var id = "room/" + str(room.id)
			if id not in session.data.discovered: continue
			var location = point(Vector3(room.x, 0, room.z))
			var visible_room = Rect2(location - Vector2.ONE * 7 * map_scale(), Vector2.ONE * 14 * map_scale()).intersection(bounds)
			if visible_room.has_area(): draw_rect(visible_room, ROOM)
			if marker.get("id", "") != id and bounds.has_point(location):
				var title: String = room.id.capitalize()
				if not world.gallery_layout.is_empty():
					title = {"mechanism": "Landing", "shortcut": "Side gallery", "archive": "North stair",
						"court": "Warden’s hall"}.get(room.id, title)
				labels.append({"location": location, "name": title})
		draw_room_shroud(self, world, point(Vector3.ZERO), map_scale())
	else:
		for id in SURFACE_IDS + CROSSING_IDS:
			if not id in session.data.discovered: continue
			if marker.get("id", "") == id: continue
			var location = point(Generator.position(session.manifest, id))
			_record_landmark(location, PLACE_NAMES[id], id in MAJOR_LANDMARKS, bounds, labels, occupied)
		for id in CASTLE_SITES:
			if not id in session.data.discovered: continue
			if marker.get("id", "") == id: continue
			var site: Dictionary = CASTLE_SITES[id]
			_record_landmark(point(site.position), site.name, id in MAJOR_LANDMARKS, bounds, labels, occupied)
	if not marker.is_empty():
		var lead = point(marker.position)
		if bounds.grow(-12).has_point(lead):
			draw_objective(self, lead)
			# Place the tracked label ahead of other destinations.
			occupied.append(Rect2(lead - Vector2.ONE * 11, Vector2.ONE * 22))
			_map_label(lead, marker.get("via", marker.name), roundi(28 * text_scale), OBJECTIVE, bounds, occupied)
		elif marker.has("destination"):
			var edge := bounds.grow(-12.0)
			var offset: Vector2 = lead - edge.get_center()
			var scale_to_edge := minf(edge.size.x / maxf(absf(offset.x) * 2.0, 0.001),
				edge.size.y / maxf(absf(offset.y) * 2.0, 0.001))
			var hit := edge.get_center() + offset * scale_to_edge
			var direction := offset.normalized()
			var side := direction.orthogonal()
			draw_icon(self, PackedVector2Array([hit + direction * 8.0, hit - direction * 6.0 + side * 6.0,
				hit - direction * 6.0 - side * 6.0]), OBJECTIVE)
	for refuge in refuge_landmarks:
		var location := point(refuge.position)
		if not bounds.grow(-11).has_point(location): continue
		var active: bool = refuge.kind == "active_respawn_refuge"
		WorldAtlas.draw_refuge(self, location, active)
		occupied.append(Rect2(location - Vector2.ONE * 11, Vector2.ONE * 22))
		_map_label(location, refuge.name, label_size, WorldAtlas.refuge_colour(active), bounds, occupied)
	if death_gold_position.is_finite():
		var gold := point(death_gold_position)
		WorldAtlas.draw_death_gold(self, gold, bounds)
		if bounds.grow(-10.0).has_point(gold):
			occupied.append(Rect2(gold - Vector2.ONE * 9, Vector2.ONE * 18))
			_map_label(gold, "Fallen gold", label_size, WorldAtlas.DEATH_GOLD, bounds, occupied)
	for label in labels:
		_map_label(label.location, label.name, label_size, PLAYER, bounds, occupied)
	if player_visible:
		draw_player(self, player_point, world.player.rotation.y)
	draw_north(self, bounds, text_scale)

func centre_player() -> void:
	pan_by(size / 2 - point(world.player.global_position))
