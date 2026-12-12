extends Node3D
## Wildlife lives in map coordinates under the rebasing surface. Families
## share a mesh and a draw call. There are no animal physics bodies or AI
## nodes. Short ground probes and decisions run on the surface’s 5 Hz tick.

const Art := preload("res://src/world/authored_wildlife_art.gd")
const Habitat := preload("res://src/world/authored_biome_dressing.gd")
const Terrain := preload("res://src/world/campaign_terrain.gd")
const Keepsakes := preload("res://src/game/authored_keepsakes.gd")
const CELL := 47.0
const LOAD_RADIUS := 46.0
const RELEASE_RADIUS := 59.0
const FAMILY_LIMIT := 5
const STEERING := [0.0, 1.05, -1.05]
const FAMILIES := {
	"hearth": ["hare", "fox", "stag"],
	"ridge": ["ibex", "hare"],
	"basin": ["fox", "stag", "hare"],
	"coast": ["crab", "heron"],
	"forest": ["stag", "fox", "hare"],
	"hills": ["ram", "hare", "fox"],
	"plains": ["hare", "ram"],
	"mire": ["heron", "hare"],
	"desert": ["fennec", "hare"],
	"lake": ["heron", "fox", "stag"],
	"upland": ["ibex", "hare"],
}
# Small scenes beside real paths, outside house footprints and door aprons.
# Each point is the centre animal. The young remain close to their parent.
const HOMES := [
	[Vector2(4.4, -1.7), "hen", 3],
	[Vector2(41, 17), "hare", 2],
	[Vector2(139, 38), "mallard", 3],
	[Vector2(372, -130), "ibex", 2],
	[Vector2(491, -34), "fox", 1],
	[Vector2(674, 134), "crab", 2],
	[Vector2(672, 158), "mallard", 3],
	[Vector2(-1029, 175), "heron", 2],
	[Vector2(-565, 283), "heron", 1],
	[Vector2(-1747, -907), "fox", 1],
	[Vector2(-2105, -1206), "stag", 2],
	[Vector2(-1605, -1546), "ram", 3],
	[Vector2(-1294, -2524), "hare", 3],
	[Vector2(-2024, -2235), "ram", 3],
	[Vector2(2094, -1997), "fennec", 2],
	[Vector2(2544, -1056), "fennec", 1],
	[Vector2(2316, -2375), "fennec", 2],
	[Vector2(895, -1335), "mallard", 3],
	[Vector2(924, -1305), "heron", 1],
	[Vector2(616, -2977), "ibex", 2],
]

class Animal:
	var home: Vector2
	var spot: Vector3
	var old: Vector3
	var heading: float
	var last_heading: float
	var destination: Vector2
	var wait := 0.0
	var alert := 0.0
	var stride := 0.0
	var size := 1.0
	var phase := 0.0
	var rng := RandomNumberGenerator.new()


class Family:
	var origin: Vector2
	var kind: String
	var visual: MultiMeshInstance3D
	var members: Array[Animal] = []


var geography: RefCounted
var motion := 1.0
var _terrain: Node3D
var _coat := ShaderMaterial.new()
var _active := {}
var _reserved: Array[Vector2] = []
var _last := Vector2.INF
var _blend := 1.0
var _shelter := false
var _night := false
var _swarm: MultiMeshInstance3D
var _dusk := 0.0


func _ready() -> void:
	_terrain = get_parent().terrain
	_coat.shader = Art.WildlifeShader
	_coat.set_shader_parameter("motion", motion)
	for site: Dictionary in geography.landmarks(): _reserved.append(site.point)
	for note: Dictionary in Keepsakes.SITES.values(): _reserved.append(note.point)
	for home in HOMES: _reserved.append(home[0])
	set_process(motion > 0.0 and DisplayServer.get_name() != "headless")


func update_nearby(point: Vector2, minutes: float, weather: String) -> void:
	var hour := fposmod(minutes, 1440.0) / 60.0
	_night = hour < 5.5 or hour >= 19.0
	_shelter = weather in ["storm", "dust", "snow"]
	if _last.distance_squared_to(point) >= 4.0:
		_last = point
		_stream(point)
	_fireflies(point, hour, weather)
	if motion <= 0.0: return
	_blend = 0.0
	for pack: Family in _active.values():
		for member in pack.members:
			_step(member, pack, point)


func _stream(point: Vector2) -> void:
	for key in _active.keys():
		var pack: Family = _active[key]
		if point.distance_squared_to(pack.origin) <= RELEASE_RADIUS ** 2: continue
		pack.visual.queue_free()
		_active.erase(key)
	for i in HOMES.size():
		var base: Vector2 = HOMES[i][0]
		if not _active.has(i) and point.distance_squared_to(base) < LOAD_RADIUS ** 2:
			_spawn(i, base, HOMES[i][1], HOMES[i][2])
	if _active.size() >= FAMILY_LIMIT: return
	var centre := Vector2i((point / CELL).floor())
	for x in range(-1, 2):
		for z in range(-1, 2):
			var key := centre + Vector2i(x, z)
			if _active.has(key): continue
			var seed_value := hash(key)
			var offset := Vector2(seed_value % 21 - 10, (seed_value >> 7) % 21 - 10)
			var base := (Vector2(key) + Vector2.ONE * 0.5) * CELL + offset
			if point.distance_squared_to(base) > LOAD_RADIUS ** 2 or not _wild(base): continue
			var region: String = geography.biome_at(base.x, base.y)
			var species: Array = FAMILIES[region]
			var kind: String = species[(seed_value >> 12) % species.size()]
			var floor_y := _ground(base)
			if not is_finite(floor_y): continue
			if floor_y < geography.water_level(base.x, base.y):
				if region == "coast": continue
				kind = "mallard"
			var count := 1 if kind in ["fox", "fennec"] else 2 + seed_value % 2
			_spawn(key, base, kind, count)
			if _active.size() >= FAMILY_LIMIT: return


func _wild(p: Vector2) -> bool:
	for site in _reserved:
		if p.distance_squared_to(site) < 38.0 ** 2: return false
	return geography.road_weight(p.x, p.y) < 0.22


func _spawn(key: Variant, base: Vector2, kind: String, count: int) -> void:
	if _active.size() >= FAMILY_LIMIT: return
	var pack := Family.new()
	pack.origin = base
	pack.kind = kind
	for n in count:
		var p: Vector2 = base + [Vector2.ZERO, Vector2(-1.9, 0.8), Vector2(1.7, -0.4)][n]
		var y := _foot(p, kind)
		if not is_finite(y): continue
		var animal := Animal.new()
		animal.rng.seed = hash(p)
		animal.home = p
		animal.destination = p
		animal.spot = Vector3(p.x, y, p.y)
		animal.old = animal.spot
		animal.wait = animal.rng.randf_range(0.5, 3.2)
		animal.heading = animal.rng.randf_range(2.26, 3.35) if n == 0 else animal.rng.randf_range(-0.3, 0.6)
		animal.last_heading = animal.heading
		animal.phase = animal.rng.randf()
		if n > 0:
			animal.size = animal.rng.randf_range(0.53, 0.68) if kind in ["hen", "mallard"] else animal.rng.randf_range(0.71, 0.9)
		pack.members.append(animal)
	if pack.members.is_empty(): return
	pack.visual = _batch(kind, pack.members.size(), pack.members[0].spot)
	_active[key] = pack
	_pose(pack, 1.0)


func _batch(kind: String, count: int, at: Vector3) -> MultiMeshInstance3D:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.use_colors = true
	group.mesh = Art.model(kind)
	group.instance_count = count
	for i in count: group.set_instance_color(i, Color.WHITE)
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = group
	visual.material_override = _coat
	visual.position = at
	visual.name = kind.capitalize()
	visual.extra_cull_margin = 1.3
	add_child(visual)
	return visual


func _step(animal: Animal, pack: Family, point: Vector2) -> void:
	animal.old = animal.spot
	animal.last_heading = animal.heading
	var p := Vector2(animal.spot.x, animal.spot.z)
	var range_m := 2.4 if pack.kind in ["hen", "ram", "crab"] else 5.4
	var nocturnal := pack.kind in ["fox", "fennec", "hare"]
	var quiet := _shelter or _night and not nocturnal
	animal.alert = maxf(0.0, animal.alert - 0.2)
	if p.distance_squared_to(point) < range_m ** 2:
		# Scatter away from the traveller, then drift back to the feeding patch.
		var escape := (p - point).normalized().rotated(animal.phase * 0.77 - 0.38)
		if escape == Vector2.ZERO: escape = Vector2.from_angle(animal.phase * TAU)
		animal.destination = animal.home + (p + escape * 4.4 - animal.home).limit_length(6.0)
		animal.alert = 1.9
		animal.wait = 0.0
	elif animal.alert <= 0.0 and quiet:
		animal.destination = animal.home
		animal.wait = 0.0
	elif animal.wait > 0.0:
		animal.wait -= 0.2
		animal.stride = 0.0
		return
	var distance := p.distance_to(animal.destination)
	if distance < 0.15:
		animal.stride = 0.0
		if quiet: return
		animal.wait = animal.rng.randf_range(1.1, 4.2) * (0.65 if _night else 1.0)
		animal.destination = animal.home + Vector2.from_angle(animal.rng.randf() * TAU) * animal.rng.randf_range(0.5, 2.35)
		return
	var hurrying := animal.alert > 0.0
	var speed := 4.45 if hurrying else 0.85
	if pack.kind in ["mallard", "crab", "hen"]: speed *= 0.63
	var step := (animal.destination - p).limit_length(speed * 0.2 * motion)
	var rise := step.length() * (0.94 if pack.kind == "ibex" else 0.51)
	for turn in STEERING:
		var ahead := p + step.rotated(turn)
		if ahead.distance_squared_to(animal.home) > 6.01 ** 2: continue
		var floor_y := _foot(ahead, pack.kind)
		if not is_finite(floor_y) or absf(floor_y - animal.spot.y) > rise: continue
		var next := Vector3(ahead.x, floor_y, ahead.y)
		if _blocked(animal.spot, next): continue
		var yaw := (ahead - p).angle() + (PI / 2.0 if pack.kind == "crab" else 0.0)
		animal.heading = lerp_angle(animal.heading, yaw, 0.77 if hurrying else 0.53)
		animal.stride = 1.0 if hurrying else 0.47
		animal.spot = next
		return
	animal.destination = p
	animal.stride = 0.0


func _blocked(from: Vector3, to: Vector3) -> bool:
	# Test static scenery only, leaving all actors and interactions untouched.
	if not Engine.is_in_physics_frame(): return false
	var start := to_global(from + Vector3.UP * 0.42)
	var end := to_global(to + Vector3.UP * 0.42 + from.direction_to(to) * 0.44)
	var ray := PhysicsRayQueryParameters3D.create(start, end, 1)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _foot(p: Vector2, kind: String) -> float:
	var y := _ground(p)
	var water: float = geography.water_level(p.x, p.y)
	if kind == "mallard": return water if y < water - 0.11 else INF
	return y if y > water + 0.05 else INF


func _ground(p: Vector2) -> float:
	var origin := Vector2i(_terrain.origin_chunk_x, _terrain.origin_chunk_z)
	var tile := Vector2i((p / Terrain.CHUNK_SIZE).floor()) - origin
	var chunk: Node3D = _terrain.chunks.get(tile)
	if chunk == null: return INF
	var mesh: Array = chunk.get_meta(Terrain.RETURN_GROUND_ARRAYS)
	return Habitat._facet(mesh[Mesh.ARRAY_VERTEX], p.posmod(Terrain.CHUNK_SIZE) / Habitat.SPACING).x


func _process(delta: float) -> void:
	_blend = minf(1.0, _blend + delta * 5.0)
	for pack: Family in _active.values(): _pose(pack, _blend)


func _pose(pack: Family, blend: float) -> void:
	var batch := pack.visual.multimesh
	for i in pack.members.size():
		var animal := pack.members[i]
		var yaw := lerp_angle(animal.last_heading, animal.heading, blend)
		var at := animal.old.lerp(animal.spot, blend) - pack.visual.position
		var basis := Basis(Vector3.UP, -yaw).scaled_local(Vector3.ONE * animal.size)
		batch.set_instance_transform(i, Transform3D(basis, at))
		var graze := 1.0 if animal.alert == 0.0 and animal.stride == 0.0 and not _shelter else 0.0
		batch.set_instance_custom_data(i, Color(animal.phase, animal.stride, graze, animal.phase))


func _fireflies(point: Vector2, hour: float, weather: String) -> void:
	var evening := smoothstep(18.5, 19.5, hour) if hour > 12 else 1.0 - smoothstep(4.5, 5.5, hour)
	if evening != _dusk:
		_dusk = evening
		_coat.set_shader_parameter("dusk", _dusk)
	if evening <= 0.0 or _shelter or weather == "rain" or motion <= 0.0:
		if is_instance_valid(_swarm): _swarm.hide()
		return
	if geography.biome_at(point.x, point.y) not in ["mire", "forest", "lake", "hearth", "basin"]:
		if is_instance_valid(_swarm): _swarm.hide()
		return
	if is_instance_valid(_swarm):
		var at := Vector2(_swarm.position.x, _swarm.position.z)
		if _swarm.visible and at.distance_squared_to(point) < 25.0 ** 2: return
		_swarm.hide()
	var anchor := (point / 20.0).round() * 20.0 + Vector2(4, -3)
	var y := _ground(anchor)
	if not is_finite(y): return
	if not is_instance_valid(_swarm):
		_swarm = _batch("firefly", 19, Vector3.ZERO)
		_swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swarm.position = Vector3(anchor.x, y, anchor.y)
	for i in _swarm.multimesh.instance_count:
		var p := anchor + Vector2.from_angle(i * 2.4) * sqrt(i) * 2.0
		var ground := _ground(p)
		if not is_finite(ground): continue
		var centre := Vector3(p.x, maxf(ground, geography.water_level(p.x, p.y)) + 1.2 + 0.5 * sin(i * 3.8), p.y)
		_swarm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, centre - _swarm.position))
		_swarm.multimesh.set_instance_custom_data(i, Color(fposmod(i * 0.61, 1.0), 0, 0, 1))
	_swarm.show()
