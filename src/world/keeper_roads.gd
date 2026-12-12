extends Node3D
## Owned by the moving surface. All positions, including tracks and travelling
## actors, stay in survey coordinates until focus requests a global target.
const Stories := preload("res://src/game/keeper_roads.gd")
const Views := preload("res://src/world/keeper_roads_art.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const Evidence := preload("res://src/world/evidence_props.gd")
const ROADS := Stories.ROADS
const ECHOES := Stories.ECHOES
const EAST := Vector2(Views.EAST.x, Views.EAST.z)
const WEST := Vector2(Views.WEST.x, Views.WEST.z)
const SPAN := "echo_span"

var world: Node3D
var _near := {}
var _tracks: MultiMeshInstance3D
var _previous := Vector2.INF
var _track_goal := Vector2.INF
var _motion := 1.0
var _time := 0.0
var _walkers: Array[Dictionary] = []


static func valid(tales: Dictionary) -> bool:
	var roads: Variant = tales.get("roads", {})
	var echoes: Variant = tales.get("echoes", {})
	if not roads is Dictionary or not echoes is Dictionary: return false
	for id in roads:
		if not ROADS.has(id) or not roads[id] is String: return false
		if roads[id] == "trail" and ROADS[id].has("trail"): continue
		if roads[id] not in ["left", "right"]: return false
	for id in echoes:
		if not ECHOES.has(id) or not echoes[id] is bool or not echoes[id]: return false
	return true


static func journal(tales: Dictionary) -> String:
	var roads: Dictionary = tales.get("roads", {})
	var echoes: Dictionary = tales.get("echoes", {})
	var lines: PackedStringArray = []
	var completed := 0
	for id: String in roads:
		var story: Dictionary = ROADS[id]
		if roads[id] == "trail":
			lines.append(story.title + "  ·  " + story.trail.hint)
		else:
			completed += 1
	lines.insert(0, "Amber stars mark strangers and finds on the roads. Follow short trails to a second star.  %d / %d" % [completed, ROADS.size()])
	lines.append("Raise Iven’s lamp to see blue footprints. They point towards a memory, even across obstacles. Find a way around.  %d / %d" % [echoes.size(), ECHOES.size()])
	if echoes.has("span"): lines.append("The old footbridge north of Alder Bridge holds even with the lamp lowered.")
	return "\n\n".join(lines)


func _ready() -> void:
	_motion = world.app.settings.get("bob", 1.0)
	_tracks = MultiMeshInstance3D.new()
	_tracks.name = "Bootprints"
	_tracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch := MultiMesh.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 4
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = 18
	_tracks.multimesh = batch
	_tracks.material_override = Evidence.unlit(Views.GLASS)
	add_child(_tracks)
	refresh()


func _physics_process(delta: float) -> void:
	if not world.app.playing(): return
	_time += delta
	if _time >= 0.16:
		_time = 0.0
		var point: Vector2 = world.global_map_point()
		if point.distance_squared_to(_previous) >= 0.81: refresh()
	if not _walkers.is_empty(): _walk(delta)


func refresh() -> void:
	if not is_inside_tree() or world.home or not _tracks: return
	var point: Vector2 = world.global_map_point()
	_previous = point
	var saved: Dictionary = world.session.tales
	var roads: Dictionary = saved.get("roads", {})
	var echoes: Dictionary = saved.get("echoes", {})
	var nearest := Vector2.INF
	var trail := Vector2.INF
	var trail_distance := 52.0 ** 2
	for id: String in ROADS:
		var story: Dictionary = ROADS[id]
		var status: String = roads.get(id, "")
		var where: Vector2 = story.trail.at if story.has("trail") and status != "" else story.at
		var reach := point.distance_squared_to(where)
		if status == "trail":
			# Load a lead from either end. The player is still next to the
			# person who gave it to them, sometimes a full bend away.
			reach = minf(reach, point.distance_squared_to(story.at))
			if story.trail.has("turn"): reach = minf(reach, point.distance_squared_to(story.trail.turn))
			if reach < trail_distance:
				trail_distance = reach
				trail = _trail_goal(point, story)
		_stream("road_" + id, reach, where, status, story, false)
	for id: String in ECHOES:
		var span := id == "span"
		var restored := echoes.has(id)
		var echo: Dictionary = ECHOES[id]
		var where: Vector2 = echo.at
		if span and point.distance_squared_to(EAST) < point.distance_squared_to(WEST): where = EAST
		var distance := point.distance_squared_to(where)
		if not restored and distance < point.distance_squared_to(nearest): nearest = where
		if not world.lamp_raised and not (span and restored): distance = INF
		_stream("echo_" + id, distance, where, "found" if restored else "", echo, true)
	_track_goal = trail if trail.is_finite() else nearest
	_guide(point, _track_goal)


func _stream(key: String, distance: float, point: Vector2, status: String, story: Dictionary, ghost: bool) -> void:
	if _near.has(key):
		var old: Dictionary = _near[key]
		if distance < 77.0 ** 2 and old.status == status: return
		remove_child(old.node)
		old.node.queue_free()
		_near.erase(key)
	if distance > 54.0 ** 2: return
	var site := Node3D.new()
	site.name = key.to_pascal_case()
	add_child(site)
	_near[key] = {"node": site, "status": status, "title": story.title}
	if key == SPAN:
		Views.bridge(site, status == "found")
		return
	site.position = _ground(point)
	var kind: String = story.trail.art if story.has("trail") and status != "" else story.art
	Views.build(site, kind, status, ghost, _motion)
	if status == "trail": _trail(site, story)


func _ground(point: Vector2) -> Vector3:
	# Use the same four-metre terrain triangles as the wayside notes.
	if absf(point.x - 140.0) <= 24.0 and absf(point.y - 48.0) < 3.03:
		return Vector3(point.x, 4.8, point.y)
	return world.waysides._ground(point)


static func _trail_goal(point: Vector2, story: Dictionary) -> Vector2:
	var end: Vector2 = story.trail.at
	if not story.trail.has("turn"): return end
	# The Cinder fork bends around a steep bank. Follow the signed road.
	var corner: Vector2 = story.trail.turn
	if point.distance_squared_to(corner) < 2.8 ** 2: return end
	var first := Geometry2D.get_closest_point_to_segment(point, story.at, corner)
	var last := Geometry2D.get_closest_point_to_segment(point, corner, end)
	return corner if point.distance_squared_to(first) < point.distance_squared_to(last) else end


func _trail(site: Node3D, story: Dictionary) -> void:
	var art := Art.new(site)
	var from: Vector2 = story.at
	var to: Vector2 = story.trail.at
	if story.trail.has("turn"):
		_mark_trail(art, site, story, from, story.trail.turn)
		_mark_trail(art, site, story, story.trail.turn, to)
	else:
		_mark_trail(art, site, story, from, to)
	art.finish()
	if story.art not in ["shade", "procession"] or _motion <= 0.0: return
	var party := Node3D.new()
	site.add_child(party)
	var actors := Views.build(party, story.art, "trail", true, _motion)
	for actor in actors:
		actor.get_node("Routine").play("Walking_A")
	party.position = _ground(from) - site.position
	var direction := from.direction_to(to)
	party.rotation.y = atan2(direction.x, direction.y)
	_walkers.append({"party": party, "start": from, "end": to, "distance": 0.0})


func _mark_trail(art: Art, site: Node3D, story: Dictionary, from: Vector2, to: Vector2) -> void:
	var direction := from.direction_to(to)
	var facing := Basis(Vector3.UP, atan2(direction.x, direction.y))
	var count := int(from.distance_to(to) / 1.1)
	for i in count:
		var point := from.lerp(to, float(i) / count) + direction.orthogonal() * (0.16 if i % 2 else -0.16)
		var pos := _ground(point) - site.position
		if story.art in ["shade", "procession", "grave"]:
			art.oval(pos + Vector3.UP * 0.07, Vector3(0.19, 0.10, 0.37), Views.WATER, facing)
			art.box(pos + facing.z * 0.12 + Vector3.UP * 0.1, Vector3(0.16, 0.06, 0.12), Views.GLASS, facing, 3)
		else:
			var hue := Views.GLASS if story.art == "tiles" else Views.AMBER
			art.box(pos + Vector3.UP * 0.10, Vector3(0.25, 0.08, 0.19), hue, Basis(Vector3.UP, i * 0.54), 3)


func _walk(delta: float) -> void:
	for i in range(_walkers.size() - 1, -1, -1):
		var group: Dictionary = _walkers[i]
		if not is_instance_valid(group.party):
			_walkers.remove_at(i)
			continue
		group.distance += delta * 2.65
		var point: Vector2 = group.start.move_toward(group.end, group.distance)
		group.party.position = _ground(point) - group.party.get_parent().position
		if point.distance_squared_to(group.end) < 1.0:
			group.party.queue_free()
			_walkers.remove_at(i)


func _guide(point: Vector2, goal: Vector2) -> void:
	_tracks.visible = world.lamp_raised and goal.is_finite() and point.distance_squared_to(goal) > 4.0
	if not _tracks.visible: return
	var axis := point.direction_to(goal)
	var facing := Basis(Vector3.UP, atan2(axis.x, axis.y))
	var batch := _tracks.multimesh
	var count := mini(9, int(point.distance_to(goal)))
	for n in count:
		var at := point + axis * (1.5 + n * 0.81) + axis.orthogonal() * (-0.16 if n % 2 else 0.16)
		var foot := _ground(at)
		foot.y = maxf(foot.y, world.geography.water_level(at.x, at.y)) + 0.086
		if _near.has(SPAN) and _near[SPAN].status == "found" and absf(foot.z + 12) < 1.7 and foot.x > WEST.x and foot.x < EAST.x:
			foot.y = maxf(foot.y, lerpf(Views.WEST.y, Views.EAST.y, inverse_lerp(WEST.x, EAST.x, foot.x)) + 0.09)
		batch.set_instance_transform(n * 2, Transform3D(facing.scaled_local(Vector3(0.20, 0.054, 0.26)), foot))
		batch.set_instance_transform(n * 2 + 1, Transform3D(facing.scaled_local(Vector3(0.16, 0.051, 0.12)), foot - facing.z * 0.21))
	batch.visible_instance_count = count * 2


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: String in _near:
		var site: Dictionary = _near[key]
		if key == SPAN:
			if not world.lamp_raised or site.status == "found": continue
			for edge in [Views.WEST, Views.EAST]:
				result.append({"id": key, "prompt": "Bind the old bridge in lamplight", "position": to_global(edge)})
			continue
		if key.begins_with("echo_") and not world.lamp_raised: continue
		var label := "Remember" if site.status in ["found", "left", "right"] else "Examine"
		if site.status == "trail": label = "Investigate"
		result.append({"id": key, "prompt": label + " · " + site.title, "position": site.node.global_position})
	return result


func interact(key: String) -> void:
	if not _near.has(key): return
	var status: String = _near[key].status
	if key.begins_with("echo_"):
		if not world.lamp_raised: return
		var memory := key.trim_prefix("echo_")
		var echo: Dictionary = ECHOES[memory]
		if status == "":
			var book: Dictionary = world.session.tales.get("echoes", {}).duplicate()
			book[memory] = true
			if not world.app.save_tales({"echoes": book}): return
			refresh()
			world.app.ambience.bell(1.36)
		world.app._dialogue(echo.title, echo.line + ("\n\n+1 training mark" if status == "" else ""))
		return
	var id := key.trim_prefix("road_")
	var story: Dictionary = ROADS[id]
	if status in ["left", "right"]:
		world.app._dialogue(story.title, story[status][1])
	elif status == "" and story.has("trail"):
		world.app.story_choice(story.title, story.trail.line,
			{story.trail.action: _commit.bind(id, status, "trail")})
	else:
		world.app.story_choice(story.title, _question(id, story), {
			story.left[0]: _commit.bind(id, status, "left"),
			story.right[0]: _commit.bind(id, status, "right"),
		})


func _question(id: String, story: Dictionary) -> String:
	# People notice the same clock and weather that the player travels in.
	var night: bool = world.session.patrol_night()
	var wet: bool = world.session.sky in ["rain", "storm"]
	match id:
		"cloth":
			if wet: return "Din’s cloth is soaking wet. ‘It was doing this before the rain,’ he says. A little silver fish flaps in the lining."
		"ink":
			if night: return "By candlelight you can see tomorrow’s catch listed in the auction book. Beneath it, almost dry, ‘One perfectly good desk’."
		"fire":
			if night: return "Your own camp, right down to the hole you burnt in the blanket. In the ashes, in your own hand, ‘Sorry I’m late’."
		"jar":
			if night: return "Fireflies spell out the price in a supposedly empty jar. The seller tries to read it. All the lights go out."
		"clock":
			if night: return "‘Noon again,’ the shepherd complains, pointing at a clock buried in the road. ‘And where’s my shadow got to?’"
		"parcel":
			if night: return "A single bottle glows in the dark. ‘Last afternoon in stock,’ whispers the merchant. ‘Who needs it most?’"
		"tap":
			if world.session.tales.has("well"):
				return "The apprentice taps twice. The same two knocks you answered at the well. ‘What do I tell them when the way is safe?’"
	return story.ask


func _commit(id: String, before: String, answer: String) -> void:
	var roads: Dictionary = world.session.tales.get("roads", {}).duplicate()
	if roads.get(id, "") != before: return
	roads[id] = answer
	if not world.app.save_tales({"roads": roads}): return
	refresh()
	var story: Dictionary = ROADS[id]
	if answer == "trail":
		world.app.ambience.knock(0.84)
		world.app.toast(story.trail.hint)
		return
	var note := "+1 training mark"
	if id == "atlas" or ((roads.values().count("left") + roads.values().count("right")) == 3 and roads.get("atlas", "") not in ["left", "right"]):
		note += "   ·   Stormbound gear"
	world.app.ambience.bell(1.11)
	world.app._dialogue(story.title, story[answer][1] + "\n\n" + note)
