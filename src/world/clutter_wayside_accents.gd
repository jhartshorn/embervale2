extends RefCounted
## Small companions for the three wayside stops, followed by three verge plants.

const VARIANT_COUNT := 8
const BARK := Color("765041")
const CUT_WOOD := Color("e6b77b")
const OLD_WOOD := Color("84725b")
const LEAF_DARK := Color("4e713d")
const LEAF_LIGHT := Color("a7c470")

static var _meshes: Array[ArrayMesh] = [null, null, null, null, null, null, null, null]


static func mesh(variant: int) -> Mesh:
	if _meshes[variant] == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		match variant:
			0: _chopping_round(surface)
			1: _repair_scraps(surface)
			2: _cold_hearth(surface)
			3: _dwarf_scrub(surface)
			4: _verge_flowers(surface)
			5: _dry_seed_heads(surface)
			6: _woodland_scrub(surface)
			7: _heath_scrub(surface)
		_meshes[variant] = surface.commit()
	return _meshes[variant]


static func _chopping_round(surface: SurfaceTool) -> void:
	var base := Vector3(-0.16, 0.0, -0.10)
	var cut := base + Vector3(0.031, 0.41, 0.015)
	var foot := _ring(base, Vector2(0.35, 0.28), 8, 0.10, 0.08)
	var shoulder := _ring(base + Vector3.UP * 0.12, Vector2(0.29, 0.25), 8, 0.10, 0.08)
	var bark_edge := _ring(cut, Vector2(0.25, 0.21), 8, 0.10, 0.08)
	_band(surface, foot, shoulder, BARK.darkened(0.27), BARK)
	_band(surface, shoulder, bark_edge, BARK, BARK.lightened(0.11))
	var sapwood := _ring(cut + Vector3.UP * 0.005, Vector2(0.218, 0.182), 8, 0.10, 0.06)
	var growth := _ring(cut + Vector3(0.008, 0.006, -0.014), Vector2(0.13, 0.103), 8, 0.10, 0.11)
	_band(surface, bark_edge, sapwood, BARK, CUT_WOOD.lightened(0.20))
	_band(surface, sapwood, growth, CUT_WOOD, Color("bb8959"))
	_disk(surface, cut + Vector3(0.027, 0.005, 0.006), growth, CUT_WOOD.lightened(0.09))
	# A split across the end and mixed-size wedges distinguish a worked round.
	_spar(surface, cut + Vector3(-0.12, 0.009, 0.065), cut + Vector3(0.10, 0.011, -0.079),
		0.018, 0.012, 0.006, Color("a06e4d"))
	_wedge(surface, Vector3(0.42, 0, 0.04), Vector2(0.32, 0.47), 0.19, 0.54, CUT_WOOD)
	_wedge(surface, Vector3(0.25, 0, 0.38), Vector2(0.20, 0.32), 0.12, -0.63, Color("d69e65"))
	_wedge(surface, Vector3(0.62, 0, 0.23), Vector2(0.18, 0.25), 0.09, 1.41, CUT_WOOD.lightened(0.12))
	for point: Vector3 in [Vector3(-0.36, 0.01, 0.27), Vector3(-0.22, 0.01, 0.34), Vector3(0.06, 0.01, 0.44),
		Vector3(0.38, 0.01, 0.58), Vector3(0.61, 0.01, -0.23)]:
		_chip(surface, point, point.x * 12.0 + point.z * 2.0, Color("dda671"))


static func _repair_scraps(surface: SurfaceTool) -> void:
	var oak := Color("9a8263")
	var peg := Vector3(-0.38, 0, -0.19)
	var head := peg + Vector3(-0.13, 0.56, 0.055)
	_spar(surface, peg, head, 0.16, 0.12, 0.13, OLD_WOOD)
	_spar(surface, peg.lerp(head, 0.62), peg.lerp(head, 0.76), 0.171, 0.171, 0.142, Color("a0aa8e"))
	_spar(surface, Vector3(-0.54, 0.055, 0.21), Vector3(0.63, 0.10, 0.32), 0.19, 0.14, 0.12, oak)
	_spar(surface, Vector3(-0.48, 0.13, 0.35), Vector3(0.41, 0.17, 0.14), 0.14, 0.11, 0.11, Color("a08a69"))
	_spar(surface, Vector3(-0.18, 0.024, -0.41), Vector3(0.51, 0.058, -0.34), 0.076, 0.064, 0.047, BARK)
	_spar(surface, Vector3(0.35, 0.027, -0.46), Vector3(0.49, 0.04, -0.18), 0.068, 0.052, 0.055, Color("596361"))
	_wedge(surface, Vector3(-0.42, 0, 0.01), Vector2(0.29, 0.38), 0.14, 0.35, Color("92775b"))
	_wedge(surface, Vector3(0.31, 0, -0.10), Vector2(0.29, 0.23), 0.11, 0.41, Color("c79c6d"))
	for point: Vector3 in [Vector3(0.58, 0.012, 0.06), Vector3(-0.24, 0.011, 0.53), Vector3(0.15, 0.01, 0.50)]:
		_chip(surface, point, -0.5 + point.x * 2.0, Color("c2a67c"))


static func _cold_hearth(surface: SurfaceTool) -> void:
	var centre := Vector3(-0.12, 0.012, 0.0)
	var ash := _ring(centre, Vector2(0.43, 0.37), 8, 0.17, 0.06)
	_disk(surface, centre + Vector3(0.01, 0.012, 0.031), ash, Color("746458"))
	for index in 7:
		var angle := index * TAU / 7.0 + 0.27
		var point := centre + Vector3(cos(angle) * 0.45, -0.007, sin(angle) * 0.38)
		var radius := 0.16 + 0.024 * sin(index * 4.2)
		var ink := Color("777d6e").lerp(Color("9a9680"), 0.45 + 0.4 * cos(index * 3.2))
		var foot := _ring(point, Vector2(radius * 0.81, radius * 0.72), 4, angle, 0.12)
		var cap := _ring(point + Vector3.UP * (0.08 + 0.03 * sin(index * 3.7)),
			Vector2(radius, radius * 0.83), 4, angle, 0.11)
		_band(surface, foot, cap, ink.darkened(0.18), ink)
		_disk(surface, point + Vector3(-0.03, 0.16, 0.022), cap, ink.lightened(0.09))
	_spar(surface, centre + Vector3(-0.21, 0.036, -0.11), centre + Vector3(0.16, 0.072, 0.12),
		0.13, 0.105, 0.07, Color("4f4039"))
	_spar(surface, centre + Vector3(0.19, 0.04, -0.15), centre + Vector3(-0.04, 0.07, 0.19),
		0.103, 0.085, 0.058, Color("59463b"))
	for fleck: Vector3 in [Vector3(-0.13, 0.031, 0.23), Vector3(0.10, 0.028, -0.16)]:
		_chip(surface, centre + fleck, fleck.x * 8.0, Color("9a755b"))
	var kettle := Vector3(0.58, 0.012, 0.18)
	var iron := Color("58605c")
	var foot := _ring(kettle, Vector2(0.134, 0.126), 6, 0.18)
	var bulge := _ring(kettle + Vector3.UP * 0.10, Vector2(0.18, 0.161), 6, 0.18)
	var lip := _ring(kettle + Vector3.UP * 0.273, Vector2(0.137, 0.134), 6, 0.18)
	_band(surface, foot, bulge, iron.darkened(0.22), iron)
	_band(surface, bulge, lip, iron, iron.lightened(0.17))
	_disk(surface, kettle + Vector3.UP * 0.25, lip, iron.darkened(0.47))
	_spar(surface, kettle + Vector3(-0.16, 0.20, 0.02), kettle + Vector3(-0.098, 0.366, 0.02),
		0.044, 0.043, 0.044, iron)
	_spar(surface, kettle + Vector3(0.16, 0.20, 0.02), kettle + Vector3(0.098, 0.366, 0.02),
		0.044, 0.043, 0.044, iron)
	_spar(surface, kettle + Vector3(-0.112, 0.366, 0.02), kettle + Vector3(0.112, 0.366, 0.02),
		0.047, 0.046, 0.045, OLD_WOOD)


static func _dwarf_scrub(surface: SurfaceTool) -> void:
	var centres := [Vector3(-0.24, 0.25, 0.08), Vector3(0.12, 0.36, -0.10),
		Vector3(0.30, 0.21, 0.22), Vector3(-0.09, 0.18, -0.32)]
	for index in centres.size():
		var centre: Vector3 = centres[index]
		var rise := 0.10 + 0.029 * (index % 2)
		var spread := 0.23 + 0.039 * cos(index * 2.4)
		var field := Color("6e9a53").lerp(Color("87a958"), 0.20 + 0.16 * index)
		var bottom_center := Vector3(centre.x * 0.68, centre.y - 0.155, centre.z * 0.68)
		var bottom := _ring(bottom_center, Vector2(spread * 0.61, spread * 0.61), 5, index * 0.88, 0.12)
		var edge := _ring(centre, Vector2(spread, spread * 0.90), 5, index * 0.88, 0.12)
		_band(surface, bottom, edge, LEAF_DARK, field)
		_disk(surface, centre + Vector3(0.031, rise, -0.02), edge, field.lightened(0.13))
		for petal in 5:
			var angle := petal * TAU / 5.0 + index * 0.89
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			var start := centre + direction * 0.065 + Vector3.UP * rise * 0.64
			var finish := centre + direction * (spread * 1.08 + 0.041) + Vector3.UP * (0.008 + 0.077 * sin(petal * 3.1))
			_leaf(surface, start, finish, 0.075 + 0.023 * cos(angle), field, LEAF_LIGHT)
	_spar(surface, Vector3(0.03, 0.0, 0.06), centres[1], 0.075, 0.038, 0.060, BARK)


static func _verge_flowers(surface: SurfaceTool) -> void:
	var heads := [Vector3(-0.19, 0.51, 0.14), Vector3(0.23, 0.40, -0.083),
		Vector3(-0.39, 0.30, -0.23), Vector3(0.34, 0.33, 0.32), Vector3(0.08, 0.58, -0.32)]
	var pink := Color("d47683")
	var blush := Color("f0b2a6")
	var cream := Color("f2d8ad")
	var blooms := [pink, blush, cream, pink.lightened(0.18), Color("cf80a2")]
	for index in heads.size():
		var head: Vector3 = heads[index]
		var base := Vector3(head.x * 0.43, -0.009, head.z * 0.41)
		_stem(surface, base, head, 0.025, LEAF_DARK, LEAF_LIGHT)
		var side := Vector3(cos(index * 3.4), 0.15, sin(index * 3.4))
		_leaf(surface, base.lerp(head, 0.40), base.lerp(head, 0.40) + side * 0.27, 0.057, LEAF_DARK, LEAF_LIGHT)
		_leaf(surface, base.lerp(head, 0.55), base.lerp(head, 0.55) - side * 0.23, 0.052,
			Color("60874b"), LEAF_LIGHT)
		var diameter := 0.125 + 0.026 * cos(index * 1.93)
		var ink: Color = blooms[index]
		for petal in 5:
			var angle := petal * TAU / 5.0 + index * 1.27
			var forward := Vector3(cos(angle), 0.0, sin(angle))
			var across := Vector3(-forward.z, 0.0, forward.x)
			var root := head + forward * 0.025
			var mid := head + forward * diameter * 0.65 + Vector3.UP * 0.021
			var tip := head + forward * diameter + Vector3.UP * (0.021 + 0.022 * sin(angle))
			_face(surface, root, mid - across * diameter * 0.35, tip, ink.darkened(0.19), ink, ink.lightened(0.19))
			_face(surface, root, tip, mid + across * diameter * 0.35, ink.darkened(0.19), ink.lightened(0.19), ink)
		var pollen := _ring(head + Vector3.UP * 0.011, Vector2(0.044, 0.044), 5, float(index))
		_disk(surface, head + Vector3.UP * 0.031, pollen, Color("f0c269").lightened(0.13 * (index % 2)))


static func _dry_seed_heads(surface: SurfaceTool) -> void:
	var dull := Color("737445")
	var straw := Color("c7a267")
	var wheat := Color("e0c487")
	for index in 7:
		var angle := float(index) * 2.39996
		var bearing := Vector3(cos(angle), 0.0, sin(angle))
		var base := bearing * (0.027 + 0.023 * index)
		var reach := 0.24 + 0.041 * index
		var height := 0.46 + 0.13 * sin(index * 1.63)
		var head := base + bearing * reach + Vector3.UP * height + Vector3(0.09, 0.0, -0.06)
		_stem(surface, base, head, 0.023, dull, straw)
		_leaf(surface, base, base + bearing * (reach + 0.095) + Vector3.UP * (height * 0.63),
			0.045, dull, straw)
		_leaf(surface, base.lerp(head, 0.34), base + bearing.rotated(Vector3.UP, 0.39) * 0.32 + Vector3.UP * 0.21,
			0.034, straw.darkened(0.23), wheat)
		var tips := _ring(head, Vector2(0.047, 0.042), 4, angle)
		_disk(surface, head + Vector3.UP * 0.117 + bearing * 0.045, tips, wheat)
		_disk(surface, head - Vector3.UP * 0.052, tips, straw, true)
	for point: Vector3 in [Vector3(0.41, 0.01, 0.21), Vector3(-0.11, 0.01, -0.39), Vector3(-0.44, 0.01, 0.08)]:
		_leaf(surface, point, point * 1.21 + Vector3.UP * 0.051, 0.044, dull, straw)


static func _woodland_scrub(surface: SurfaceTool) -> void:
	var fern := Color("517443")
	var olive := Color("749456")
	var centres := [Vector3(-0.48, 0.46, 0.08), Vector3(0.10, 0.65, -0.19),
		Vector3(0.48, 0.44, 0.24), Vector3(-0.11, 0.30, 0.49),
		Vector3(0.47, 0.40, -0.46)]
	var spreads := [Vector2(0.48, 0.44), Vector2(0.57, 0.49), Vector2(0.49, 0.41),
		Vector2(0.46, 0.41), Vector2(0.40, 0.43)]
	for index in centres.size():
		var ink := fern.lerp(olive, [0.26, 0.58, 0.41, 0.35, 0.27][index])
		_scrub_lobe(surface, centres[index], spreads[index], 0.33 + 0.046 * (index % 2), index * 1.13, ink)
	var litter := Color("4d693c")
	_scrub_edges(surface, litter, Color("8a9b53"), 0.72, 9)
	for index in 5:
		var centre: Vector3 = centres[index]
		var phase := index * 2.39996
		var move := Vector3(cos(phase), 0.0, sin(phase))
		var root := centre + move * 0.075 + Vector3.UP * 0.31
		_leaf(surface, root, root + move * 0.29 + Vector3.UP * 0.058, 0.093, fern, olive.lightened(0.09))


static func _heath_scrub(surface: SurfaceTool) -> void:
	var dusty := Color("6e7e59")
	var straw := Color("ae9f67")
	var centres := [Vector3(-0.58, 0.35, -0.08), Vector3(-0.15, 0.53, 0.09),
		Vector3(0.37, 0.43, -0.20), Vector3(0.61, 0.25, 0.27)]
	var spreads := [Vector2(0.39, 0.46), Vector2(0.47, 0.45), Vector2(0.45, 0.48), Vector2(0.36, 0.42)]
	for index in centres.size():
		var ink := dusty.lerp(straw, [0.09, 0.21, 0.15, 0.29][index])
		_scrub_lobe(surface, centres[index], spreads[index], 0.29 + 0.046 * (index % 2), 0.13 + index * 0.57, ink)
	var tips := [Vector3(-0.53, 0.79, 0.24), Vector3(-0.15, 0.91, 0.16),
		Vector3(0.27, 0.93, -0.38), Vector3(0.51, 0.71, -0.44)]
	for index in tips.size():
		var head: Vector3 = tips[index]
		var base := Vector3(head.x * 0.62, 0.12, head.z * 0.58)
		_stem(surface, base, head, 0.033, BARK.lerp(dusty, 0.32), straw)
		var lean := Vector3(cos(index * 1.8), 0.19, sin(index * 1.8))
		_leaf(surface, base.lerp(head, 0.73), head + lean * 0.22, 0.073, dusty, straw)
	_scrub_edges(surface, Color("6d7348"), straw, 0.75, 9)


static func _scrub_lobe(surface: SurfaceTool, centre: Vector3, spread: Vector2, rise: float, turn: float, ink: Color) -> void:
	var ankle := _ring(centre - Vector3.UP * (rise * 0.61), spread * 0.56, 6, turn, 0.11)
	var skirt := _ring(centre, spread, 6, turn, 0.11)
	var shoulder := _ring(centre + Vector3(0.03, rise * 0.64, -0.026), spread * 0.73, 6, turn, 0.11)
	_band(surface, ankle, skirt, ink.darkened(0.24), ink)
	_band(surface, skirt, shoulder, ink, ink.lightened(0.07))
	_disk(surface, centre + Vector3(0.049, rise, 0.022), shoulder, ink.lightened(0.16))


static func _scrub_edges(surface: SurfaceTool, dark: Color, tip: Color, spread: float, leaves: int) -> void:
	for index in leaves:
		var angle := index * 2.39996
		var bearing := Vector3(cos(angle), 0.0, sin(angle))
		var root := bearing * (spread * (0.43 + 0.078 * cos(index * 2.17))) + Vector3.UP * 0.084
		var end := bearing * (spread * (1.11 + 0.12 * cos(index))) + Vector3.UP * (0.038 + 0.12 * (index % 3))
		_leaf(surface, root, end, 0.075 + 0.028 * cos(index * 2.0), dark, tip)


static func _ring(centre: Vector3, radius: Vector2, sides: int, turn: float, wobble := 0.0) -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in sides:
		var angle := index * TAU / sides + turn
		var irregular := 1.0 + wobble * sin(index * 2.39)
		points.append(centre + Vector3(cos(angle) * radius.x, 0.0, sin(angle) * radius.y) * irregular)
	return points


static func _band(surface: SurfaceTool, lower: PackedVector3Array, upper: PackedVector3Array, base: Color, edge: Color) -> void:
	for index in lower.size():
		var next := (index + 1) % lower.size()
		var shade := 1.0 + 0.072 * cos(index * 2.35)
		_face(surface, lower[index], lower[next], upper[next], base * shade, base * shade, edge * shade)
		_face(surface, lower[index], upper[next], upper[index], base * shade, edge * shade, edge * shade)


static func _disk(surface: SurfaceTool, centre: Vector3, edge: PackedVector3Array, ink: Color, reverse := false) -> void:
	for index in edge.size():
		var next := (index + 1) % edge.size()
		var dusk := ink.darkened(0.15 + 0.045 * sin(index * 2.4))
		if reverse:
			_face(surface, centre, edge[next], edge[index], ink, dusk, dusk)
		else:
			_face(surface, centre, edge[index], edge[next], ink, dusk, dusk)


static func _spar(surface: SurfaceTool, from: Vector3, to: Vector3, root: float, tip: float, thickness: float, ink: Color) -> void:
	var shaft := (to - from).normalized()
	var across := Vector3.UP.cross(shaft).normalized() if absf(shaft.y) < 0.99 else Vector3.RIGHT
	var depth := across.cross(shaft).normalized()
	var ends := PackedVector3Array()
	var cap := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		ends.append(from + across * corner.x * root * 0.5 + depth * corner.y * thickness * 0.5)
		cap.append(to + across * corner.x * tip * 0.5 + depth * corner.y * thickness * 0.49)
	_band(surface, ends, cap, ink.darkened(0.16), ink)
	_face(surface, cap[0], cap[1], cap[2], ink.lightened(0.18), ink.lightened(0.18), ink.lightened(0.18))
	_face(surface, cap[0], cap[2], cap[3], ink.lightened(0.18), ink.lightened(0.18), ink.lightened(0.18))


static func _wedge(surface: SurfaceTool, centre: Vector3, size: Vector2, height: float, heading: float, ink: Color) -> void:
	var wide := Vector3(cos(heading), 0, sin(heading))
	var deep := Vector3(-wide.z, 0, wide.x)
	var points := [Vector2(-0.50, -0.42), Vector2(0.46, -0.51), Vector2(0.38, 0.51), Vector2(-0.35, 0.37)]
	var floor := PackedVector3Array()
	var edge := PackedVector3Array()
	for index in points.size():
		var corner: Vector2 = points[index]
		var offset := wide * corner.x * size.x + deep * corner.y * size.y
		floor.append(centre + offset)
		edge.append(centre + offset * 0.81 + Vector3.UP * height * (0.75 if index in [0, 1] else 0.16))
	_band(surface, floor, edge, ink.darkened(0.38), ink.darkened(0.11))
	_face(surface, edge[0], edge[1], edge[2], ink.lightened(0.15), ink, ink.darkened(0.08))
	_face(surface, edge[0], edge[2], edge[3], ink.lightened(0.15), ink.darkened(0.08), ink)


static func _chip(surface: SurfaceTool, centre: Vector3, heading: float, ink: Color) -> void:
	var direction := Vector3(cos(heading), 0.0, sin(heading))
	var across := Vector3(-direction.z, 0.0, direction.x)
	var tail := centre - direction * (0.097 + 0.018 * sin(heading))
	var tip := centre + direction * (0.10 + 0.013 * cos(heading))
	var ridge := centre + Vector3.UP * 0.032
	_face(surface, tail, centre - across * 0.038, ridge, ink.darkened(0.19), ink.darkened(0.16), ink.lightened(0.16))
	_face(surface, centre - across * 0.038, tip, ridge, ink.darkened(0.16), ink, ink.lightened(0.16))
	_face(surface, tail, ridge, centre + across * 0.038, ink.darkened(0.19), ink.lightened(0.16), ink)
	_face(surface, ridge, tip, centre + across * 0.038, ink.lightened(0.16), ink, ink)


static func _stem(surface: SurfaceTool, root: Vector3, top: Vector3, width: float, base: Color, leaf: Color) -> void:
	for across: Vector3 in [Vector3.RIGHT * width, Vector3.BACK * width]:
		_face(surface, root + across, root - across, top - across * 0.37, base, base, leaf)
		_face(surface, root + across, top - across * 0.37, top + across * 0.37, base, leaf, leaf)


static func _leaf(surface: SurfaceTool, root: Vector3, tip: Vector3, width: float, low: Color, high: Color) -> void:
	var axis := tip - root
	var across := Vector3(-axis.z, 0.0, axis.x).normalized() * width
	var centre := root.lerp(tip, 0.53)
	var ridge := centre + Vector3.UP * width * 0.49
	_face(surface, root, centre - across, ridge, low, low, high)
	_face(surface, centre - across, tip, ridge, low, high, high)
	_face(surface, root, ridge, centre + across, low, high, low.lerp(high, 0.38))
	_face(surface, ridge, tip, centre + across, high, high, low.lerp(high, 0.38))


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, first: Color, second: Color, third: Color) -> void:
	surface.set_normal((c - a).cross(b - a).normalized())
	surface.set_color(first)
	surface.add_vertex(a)
	surface.set_color(second)
	surface.add_vertex(b)
	surface.set_color(third)
	surface.add_vertex(c)
