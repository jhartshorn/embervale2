extends RefCounted

# Cosmetic verge dressing. Candidates use the rendered road polylines, with
# their complete footprint tested against every route and protected area.
# No collider or saved state is added; older player and wagon poses stay valid.
const LENGTH = 2.4
const ROAD_MARGIN = 1.25
const LEGACY_MARGIN = 3.0
const CELL_SIZE = 16.0
const MAX_DETAILS = 180
# The fort approach is generated after the settlement routes. Reserve a share
# of the cosmetic budget so early roads cannot consume it before we reach it.
const FORT_DETAIL_RESERVE = 36
const FORT_APPROACH_RADIUS = 85.0

# These are site/yard centers, not quest anchors. This keeps unrelated points
# of interest from making fences more common in open countryside.
static func _settlement_centers(world: Node3D) -> Array:
	var centers: Array = []
	for yard in world.settlement_yards:
		if yard.get("class") in ["common", "fort_yard"]:
			centers.append(yard.center)
	return centers

static func _fence_probability(position: Vector3, centers: Array) -> float:
	var nearest = INF
	for center in centers:
		nearest = minf(nearest, position.distance_to(center))
	# Gradual transition, so there is no visible ring of uniform fence choice.
	var influence = 1.0 - smoothstep(15.0, 110.0, nearest)
	return lerpf(0.30, 0.75, influence)

static func build(world: Node3D, render: bool = true) -> Array:
	var result: Array = []
	var legacy = _legacy_segments(world)
	var cells = _road_cells(world.road_paths)
	var seed: String = world.session.manifest.seed
	var site_centers = _settlement_centers(world)
	var fort_center: Variant = null
	for yard in world.settlement_yards:
		if yard.get("class") == "fort_yard":
			fort_center = yard.center
			break
	var outside_fort_count = 0
	for road_index in world.road_paths.size():
		if result.size() >= MAX_DETAILS: break
		var road: Dictionary = world.road_paths[road_index]
		if road.get("class", "road") != "road": continue
		var points: PackedVector3Array = road.points
		if points.size() < 14: continue # Leave short approaches and joints open.
		for i in range(4, points.size() - 4, 2):
			if result.size() >= MAX_DETAILS: break
			var tangent: Vector3 = (points[i + 1] - points[i - 1]).normalized()
			if tangent.length_squared() < 0.9: continue
			var normal = Vector3(-tangent.z, 0, tangent.x)
			for side in [-1, 1]:
				if result.size() >= MAX_DETAILS: break
				# Segments in one group share a style, forming short broken runs.
				var group = int((i - 4) / 6)
				var key = "%d/%d/%d" % [road_index, side, group]
				var roll = Generator.draw(seed, "scenery", "verge/run/" + key)
				if roll % 100 >= 55: continue
				# Use one position and random draw per run to retain coherent runs,
				# with a higher chance of fences close to actual settlement sites.
				var group_point: Vector3 = points[mini(4 + group * 6 + 2, points.size() - 1)]
				var style = float(Generator.draw(seed, "scenery", "verge/style/" + key) % 10000) / 10000.0
				var fence_chance = _fence_probability(group_point, site_centers)
				var kind = "fence" if style < fence_chance else ("plant" if style < fence_chance + 0.15 else "stone")
				# Each sampled post wanders gently in and out from the road. The
				# join pass connects these offsets into irregular, continuous runs.
				var wander = Generator.draw(seed, "scenery", "verge/wander/" + key, i)
				var lateral = (float(wander % 161) - 80.0) / 100.0
				var along = (float((wander >> 8) % 51) - 25.0) / 100.0
				var offset = float(road.width) * 0.5 + float(road.verge) + 2.0 + lateral
				var p: Vector3 = points[i] + normal * float(side) * offset + tangent * along
				p.y = 0.0
				if not _allowed(world, p, tangent, LENGTH, legacy, cells): continue
				var near_fort = fort_center != null and p.distance_to(fort_center) < FORT_APPROACH_RADIUS
				if fort_center != null and not near_fort and outside_fort_count >= MAX_DETAILS - FORT_DETAIL_RESERVE: continue
				var duplicate = false
				for existing in result:
					if p.distance_to(existing.position) < 2.3: duplicate = true; break
				if duplicate: continue
				result.append({"position": p, "direction": tangent, "length": LENGTH, "kind": kind, "road_index": road_index, "run": key, "sample": i, "original_position": p})
				if not near_fort: outside_fort_count += 1
				# Occasional loose rocks add a softer transition behind the boundary.
				if result.size() < MAX_DETAILS and roll % 4 == 0 and i % 6 == 0:
					var rock = p + normal * float(side) * 2.0
					var rock_near_fort = fort_center != null and rock.distance_to(fort_center) < FORT_APPROACH_RADIUS
					if (fort_center == null or rock_near_fort or outside_fort_count < MAX_DETAILS - FORT_DETAIL_RESERVE) and _allowed(world, rock, tangent, 0.7, legacy, cells):
						result.append({"position": rock, "direction": tangent, "length": 0.7, "kind": "clutter", "road_index": road_index})
						if not rock_near_fort: outside_fort_count += 1
	_join_runs(world, result, legacy, cells)
	if render: _add_batches(world, result)
	return result

# Connect adjacent samples at shared, slightly irregular joints.
# The final visible footprint is checked again against every protected area.
static func _joint_position(seed: String, previous: Dictionary, current: Dictionary) -> Vector3:
	var mid: Vector3 = (previous.original_position + current.original_position) / 2.0
	var direction: Vector3 = (current.original_position - previous.original_position).normalized()
	var normal = Vector3(-direction.z, 0, direction.x)
	var random = Generator.draw(seed, "scenery", "verge/joint/" + current.run, int(current.sample))
	return mid + normal * ((float(random % 91) - 45.0) / 100.0)

static func _join_runs(world: Node3D, details: Array, legacy: Array, cells: Dictionary) -> void:
	var grouped: Dictionary = {}
	for index in details.size():
		var item: Dictionary = details[index]
		if item.kind == "clutter": continue
		if not grouped.has(item.run): grouped[item.run] = []
		grouped[item.run].append(index)
	for indices in grouped.values():
		# Commit a joined run as a unit, so a rejected segment cannot leave
		# its neighbours attached to a different endpoint.
		var joined: Array = []
		var accepted = true
		for ordinal in indices.size():
			var index: int = indices[ordinal]
			var item: Dictionary = details[index]
			var start: Vector3 = item.position - item.direction * (LENGTH / 2.0)
			var finish: Vector3 = item.position + item.direction * (LENGTH / 2.0)
			if ordinal > 0:
				var previous: Dictionary = details[indices[ordinal - 1]]
				if int(previous.sample) + 2 == int(item.sample): start = _joint_position(world.session.manifest.seed, previous, item)
			if ordinal + 1 < indices.size():
				var next: Dictionary = details[indices[ordinal + 1]]
				if int(next.sample) == int(item.sample) + 2: finish = _joint_position(world.session.manifest.seed, item, next)
			var displacement = finish - start
			var length = displacement.length()
			if length < 0.01:
				accepted = false
				break
			var center = (start + finish) / 2.0
			var tangent = displacement / length
			if not _allowed(world, center, tangent, length, legacy, cells):
				accepted = false
				break
			joined.append({"position": center, "direction": tangent, "length": length})
		if accepted:
			for ordinal in indices.size():
				var item: Dictionary = details[indices[ordinal]]
				item.position = joined[ordinal].position
				item.direction = joined[ordinal].direction
				item.length = joined[ordinal].length

static func _legacy_segments(world: Node3D) -> Array:
	var m: Dictionary = world.session.manifest
	var stage: Vector3 = Generator.position(m, "cart_staging")
	var approach: Vector3 = Generator.position(m, "cart_approach")
	var delivery: Vector3 = Generator.position(m, "recipient") + Vector3(-6, 0, 3)
	var lines: Array = [[stage, approach]]
	for route in ["bridge", "causeway"]:
		var crossing: Vector3 = Generator.position(m, route)
		lines.append([approach, Vector3(-19, 0, crossing.z)])
		lines.append([Vector3(-19, 0, crossing.z), Vector3(19, 0, crossing.z)])
		lines.append([Vector3(19, 0, crossing.z), delivery])
	return lines

static func _road_cells(paths: Array) -> Dictionary:
	# Index sampled road segments by expanded bounds; checking one cell per
	# sample keeps the many frontage and duplicated route polylines cheap.
	var cells: Dictionary = {}
	for path in paths:
		var pts: PackedVector3Array = path.points
		var radius: float = float(path.width) * 0.5 + ROAD_MARGIN
		for j in range(1, pts.size()):
			var a = Vector2(pts[j - 1].x, pts[j - 1].z)
			var b = Vector2(pts[j].x, pts[j].z)
			var x0 = floori((minf(a.x, b.x) - radius) / CELL_SIZE)
			var x1 = floori((maxf(a.x, b.x) + radius) / CELL_SIZE)
			var z0 = floori((minf(a.y, b.y) - radius) / CELL_SIZE)
			var z1 = floori((maxf(a.y, b.y) + radius) / CELL_SIZE)
			var record = {"a": a, "b": b, "radius": radius}
			for x in range(x0, x1 + 1):
				for z in range(z0, z1 + 1):
					var key = Vector2i(x, z)
					if not cells.has(key): cells[key] = []
					cells[key].append(record)
	return cells

static func _allowed(world: Node3D, p: Vector3, tangent: Vector3, length: float, legacy: Array, cells: Dictionary) -> bool:
	for offset in [-0.5, 0.0, 0.5]:
		var sample: Vector3 = p + tangent * (length * offset)
		var v = Vector2(sample.x, sample.z)
		# Stay off the river, crossings, site approaches and quest anchors.
		if absf(sample.x) < 27.0 or absf(sample.x) > 210.0 or absf(sample.z) > 165.0: return false
		if world._castle_reserved(v, 5.0): return false
		for anchor in world.session.manifest.positions.values():
			if v.distance_to(Vector2(anchor[0] / 100.0, anchor[2] / 100.0)) < 12.0: return false
		for house in world.settlement_houses:
			if absf(sample.x - house.x) < 9.0 and absf(sample.z - house.z) < 10.0: return false
		for yard in world.settlement_yards:
			var d: Vector3 = sample - yard.center
			if absf(d.x) < float(yard.radius_x) + 3.0 and absf(d.z) < float(yard.radius_z) + 3.0: return false
		for line in legacy:
			var nearest = Geometry2D.get_closest_point_to_segment(v, Vector2(line[0].x, line[0].z), Vector2(line[1].x, line[1].z))
			if v.distance_to(nearest) < LEGACY_MARGIN: return false
		var cell = Vector2i(floori(v.x / CELL_SIZE), floori(v.y / CELL_SIZE))
		for segment in cells.get(cell, []):
			var nearest = Geometry2D.get_closest_point_to_segment(v, segment.a, segment.b)
			if v.distance_to(nearest) < segment.radius: return false
	return true

static func _batch(parent: Node3D, name: String, shape: Mesh, colour: Color, transforms: Array) -> void:
	if transforms.is_empty(): return
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape
	mm.instance_count = transforms.size()
	for i in transforms.size(): mm.set_instance_transform(i, transforms[i])
	var instance = MultiMeshInstance3D.new()
	instance.name = name
	instance.add_to_group("roadside_dressing")
	instance.multimesh = mm
	var mat = StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 1.0
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

static func _box(size: Vector3) -> BoxMesh:
	var mesh = BoxMesh.new()
	mesh.size = size
	return mesh

static func _add_batches(world: Node3D, details: Array) -> void:
	var posts: Array = []
	var rails: Array = []
	var stones: Array = []
	var rubble: Array = []
	var plants: Array = []
	var post_positions: Dictionary = {}
	for item in details:
		var p: Vector3 = item.position
		var d: Vector3 = item.direction
		var length: float = item.length
		var basis = Basis(Vector3.UP, atan2(d.x, d.z))
		if item.kind == "fence":
			for end in [-1, 1]:
				var foot = p + d * (float(end) * length / 2.0)
				var key = Vector2i(roundi(foot.x * 100.0), roundi(foot.z * 100.0))
				if not post_positions.has(key):
					post_positions[key] = true
					posts.append(Transform3D(basis, foot + Vector3.UP * 0.45))
			for height in [0.38, 0.73]:
				rails.append(Transform3D(basis * Basis.from_scale(Vector3(1, 1, length / LENGTH)), p + Vector3.UP * height))
		elif item.kind == "stone":
			# Each seeded slot can be empty, with irregular boulders and a
			# broken upper course rather than a uniform row of identical stones.
			var count = maxi(2, floori(length / 0.48))
			var key = "verge/stone/%.2f/%.2f" % [p.x, p.z]
			for n in count:
				var random = Generator.draw(world.session.manifest.seed, "scenery", key, n)
				if (random >> 3) % 100 < 26: continue
				var along = -length * 0.5 + (float(n) + 0.5) * length / count
				var width = 0.30 + float((random >> 10) % 30) / 100.0
				var height = 0.20 + float((random >> 16) % 24) / 100.0
				var depth = length / count * (0.55 + float((random >> 22) % 40) / 100.0)
				var scale = Vector3(width, height, depth)
				# Small independent offsets and rotations break the ruler-straight
				# rows while remaining within the tested clearance envelope.
				var normal = Vector3(-d.z, 0, d.x)
				var shape_random = Generator.draw(world.session.manifest.seed, "scenery", key + "/shape", n)
				var sideways = (float(shape_random % 61) - 30.0) / 100.0
				var forward = (float((shape_random >> 8) % 21) - 10.0) / 100.0
				var angle = deg_to_rad(float((shape_random >> 16) % 51) - 25.0)
				var stone_basis = basis * Basis(Vector3.UP, angle)
				var location = p + d * (along + forward) + normal * sideways
				stones.append(Transform3D(stone_basis * Basis.from_scale(scale), location + Vector3.UP * height * 0.5))
				if (random >> 6) % 100 < 50:
					var top_scale = scale * Vector3(0.78, 0.75, 0.70)
					stones.append(Transform3D(stone_basis * Basis.from_scale(top_scale), location + Vector3.UP * (height + top_scale.y * 0.5)))
		elif item.kind == "plant":
			# Use the same low-poly grass as the meadow, in small broken
			# clusters along the protected boundary footprint.
			var key = "verge/plant/%.2f/%.2f" % [p.x, p.z]
			var count = maxi(2, floori(length / 0.6))
			for n in count:
				var random = Generator.draw(world.session.manifest.seed, "scenery", key, n)
				if (random >> 4) % 100 < 22: continue
				var along = -length * 0.5 + (float(n) + 0.5) * length / count
				var scale = 0.45 + float((random >> 12) % 30) / 100.0
				var angle = float((random >> 19) % 360) * PI / 180.0
				var normal = Vector3(-d.z, 0, d.x)
				var offset = (float((random >> 8) % 71) - 35.0) / 100.0
				var forward = (float((random >> 27) % 31) - 15.0) / 100.0
				plants.append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale), p + d * (along + forward) + normal * offset))
		else:
			rubble.append(Transform3D(basis * Basis.from_scale(Vector3(0.55, 0.3, 0.65)), p + Vector3.UP * 0.15))
	var rough = SphereMesh.new()
	rough.radius = 0.5
	rough.height = 1.0
	rough.radial_segments = 5
	rough.rings = 3
	_batch(world.geometry, "RoadsideFencePosts", _box(Vector3(0.16, 0.9, 0.16)), Color("66543e"), posts)
	_batch(world.geometry, "RoadsideFenceRails", _box(Vector3(0.12, 0.13, LENGTH)), Color("806b4d"), rails)
	_batch(world.geometry, "RoadsideStoneWall", rough, Color("777c6c"), stones)
	_batch(world.geometry, "RoadsideRubble", rough, Color("89897a"), rubble)
	if not plants.is_empty():
		var source = load("res://assets/scenery/nature/Grass_1_A_Color1.gltf").instantiate()
		var grass_mesh: Mesh = source.get_child(0).mesh
		_batch(world.geometry, "RoadsidePlants", grass_mesh, Color("708c58"), plants)
		source.free()

const Generator = preload("res://src/world/generator.gd")
