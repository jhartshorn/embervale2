extends RefCounted

# The demo uses isolated, smooth hills. Their entire footprint stays outside
# existing flat routes and gameplay sites, including a mesh-cell safety margin.
# All hills are nonnegative so the district's existing fixed-height anchors
# and player recovery points can remain on the original flat surface.
const Generator = preload("res://src/world/generator.gd")
const X_MIN = -220.0
const X_MAX = 220.0
const RIVER_EDGE = 14.0
const Z_MIN = -180.0
const Z_MAX = 180.0
const X_STEPS = 52
const Z_STEPS = 90
const DX = 206.0 / X_STEPS
const DZ = 360.0 / Z_STEPS
const PAD = 7.0

static func create_hills(world: Node3D) -> Array:
	var hills: Array = []
	var seed: String = world.session.manifest.seed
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
			if absf(x) < RIVER_EDGE + radius + PAD or absf(x) > X_MAX - radius - 1.0 or absf(z) > Z_MAX - radius - 1.0: continue
			if not _hill_allowed(world, center, radius): continue
			var overlaps = false
			for existing in hills:
				if center.distance_to(existing.center) < radius + float(existing.radius) + 2.0: overlaps = true; break
			if overlaps: continue
			var height = 5.0 * (0.9 + float((shape_random >> 10) % 71) / 100.0)
			hills.append({"center": center, "radius": radius, "height": height})
	return hills

static func _hill_allowed(world: Node3D, center: Vector2, radius: float) -> bool:
	var margin = radius + PAD
	if world._castle_reserved(center, margin): return false
	for house in world.settlement_houses:
		if absf(center.x - house.x) < margin + 9.0 and absf(center.y - house.z) < margin + 10.0: return false
	for yard in world.settlement_yards:
		if absf(center.x - yard.center.x) < margin + float(yard.radius_x) and absf(center.y - yard.center.z) < margin + float(yard.radius_z): return false
	for anchor in world.session.manifest.positions.values():
		if center.distance_to(Vector2(anchor[0], anchor[2]) / 100.0) < margin + 14.0: return false
	# Fixed scenery and enemy spawn points outside the manifest also need level
	# ground. Both signs and their interaction positions remain at height zero.
	for site in [Vector2(44, 49), Vector2(84, 62), Vector2(-68, -24), Vector2(94, -25)]:
		if center.distance_to(site) < margin + 10.0: return false
	for road in world.road_paths:
		var pts: PackedVector3Array = road.points
		for i in range(1, pts.size()):
			var a = Vector2(pts[i - 1].x, pts[i - 1].z)
			var b = Vector2(pts[i].x, pts[i].z)
			var q = Geometry2D.get_closest_point_to_segment(center, a, b)
			if center.distance_to(q) < margin + float(road.width) * 0.5 + float(road.verge): return false
	return true

static func sample(hills: Array, x: float, z: float) -> float:
	var point = Vector2(x, z)
	for hill in hills:
		var u = point.distance_to(hill.center) / float(hill.radius)
		if u < 1.0:
			# Smoothly reaches zero with zero derivative at the hill edge.
			var t = 1.0 - u * u
			return float(hill.height) * t * t
	return 0.0

static func height(hills: Array, x: float, z: float) -> float:
	# Match the two triangles used by the visual and collision mesh exactly,
	# rather than placing small objects on the underlying smooth analytic hill.
	if absf(x) < RIVER_EDGE or absf(x) > X_MAX or z < Z_MIN or z > Z_MAX: return 0.0
	var x0 = X_MIN if x < 0.0 else RIVER_EDGE
	var fx = clampf((x - x0) / DX, 0.0, X_STEPS - 0.00001)
	var fz = clampf((z - Z_MIN) / DZ, 0.0, Z_STEPS - 0.00001)
	var ix = floori(fx)
	var iz = floori(fz)
	fx -= ix
	fz -= iz
	var xx = x0 + ix * DX
	var zz = Z_MIN + iz * DZ
	var a = sample(hills, xx, zz)
	var b = sample(hills, xx + DX, zz)
	var c = sample(hills, xx, zz + DZ)
	var d = sample(hills, xx + DX, zz + DZ)
	if fx + fz <= 1.0: return a * (1.0 - fx - fz) + b * fx + c * fz
	return d * (fx + fz - 1.0) + b * (1.0 - fz) + c * (1.0 - fx)

static func add_ground(parent: Node3D, hills: Array, material: Material) -> void:
	for x0 in [X_MIN, RIVER_EDGE]:
		var vertices = PackedVector3Array()
		var normals = PackedVector3Array()
		var indices = PackedInt32Array()
		for iz in Z_STEPS + 1:
			var z = Z_MIN + iz * DZ
			for ix in X_STEPS + 1:
				var x = x0 + ix * DX
				vertices.append(Vector3(x, sample(hills, x, z), z))
				var nx = sample(hills, x - DX, z) - sample(hills, x + DX, z)
				var nz = sample(hills, x, z - DZ) - sample(hills, x, z + DZ)
				normals.append(Vector3(nx / (2.0 * DX), 1.0, nz / (2.0 * DZ)).normalized())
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
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var visual = MeshInstance3D.new()
		visual.name = "WestTerrain" if x0 < 0 else "EastTerrain"
		visual.mesh = mesh
		visual.material_override = material
		parent.add_child(visual)
		var body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape = CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		body.add_child(shape)
		visual.add_child(body)
