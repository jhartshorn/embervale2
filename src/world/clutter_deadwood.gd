extends RefCounted

const VARIANT_COUNT := 3
const SIDES := 10
const BARK_SHADE := Color("4f3731")
const BARK_LIGHT := Color("916344")
const MOSS_SHADE := Color("657948")
const MOSS_LIGHT := Color("94a957")
const SAPWOOD := Color("d5a269")
const GROWTH_RING := Color("98613e")
const HEARTWOOD := Color("b8794e")
const HOLLOW_SHADE := Color("2c1e20")

static var meshes: Array[ArrayMesh] = [null, null, null]
static var collision_hulls: Array = [[], [], []]


static func mesh(variant: int) -> Mesh:
	if meshes[variant] == null:
		_build(variant)
	return meshes[variant]


static func hulls(variant: int) -> Array[PackedVector3Array]:
	if meshes[variant] == null:
		_build(variant)
	var result: Array[PackedVector3Array] = collision_hulls[variant]
	return result


static func _build(variant: int) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bounds: Array[PackedVector3Array]
	match variant:
		0: bounds = _hollow_log(surface)
		1: bounds = _uprooted_tree(surface)
		_: bounds = _broken_log(surface)
	meshes[variant] = surface.commit()
	collision_hulls[variant] = bounds


static func _hollow_log(surface: SurfaceTool) -> Array[PackedVector3Array]:
	var centres := PackedVector3Array([
		Vector3(-1.76, 0.51, 0.05), Vector3(-1.02, 0.54, 0.04),
		Vector3(0.76, 0.52, 0.10), Vector3(1.67, 0.48, -0.05),
	])
	var radii := PackedVector2Array([
		Vector2(0.55, 0.64), Vector2(0.57, 0.62), Vector2(0.52, 0.57), Vector2(0.50, 0.59),
	])
	var outer := _outer_rings(surface, centres, radii, 0.10, 0.63, 0.13)
	var inner: Array[PackedVector3Array] = []
	for index in centres.size():
		var depth := 0.67 if index in [0, centres.size() - 1] else 0.56
		inner.append(_inset(outer[index], centres[index] + Vector3.DOWN * 0.032, depth))
		if index == 0: continue
		for side in SIDES:
			var next := (side + 1) % SIDES
			var mouth := index in [1, centres.size() - 1]
			var lip := GROWTH_RING.darkened(0.14) if mouth else HOLLOW_SHADE
			var inner_colour := HOLLOW_SHADE.lightened(0.02 * (side % 3))
			var inward := centres[index].lerp(centres[index - 1], 0.5) - inner[index][side].lerp(inner[index - 1][next], 0.5)
			inward.x = 0.0
			var leading := lip if index == 1 else inner_colour
			var trailing := lip if index == centres.size() - 1 else inner_colour
			_quad(surface, inner[index - 1][side], inner[index - 1][next], inner[index][next], inner[index][side],
				leading, leading, trailing, trailing, inward)
	_mouth(surface, outer[0], inner[0], centres[0], Vector3.LEFT)
	_mouth(surface, outer[-1], inner[-1], centres[-1], Vector3.RIGHT)
	_branch(surface, Vector3(0.64, 0.82, 0.39), Vector3(0.93, 1.13, 0.66), 0.14, 0.07, 0.46)
	_branch(surface, Vector3(-1.17, 0.60, -0.40), Vector3(-1.49, 0.72, -0.79), 0.15, 0.058, 0.25)
	# The two lengths of bark leave the aperture clear between them.
	var cheeks: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for index in outer.size():
		for flank in cheeks.size():
			var direction := 1 if flank == 0 else -1
			for step in range(1, 5):
				cheeks[flank].append(outer[index][posmod(direction * step, SIDES)])
			cheeks[flank].append(inner[index][0])
	return cheeks


static func _uprooted_tree(surface: SurfaceTool) -> Array[PackedVector3Array]:
	var centres := PackedVector3Array([
		Vector3(-1.84, 0.53, -0.22), Vector3(-1.22, 0.48, -0.14),
		Vector3(0.37, 0.46, 0.03), Vector3(1.96, 0.34, 0.18),
	])
	var radii := PackedVector2Array([
		Vector2(0.59, 0.63), Vector2(0.54, 0.56), Vector2(0.46, 0.47), Vector2(0.34, 0.34),
	])
	var rings := _outer_rings(surface, centres, radii, 0.39, 0.25, 0.25)
	_wood_end(surface, rings[0], centres[0] + Vector3.LEFT * 0.05, Vector3.LEFT)
	_wood_end(surface, rings[-1], centres[-1], Vector3.RIGHT)
	_branch(surface, Vector3(-1.59, 0.57, 0.14), Vector3(-2.19, 0.25, 1.03), 0.24, 0.061, 0.22)
	_branch(surface, Vector3(-1.67, 0.50, -0.47), Vector3(-2.35, 0.26, -1.02), 0.22, 0.055, 0.18)
	_branch(surface, Vector3(-1.75, 0.80, -0.18), Vector3(-2.37, 0.91, -0.46), 0.21, 0.066, 0.09)
	_branch(surface, Vector3(0.41, 0.70, 0.29), Vector3(0.94, 1.19, 0.91), 0.23, 0.11, 0.08)
	var root := PackedVector3Array()
	root.append_array(rings[0])
	root.append_array(_ring(Vector3(-2.18, 0.25, 0.95), Vector2(0.061, 0.076), 0.0, 0.0, 6))
	return [_trunk_hull(rings), root]


static func _broken_log(surface: SurfaceTool) -> Array[PackedVector3Array]:
	var near_centres := PackedVector3Array([
		Vector3(-1.61, 0.34, -0.21), Vector3(-0.99, 0.46, -0.15), Vector3(0.27, 0.51, 0.04),
	])
	var far_centres := PackedVector3Array([
		Vector3(0.49, 0.36, 0.36), Vector3(1.17, 0.33, 0.47), Vector3(1.77, 0.26, 0.63),
	])
	var near := _outer_rings(surface, near_centres,
		PackedVector2Array([Vector2(0.37, 0.44), Vector2(0.50, 0.57), Vector2(0.53, 0.56)]), 0.22, 0.92, 0.28)
	var far := _outer_rings(surface, far_centres,
		PackedVector2Array([Vector2(0.39, 0.41), Vector2(0.37, 0.37), Vector2(0.27, 0.30)]), 0.49, 0.84, 0.12)
	_wood_end(surface, near[0], near_centres[0], Vector3.LEFT)
	_wood_end(surface, near[-1], near_centres[-1] + Vector3.RIGHT * 0.12, Vector3.RIGHT)
	_wood_end(surface, far[0], far_centres[0] + Vector3.LEFT * 0.04, Vector3.LEFT)
	_wood_end(surface, far[-1], far_centres[-1], Vector3.RIGHT)
	_branch(surface, Vector3(-1.12, 0.60, -0.48), Vector3(-0.86, 0.76, -1.01), 0.13, 0.064, 0.57)
	return [_trunk_hull(near), _trunk_hull(far)]


static func _outer_rings(surface: SurfaceTool, centres: PackedVector3Array, radii: PackedVector2Array,
		phase: float, moss: float, splinter: float) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	for index in centres.size():
		var edge := splinter if index in [0, centres.size() - 1] else 0.0
		rings.append(_ring(centres[index], radii[index], phase, edge, SIDES))
		if index == 0: continue
		for side in SIDES:
			var next := (side + 1) % SIDES
			var a := rings[index - 1][side]
			var b := rings[index - 1][next]
			var c := rings[index][next]
			var d := rings[index][side]
			var outward := (a + b + c + d) * 0.25 - (centres[index] + centres[index - 1]) * 0.5
			outward.x = 0.0
			var prior := _bark(side, index - 1, phase, moss)
			var current := _bark(side, index, phase, moss)
			_quad(surface, a, b, c, d, prior, prior, current, current, outward)
			if sin(side * 3.67 + index * 2.11 + phase * 7.0) > 0.40:
				_bark_scar(surface, a, c, d, prior.lerp(current, 0.5), outward, phase)
	return rings


static func _bark_scar(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		colour: Color, outward: Vector3, phase: float) -> void:
	# Follow the face plane so these irregular cracks sit on the bark without
	# cutting into the trunk or requiring a second surface or material.
	var lift := outward.normalized() * 0.008
	var first := a.lerp(c, 0.13 + phase * 0.15).lerp(b, 0.17) + lift
	var point := a.lerp(c, 0.72 + phase * 0.22).lerp(b, 0.10) + lift
	var upper := a.lerp(c, 0.43).lerp(b, 0.25) + lift
	var lower := a.lerp(c, 0.54).lerp(b, 0.15) + lift
	_quad(surface, first, upper, point, lower, colour, colour.darkened(0.40),
		colour, colour.darkened(0.25), outward)


static func _ring(centre: Vector3, radius: Vector2, phase: float, splinter: float, sides: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	for side in sides:
		var angle := TAU * float(side) / sides + phase
		var lobe := 1.0 + 0.09 * sin(side * 2.31 + 3.5 * phase)
		var bite := splinter * (0.54 * sin(side * 2.56 + phase) + 0.45 * cos(side * 1.15))
		result.append(centre + Vector3(bite, cos(angle) * radius.x * lobe, sin(angle) * radius.y * lobe))
	return result


static func _bark(side: int, section: int, phase: float, moss: float) -> Color:
	var hue := 0.50 + 0.26 * sin(side * 2.99 + phase) + 0.15 * cos(section * 1.62 + side)
	var colour := BARK_SHADE.lerp(BARK_LIGHT, hue)
	var crown := cos(TAU * (side + 0.5) / SIDES + phase)
	var patch := crown + 0.39 * sin(section * 1.87 + side * 1.71 + phase)
	var green := smoothstep(0.23, 1.05, patch) * moss
	return colour.lerp(MOSS_SHADE.lerp(MOSS_LIGHT, clampf(0.45 * patch, 0.0, 0.72)), green)


static func _inset(ring: PackedVector3Array, centre: Vector3, amount: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for vertex in ring:
		result.append(centre.lerp(vertex, amount))
	return result


static func _mouth(surface: SurfaceTool, outer: PackedVector3Array, inner: PackedVector3Array, centre: Vector3, direction: Vector3) -> void:
	var bark_edge := _inset(outer, centre, 0.85)
	for side in SIDES:
		var next := (side + 1) % SIDES
		var rim := SAPWOOD.darkened(0.22 + 0.07 * sin(side * 2.7))
		var grain := GROWTH_RING.lightened(0.09 + 0.04 * sin(side))
		_quad(surface, outer[side], outer[next], bark_edge[next], bark_edge[side],
			BARK_SHADE, BARK_SHADE, rim, rim, direction)
		_quad(surface, bark_edge[side], bark_edge[next], inner[next], inner[side],
			rim, rim, grain, grain, direction)


static func _wood_end(surface: SurfaceTool, outer: PackedVector3Array, centre: Vector3, direction: Vector3) -> void:
	var edge := _inset(outer, centre, 0.83)
	var ring := _inset(outer, centre + Vector3(0.0, 0.0, 0.027), 0.57)
	for side in SIDES:
		var next := (side + 1) % SIDES
		var shade := sin(side * 1.43) * 0.09
		var sap := SAPWOOD.lightened(shade)
		var wood := HEARTWOOD.lightened(shade)
		_quad(surface, outer[side], outer[next], edge[next], edge[side],
			BARK_SHADE, BARK_SHADE, sap, sap, direction)
		_quad(surface, edge[side], edge[next], ring[next], ring[side],
			sap, sap, GROWTH_RING, GROWTH_RING, direction)
		_face(surface, ring[side], ring[next], centre, wood, wood, HEARTWOOD.darkened(0.17), direction)


static func _branch(surface: SurfaceTool, start: Vector3, finish: Vector3, base: float, tip: float, moss: float) -> void:
	var axis := (finish - start).normalized()
	var across := axis.cross(Vector3.UP).normalized()
	var vertical := axis.cross(across)
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	const SIDES_PER_BRANCH := 6
	for side in SIDES_PER_BRANCH:
		var angle := TAU * side / SIDES_PER_BRANCH
		var ray := across * cos(angle) + vertical * sin(angle)
		lower.append(start + ray * base)
		upper.append(finish + ray * tip + axis * (0.055 * sin(side * 2.1)))
	for side in SIDES_PER_BRANCH:
		var next := (side + 1) % SIDES_PER_BRANCH
		var outward := lower[side].lerp(lower[next], 0.5) - start
		var bark := _bark(side, 1, 0.0, moss)
		_quad(surface, lower[side], lower[next], upper[next], upper[side],
			bark, bark, bark.lightened(0.18), bark.lightened(0.18), outward)
		_face(surface, upper[side], upper[next], finish, SAPWOOD, SAPWOOD, GROWTH_RING, axis)


static func _trunk_hull(rings: Array[PackedVector3Array]) -> PackedVector3Array:
	var result := PackedVector3Array()
	for ring in rings:
		result.append_array(ring)
	return result


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		first: Color, second: Color, third: Color, fourth: Color, outward: Vector3) -> void:
	_face(surface, a, b, c, first, second, third, outward)
	_face(surface, a, c, d, first, third, fourth, outward)


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		first: Color, second: Color, third: Color, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(outward) < 0.0:
		_emit(surface, a, first, -normal)
		_emit(surface, c, third, -normal)
		_emit(surface, b, second, -normal)
	else:
		_emit(surface, a, first, normal)
		_emit(surface, b, second, normal)
		_emit(surface, c, third, normal)


static func _emit(surface: SurfaceTool, vertex: Vector3, colour: Color, normal: Vector3) -> void:
	surface.set_color(colour)
	surface.set_normal(normal)
	surface.add_vertex(vertex)
