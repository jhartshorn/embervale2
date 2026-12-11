extends Node3D
## A red forked streamer at the verge points along each short stone trail.
## After the player helps out, the streamer is replaced by a gold knot.
const Keepsakes := preload("res://src/game/authored_keepsakes.gd")
const Art := preload("res://src/world/authored_settlement_art.gd")
const Diorama := preload("res://src/world/authored_wayside_art.gd")
const SPACING := float(preload("res://src/world/coastal_plan.gd").TERRAIN_SAMPLE_SPACING)

var geography: RefCounted
var motion := 1.0
var _active := {}
var _time := 0.0


func update_nearby(point: Vector2, record: Dictionary) -> void:
	for id: String in Keepsakes.SITES:
		var site: Dictionary = Keepsakes.SITES[id]
		var distance := point.distance_squared_to(site.point)
		if _active.has(id):
			if distance <= 105.0 ** 2 and _active[id].done == record.has(id): continue
			var old: Node3D = _active[id].node
			remove_child(old)
			old.queue_free()
			_active.erase(id)
		if distance <= 79.0 ** 2: _mount(id, site, record.has(id))
	set_process(not _active.is_empty() and motion > 0.0)


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _active:
		var site: Dictionary = _active[id]
		var prompt: String = "Read the wayside note" if site.done else Keepsakes.SITES[id].prompt
		result.append({"id": "wayside_" + id, "position": site.node.global_position, "prompt": prompt})
	return result


func _mount(id: String, site: Dictionary, done: bool) -> void:
	var node := Node3D.new()
	node.name = id.to_pascal_case()
	node.position = _ground(site.point)
	add_child(node)
	var marker := Art.new(node)
	var post := _ground(site.verge) - node.position
	var direction := Vector3(-post.x, 0, -post.z).normalized()
	var basis := Basis(Vector3.UP, atan2(-direction.z, direction.x))
	marker.box(post + Vector3.UP * 0.81, Vector3(0.105, 2.13, 0.105), Diorama.WOOD)
	marker.box(post + Vector3.UP * 1.89, Vector3(0.18, 0.21, 0.18), Diorama.GOLD)
	if done:
		marker.box(post + Vector3.UP * 1.56, Vector3(0.43, 0.43, 0.13), Diorama.GOLD, Basis(Vector3.BACK, PI * 0.25))
	else:
		for end in [-1.0, 1.0]:
			# The fixed camera sees a strip pointing up the valley edge-on.
			# Angle the tails apart in both planes to keep the fork visible.
			var ribbon := basis * Basis(Vector3.UP, end * 0.38) * Basis(Vector3.BACK, end * 0.29)
			marker.box(post + Vector3.UP * 1.54 + ribbon.x * 0.89, Vector3(1.79, 0.36, 0.19), Diorama.RED, ribbon)
		marker.box(post + Vector3.UP * 1.54 + direction * 0.24, Vector3(0.18, 0.61, 0.54), Diorama.PAPER, basis)
	var steps := int(site.verge.distance_to(site.point) / 0.78)
	for i in range(1, steps - 1):
		var trail: Vector2 = site.verge.lerp(site.point, float(i) / steps)
		trail += Vector2(direction.z, -direction.x) * (0.14 * (-1 if i % 2 else 1) + sin(i * 0.55) * 0.48)
		marker.box(_ground(trail) - node.position, Vector3(0.39, 0.15, 0.54),
			Diorama.STONE if i % 2 else Color("b8aa8a"), basis * Basis(Vector3.UP, 0.34 * sin(i * 2.1)))
	# Leave the sight ray to the interaction above the footprint.
	var width := 3.35 if id in ["loom", "harp", "chimes", "apiary", "lamps", "sail", "wheel"] else 1.47
	marker.solid(Vector3(0, 0.13, 0), Vector3(width, 1.21, 1.2))
	marker.finish()
	var part := Diorama.new().build(node, id, done)
	_active[id] = {"node": node, "part": part, "done": done}


func _process(delta: float) -> void:
	_time += delta * motion
	for id: String in _active:
		if not _active[id].done: continue
		var part: Node3D = _active[id].part
		match id:
			"pinwheel": part.rotation.z = -_time * 1.36
			"wheel": part.rotation.z = _time * 0.76
			"orrery": part.rotation.y = -_time * 0.63
			"chimes": part.rotation.x = sin(_time * 2.5) * 0.18
			"kite": part.rotation.z = 0.14 + sin(_time * 1.7) * 0.22


func _ground(point: Vector2) -> Vector3:
	# Interpolate the same triangle as the four-metre collision lattice.
	var corner := (point / SPACING).floor() * SPACING
	var t := (point - corner) / SPACING
	var opposite := t.x + t.y > 1.0
	var tip := corner + Vector2.ONE * SPACING if opposite else corner
	var across: float = geography.height_at(corner.x + SPACING, corner.y)
	var along: float = geography.height_at(corner.x, corner.y + SPACING)
	if opposite: t = Vector2(1.0 - t.y, 1.0 - t.x)
	var y: float = geography.height_at(tip.x, tip.y) * (1.0 - t.x - t.y) + across * t.x + along * t.y
	return Vector3(point.x, y, point.y)
