extends RefCounted
## Small signs of use beside the road. Each kit shares one opaque surface.

const VARIANT_COUNT := 3
const END_GRAIN := Color("e0b47c")
const BARK := Color("765040")
const OAK := Color("a77953")
const GREYWASH := Color("7f9083")
const SLATE := Color("73736a")
const LINEN := Color("b9a07d")
const CLAY := Color("bc7457")
const TRIM := Color("58493a")
const IRON := Color("666b63")

static var _meshes: Array[ArrayMesh] = [null, null, null]
static var _hulls: Dictionary = {}


static func mesh(variant: int) -> Mesh:
	if _meshes[variant] == null:
		_build(variant)
	return _meshes[variant]


static func hulls(variant: int) -> Array[PackedVector3Array]:
	if _meshes[variant] == null:
		_build(variant)
	return _hulls[variant]


static func _build(variant: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blockers: Array[PackedVector3Array]
	match variant:
		0: blockers = _wood_rack(surface)
		1: blockers = _repair_cache(surface)
		2: blockers = _rest_bench(surface)
	_meshes[variant] = surface.commit()
	_hulls[variant] = blockers


static func _wood_rack(surface: SurfaceTool) -> Array[PackedVector3Array]:
	# Close-set cut ends convey the grain. The uneven upper course keeps the
	# rack from reading as a rectangular block in the overhead view.
	for side in [-1.0, 1.0]:
		_box(surface, Vector3(side * 0.73, 0.10, 0), Vector3(0.30, 0.20, 1.13), SLATE)
		_box(surface, Vector3(side * 0.79, 0.20, 0), Vector3(0.16, 0.15, 1.31), OAK)
		for end in [-1.0, 1.0]:
			_box(surface, Vector3(side * 0.78, 0.57, end * 0.43), Vector3(0.12, 0.80, 0.14), BARK)
	for row in 3:
		var count := 4 if row == 0 else 3
		for column in count:
			var phase := float(column * 7 + row * 11)
			var offset := 0.018 * sin(phase)
			var x := (float(column) - float(count - 1) * 0.5) * (0.34 if row == 0 else 0.39) + offset
			var width := 0.32 + 0.035 * cos(phase * 2.0)
			var depth := 0.98 + 0.19 * sin(phase * 1.8)
			_split_piece(surface, Vector3(x, 0.30 + row * 0.22, offset * 3.0),
				width, depth, 0.17 + 0.19 * cos(phase), 0.02 + float((column + row) % 3) * 0.08)
	_split_piece(surface, Vector3(0.94, 0.11, 0.48), 0.18, 0.52, -0.6, 0.22)
	_split_piece(surface, Vector3(0.79, 0.06, 0.88), 0.12, 0.24, 1.0, 0.38)
	_box(surface, Vector3(-0.11, 0.025, 0.84), Vector3(0.26, 0.05, 0.075), END_GRAIN, -0.35)
	return [_bounds(Vector3(0, 0.50, 0), Vector3(1.68, 0.98, 1.10))]


static func _repair_cache(surface: SurfaceTool) -> Array[PackedVector3Array]:
	# Scuffed paint, iron bands and a sand-coloured rope distinguish this
	# maintenance pile from the warm untreated woods at the rest bench.
	_crate(surface, Vector3(-0.53, 0.29, 0.08), Vector3(0.96, 0.58, 0.73), 0.12, GREYWASH)
	_crate(surface, Vector3(-0.39, 0.76, 0.03), Vector3(0.61, 0.36, 0.53), -0.14, OAK.lightened(0.14))
	_barrel(surface, Vector3(0.45, 0, -0.17))
	_rope(surface, Vector3(0.46, 0.035, 0.48))
	_bevel_box(surface, Vector3(-0.72, 0.087, 0.64), Vector3(0.45, 0.17, 0.25), -0.26, Color("a89566"), 0.06)
	_box(surface, Vector3(-0.68, 0.176, 0.64), Vector3(0.054, 0.024, 0.27), TRIM, -0.26)
	_box(surface, Vector3(0.04, 0.041, 0.83), Vector3(0.54, 0.077, 0.085), OAK, -0.51)
	_box(surface, Vector3(0.30, 0.049, 0.95), Vector3(0.14, 0.091, 0.18), IRON, -0.51)
	return [_bounds(Vector3(-0.49, 0.47, 0.07), Vector3(0.96, 0.94, 0.73), 0.12),
		_bounds(Vector3(0.45, 0.40, -0.17), Vector3(0.61, 0.80, 0.61))]


static func _rest_bench(surface: SurfaceTool) -> Array[PackedVector3Array]:
	for side in [-1.0, 1.0]:
		_bevel_box(surface, Vector3(side * 0.67, 0.14, -0.04), Vector3(0.29, 0.28, 0.51),
			side * 0.08, SLATE, 0.085)
		_box(surface, Vector3(side * 0.67, 0.32, -0.04), Vector3(0.26, 0.13, 0.47), BARK)
	_bevel_box(surface, Vector3(0, 0.42, -0.04), Vector3(2.22, 0.16, 0.52), 0.025, OAK.lightened(0.12), 0.09)
	_box(surface, Vector3(0.01, 0.436, 0.212), Vector3(1.98, 0.065, 0.024), OAK.darkened(0.18), 0.025)
	_box(surface, Vector3(-0.32, 0.501, -0.04), Vector3(1.12, 0.007, 0.022), END_GRAIN.lerp(OAK, 0.29), 0.035)
	# A faded satchel and its strap pick up cool colours against the clay.
	_bevel_box(surface, Vector3(-0.54, 0.62, -0.02), Vector3(0.49, 0.25, 0.38), 0.22, LINEN, 0.095)
	_box(surface, Vector3(-0.54, 0.737, -0.014), Vector3(0.37, 0.05, 0.27), Color("a58b69"), 0.22)
	for x in [-0.67, -0.43]:
		_box(surface, Vector3(x, 0.758, -0.004), Vector3(0.051, 0.023, 0.30), Color("617c72"), 0.22)
	_box(surface, Vector3(-0.44, 0.771, 0.076), Vector3(0.073, 0.023, 0.065), Color("dcc189"), 0.22)
	_jug(surface, Vector3(1.10, 0, 0.41), CLAY, 1.0)
	_jug(surface, Vector3(0.67, 0, 0.53), Color("c8a375"), 0.57)
	return [_bounds(Vector3(0, 0.24, -0.04), Vector3(2.14, 0.49, 0.48), 0.025)]


static func _crate(surface: SurfaceTool, center: Vector3, size: Vector3, yaw: float, colour: Color) -> void:
	_bevel_box(surface, center, size, yaw, colour, 0.06)
	var basis := Basis(Vector3.UP, yaw)
	var top := center + Vector3.UP * size.y * 0.5
	for side in [-1.0, 1.0]:
		var brace := basis * Vector3(side * size.x * 0.28, 0.025, 0)
		_box(surface, top + brace, Vector3(0.10, 0.055, size.z - 0.05), END_GRAIN, yaw)
		# Dark front joints are thick enough to read at game zoom.
		var joint := basis * Vector3(0, side * size.y * 0.16, size.z * 0.5 + 0.007)
		_box(surface, center + joint, Vector3(size.x * 0.77, 0.024, 0.018), colour.darkened(0.23), yaw)


static func _split_piece(surface: SurfaceTool, center: Vector3, width: float, depth: float, yaw: float, tone: float) -> void:
	var cross_section := [Vector2(-0.45, -0.27), Vector2(-0.51, 0.13), Vector2(-0.16, 0.46),
		Vector2(0.32, 0.32), Vector2(0.53, -0.17)]
	var basis := Basis(Vector3.UP, yaw)
	var rear := PackedVector3Array()
	var front := PackedVector3Array()
	for point: Vector2 in cross_section:
		rear.append(center + basis * Vector3(point.x * width, point.y * width * 0.95, -depth * 0.5))
		front.append(center + basis * Vector3(point.x * width * 0.86, point.y * width, depth * 0.5))
	for i in rear.size():
		var j := (i + 1) % rear.size()
		var side_tint := BARK.lerp(OAK, tone) if i <= 1 or i == 4 else END_GRAIN.lerp(OAK, 0.43 + tone)
		_quad_out(surface, rear[i], rear[j], front[j], front[i], center, side_tint)
	for i in range(1, rear.size() - 1):
		_face_out(surface, rear[0], rear[i], rear[i + 1], center, END_GRAIN.lerp(OAK, tone + 0.12))
		_face_out(surface, front[0], front[i], front[i + 1], center, END_GRAIN.lerp(OAK, tone))
	var cut := center + basis * Vector3(-0.035 * width, 0.015 * width, depth * 0.5 + 0.003)
	var grain_width := width * 0.29
	_quad_out(surface, cut + basis * Vector3(-grain_width, 0.003, 0), cut + basis * Vector3(-grain_width * 0.35, 0.028, 0),
		cut + basis * Vector3(grain_width, 0.02, 0), cut + basis * Vector3(grain_width * 0.76, 0.008, 0),
		center, END_GRAIN.lerp(BARK, 0.45))


static func _barrel(surface: SurfaceTool, center: Vector3) -> void:
	var levels := [Vector2(0.02, 0.245), Vector2(0.13, 0.289), Vector2(0.23, 0.315),
		Vector2(0.55, 0.315), Vector2(0.64, 0.287), Vector2(0.76, 0.245)]
	_round_skin(surface, center, levels, [OAK, IRON, OAK, IRON, OAK], END_GRAIN.lerp(OAK, 0.40), 8)
	_box(surface, center + Vector3(0, 0.763, 0.028), Vector3(0.44, 0.012, 0.03), BARK)
	_box(surface, center + Vector3(0.07, 0.789, -0.078), Vector3(0.073, 0.049, 0.071), TRIM, 0.29)


static func _rope(surface: SurfaceTool, center: Vector3) -> void:
	var levels := [Vector2(-0.008, 0.24), Vector2(0.059, 0.24), Vector2(0.136, 0.195),
		Vector2(0.136, 0.100), Vector2(0.025, 0.074)]
	_round_skin(surface, center, levels, [TRIM.lerp(LINEN, 0.83), LINEN, END_GRAIN, LINEN.darkened(0.19)],
		LINEN.darkened(0.38), 8)
	_box(surface, center + Vector3(0.19, 0.035, 0.13), Vector3(0.29, 0.057, 0.057), LINEN, 0.59)


static func _jug(surface: SurfaceTool, center: Vector3, colour: Color, scale: float) -> void:
	var shape := [Vector2(0.01, 0.105), Vector2(0.15, 0.19), Vector2(0.34, 0.17),
		Vector2(0.43, 0.081), Vector2(0.50, 0.081), Vector2(0.54, 0.102)]
	var levels: Array[Vector2] = []
	for level: Vector2 in shape:
		levels.append(level * scale)
	_round_skin(surface, center, levels, [colour, colour, colour.lightened(0.12), colour.darkened(0.11),
		colour.lightened(0.22)], colour.darkened(0.48), 7)
	if scale < 0.8: return
	# The three clay bands leave an opening that reads as a pitcher handle.
	_box(surface, center + Vector3(0.13, 0.375, 0), Vector3(0.13, 0.065, 0.07), colour)
	_box(surface, center + Vector3(0.22, 0.30, 0), Vector3(0.075, 0.17, 0.07), colour)
	_box(surface, center + Vector3(0.17, 0.22, 0), Vector3(0.12, 0.063, 0.07), colour)


static func _round_skin(surface: SurfaceTool, center: Vector3, levels: Array, colours: Array, lid: Color, sides: int) -> void:
	var rings: Array[PackedVector3Array] = []
	for level: Vector2 in levels:
		var points := PackedVector3Array()
		for i in sides:
			var angle := (i + 0.5) * TAU / sides
			points.append(center + Vector3(cos(angle) * level.y, level.x, sin(angle) * level.y))
		rings.append(points)
	for row in range(rings.size() - 1):
		for i in sides:
			var j := (i + 1) % sides
			var tint: Color = colours[row] * (1.0 + 0.048 * sin(i * 2.39))
			_quad(surface, rings[row][i], rings[row][j], rings[row + 1][j], rings[row + 1][i], tint)
	var top := rings[rings.size() - 1]
	for i in range(1, sides - 1):
		_face(surface, top[0], top[i], top[i + 1], lid)


static func _box(surface: SurfaceTool, center: Vector3, size: Vector3, colour: Color, yaw := 0.0) -> void:
	var points := _bounds(center, size, yaw)
	for side in 4:
		var next := (side + 1) % 4
		_quad(surface, points[side], points[next], points[4 + next], points[4 + side], colour.darkened(0.11))
	_quad(surface, points[4], points[5], points[6], points[7], colour)
	_quad(surface, points[3], points[2], points[1], points[0], colour.darkened(0.30))


static func _bevel_box(surface: SurfaceTool, center: Vector3, size: Vector3, yaw: float, colour: Color, bevel: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var half := size * 0.5
	var x := half.x
	var z := half.z
	var b := minf(bevel, minf(x, z) * 0.65)
	var corners := [Vector2(x - b, z), Vector2(-x + b, z), Vector2(-x, z - b), Vector2(-x, -z + b),
		Vector2(-x + b, -z), Vector2(x - b, -z), Vector2(x, -z + b), Vector2(x, z - b)]
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for point: Vector2 in corners:
		bottom.append(center + basis * Vector3(point.x, -half.y, point.y))
		top.append(center + basis * Vector3(point.x * 0.94, half.y, point.y * 0.94))
	for i in top.size():
		var j := (i + 1) % top.size()
		_quad(surface, bottom[i], bottom[j], top[j], top[i], colour.darkened(0.10 if i % 2 == 0 else 0.20))
	for i in range(1, top.size() - 1):
		_face(surface, top[0], top[i], top[i + 1], colour)
		_face(surface, bottom[0], bottom[i + 1], bottom[i], colour.darkened(0.25))


static func _bounds(center: Vector3, size: Vector3, yaw := 0.0) -> PackedVector3Array:
	var points := PackedVector3Array()
	var basis := Basis(Vector3.UP, yaw)
	var half := size * 0.5
	for y in [-half.y, half.y]:
		for corner in [Vector2(half.x, half.z), Vector2(-half.x, half.z),
			Vector2(-half.x, -half.z), Vector2(half.x, -half.z)]:
			points.append(center + basis * Vector3(corner.x, y, corner.y))
	return points


static func _quad_out(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, colour: Color) -> void:
	_face_out(surface, a, b, c, inside, colour)
	_face_out(surface, a, c, d, inside, colour)


static func _face_out(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, colour: Color) -> void:
	if (c - a).cross(b - a).dot(a - inside) > 0.0:
		_face(surface, a, b, c, colour)
	else:
		_face(surface, a, c, b, colour)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	_face(surface, a, b, c, colour)
	_face(surface, a, c, d, colour)


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, colour: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	surface.set_normal(normal)
	surface.set_color(colour)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
