extends RefCounted

const VARIANT_COUNT := 4
const CAP_SIDES := 6
const STEM_SIDES := 5
const STEM_SHADE := Color("9f8a73")
const STEM_LIGHT := Color("e3ceb0")
const FERN_ROOT := Color("456034")
const FERN_LEAF := Color("7eaa59")
const FERN_EDGE := Color("c1ce79")

static var meshes: Array[ArrayMesh] = [null, null, null, null]


static func mesh(variant: int) -> Mesh:
	if meshes[variant] == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		match variant:
			0:
				_oyster_bark(surface)
			1:
				_fiddleheads(surface)
			2:
				_woodland_caps(surface)
			3:
				_bank_ferns(surface)
		meshes[variant] = surface.commit()
	return meshes[variant]


static func _oyster_bark(surface: SurfaceTool) -> void:
	var bark := PackedVector3Array([
		Vector3(-0.70, 0.02, 0.06), Vector3(0.61, 0.02, -0.44),
		Vector3(0.74, 0.01, -0.11), Vector3(-0.54, 0.01, 0.42),
		Vector3(-0.57, 0.29, 0.08), Vector3(0.55, 0.13, -0.34),
		Vector3(0.66, 0.21, -0.13), Vector3(-0.47, 0.35, 0.30),
	])
	var low := Color("5d4031")
	var high := Color("9c7852")
	for i in 4:
		var next := (i + 1) % 4
		_face(surface, bark[i], bark[next], bark[i + 4], low, low, high)
		_face(surface, bark[next], bark[next + 4], bark[i + 4], low, high, high)
	_face(surface, bark[4], bark[5], bark[6], high, Color("8b975b"), high)
	_face(surface, bark[4], bark[6], bark[7], high, high, Color("b39065"))
	var golden := Color("da9a41")
	var rust := Color("c97736")
	_cap(surface, Vector3(-0.43, 0.38, 0.25), 0.34, 0.48, golden, 0.8)
	_cap(surface, Vector3(-0.19, 0.31, 0.41), 0.26, 0.49, Color("efa755"), 0.2)
	_cap(surface, Vector3(0.12, 0.22, 0.26), 0.21, 0.47, rust, -0.5)
	_cap(surface, Vector3(0.40, 0.19, -0.08), 0.14, 0.67, golden, -1.4)
	_cap(surface, Vector3(-0.44, 0.58, 0.16), 0.22, 0.62, rust, 0.9)
	# Moss and leaf litter break up the straight piece of bark.
	_leaf(surface, Vector3(0.49, 0.18, -0.22), Vector3(0.31, 0.29, -0.08), 0.13, FERN_ROOT, FERN_LEAF)
	_litter(surface, Vector3(0.05, 0.02, 0.41), 0.5, Color("9d744a"))


static func _fiddleheads(surface: SurfaceTool) -> void:
	_fern(surface, Vector3(-0.20, 0.02, 0.12), 0.77, 0.49, 0.3, 5, FERN_LEAF, FERN_EDGE)
	_fern(surface, Vector3(0.53, 0.02, -0.31), 0.45, 0.31, -0.8, 3, Color("658c49"), Color("a8bb66"))
	_curl(surface, Vector3(0.10, 0.03, 0.31), 0.53, 1.0)
	_curl(surface, Vector3(0.20, 0.03, 0.15), 0.67, -0.5)
	_litter(surface, Vector3(0.06, 0.02, -0.36), -0.8, Color("9b7753"))


static func _woodland_caps(surface: SurfaceTool) -> void:
	_fungus(surface, Vector3(-0.40, 0.01, 0.07), 0.62, 0.34, Color("be6d6a"), 0.8)
	_fungus(surface, Vector3(0.16, 0.02, -0.18), 0.36, 0.27, Color("dec496"), 2.7)
	_fungus(surface, Vector3(0.18, 0.01, 0.34), 0.27, 0.19, Color("e8cea3"), -1.2)
	_fungus(surface, Vector3(0.53, 0.01, -0.47), 0.45, 0.20, Color("a85e59"), 1.8)
	_fern(surface, Vector3(-0.43, 0.02, -0.32), 0.49, 0.40, -1.7, 3, FERN_LEAF, FERN_EDGE)
	_litter(surface, Vector3(0.32, 0.02, 0.05), 2.1, Color("9a5d46"))


static func _bank_ferns(surface: SurfaceTool) -> void:
	_fern(surface, Vector3(0.15, 0.01, -0.17), 0.80, 0.41, -0.7, 5, Color("5c9676"), Color("a9c681"))
	_fern(surface, Vector3(-0.40, 0.02, 0.20), 0.48, 0.33, 1.2, 2, Color("557f68"), Color("a8b875"))
	_fungus(surface, Vector3(0.42, 0.02, 0.31), 0.34, 0.27, Color("8f71ae"), 1.0)
	_fungus(surface, Vector3(0.64, 0.02, 0.55), 0.23, 0.23, Color("b185b6"), 1.7)
	_litter(surface, Vector3(-0.30, 0.02, 0.44), 1.6, Color("888252"), 3)


static func _fungus(surface: SurfaceTool, root: Vector3, height: float, radius: float, ink: Color, angle: float) -> void:
	var lean := Vector3(cos(angle), 0.0, sin(angle)) * height * 0.17
	var crown := root + Vector3.UP * height + lean
	for side in STEM_SIDES:
		var a := _spoke(side, STEM_SIDES, angle)
		var b := _spoke(side + 1, STEM_SIDES, angle)
		var foot_a := root + a * radius * 0.28
		var foot_b := root + b * radius * 0.28
		var tip_a := crown + a * radius * 0.19
		var tip_b := crown + b * radius * 0.19
		_face(surface, foot_a, foot_b, tip_a, STEM_SHADE, STEM_SHADE, STEM_LIGHT)
		_face(surface, foot_b, tip_b, tip_a, STEM_SHADE, STEM_LIGHT, STEM_LIGHT)
	_cap(surface, crown, radius, 0.87, ink, angle)


static func _cap(surface: SurfaceTool, centre: Vector3, radius: float, oval: float, ink: Color, angle: float) -> void:
	var rim := PackedVector3Array()
	var shoulder := PackedVector3Array()
	for side in CAP_SIDES:
		var spoke := _spoke(side, CAP_SIDES, 0.0)
		spoke.z *= oval
		var turn := float(side) * 2.40 + angle
		var offset := spoke.rotated(Vector3.UP, angle) * radius * (0.94 + 0.10 * sin(turn))
		rim.append(centre + offset - Vector3.UP * radius * (0.05 + 0.05 * sin(turn)))
		shoulder.append(centre + offset * 0.70 + Vector3.UP * radius * 0.21)
	var peak := centre + Vector3.UP * radius * 0.32
	var edge := ink.darkened(0.14)
	var glow := ink.lightened(0.28)
	var gills := Color("b09369").lerp(ink, 0.23)
	for side in CAP_SIDES:
		var next := (side + 1) % CAP_SIDES
		var lip := edge.lerp(glow, 0.20 + 0.12 * sin(side * 2.40 + angle))
		_face(surface, rim[side], rim[next], shoulder[side], lip, edge, ink)
		_face(surface, rim[next], shoulder[next], shoulder[side], edge, ink, ink)
		_face(surface, peak, shoulder[side], shoulder[next], glow, ink, ink)
		_face(surface, centre, rim[next], rim[side], gills, lip, lip)


static func _fern(surface: SurfaceTool, root: Vector3, reach: float, height: float, turn: float, fronds: int, ink: Color, tip: Color) -> void:
	for index in fronds:
		var angle := turn + float(index) * TAU / fronds + sin(index * 2.40) * 0.19
		var forward := Vector3(cos(angle), 0.0, sin(angle))
		var sideways := Vector3(-forward.z, 0.0, forward.x)
		var frond_reach := reach * (0.86 + 0.12 * sin(index * 2.40 + turn))
		var frond_height := height * (0.84 + 0.14 * cos(index * 2.40))
		var previous := root
		for rung in 3:
			var t := float(rung + 1) * 0.25
			var centre := root + forward * frond_reach * t
			centre += Vector3.UP * frond_height * sin(t * 1.95)
			var stalk := sideways * 0.014
			_face(surface, previous + stalk, previous - stalk, centre - stalk, FERN_ROOT, FERN_ROOT, ink)
			_face(surface, previous + stalk, centre - stalk, centre + stalk, FERN_ROOT, ink, ink)
			var spread := frond_reach * (0.25 - rung * 0.061)
			for side: float in [-1.0, 1.0]:
				var end := centre + sideways * spread * side + forward * (0.12 - rung * 0.021)
				_pinna(surface, centre, end + Vector3.DOWN * 0.018, spread * 0.28, ink, tip)
			previous = centre
		_pinna(surface, previous, root + forward * frond_reach + Vector3.UP * frond_height * 0.89, 0.026, ink, tip)


static func _curl(surface: SurfaceTool, base: Vector3, height: float, turn: float) -> void:
	var centre := base + Vector3.UP * height
	var previous := base
	var inner := base
	for index in 9:
		var t := float(index) / 8.0
		var angle := turn + t * (TAU + 0.9)
		var forward := Vector3(cos(angle), 0.0, sin(angle))
		var radius := lerpf(0.16, 0.035, t)
		var outer_now := centre + forward * radius
		var inner_now := centre + forward * (radius - 0.032)
		if index == 0:
			var side := Vector3(-forward.z, 0.0, forward.x) * 0.023
			_face(surface, base + side, base - side, outer_now, FERN_ROOT, FERN_ROOT, FERN_LEAF)
		else:
			_face(surface, previous, inner_now, inner, FERN_LEAF, FERN_EDGE, FERN_EDGE)
			_face(surface, previous, outer_now, inner_now, FERN_LEAF, FERN_LEAF, FERN_EDGE)
		previous = outer_now
		inner = inner_now


static func _litter(surface: SurfaceTool, centre: Vector3, turn: float, ink: Color, count: int = 4) -> void:
	for i in count:
		var spread := _spoke(i, count, turn)
		var origin := centre + spread * 0.16
		var tip := origin + spread.rotated(Vector3.UP, 0.42 - 0.30 * i) * (0.16 + i * 0.021)
		_leaf(surface, origin, tip + Vector3.UP * 0.017, 0.047, ink.darkened(0.10 * i), ink.lightened(0.20))


static func _pinna(surface: SurfaceTool, start: Vector3, finish: Vector3, width: float, ink: Color, tip: Color) -> void:
	var axis := finish - start
	var side := Vector3(-axis.z, 0.0, axis.x).normalized() * width
	var mid := start.lerp(finish, 0.53) - Vector3.UP * width * 0.42
	_face(surface, start, mid - side, finish, ink, ink.darkened(0.13), tip)
	_face(surface, start, finish, mid + side, ink, tip, ink.lightened(0.10))


static func _leaf(surface: SurfaceTool, start: Vector3, finish: Vector3, width: float, ink: Color, tip: Color) -> void:
	var axis := finish - start
	var side := Vector3(-axis.z, 0.0, axis.x).normalized() * width
	var mid := start.lerp(finish, 0.54)
	var ridge := mid + Vector3.UP * width * 0.43
	_face(surface, start, mid - side, ridge, ink, ink, tip)
	_face(surface, mid - side, finish, ridge, ink, tip, tip)
	_face(surface, start, ridge, mid + side, ink, tip, ink)
	_face(surface, ridge, finish, mid + side, tip, tip, ink)


static func _spoke(index: int, count: int, angle: float) -> Vector3:
	var heading := angle + float(index) * TAU / count
	return Vector3(cos(heading), 0.0, sin(heading))


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, first: Color, second: Color, third: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	surface.set_normal(normal)
	surface.set_color(first)
	surface.add_vertex(a)
	surface.set_color(second)
	surface.add_vertex(b)
	surface.set_color(third)
	surface.add_vertex(c)
