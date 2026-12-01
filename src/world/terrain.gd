extends RefCounted

# Seeded hills are flattened around gameplay footprints and blended into the
# surrounding landscape. Grid values drive visual and physical surfaces alike.
const Generator = preload("res://src/world/generator.gd")
const River = preload("res://src/world/river.gd")
const DistrictLandscape = preload("res://src/world/district_landscape.gd")
const X_MIN = -220.0
const X_MAX = 220.0
const Z_MIN = -180.0
const Z_MAX = 180.0
const X_STEPS = 52
const Z_STEPS = 90
const DZ = 360.0 / Z_STEPS
const PAD = 7.0

static func create_hills(world: Node3D) -> Array:
	var hills: Array = []
	var seed: String = world.session.manifest.seed
	# A seeded ridge near the inn shows the changed terrain in ordinary play.
	# The exact same protected-area mask applies; this is not an obstruction.
	var inn: Vector3 = Generator.position(world.session.manifest, "inn")
	var accent = Generator.draw(seed, "terrain", "hill/inn-accent")
	hills.append({"center": Vector2(inn.x - 32.0, inn.z + 12.0), "radius": 27.0, "height": 6.5 + float(accent % 151) / 100.0})
	# Candidate order and draws are stable and independent of scene timing.
	for gz in range(8):
		for gx in range(10):
			var index = gz * 10 + gx
			var random = Generator.draw(seed, "terrain", "hill/candidate", index)
			if random % 100 >= 75: continue
			var x = -195.0 + float(gx) * 43.0 + float((random >> 8) % 1501) / 100.0 - 7.5
			var z = -155.0 + float(gz) * 43.0 + float((random >> 19) % 1501) / 100.0 - 7.5
			var shape_random = Generator.draw(seed, "terrain", "hill/shape", index)
			var radius = 17.0 + float(shape_random % 901) / 100.0
			var center = Vector2(x, z)
			if absf(x) > X_MAX - radius - 1.0 or absf(z) > Z_MAX - radius - 1.0: continue
			var overlaps = false
			for existing in hills:
				if center.distance_to(existing.center) < radius + float(existing.radius) + 2.0: overlaps = true; break
			if overlaps: continue
			var height = 5.0 * (0.9 + float((shape_random >> 10) % 71) / 100.0)
			hills.append({"center": center, "radius": radius, "height": height})
	return hills

# Return distance outside a protected axis-aligned footprint.
static func _rect_distance(p: Vector2, center: Vector2, half: Vector2) -> float:
	var d = (p - center).abs() - half
	return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length()

static func _road_index(world: Node3D, cell_size: float, blend: float) -> Dictionary:
	var cells: Dictionary = {}
	for road in world.road_paths:
		var points: PackedVector3Array = road.points
		# Protect roadside dressing as well as the verge, plus > one grid diagonal.
		var flat = float(road.width) * 0.5 + float(road.verge) + 6.0
		var reach = flat + blend
		for i in range(1, points.size()):
			var a = Vector2(points[i - 1].x, points[i - 1].z)
			var b = Vector2(points[i].x, points[i].z)
			var record = [a, b, flat]
			for x in range(floori((minf(a.x,b.x)-reach)/cell_size), floori((maxf(a.x,b.x)+reach)/cell_size)+1):
				for z in range(floori((minf(a.y,b.y)-reach)/cell_size), floori((maxf(a.y,b.y)+reach)/cell_size)+1):
					var key = Vector2i(x,z)
					if not cells.has(key): cells[key] = []
					cells[key].append(record)
	# Roadside objects retain their original ground poses. Preserve each actual
	# footprint, without forcing the whole rural verge to remain flat.
	for item in world.roadside_details:
		var p: Vector3 = item.position
		var d: Vector3 = item.direction
		var half = float(item.length) * 0.5
		var a = Vector2(p.x - d.x * half, p.z - d.z * half)
		var b = Vector2(p.x + d.x * half, p.z + d.z * half)
		var flat = 7.0
		var reach = flat + blend
		for x in range(floori((minf(a.x,b.x)-reach)/cell_size), floori((maxf(a.x,b.x)+reach)/cell_size)+1):
			for z in range(floori((minf(a.y,b.y)-reach)/cell_size), floori((maxf(a.y,b.y)+reach)/cell_size)+1):
				var key = Vector2i(x,z)
				if not cells.has(key): cells[key] = []
				cells[key].append([a,b,flat])
	return cells

static func _mask(world: Node3D, p: Vector2, cells: Dictionary, blend: float) -> float:
	# Distances include more than a mesh-cell diagonal, so interpolation cannot
	# lift the edges of fixed road overlays or protected building footprints.
	var banks: Vector2 = River.edges(world.river_profile, p.y)
	var clearance = maxf(banks.x - p.x, p.x - banks.y) - PAD
	for house in world.settlement_houses:
		clearance = minf(clearance, _rect_distance(p, Vector2(house.x, house.z), Vector2(9,10)) - PAD)
	for yard in world.settlement_yards:
		clearance = minf(clearance, _rect_distance(p, Vector2(yard.center.x, yard.center.z), Vector2(yard.radius_x, yard.radius_z)) - PAD)
	for anchor in world.session.manifest.positions.values():
		clearance = minf(clearance, p.distance_to(Vector2(anchor[0], anchor[2]) / 100.0) - 6.0 - PAD)
	for site in [Vector2(44,49), Vector2(84,62), Vector2(-68,-24), Vector2(94,-25)]:
		clearance = minf(clearance, p.distance_to(site) - 10.0 - PAD)
	clearance = minf(clearance, _rect_distance(p, Vector2(world.FORT_CENTER.x,world.FORT_CENTER.z), Vector2.ONE * world.FORT_HALF) - PAD)
	for tower in [world.WEST_WATCHTOWER, world.EAST_WATCHTOWER]:
		clearance = minf(clearance, _rect_distance(p, Vector2(tower.x, tower.z + 2.25), Vector2(3.5,5.75)) - PAD)
	var key = Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
	for road in cells.get(key, []):
		clearance = minf(clearance, p.distance_to(Geometry2D.get_closest_point_to_segment(p,road[0],road[1])) - float(road[2]))
		if clearance <= 0.0: return 0.0
	return smoothstep(0.0, blend, clearance)

# One grid row follows each bank; the same canonical shoreline samples are
# consumed by water geometry. Outer edges remain at the world boundary.
static func _grid_x(west: bool, bank: float, ix: int) -> float:
	var u = float(ix) / X_STEPS
	return lerpf(X_MIN, bank, u) if west else lerpf(bank, X_MAX, u)

static func build_field(world: Node3D, hills: Array) -> Dictionary:
	var cells = _road_index(world, 16.0, 18.0)
	var result: Dictionary = {}
	var west_edges = PackedFloat32Array()
	var east_edges = PackedFloat32Array()
	for iz in Z_STEPS + 1:
		var banks: Vector2 = River.edges(world.river_profile, Z_MIN + iz * DZ)
		west_edges.append(banks.x)
		east_edges.append(banks.y)
	result["west_edges"] = west_edges
	result["east_edges"] = east_edges
	for west in [true, false]:
		var values = PackedFloat32Array()
		values.resize((X_STEPS + 1) * (Z_STEPS + 1))
		var edges: PackedFloat32Array = west_edges if west else east_edges
		for iz in Z_STEPS + 1:
			var z = Z_MIN + iz * DZ
			for ix in X_STEPS + 1:
				var x = _grid_x(west, edges[iz], ix)
				var h = sample(hills, x, z)
				if h > 0.0: h *= _mask(world, Vector2(x, z), cells, 18.0)
				if world.district_attachment != null:
					h *= smoothstep(0.0, 20.0, DistrictLandscape.inner_distance(x, z))
					h *= DistrictLandscape.road_ground_weight(x + DistrictLandscape.OFFSET.x, z + DistrictLandscape.OFFSET.y)
				values[iz * (X_STEPS + 1) + ix] = h
		# Limit the rise by lowering only, preserving protected flat cells.
		var stride = X_STEPS + 1
		for pass_index in 3:
			for iz in Z_STEPS + 1:
				var dx = absf(_grid_x(west, edges[iz], 1) - _grid_x(west, edges[iz], 0))
				for ix in X_STEPS + 1:
					var i = iz * stride + ix
					if ix > 0: values[i] = minf(values[i], values[i-1] + dx * 0.38)
					if iz > 0: values[i] = minf(values[i], values[i-stride] + DZ * 0.34)
			for iz in range(Z_STEPS, -1, -1):
				var dx = absf(_grid_x(west, edges[iz], 1) - _grid_x(west, edges[iz], 0))
				for ix in range(X_STEPS, -1, -1):
					var i = iz * stride + ix
					if ix < X_STEPS: values[i] = minf(values[i], values[i+1] + dx * 0.38)
					if iz < Z_STEPS: values[i] = minf(values[i], values[i+stride] + DZ * 0.34)
		result["west" if west else "east"] = values
	return result

static func sample(hills: Array, x: float, z: float) -> float:
	var point = Vector2(x, z)
	for hill in hills:
		var u = point.distance_to(hill.center) / float(hill.radius)
		if u < 1.0:
			# Smoothly reaches zero with zero derivative at the hill edge.
			var t = 1.0 - u * u
			return float(hill.height) * t * t
	return 0.0

static func height(field: Dictionary, x: float, z: float) -> float:
	# Interpolate the *actual warped mesh triangle*, not a rectangular grid.
	# River edges are sampled on the same rows as the mesh and water.
	if field.is_empty() or x < X_MIN or x > X_MAX or z < Z_MIN or z > Z_MAX: return 0.0
	var fz = clampf((z - Z_MIN) / DZ, 0.0, Z_STEPS - 0.00001)
	var iz = floori(fz)
	var t = fz - iz
	var west_edges: PackedFloat32Array = field.west_edges
	var east_edges: PackedFloat32Array = field.east_edges
	var west_bank = lerpf(west_edges[iz], west_edges[iz + 1], t)
	var east_bank = lerpf(east_edges[iz], east_edges[iz + 1], t)
	if x > west_bank and x < east_bank: return 0.0
	var west = x <= west_bank
	var edges: PackedFloat32Array = west_edges if west else east_edges
	var bank = west_bank if west else east_bank
	var u = (x - X_MIN) / (bank - X_MIN) if west else (x - bank) / (X_MAX - bank)
	var fx = clampf(u * X_STEPS, 0.0, X_STEPS - 0.00001)
	var ix = floori(fx)
	var ax = _grid_x(west, edges[iz], ix)
	var bx = _grid_x(west, edges[iz], ix + 1)
	var cx = _grid_x(west, edges[iz + 1], ix)
	var dx = _grid_x(west, edges[iz + 1], ix + 1)
	var values: PackedFloat32Array = field["west" if west else "east"]
	var index = iz * (X_STEPS + 1) + ix
	var a = values[index]
	var b = values[index + 1]
	var c = values[index + X_STEPS + 1]
	var d = values[index + X_STEPS + 2]
	var left = (1.0 - t) * ax + t * cx
	var wb = (x - left) / (bx - ax)
	if wb <= 1.0 - t:
		return a * (1.0 - t - wb) + b * wb + c * t
	var wd = (x - (1.0 - t) * bx - t * cx) / (dx - cx)
	return b * (1.0 - t) + c * (t - wd) + d * wd

static func add_ground(parent: Node3D, field: Dictionary, material: Material, attachment: RefCounted = null) -> void:
	for west in [true, false]:
		var resources: Dictionary = attachment.ground_meshes.get(west, {}) if attachment != null else {}
		if resources.is_empty():
			var mesh := _ground_mesh(field, west, attachment != null)
			resources = {"mesh": mesh, "shape": mesh.create_trimesh_shape()}
			if attachment != null: attachment.ground_meshes[west] = resources
		var visual = MeshInstance3D.new()
		visual.name = "WestTerrain" if west else "EastTerrain"
		visual.mesh = resources.mesh
		visual.material_override = material
		parent.add_child(visual)
		var body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape = CollisionShape3D.new()
		shape.shape = resources.shape
		body.add_child(shape)
		visual.add_child(body)

static func _ground_mesh(field: Dictionary, west: bool, attached: bool) -> ArrayMesh:
	var edges: PackedFloat32Array = field["west_edges" if west else "east_edges"]
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var indices = PackedInt32Array()
	var colours := PackedColorArray()
	var values: PackedFloat32Array = field["west" if west else "east"]
	var stride = X_STEPS + 1
	for iz in Z_STEPS + 1:
		var z = Z_MIN + iz * DZ
		for ix in X_STEPS + 1:
			var x = _grid_x(west, edges[iz], ix)
			var i = iz * stride + ix
			vertices.append(Vector3(x, values[i], z))
			if attached:
				var paint := DistrictLandscape.road_colour_weight(x + DistrictLandscape.OFFSET.x, z + DistrictLandscape.OFFSET.y)
				var rim := 1.0 - smoothstep(0.0, 24.0, DistrictLandscape.inner_distance(x, z))
				var tint := DistrictLandscape.JOIN_GRASS.lerp(DistrictLandscape.BRANCH_COLOUR, paint)
				tint.a = maxf(rim, paint)
				colours.append(tint)
			var l = maxi(ix - 1, 0)
			var r = mini(ix + 1, X_STEPS)
			var near_z = maxi(iz - 1, 0)
			var far_z = mini(iz + 1, Z_STEPS)
			var span_x = _grid_x(west, edges[iz], r) - _grid_x(west, edges[iz], l)
			var gx = (values[iz * stride + r] - values[iz * stride + l]) / span_x
			var shift_x = _grid_x(west, edges[far_z], ix) - _grid_x(west, edges[near_z], ix)
			var gz = (values[far_z * stride + ix] - values[near_z * stride + ix] - gx * shift_x) / (float(far_z - near_z) * DZ)
			normals.append(Vector3(-gx, 1.0, -gz).normalized())
	for iz in Z_STEPS:
		for ix in X_STEPS:
			var a = iz * (X_STEPS + 1) + ix
			var b = a + 1
			var c = a + X_STEPS + 1
			var d = c + 1
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	if attached: arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
